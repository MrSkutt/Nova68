; Gallery: one of each kind of control a form can have, in an app in assembler (see the manual's
; Apps). gallery.bas is the same app in Basic, on the same form, gallery.form.
;
; The ROM draws the form with its values, a long for each control's id (ROM_FORMDRAW), and says
; which control a point is on, and the part of it (ROM_FORMHIT): the segment or option, the
; slider's value there, a stepper's side, a list's item or a place on its scroll bar, a popup's
; item in its open menu. What a press does to a value is the app's to do, as here:
;   a box          its value ticked or not (≠ 0)
;   segments       its value the one chosen (from 0); options (radio) the same
;   a slider       its value 0–1000; held, the pointer moves it on (EV_DRAG)
;   a stepper      the part $FFFF for its <, 1 for its >; its value its text
;   a list         its value's low word the one chosen ($FFFF none), its upper word the first shown;
;                  the part its item, or $8000 + the first to show on its scroll bar
;   a popup        its value's low word the one chosen, its upper word ≠ 0 while its menu is open;
;                  the part $FFFF for itself (opens or closes its menu), or the item in its menu
;   a field        its value its text; the app types into it, the ROM shows the cursor
;   a label        its value a text in place of the form's; a bar (progress) 0–1000
; ROM_FORMTEXT gives the list its items from the program; the wheel (EV_SCROLL, the pointer in
; D2, D3) scrolls it.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o gallery_asm.app gallery_asm.s

        include "nova68.i"
        include "gallery_form.i"                ; its controls' ids (ID_NAME …), as its form has them

W               equ     400                     ; its contents' size (its form's)
H               equ     262
NAME_MAX        equ     31                      ; letters typed into the field, at most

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

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_SCROLL,d0
        beq     scroll
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        beq     open
        bra     nothing

; ── Opened: where things start ──────────────────────────────────────────────

open:   lea     form,a0                         ; the list's items: the program's
        moveq   #ID_PLANETS,d1
        lea     planet_names,a1
        rom     ROM_FORMTEXT
        move.l  #name_buf,name_text             ; the field's text: typed here
        move.l  #count_buf,count_text
        move.l  #status_buf,status_text
        move.l  #2,planets                      ; Earth chosen, from the first shown
        move.l  #300,volume
        move.l  #300,level
        bsr     show_count
        lea     txt_start,a0
        bsr     status
        bra     nothing

; ── Its contents drawn: the form, with its values ───────────────────────────

draw:   lea     form,a0
        lea     values,a1
        moveq   #0,d1                           ; the field with the cursor, or 0
        move.w  focus,d1
        rom     ROM_FORMDRAW
        bra     nothing

; ── A press at D1, D2 ───────────────────────────────────────────────────────

press:  bsr     hit                             ; → D0 the id, D2 the part
        tst.w   fruit                           ; the popup's menu open: a press elsewhere closes it
        beq.s   .open
        cmp.w   #ID_FRUIT,d0
        beq.s   .open
        clr.w   fruit
        bra     redraw
.open:  clr.w   focus                           ; the field has the cursor while it is pressed
        cmp.w   #ID_NAME,d0
        bne.s   .which
        move.w  #ID_NAME,focus
.which: cmp.w   #ID_HELLO,d0
        beq     hello
        cmp.w   #ID_LOUD,d0
        beq     loud_box
        cmp.w   #ID_SIZE,d0
        beq     size_seg
        cmp.w   #ID_COLOUR,d0
        beq     colour_opt
        cmp.w   #ID_COUNT,d0
        beq     count_step
        cmp.w   #ID_FRUIT,d0
        beq     fruit_popup
        cmp.w   #ID_PLANETS,d0
        beq     planet_list
        cmp.w   #ID_VOLUME,d0
        beq     volume_slider
        bra     redraw                          ; (the field, or nothing: drawn, its cursor or none)

; The button held after a press: the slider follows the pointer, and the list's scroll bar
drag:   bsr     hit
        cmp.w   #ID_VOLUME,d0
        beq     volume_slider
        cmp.w   #ID_PLANETS,d0
        bne     nothing
        btst    #15,d2
        bne     planet_list
        bra     nothing

; The wheel turned D1 steps over D2, D3: the list there scrolls
scroll: move.l  d1,d4
        move.l  d2,d1
        move.l  d3,d2
        bsr     hit
        cmp.w   #ID_PLANETS,d0
        bne     nothing
        move.w  planets,d0                      ; its first shown (the ROM keeps it as far as it goes)
        add.w   d4,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,planets
        bra     redraw

; D1, D2 = a point → D0 = the control's id there (0 none), D2 = the part
hit:    lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT
        move.l  d0,d2
        swap    d2
        and.l   #$FFFF,d2
        and.l   #$FFFF,d0
        rts

; ── What each control does ──────────────────────────────────────────────────

hello:  lea     line,a1                         ; "Hello, Ada!", or who?
        tst.b   name_buf
        bne.s   .named
        lea     txt_who,a0
        bsr     copy
        bra.s   .loud
.named: lea     txt_hello,a0
        bsr     copy
        lea     name_buf,a0
        bsr     copy
        move.b  #'!',(a1)+
.loud:  clr.b   (a1)
        tst.l   loud                            ; Loud: in capitals
        beq.s   .said
        lea     line,a0
.upper: move.b  (a0),d0
        beq.s   .said
        cmp.b   #'a',d0
        blo.s   .next
        cmp.b   #'z',d0
        bhi.s   .next
        sub.b   #'a'-'A',(a0)
.next:  addq.l  #1,a0
        bra.s   .upper
.said:  lea     line,a0
        bsr     status
        bra     redraw

loud_box:
        eor.l   #1,loud                         ; a box: ticked, or not
        lea     txt_quiet,a0
        tst.l   loud
        beq.s   .said
        lea     txt_loud,a0
.said:  bsr     status
        bra     redraw

size_seg:
        move.l  d2,size                         ; segments: the one chosen
        lea     txt_size,a0
        moveq   #ID_SIZE,d1
        bra     chosen

colour_opt:
        move.l  d2,colour                       ; options: the one chosen
        lea     txt_colour,a0
        moveq   #ID_COLOUR,d1
        bra     chosen

count_step:
        cmp.w   #$FFFF,d2                       ; a stepper: its < counts down, its > up
        bne.s   .up
        tst.l   count
        beq.s   .shown
        subq.l  #1,count
        bra.s   .shown
.up:    addq.l  #1,count
.shown: bsr     show_count
        lea     line,a1
        lea     txt_counted,a0
        bsr     copy
        move.l  count,d0
        bsr     digits
        clr.b   (a1)
        lea     line,a0
        bsr     status
        bra     redraw

fruit_popup:
        cmp.w   #$FFFF,d2                       ; the popup itself: its menu opened, or closed
        bne.s   .item
        eor.w   #1,fruit
        bra     redraw
.item:  move.w  d2,fruit+2                      ; an item in its menu: chosen, the menu closed
        clr.w   fruit
        lea     txt_fruit,a0
        moveq   #ID_FRUIT,d1
        bra     chosen

planet_list:
        cmp.w   #$FFFF,d2                       ; under its last item: nothing
        beq     nothing
        btst    #15,d2                          ; its scroll bar: shown from there
        beq.s   .item
        and.w   #$7FFF,d2
        move.w  d2,planets
        bra     redraw
.item:  move.w  d2,planets+2                    ; an item: chosen (the first shown kept)
        lea     line,a1                         ; "Planet 4: Mars"
        lea     txt_planet,a0
        bsr     copy
        moveq   #1,d0
        add.w   d2,d0
        bsr     digits
        move.b  #':',(a1)+
        move.b  #' ',(a1)+
        lea     planet_names,a0
        move.l  d2,d0
        bsr     item
        bsr     copy
        clr.b   (a1)
        lea     line,a0
        bsr     status
        bra     redraw

volume_slider:
        cmp.l   volume,d2                       ; the slider: its value, and the bar's
        beq     nothing
        move.l  d2,volume
        move.l  d2,level
        lea     line,a1                         ; "Volume: 50%"
        lea     txt_volume,a0
        bsr     copy
        move.l  d2,d0
        divu.w  #10,d0
        and.l   #$FFFF,d0
        bsr     digits
        move.b  #'%',(a1)+
        clr.b   (a1)
        lea     line,a0
        bsr     status
        bra     redraw

; The words A0, then item D2 of control D1's items (its form's) in the status line
chosen: lea     line,a1
        bsr     copy
        move.l  d2,-(sp)
        lea     form,a0                         ; its items: where its control says they are
        rom     ROM_FORMFIND
        move.l  d0,a2
        move.l  CTL_TEXT(a2),d0
        lea     form,a0
        adda.l  d0,a0
        move.l  (sp)+,d0
        bsr     item
        bsr     copy
        clr.b   (a1)
        lea     line,a0
        bsr     status
        bra     redraw

; ── Keys: typed into the field while it has the cursor ──────────────────────

key:    cmp.w   #ID_NAME,focus
        bne     nothing
        tst.l   d1
        beq.s   .key
        cmp.l   #32,d1                          ; a letter (here only those of ASCII)
        blo     nothing
        cmp.l   #126,d1
        bhi     nothing
        lea     name_buf,a0
        bsr     length
        cmp.l   #NAME_MAX,d0
        bhs     nothing
        move.b  d1,(a0,d0.l)
        clr.b   1(a0,d0.l)
        bra     redraw
.key:   cmp.w   #KEY_BACKSPACE,d2               ; Backspace: the last letter out
        bne.s   .enter
        lea     name_buf,a0
        bsr     length
        tst.l   d0
        beq     nothing
        clr.b   -1(a0,d0.l)
        bra     redraw
.enter: cmp.w   #KEY_RETURN,d2                  ; Return: as Say Hello
        beq     hello
        cmp.w   #KEY_ENTER,d2
        beq     hello
        bra     nothing

redraw: moveq   #APP_REDRAW,d0
        rts
nothing:
        moveq   #0,d0
        rts

; ── Text ────────────────────────────────────────────────────────────────────

; The stepper's text: "Count: 3"
show_count:
        lea     count_buf,a1
        lea     txt_count,a0
        bsr     copy
        move.l  count,d0
        bsr     digits
        clr.b   (a1)
        rts

; The text A0 in the status line
status: lea     status_buf,a1
        bsr     copy
        clr.b   (a1)
        rts

; The text A0 to A1, without its zero; A1 after it
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

; The text A0's length → D0
length: moveq   #0,d0
.count: tst.b   (a0,d0.l)
        beq.s   .done
        addq.l  #1,d0
        bra.s   .count
.done:  rts

; The items A0 (each ending with 0), D0 = which, from 0 → A0 at it
item:   move.l  d0,-(sp)
        bra.s   .next
.skip:  tst.b   (a0)+
        bne.s   .skip
.next:  subq.l  #1,d0
        bpl.s   .skip
        move.l  (sp)+,d0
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

title:          dc.b    "Gallery (assembler)",0
planet_names:   dc.b    "Mercury",0,"Venus",0,"Earth",0,"Mars",0
                dc.b    "Jupiter",0,"Saturn",0,"Uranus",0,"Neptune",0,0
txt_start:      dc.b    "Press, choose or type something",0
txt_who:        dc.b    "Hello! Who are you?",0
txt_hello:      dc.b    "Hello, ",0
txt_loud:       dc.b    "Loud",0
txt_quiet:      dc.b    "Quiet",0
txt_size:       dc.b    "Size: ",0
txt_colour:     dc.b    "Colour: ",0
txt_count:      dc.b    "Count: ",0
txt_counted:    dc.b    "Counted to ",0
txt_fruit:      dc.b    "Fruit: ",0
txt_planet:     dc.b    "Planet ",0
txt_volume:     dc.b    "Volume: ",0
        even
form:           incbin  "gallery.form"          ; its controls (the form designer's)
        even

        bss

values:                                         ; a long for each id, as its form has them:
name_text:      ds.l    1                       ; 1 the field: its text
hello_text:     ds.l    1                       ; 2 the button: its text (0: the form's)
loud:           ds.l    1                       ; 3 the box: ticked
size:           ds.l    1                       ; 4 the segments: the one chosen
colour:         ds.l    1                       ; 5 the options: the one chosen
count_text:     ds.l    1                       ; 6 the stepper: its text
fruit:          ds.l    1                       ; 7 the popup: open (upper word), the one chosen
planets:        ds.l    1                       ; 8 the list: the first shown (upper), the one chosen
volume:         ds.l    1                       ; 9 the slider, 0–1000
level:          ds.l    1                       ; 10 the bar, 0–1000
status_text:    ds.l    1                       ; 11 the status line: its text
count:          ds.l    1
focus:          ds.w    1                       ; the field with the cursor, 0 none
name_buf:       ds.b    NAME_MAX+1
count_buf:      ds.b    24
status_buf:     ds.b    80
line:           ds.b    80
digits_buf:     ds.b    12
digit_end:
