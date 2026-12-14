; Notes: an app in assembler whose forms have windows of their own (see the manual's Apps).
; notes.bas is the same app in Basic, on the same forms.
;
; Its first window is notes.form, a list of notes. New Note… opens note.form as a dialog in a
; window of its own (ROM_APPWINDOW, D4 = 1: the app's other windows wait while it is open), and
; About opens about.form beside it (D4 = 0). Each window has its number in the app: 0 its first,
; 1 the dialog, 2 About here; every event says in D4 which window it happened in, and the app draws
; and answers with that window's form. ROM_APPWINCLOSE closes one of them; its close button closes
; it too (EV_CLOSE, D4 its number). The dialog's Add puts the note in the first window's list, so
; that it answers APP_REDRAWALL: all of the app's windows drawn again.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o notes_asm.app notes_asm.s

        include "nova68.i"
        include "notes_form.i"                  ; its forms' controls' ids (ID_NOTES …)
        include "note_form.i"
        include "about_form.i"

W               equ     260                     ; its first window's contents (notes.form's)
H               equ     186
WIN_NOTE        equ     1                       ; its own windows' numbers: the dialog …
WIN_ABOUT       equ     2                       ; … and About
TEXT_MAX        equ     47                      ; a note's letters, at most
ITEMS_MAX       equ     2000                    ; the list's items, all of them

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    0                               ; its icon: NovaOS's for apps
        dc.l    0                               ; no menu of its own
        dc.l    0                               ; nothing kept for it
        dc.l    0                               ; its window keeps its size

; D0 = what happened, D1, D2, D3 its values, D4 the window it happened in → D0 = the answer
event:  cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_CLOSE,d0
        beq     closed
        bra     nothing

; ── Opened: its list's items its own (none yet) ─────────────────────────────

open:   clr.w   items                           ; (an empty one: no items)
        lea     notes_form,a0
        moveq   #ID_NOTES,d1
        lea     items,a1
        rom     ROM_FORMTEXT
        move.l  #$FFFF,notes_list               ; none chosen
        move.l  #note_text,note_field           ; the dialog's field: typed here
        bra     nothing

; ── Drawn: the form of the window D4 ────────────────────────────────────────

draw:   bsr     window_form                     ; → A0 its form, A1 its values, D5 its field
        move.l  d5,d1
        rom     ROM_FORMDRAW
        bra     nothing

; Window D4 → A0 its form, A1 its values, D5 the field with the cursor (0 none)
window_form:
        moveq   #0,d5
        cmp.l   #WIN_NOTE,d4
        bne.s   .notnote
        lea     note_form,a0
        lea     note_values,a1
        moveq   #ID_TEXT,d5                     ; (the dialog's field: always typed into)
        rts
.notnote:
        cmp.l   #WIN_ABOUT,d4
        bne.s   .first
        lea     about_form,a0
        lea     about_values,a1
        rts
.first: lea     notes_form,a0
        lea     notes_values,a1
        rts

; ── A press at D1, D2 in window D4 ──────────────────────────────────────────

press:  bsr     window_form                     ; the control there, in that window's form
        rom     ROM_FORMHIT                     ; (D1, D2: the point; A1 its values)
        move.l  d0,d2
        swap    d2                              ; D2: the part
        cmp.l   #WIN_NOTE,d4
        beq     press_note
        cmp.l   #WIN_ABOUT,d4
        beq     press_about
        cmp.w   #ID_ADD,d0                      ; its first window: New Note…, About, the list
        beq     new_note
        cmp.w   #ID_ABOUT,d0
        beq     about
        cmp.w   #ID_NOTES,d0
        bne     nothing
        cmp.w   #$8000,d2                       ; (an item: chosen; its scroll bar: shown from there)
        bhs.s   .bar
        move.w  d2,notes_list+2
        bra     redraw
.bar:   cmp.w   #$FFFF,d2
        beq     nothing
        and.w   #$7FFF,d2
        move.w  d2,notes_list
        bra     redraw

; New Note…: the dialog, its field empty, in a window of its own that keeps the others waiting
new_note:
        clr.b   note_text
        moveq   #WIN_NOTE,d1
        lea     note_form,a0
        moveq   #1,d4                           ; (a dialog)
        bra.s   window

; About: about.form in a window of its own, beside the first
about:  moveq   #WIN_ABOUT,d1
        lea     about_form,a0
        moveq   #0,d4
        ; (on)

; Form A0 in the app's window D1, as large as the form, its title the form's (D4 = 1 a dialog); in
; front if it is open
window: moveq   #0,d2
        moveq   #0,d3
        move.w  FORM_W(a0),d2
        move.w  FORM_H(a0),d3
        move.l  FORM_TITLE(a0),d0               ; (its title: in the form, there as long as the app is)
        add.l   d0,a0
        rom     ROM_APPWINDOW
        bra     nothing

; The dialog: its field, Add, Cancel
press_note:
        cmp.w   #ID_OK,d0
        beq.s   add_note
        cmp.w   #ID_CANCEL,d0
        beq.s   close_note
        bra     nothing

; Add: the note at the list's end (if it has letters), the count told, the dialog closed; all the
; app's windows drawn again, the first's list with them
add_note:
        tst.b   note_text
        beq.s   close_note
        lea     items,a1                        ; the items' end: after the last one's zero
.end:   tst.b   (a1)
        beq.s   .at
.skip:  tst.b   (a1)+
        bne.s   .skip
        bra.s   .end
.at:    move.l  a1,d0                           ; (room for it, its zero and the empty one?)
        sub.l   #items,d0
        add.l   #TEXT_MAX+2,d0
        cmp.l   #ITEMS_MAX,d0
        bhi.s   close_note
        lea     note_text,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        clr.b   (a1)                            ; (the empty one after the last)
        addq.l  #1,count
        lea     count_text,a1                   ; "3 notes"
        move.l  count,d0
        bsr     digits
        lea     txt_notes,a0
.word:  move.b  (a0)+,(a1)+
        bne.s   .word
        move.l  #count_text,notes_count
        ; (on)

; Cancel (or Add done): the dialog's window closed
close_note:
        moveq   #WIN_NOTE,d1
        rom     ROM_APPWINCLOSE
        move.l  #APP_REDRAW|APP_REDRAWALL,d0
        rts

; About's Close: its window closed
press_about:
        cmp.w   #ID_CLOSE,d0
        bne     nothing
        moveq   #WIN_ABOUT,d1
        rom     ROM_APPWINCLOSE
        bra     nothing

; ── Keys: into the dialog's field (Return adds, Esc cancels) ───────────────

key:    cmp.l   #WIN_NOTE,d4
        bne     nothing
        tst.l   d1
        beq.s   .key
        cmp.l   #32,d1                          ; a letter (here only those of ASCII)
        blo     nothing
        cmp.l   #126,d1
        bhi     nothing
        lea     note_text,a0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq.s   .typed
        addq.l  #1,d0
        bra.s   .len
.typed: cmp.l   #TEXT_MAX,d0
        bhs     nothing
        move.b  d1,(a0,d0.l)
        clr.b   1(a0,d0.l)
        bra     redraw
.key:   cmp.w   #KEY_RETURN,d2
        beq     add_note
        cmp.w   #KEY_ENTER,d2
        beq     add_note
        cmp.w   #KEY_ESC,d2
        beq     close_note
        cmp.w   #KEY_BACKSPACE,d2
        bne     nothing
        lea     note_text,a0
        tst.b   (a0)
        beq     nothing
.last:  tst.b   1(a0)
        beq.s   .out
        addq.l  #1,a0
        bra.s   .last
.out:   clr.b   (a0)
        bra     redraw

; A window of its own closed by its close button (EV_CLOSE, D4 its number): nothing to keep
closed: bra     nothing

redraw: moveq   #APP_REDRAW,d0
        rts
nothing:
        moveq   #0,d0
        rts

; D0 (0–655 359) in digits to A1; A1 after them
digits: movem.l d0-d2/a2,-(sp)
        lea     digit_end,a2
        moveq   #0,d2
.div:   divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(a2)
        clr.w   d0
        swap    d0
        addq.w  #1,d2
        tst.l   d0
        bne.s   .div
        subq.w  #1,d2
.copy:  move.b  (a2)+,(a1)+
        dbf     d2,.copy
        movem.l (sp)+,d0-d2/a2
        rts

        data

title:          dc.b    "Notes (assembler)",0
txt_notes:      dc.b    " notes",0
        even
notes_form:     incbin  "notes.form"            ; its forms (the form designer's)
        even
note_form:      incbin  "note.form"
        even
about_form:     incbin  "about.form"
        even

        bss

notes_values:                                   ; notes.form's, a long for each id:
notes_list:     ds.l    1                       ; 1 the list: the first shown, the one chosen
                ds.l    2                       ; 2, 3 the buttons
notes_count:    ds.l    1                       ; 4 the count: its text (0: the form's)
note_values:                                    ; note.form's:
note_field:     ds.l    1                       ; 1 the field: its text
                ds.l    2                       ; 2, 3 the buttons
about_values:   ds.l    1                       ; about.form's: 1 Close
count:          ds.l    1
count_text:     ds.b    24
note_text:      ds.b    TEXT_MAX+1
digits_buf:     ds.b    12
digit_end:
        even
items:          ds.b    ITEMS_MAX               ; the list's items, each ending with 0, an empty one after
