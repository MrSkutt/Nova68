; To Do: a list of things to do, ticked off as they are done, an app (see the manual's Apps).
;
; The list is a text file, as Markdown writes one ("# A heading", "- [ ] to do", "- [x] done"), so
; that the editor, Help and anyone else can read it and write in it too: /system/To Do.todo, or one
; opened (a double-click on a .todo). It is read again when the window comes to the front, and
; each second while it is in front if it changed on the drive (nothing being typed), and saved at
; each change. A line is kept as the file has it, however long, with the spaces and the empty lines
; before it: only what is changed here is changed there. A list too long to be read whole is only
; shown, never saved; one that could not be saved is said to be so, and tried again.
;
; Typed text goes into the field at the top; Return adds it as a task (after the row chosen, or at
; the end of the first part, before its second heading), "# …" as a heading. A click on a task's box ticks it; a click on a row chooses it, Up
; and Down too; a double-click (or Return with nothing typed) edits its text in the field, Return
; keeps it, Esc not. Space ticks the row chosen, Backspace (nothing typed) takes it away, Cmd+Up
; and Cmd+Down move it. Clear Done takes away the tasks done, for good (it asks, "Sure?": pressed again); Hide Done only leaves them out
; of sight (and the headings with nothing left under them), until Show Done: they stay in the file. One
; ticked then stays a moment before it goes. The right button (or Ctrl+click) on
; a row chooses it and has a menu: Mark Done (or Not Done), Edit, Move Up, Move Down and Delete;
; below the rows, Hide Done, Clear Done and Print.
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
ITEMS_MAX       equ     8000
ITEM            equ     16
I_KIND          equ     0                       ; B
I_DONE          equ     1                       ; B
I_BLANKS        equ     2                       ; B  the empty lines before it
I_KEPT          equ     3                       ; B  ticked just now: still shown a moment, done or not
I_LINE          equ     4                       ; L  its line as the file has it, ending with 0 (in texts)
I_TEXT          equ     8                       ; L  its text, in the line
I_BOX           equ     12                      ; L  what is in its box, in the line (0: no box)
FIELD_MAX       equ     1000                    ; the most that is typed
SHOWN_MAX       equ     400                     ; the most of a text that is drawn (more than any screen's width)
K_TASK          equ     1
K_HEAD          equ     2
K_NOTE          equ     3
FILE_MAX        equ     $40000                  ; a list: less than 256 KB
KEPT_FOR        equ     75                      ; frames
SURE_FOR        equ     240
TEXTS_MAX       equ     (FILE_MAX*3)            ; its lines, and those changed since it was read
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
C_RED           equ     19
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
        bsr     read_hide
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
tick:   tst.w   sure                            ; Clear Done's question: not answered, no longer asked
        beq.s   .asked
        subq.w  #1,sure
        bne.s   .asked
        move.w  d1,infront
        bra     redraw
.asked: tst.w   waiting                         ; those ticked a moment ago, out of sight now
        beq.s   .now
        subq.w  #1,waiting
        bne.s   .now
        move.w  d1,infront
        bsr     let_go
        bra     redraw
.now:   move.w  infront,d0
        move.w  d1,infront
        tst.w   d1
        beq     none
        tst.w   d0
        bne.s   .poll
        tst.w   unsaved                         ; (what is here is newer)
        bne     none
        bsr     load
        bra     redraw
.again: bsr     save
        tst.w   unsaved
        bne     none
        bra     redraw
.poll:  addq.w  #1,polled                       ; in front: each second, changed on the drive
        cmp.w   #60,polled                      ; (written by someone else) and nothing being
        blo     none                            ; typed: read again, not written over later
        clr.w   polled
        tst.w   unsaved                         ; (not saved the last time: tried again)
        bne.s   .again
        tst.w   editing
        bpl     none
        tst.b   field
        bne     none
        lea     keep,a0
        lea     fbuf,a1
        move.l  #FILE_MAX,d1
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
load:   movem.l d0-d1/a0-a1,-(sp)
        clr.w   cut
        clr.w   unsaved
        lea     keep,a0
        lea     fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bpl.s   .read
        cmp.l   #-1,d0                          ; none yet: an empty list (one that cannot be read: not
        beq.s   .none                           ; to be written over)
        move.w  #1,cut
.none:  moveq   #0,d0
.read:  lea     fbuf,a0
        bsr     sum_of                          ; (what it was, to see it changed)
        move.l  d1,file_sum
        move.l  d0,file_len
        clr.b   (a0,d0.l)
        cmp.l   #FILE_MAX,d0                    ; (as much as there is room for: perhaps more)
        blo.s   .whole
        move.w  #1,cut
.whole: lea     keep,a0                         ; the window's title: the file's name
        bsr     set_title
        bsr     read_items
        bsr     find_rows
        move.w  n_items,d0
        cmp.w   editing,d0
        bgt.s   .done
        move.w  #-1,editing
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; fbuf's text (file_len bytes, a 0 after them) into the items, their lines into texts
read_items:
        movem.l d0/d4/a0-a3,-(sp)
        clr.w   n_items
        clr.w   crlf
        moveq   #0,d4                           ; (the empty lines before the next)
        lea     texts,a1
        lea     fbuf,a2
.line:  tst.b   (a2)
        beq.s   .end
        cmp.w   #ITEMS_MAX,n_items
        bhs.s   .cut
        move.l  a1,a0                           ; the line, without its end
.cp:    move.b  (a2),d0
        beq.s   .eol
        addq.l  #1,a2
        cmp.b   #10,d0
        beq.s   .eol
        cmp.b   #13,d0
        bne.s   .put
        cmp.b   #10,(a2)
        bne.s   .put
        move.w  #1,crlf
        bra.s   .cp
.put:   move.b  d0,(a1)+
        bra.s   .cp
.eol:   clr.b   (a1)+
        move.l  a0,a3                           ; only spaces, or none: an empty line
.blank: cmp.b   #' ',(a3)+
        beq.s   .blank
        tst.b   -1(a3)
        bne.s   .item
        move.l  a0,a1
        cmp.w   #255,d4
        bhs.s   .line
        addq.w  #1,d4
        bra.s   .line
.item:  move.w  n_items,d0
        bsr     item_ptr                        ; → A3
        move.b  d4,I_BLANKS(a3)
        clr.b   I_KEPT(a3)
        moveq   #0,d4
        bsr     read_line
        addq.w  #1,n_items
        bra.s   .line
.end:   lea     fbuf,a0                         ; (a 0 in the file: not a text, and not all of it read)
        add.l   file_len,a0
        cmp.l   a0,a2
        beq.s   .done
.cut:   move.w  #1,cut
.done:  move.w  d4,tail_blanks
        move.l  a1,texts_end
        movem.l (sp)+,d0/d4/a0-a3
        rts

; The line A0 (in texts) as item A3's: its kind, where its text and its box are in it
read_line:
        movem.l d0/d2-d3/a0,-(sp)
        move.l  a0,I_LINE(a3)
        clr.l   I_BOX(a3)
.lead:  cmp.b   #' ',(a0)                       ; (spaces before it)
        bne.s   .what
        addq.l  #1,a0
        bra.s   .lead
.what:  moveq   #K_NOTE,d2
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
        tst.b   1(a0)
        beq.s   .add
        cmp.b   #']',2(a0)
        bne.s   .add
        move.b  1(a0),d0
        cmp.b   #' ',d0
        beq.s   .box
        or.b    #$20,d0
        cmp.b   #'x',d0
        bne.s   .add
        moveq   #1,d3
.box:   addq.l  #1,a0
        move.l  a0,I_BOX(a3)
        addq.l  #2,a0
        cmp.b   #' ',(a0)
        bne.s   .add
        addq.l  #1,a0
.add:   move.b  d2,I_KIND(a3)
        move.b  d3,I_DONE(a3)
        move.l  a0,I_TEXT(a3)
        movem.l (sp)+,d0/d2-d3/a0
        rts

; Item A3 given the text A0, as a K_… (D1): what its line has before its text as it was, if it is
; still of that kind; else as Markdown writes it
new_text:
        movem.l d0/d2/a0-a2,-(sp)
        move.l  texts_end,a2
        move.l  a2,d2
        cmp.b   I_KIND(a3),d1
        bne.s   .other
        move.l  I_LINE(a3),a1
.same:  cmp.l   I_TEXT(a3),a1
        bhs.s   .text
        move.b  (a1)+,(a2)+
        bra.s   .same
.other: lea     txt_hash,a1
        cmp.b   #K_HEAD,d1
        beq.s   .put
        lea     txt_none,a1
        cmp.b   #K_TASK,d1
        bne.s   .put
        lea     txt_open,a1
        tst.b   I_DONE(a3)
        beq.s   .put
        lea     txt_ticked,a1
.put:   move.b  (a1)+,(a2)+
        bne.s   .put
        subq.l  #1,a2
.text:  move.b  (a0)+,(a2)+
        bne.s   .text
        move.l  a2,texts_end
        move.l  d2,a0
        bsr     read_line
        movem.l (sp)+,d0/d2/a0-a2
        rts

; Item A3 (a task) ticked, or not any more
toggle: movem.l d1/a0,-(sp)
        eor.b   #1,I_DONE(a3)
        tst.w   hide
        beq.s   .stays
        move.b  #1,I_KEPT(a3)
        move.w  #KEPT_FOR,waiting
.stays:
        move.l  I_BOX(a3),d1
        beq.s   .nobox
        move.l  d1,a0
        move.b  #' ',(a0)
        tst.b   I_DONE(a3)
        beq.s   .done
        move.b  #'x',(a0)
        bra.s   .done
.nobox: clr.b   I_KIND(a3)                      ; ("- something": given one)
        move.l  I_TEXT(a3),a0
        moveq   #K_TASK,d1
        bsr     new_text
.done:  movem.l (sp)+,d1/a0
        rts

; The items written to the file (keep), as they were read but for what is changed. One that is not
; read whole is not written: it is read again, as it was
save:   movem.l d0-d3/a0-a3,-(sp)
        tst.w   cut
        beq.s   .whole
        bsr     beep
        bsr     load
        bra     .done
.whole: lea     fbuf,a1
        moveq   #0,d2
.each:  cmp.w   n_items,d2
        bhs.s   .tail
        move.w  d2,d0
        bsr     item_ptr
        moveq   #0,d0
        move.b  I_BLANKS(a3),d0
        tst.w   d2                              ; (a heading moved to the top: none before it)
        bne.s   .next
        cmp.b   #K_HEAD,I_KIND(a3)
        bne.s   .next
        moveq   #0,d0
        bra.s   .next
.blank: bsr     put_end
.next:  dbf     d0,.blank
        move.l  I_LINE(a3),a0
        bsr     copy_str
        bsr     put_end
        addq.w  #1,d2
        bra.s   .each
.tail:  move.w  tail_blanks,d0
        bra.s   .last
.empty: bsr     put_end
.last:  dbf     d0,.empty
        clr.b   (a1)
        move.l  a1,d2                           ; its length
        sub.l   #fbuf,d2
        cmp.l   #FILE_MAX,d2                    ; (more than can be read again)
        bhs.s   .fail
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        lea     fbuf,a0
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0                              ; (on a full drive it is told first now)
        bmi.s   .fail
        cmp.l   d2,d1
        bne.s   .fail
        clr.w   unsaved
        move.l  d2,file_len
        move.l  d2,d0                           ; (what it is now)
        lea     fbuf,a0
        bsr     sum_of
        move.l  d1,file_sum
        cmp.l   #texts+FILE_MAX+(FILE_MAX/2),texts_end  ; room again for lines to come
        blo.s   .done
        bsr     read_items
        bra.s   .done
.fail:  tst.w   unsaved                         ; (told once)
        bne.s   .done
        move.w  #1,unsaved
        bsr     beep
.done:  bsr     find_rows
        movem.l (sp)+,d0-d3/a0-a3
        rts

; ── What is shown of it ─────────────────────────────────────────────────────

; The items shown → rows, their numbers, n_rows of them: all, or with Hide Done those not done, and no
; heading that has nothing left under it. The row chosen, if it is not among them, no longer is
find_rows:
        movem.l d0-d5/a0/a3,-(sp)
        lea     rows,a0
        moveq   #0,d2                           ; the item
        moveq   #0,d3                           ; the rows
        moveq   #-1,d4                          ; a heading's row, nothing shown under it yet, …
        moveq   #0,d5                           ; … and whether something is hidden there
.each:  cmp.w   n_items,d2
        bhs.s   .last
        move.w  d2,d0
        bsr     item_ptr
        tst.w   hide
        beq.s   .show
        cmp.b   #K_HEAD,I_KIND(a3)
        bne.s   .nothead
        bsr.s   .left
        move.w  d3,d4
        moveq   #0,d5
        bra.s   .put
.nothead:
        cmp.b   #K_TASK,I_KIND(a3)
        bne.s   .show
        tst.b   I_DONE(a3)
        beq.s   .show
        tst.b   I_KEPT(a3)
        bne.s   .show
        moveq   #1,d5
        bra.s   .next
.show:  moveq   #-1,d4
.put:   move.w  d2,(a0)+
        addq.w  #1,d3
.next:  addq.w  #1,d2
        bra.s   .each
.last:  bsr.s   .left
        move.w  d3,n_rows
        move.w  sel,d0
        bmi.s   .done
        bsr     row_of
        tst.w   d1
        bpl.s   .done
        move.w  #-1,sel
.done:  movem.l (sp)+,d0-d5/a0/a3
        rts
; (the heading before, if all under it is hidden, out)
.left:  tst.w   d4
        bmi.s   .stays
        tst.w   d5
        beq.s   .stays
        move.w  d4,d3
        subq.l  #2,a0
.stays: rts

; → D1: item D0's row, −1 if it is not shown
row_of: move.l  a0,-(sp)
        lea     rows,a0
        moveq   #0,d1
.find:  cmp.w   n_rows,d1
        bhs.s   .no
        cmp.w   (a0)+,d0
        beq.s   .done
        addq.w  #1,d1
        bra.s   .find
.no:    moveq   #-1,d1
.done:  move.l  (sp)+,a0
        rts

; → D0: row D1's item
row_item:
        move.l  a0,-(sp)
        lea     rows,a0
        moveq   #0,d0
        move.w  d1,d0
        add.l   d0,d0
        add.l   d0,a0
        moveq   #0,d0
        move.w  (a0),d0
        move.l  (sp)+,a0
        rts

; Those ticked a moment ago as the others: hidden
let_go: movem.l d0/d2/a3,-(sp)
        clr.w   waiting
        moveq   #0,d2
.each:  cmp.w   n_items,d2
        bhs.s   .done
        move.w  d2,d0
        bsr     item_ptr
        clr.b   I_KEPT(a3)
        addq.w  #1,d2
        bra.s   .each
.done:  bsr     find_rows
        movem.l (sp)+,d0/d2/a3
        rts

; Hide Done, Show Done: the one or the other, and kept for the next time (todo.cfg)
hide_done:
        movem.l d0-d2/a0,-(sp)
        eor.w   #1,hide
        bsr     hide_names
        bsr     let_go
        bsr     show_sel
        lea     txt_cfg,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done                           ; (not kept: no harm)
        move.l  d0,d1
        move.b  #'0',line_buf
        tst.w   hide
        beq.s   .put
        move.b  #'1',line_buf
.put:   lea     line_buf,a0
        moveq   #1,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

read_hide:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   hide
        lea     txt_cfg,a0
        lea     line_buf,a1
        moveq   #1,d1
        rom     ROM_LOAD
        cmp.l   #1,d0
        bne.s   .done
        cmp.b   #'1',line_buf
        bne.s   .done
        move.w  #1,hide
.done:  bsr.s   hide_names
        movem.l (sp)+,d0-d1/a0-a1
        rts

; What the button and the menus' items do now
hide_names:
        move.l  a0,-(sp)
        lea     txt_hide,a0
        tst.w   hide
        beq.s   .put
        lea     txt_show,a0
.put:   move.l  a0,hide_name
        move.l  a0,menu_hide
        move.l  a0,popup_hide
        move.l  (sp)+,a0
        rts

; The end of a line at A1, as the file has them
put_end:
        tst.w   crlf
        beq.s   .lf
        move.b  #13,(a1)+
.lf:    move.b  #10,(a1)+
        rts

; A low, soft tone: not done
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

; → A0: item A3's text as it is drawn: the start of it, if it is long (whole letters)
shown_text:
        movem.l d0-d1/a1,-(sp)
        move.l  I_TEXT(a3),a0
        lea     shown,a1
        move.w  #SHOWN_MAX-1,d1
.byte:  move.b  (a0)+,(a1)+
        dbeq    d1,.byte
        beq.s   .done
.cut:   move.b  -(a1),d0                        ; (back to a letter's first byte: it is left out)
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cut
        clr.b   (a1)
.done:  lea     shown,a0
        movem.l (sp)+,d0-d1/a1
        rts

; → A3: item D0
item_ptr:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lsl.l   #4,d0                           ; (ITEM)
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
        clr.l   I_KIND(a3)                      ; (no kind yet, not done, no empty line before it …)
        cmp.b   #K_HEAD,d1
        bne.s   .text
        move.b  #1,I_BLANKS(a3)                 ; (… but one before a heading)
.text:  bsr     new_text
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
        cmp.b   #K_NOTE,I_KIND(a3)              ; (another line stays one)
        bne.s   .change
        moveq   #K_NOTE,d1
.change:
        bsr     new_text
        move.w  #-1,editing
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
        bsr     find_rows
        bsr     show_sel
.saved: clr.b   field
        bsr     save
        rts
.edit:  move.w  sel,d0                          ; nothing typed: the row chosen edited
        bmi.s   .out
        bsr     edit_row
.out:   rts

; Row D0's text into the field, to be edited (one longer than the field takes: not here)
edit_row:
        movem.l d1/a0-a1/a3,-(sp)
        bsr     item_ptr
        move.l  I_TEXT(a3),a0
        move.l  d0,d1
        bsr     length
        exg     d0,d1
        cmp.l   #FIELD_MAX-4,d1
        blo.s   .fits
        bsr     beep
        bra.s   .out
.fits:  move.w  d0,editing
        lea     field,a1
        cmp.b   #K_HEAD,I_KIND(a3)
        bne.s   .text
        move.b  #'#',(a1)+
        move.b  #' ',(a1)+
.text:  move.l  I_TEXT(a3),a0
        bsr     copy_str
        move.l  #-1,fcur                        ; (the cursor at its end)
.out:   movem.l (sp)+,d1/a0-a1/a3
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
        move.w  n_rows,d1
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
        move.w  sel,d0
        bmi.s   .done
        bsr     row_of
        tst.w   d1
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
        tst.w   n_rows                          ; all of it done, and hidden
        bne.s   .row
        tst.w   n_items
        beq     .done
        lea     txt_alldone,a0
        moveq   #PAD+4,d1
        moveq   #BAR_H+8,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     .done
.row:   tst.l   d6
        beq     .done
        cmp.w   n_rows,d7
        bhs     .done
        move.l  d7,d2                           ; its top
        sub.w   top,d2
        mulu.w  #ROW_H,d2
        add.l   #BAR_H+2,d2
        move.l  d2,row_y
        move.l  d7,d1
        bsr     row_item
        bsr     item_ptr
        moveq   #0,d5                           ; its ground: chosen, or none
        clr.w   lit
        cmp.w   sel,d0
        bne.s   .plain
        move.w  #1,lit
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
        bsr     shown_text                      ; a note: dim
        moveq   #PAD+4,d1
        move.l  row_y,d2
        addq.l  #4,d2
        moveq   #C_TEXTDIM,d3
        bsr     on_chosen
        moveq   #0,d4
        bsr     fit_text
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
.text:  bsr     shown_text
        move.l  #TEXT_X,d1
        move.l  row_y,d2
        addq.l  #4,d2
        moveq   #C_TEXT,d3
        tst.b   I_DONE(a3)
        beq.s   .col
        moveq   #C_TEXTDIM,d3
.col:   bsr     on_chosen
        moveq   #0,d4
        bsr     fit_text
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
.head:  bsr     shown_text                      ; a heading: bold, a line under it
        moveq   #PAD+4,d1
        move.l  row_y,d2
        addq.l  #4,d2
        moveq   #C_ACCENT,d3
        bsr     on_chosen
        moveq   #STYLE_BOLD,d4
        bsr     fit_text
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

; The row's text (A0: shown) no wider than its row from x D1, in style D4: one too long is cut
; after a whole letter and ends with two dots, as NovaOS's window titles do (it was cut mid-letter
; by the scroll bar)
fit_text:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d5                           ; D5: the room for it
        move.w  win_w,d5
        sub.l   #SB_W+6,d5
        sub.l   d1,d5
        move.l  d4,d7
        move.l  d7,d1
        rom     ROM_GFXTEXTW
        cmp.l   d5,d0
        bls.s   .fits
        lea     txt_dots,a0                     ; (the dots' room off it)
        move.l  d7,d1
        rom     ROM_GFXTEXTW
        sub.l   d0,d5
        moveq   #0,d6                           ; D6: the width so far
.letter:
        lea     one_letter,a1                   ; the next letter, alone: its width
        move.l  a2,a0
        move.b  (a0)+,(a1)+
        beq.s   .cut
.more:  move.b  (a0),d0                         ; (its other bytes, in UTF-8)
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .whole
        move.b  (a0)+,(a1)+
        bra.s   .more
.whole: clr.b   (a1)
        move.l  a0,-(sp)
        lea     one_letter,a0
        move.l  d7,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,a0
        add.l   d0,d6
        cmp.l   d5,d6
        bhi.s   .cut
        move.l  a0,a2
        bra.s   .letter
.cut:   lea     shown,a0                        ; (no space before the dots)
.space: cmp.l   a0,a2
        bls.s   .dots
        cmp.b   #' ',-1(a2)
        bne.s   .dots
        subq.l  #1,a2
        bra.s   .space
.dots:  move.b  #'.',(a2)+
        move.b  #'.',(a2)+
        clr.b   (a2)
.fits:  movem.l (sp)+,d0-d7/a0-a2
        rts

; D3 white if the row being drawn is the one chosen (on the accent)
on_chosen:
        tst.w   lit
        beq.s   .no
        move.l  #C_ONACCENT,d3
.no:    rts

; Where it is in the list: a thin bar at the right
draw_place:
        bsr     room_rows
        move.l  d0,d6
        moveq   #0,d7
        move.w  n_rows,d7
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
        lea     txt_unsaved,a0                  ; what is wrong, or "3 of 12 done"
        tst.w   unsaved
        bne.s   .said
        lea     txt_cut,a0
        tst.w   cut
        bne.s   .said
        bsr     counts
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
        moveq   #C_TEXTDIM,d3
        bra.s   .foot
.said:  moveq   #C_RED,d3
.foot:  moveq   #PAD,d1
        move.l  d7,d2
        add.l   #11,d2
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     hide_place
        move.l  hide_name,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     clear_place
        lea     txt_clear,a0
        moveq   #0,d5
        tst.w   sure
        beq.s   .button
        lea     txt_sure,a0
        moveq   #1,d5
.button:
        rom     ROM_GUIBUTTON
        rts

; → D1 … D4: Hide Done's place, before Clear Done
hide_place:
        bsr     clear_place
        sub.l   #96+6,d1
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

; Pressed at D1, D2 (D3 the keys held): Add, Hide Done, Clear Done, a task's box, or a row
press:  move.l  d1,d5
        move.l  d2,d6
        move.w  d3,mods
        move.w  sure,was_sure                   ; (anything else pressed: not sure)
        clr.w   sure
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
        tst.w   was_sure
        bne.s   .clear
        bsr     counts                          ; (none done: nothing to ask about)
        tst.l   d0
        beq     redraw
        move.w  #SURE_FOR,sure
        bra     redraw
.clear: bsr     clear_done
        bra     redraw
.notclear:
        bsr     hide_place
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nothide
        bsr     hide_done
        bra     redraw
.nothide:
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
        cmp.w   n_rows,d1
        bhs     .nothing
        bsr     row_item
        bsr     item_ptr
        cmp.b   #K_TASK,I_KIND(a3)              ; its box: ticked, or not
        bne.s   .choose
        cmp.l   #PAD+6+BOX+4,d5
        bgt.s   .choose
        bsr     toggle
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
; Move Up and Down, Delete); below them the list's (Hide Done, Clear Done, Print)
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
        cmp.w   n_rows,d1
        bhs.s   .popup
        bsr     row_item
        move.w  d0,sel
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

; An item of a menu chosen (D1): Print and Hide Done the menu bar's, the rest those at the pointer
menu_chosen:
        cmp.w   #M_PRINT,d1
        beq     print_list
        cmp.w   #M_HIDE,d1
        bne.s   .nothide
        bsr     hide_done
        bra     redraw
.nothide:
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
        bsr     toggle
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
        clr.b   field
        bsr     take_away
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
        bsr     toggle
        bsr     save
        bra     redraw
.bs:    cmp.w   #KEY_BACKSPACE,d2               ; Backspace, nothing typed: the row chosen out
        bne.s   .field
        tst.b   field
        beq     .take
.field: lea     field,a0                        ; the field's keys: letters in at its cursor, the
        move.l  #FIELD_MAX,d4                   ; arrows, Backspace, Delete, Cmd+C, X, V (the ROM's)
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
        bsr     take_away
        bra     redraw
.notbs: moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        bne     none
.move:  move.w  d0,d2                           ; (−1 up, 1 down)
        move.w  sel,d0
        bsr     row_of                          ; → D1 (−1: none chosen)
        btst    #3,d3                           ; Cmd: the row moved
        bne.s   .shift
        tst.w   d1
        bpl.s   .from
        tst.w   d2
        bpl.s   .from
        move.w  n_rows,d1
.from:  add.w   d2,d1
        bmi     none
        cmp.w   n_rows,d1
        bhs     none
        bsr     row_item
        move.w  d0,sel
        bsr     show_sel
        bra     redraw
.shift: tst.w   d1                              ; past the row before or after it, and what is hidden between
        bmi     none
        add.w   d2,d1
        bmi     none
        cmp.w   n_rows,d1
        bhs     none
        bsr     row_item                        ; → D0 where it goes
        move.w  d0,d3
        move.w  sel,d1
        tst.w   d2
        bpl.s   .downward
.up:    move.w  d1,d0
        subq.w  #1,d0
        bsr     swap_items
        move.w  d0,d1
        cmp.w   d3,d1
        bhi.s   .up
        bra.s   .moved
.downward:
        move.w  d1,d0
        bsr     swap_items
        addq.w  #1,d1
        cmp.w   d3,d1
        blo.s   .downward
.moved: move.w  d1,sel
        bsr     find_rows
        bsr     show_sel
        bsr     save
        bra     redraw

; The row chosen taken away, for good: the next one chosen
take_away:
        movem.l d0-d1,-(sp)
        move.w  sel,d0
        move.w  #-1,editing
        bsr     row_of                          ; → D1
        bsr     remove
        move.w  #-1,sel
        bsr     find_rows
        cmp.w   n_rows,d1
        blo.s   .there
        move.w  n_rows,d1
        subq.w  #1,d1
        bmi.s   .none
.there: bsr     row_item
        move.w  d0,sel
.none:  bsr     save
        movem.l (sp)+,d0-d1
        rts

; ── Printed ─────────────────────────────────────────────────────────────────

; The list on the machine's printer: its name wide at the top, its headings bold, its tasks [ ] and
; [x] (those shown: with Hide Done not the ones done); the printout opened, so that the Printer shows it printed
print_list:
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
        lea     fbuf,a1
        lea     prn_head,a0
        bsr     copy_str
        lea     title,a0
        bsr     copy_str
        lea     prn_title,a0
        bsr     copy_str
        moveq   #0,d2
.each:  cmp.w   n_rows,d2
        bhs     .sent
        move.w  d2,d1
        bsr     row_item
        bsr     item_ptr
        move.b  I_KIND(a3),d0
        lea     prn_note,a0
        cmp.b   #K_HEAD,d0
        bne.s   .nothead
        lea     prn_headon,a0
        bsr     copy_str
        move.l  I_TEXT(a3),a0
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
        move.l  I_TEXT(a3),a0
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
txt_sure:       dc.b    "Sure?",0
txt_hide:       dc.b    "Hide Done",0
txt_show:       dc.b    "Show Done",0
txt_alldone:    dc.b    "All of it is done",0
txt_cfg:        dc.b    "/system/todo.cfg",0
txt_of:         dc.b    " of ",0
txt_done:       dc.b    " done",0
txt_unsaved:    dc.b    "Not saved: is the drive full?",0
txt_cut:        dc.b    "Too long to be changed here",0
txt_tick:       dc.b    "v",0
txt_hash:       dc.b    "# ",0
txt_open:       dc.b    "- [ ] ",0
txt_ticked:     dc.b    "- [x] ",0
txt_none:       dc.b    0
txt_dots:       dc.b    "..",0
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
M_HIDE          equ     8
hide_name:                                      ; what the button says: Hide Done, or Show Done …
        dc.l    txt_hide
menu:   dc.l    txt_menu
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    M_HIDE
menu_hide:                                      ; … and the menus' items
        dc.l    txt_hide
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
        dc.w    M_HIDE
popup_hide:
        dc.l    txt_hide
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
sure:           ds.w    1                       ; frames left to answer Clear Done's question
was_sure:       ds.w    1
hide:           ds.w    1                       ; Hide Done: those done are not shown
waiting:        ds.w    1                       ; frames until those ticked just now are hidden too
n_rows:         ds.w    1                       ; the rows, …
lit:            ds.w    1                       ; (the one being drawn is the one chosen)
cut:            ds.w    1                       ; the list is not all here: not to be saved
unsaved:        ds.w    1                       ; what is here is not on the drive
crlf:           ds.w    1                       ; its lines end with CR LF
tail_blanks:    ds.w    1                       ; the empty lines after the last
        even
file_len:       ds.l    1
texts_end:      ds.l    1                       ; where the next line goes in texts
field:          ds.b    FIELD_MAX+8
line_buf:       ds.b    64
shown:          ds.b    SHOWN_MAX+8
one_letter:     ds.b    8                       ; (a letter alone, measured)
        even
rows:           ds.w    ITEMS_MAX               ; … each one's item
items:          ds.b    ITEMS_MAX*ITEM
texts:          ds.b    TEXTS_MAX
fbuf:           ds.b    TEXTS_MAX+FILE_MAX+(ITEMS_MAX*32)       ; (as it is written, or printed)
        even
