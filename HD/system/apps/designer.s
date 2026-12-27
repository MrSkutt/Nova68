; Designer: NovaOS's form designer, an app (see the manual's Apps).
;
; It lays out a form (.form): a window's controls, which the ROM draws for an app and says what
; was pressed in (ROM_FORMDRAW, ROM_FORMHIT), for assembler and Basic alike. NovaOS opens it for
; forms, a window for each; File's New Form makes one.
;
; At its left the toolbox: Arrow chooses, the others put a control where the form is clicked
; next. A control is chosen with a click, moved by dragging, sized by dragging its corner; the
; arrows move it (with Shift: size it), Delete takes it out, Esc chooses none. At its right its
; properties: a click on one types it (Return or Tab keeps it, Esc does not), a click on a flag
; ticks it. With no control chosen, the form's own: its title and size. Cmd+Z undoes (NovaOS's Edit
; menu too), Shift+Cmd+Z does again. Alt+S saves; the Form menu has Open (Cmd+O) and Save As
; (Shift+Alt+S, a form without a file too), each a sheet that comes down to choose a file (files.s),
; Save, Delete, Duplicate (Cmd+D), Bring to Front and Send to Back.
;
; Build:  rmac -p -m68040 -i../../../sdk -o designer.app designer.s

        include "nova68.i"

W               equ     620                     ; its contents' size, at first (room for a new form, 240 wide)
H               equ     280
PATH            equ     192
MAX_CTL         equ     64                      ; a form's controls, at most
TEXT_MAX        equ     64                      ; a control's text, with its 0
NAME_MAX        equ     32                      ; its name
FILE_MAX        equ     16384                   ; a form's file, at most
; a control, as it is laid out here (its first 12 bytes as a form's: kind … height)
M_KIND          equ     0                       ; B
M_FLAGS         equ     1                       ; B
M_ID            equ     2                       ; W
M_X             equ     4                       ; W
M_Y             equ     6
M_W             equ     8
M_H             equ     10
M_TEXT          equ     12                      ; its text (segments: "One|Two|Three")
M_NAME          equ     (M_TEXT+TEXT_MAX)
M_SIZE          equ     (M_NAME+NAME_MAX)
; undone and done again: the form as it was before each change, so many times
SLOTS           equ     32
SNAP            equ     (72+(MAX_CTL*M_SIZE)+8)    ; count, width, height, (a word), title, controls
UNDO_MEMORY     equ     ((2*SLOTS)*SNAP)
; where things are
TOOLS           equ     13                      ; Arrow, then a tool for each kind (FK_…), two a row
TOOL_X          equ     8
TOOL_Y          equ     8
TOOL_W          equ     64                      ; (Segments and Progress in Phosphor's letters too)
TOOL_H          equ     20
TOOL_STEP       equ     23                      ; a row's
TOOL_COL        equ     (TOOL_W+4)              ; the second's place in its row
AREA_X          equ     (2*TOOL_COL+TOOL_X+6)   ; the form's area (rmac: left to right)
FORM_X          equ     (AREA_X+12)             ; the form in it
FORM_Y          equ     12
PROP_W          equ     190                     ; the properties, at the right
ROWS_Y          equ     30
ROW_H           equ     20
LABEL_W         equ     50
GRID            equ     2                       ; places and sizes snap to it
HANDLE          equ     6                       ; the corner that sizes
ASK_W           equ     300
ASK_H           equ     92
BTN_W           equ     82
BTN_H           equ     22
KEY_TAB         equ     $2B
; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_STRIPE        equ     26
; its menu's items
M_SAVE          equ     1
M_DELETE        equ     2
M_DUP           equ     3
M_FRONT         equ     4
M_BACK          equ     5
M_OPEN          equ     6
M_SAVEAS        equ     7
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    UNDO_MEMORY                     ; memory after its BSS: what is undone
        dc.l    form_exts                       ; the files it opens: forms
        dc.l    icon_pic                        ; its icon
        dc.l    menu                            ; its menu
        dc.l    keep                            ; what NovaOS keeps for it: its file
        dc.l    APPF_SIZE|APPF_DOCS|APPK_DEVELOP             ; sized; a window for each form

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_KEY,d0
        beq     key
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
redraw: bsr     make_title
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ───────────────────────────────────────────

; Opened: an empty form; with what NovaOS kept (D1 = 1), its file read again
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: the snapshots, undone and done again)
        move.l  a0,undo_mem
        add.l   #SLOTS*SNAP,a0
        move.l  a0,redo_mem
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     new_form
        tst.l   d7
        beq.s   .new
        tst.b   keep
        beq.s   .new
        bsr     load_form
        beq.s   .new
        clr.b   keep
        bsr     new_form
.new:   bsr     make_title
        bra     none

; An empty form, nothing chosen
new_form:
        clr.w   count
        move.w  #240,f_w
        move.w  #160,f_h
        lea     txt_untitled,a0
        lea     f_title,a1
        moveq   #TEXT_MAX,d1
        bsr     copy_max
        move.w  #-1,sel
        move.w  #-1,edit_row
        clr.w   tool
        clr.w   mode
        clr.w   modified
        clr.w   pending
        clr.l   msg
        clr.w   u_stack+2                       ; nothing to undo, or do again
        clr.w   r_stack+2
        rts

; A file given (D1 its path, D2 = 1 dropped)
file:   move.l  d1,a2
        lea     keep,a0                         ; the one it has: nothing to do
        move.l  a2,a1
        bsr     same_text
        beq     redraw
        tst.w   modified
        bne     beep_none
        tst.l   d2                              ; dropped: only on a window without a file
        beq.s   .take
        tst.b   keep
        bne     beep_none
.take:  move.l  a2,a0
        lea     keep,a1
        move.l  #PATH,d1
        bsr     copy_max
        bsr     load_form
        beq     redraw
        clr.b   keep
        bsr     new_form
        bra     beep_none

; Its window closes: with changes, asked first (and kept open)
close:  tst.w   modified
        beq     none
        tst.b   keep
        beq     none
        bsr     commit_edit
        move.w  #1,asking
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved
leave:  tst.w   modified
        beq     none
        tst.b   keep
        beq     none
        bsr     commit_edit
        bsr     save_form
        bra     none

; ── The file ────────────────────────────────────────────────────────────────

; The form keep names read into its controls → Z set if it was
load_form:
        movem.l d1-d7/a0-a4,-(sp)
        lea     keep,a0
        lea     filebuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .fail
        move.l  d0,d6                           ; its length
        lea     filebuf,a2
        cmp.l   #FORM_HEAD,d6
        blo     .fail
        cmp.l   #"NFRM",(a2)
        bne     .fail
        moveq   #0,d7                           ; its controls, as many as fit in it and here
        move.w  FORM_COUNT(a2),d7
        move.l  d7,d0
        mulu.w  #CTL_SIZE,d0
        add.l   #FORM_HEAD,d0
        cmp.l   d6,d0
        bhi     .fail
        cmp.w   #MAX_CTL,d7
        bls.s   .fits
        moveq   #MAX_CTL,d7
.fits:  bsr     new_form
        move.w  FORM_W(a2),f_w
        move.w  FORM_H(a2),f_h
        move.w  d7,count
        move.l  FORM_TITLE(a2),d0
        lea     f_title,a1
        moveq   #TEXT_MAX,d1
        bsr     take_text
        lea     FORM_HEAD(a2),a3
        lea     ctls,a4
        bra.s   .next
.ctl:   move.l  (a3),(a4)                       ; kind, flags, id, x, y, width, height
        move.l  4(a3),4(a4)
        move.l  8(a3),8(a4)
        move.l  CTL_TEXT(a3),d0
        lea     M_TEXT(a4),a1
        moveq   #TEXT_MAX,d1
        bsr     has_items
        beq.s   .plain
        bsr     take_list
        bra.s   .named
.plain: bsr     take_text
.named: move.l  CTL_NAME(a3),d0
        lea     M_NAME(a4),a1
        moveq   #NAME_MAX,d1
        bsr     take_text
        lea     CTL_SIZE(a3),a3
        lea     M_SIZE(a4),a4
.next:  dbf     d7,.ctl
        clr.w   modified
        moveq   #0,d0                           ; (Z set)
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        rts

; The file's text at D0 (from A2, its length D6; 0 none) into A1, D1 bytes at most with its 0
take_text:
        movem.l d0-d1/a0-a1,-(sp)
        clr.b   (a1)
        tst.l   d0
        beq.s   .done
        cmp.l   d6,d0
        bhs.s   .done
        lea     (a2,d0.l),a0
        subq.l  #2,d1
.cp:    move.b  (a0)+,(a1)+
        dbeq    d1,.cp
        clr.b   (a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The same for segments: their texts one after another become "One|Two|Three"
take_list:
        movem.l d0-d2/a0-a1/a3,-(sp)
        move.l  a1,a3                           ; (its start)
        clr.b   (a1)
        tst.l   d0
        beq.s   .done
        cmp.l   d6,d0
        bhs.s   .done
        lea     (a2,d0.l),a0
        subq.l  #2,d1
.part:  tst.b   (a0)
        beq.s   .end
.cp:    move.b  (a0)+,d2
        beq.s   .sep
        move.b  d2,(a1)+
        subq.l  #1,d1
        bmi.s   .end
        bra.s   .cp
.sep:   move.b  #'|',(a1)+
        subq.l  #1,d1
        bpl.s   .part
.end:   cmp.l   a3,a1                           ; (no | after the last)
        beq.s   .ended
        cmp.b   #'|',-1(a1)
        bne.s   .ended
        subq.l  #1,a1
.ended: clr.b   (a1)
.done:  movem.l (sp)+,d0-d2/a0-a1/a3
        rts

; The form made a .form in filebuf, its controls D4, D5 further on → D0 = its length
serialize:
        movem.l d1-d7/a0-a4,-(sp)
        lea     filebuf,a2
        move.l  #"NFRM",(a2)
        move.w  #1,FORM_VERSION(a2)
        move.w  f_w,FORM_W(a2)
        move.w  f_h,FORM_H(a2)
        move.w  count,FORM_COUNT(a2)
        moveq   #0,d7
        move.w  count,d7
        move.l  d7,d0
        mulu.w  #CTL_SIZE,d0
        add.l   #FORM_HEAD,d0
        lea     (a2,d0.l),a1                    ; the texts, after the controls
        lea     f_title,a0
        bsr     put_text
        move.l  d0,FORM_TITLE(a2)
        lea     FORM_HEAD(a2),a3
        lea     ctls,a4
        bra.s   .next
.ctl:   move.l  (a4),(a3)
        move.l  4(a4),4(a3)
        move.l  8(a4),8(a3)
        add.w   d4,CTL_X(a3)
        add.w   d5,CTL_Y(a3)
        lea     M_TEXT(a4),a0
        bsr     has_items
        beq.s   .plain
        bsr     put_list
        bra.s   .texted
.plain: bsr     put_text
.texted:
        move.l  d0,CTL_TEXT(a3)
        lea     M_NAME(a4),a0
        bsr     put_text
        move.l  d0,CTL_NAME(a3)
        lea     CTL_SIZE(a3),a3
        lea     M_SIZE(a4),a4
.next:  dbf     d7,.ctl
        move.l  a1,d0
        sub.l   a2,d0
        movem.l (sp)+,d1-d7/a0-a4
        rts

; The text A0 at A1 (from A2), A1 after it → D0 = its place, 0 if it is empty
put_text:
        moveq   #0,d0
        tst.b   (a0)
        beq.s   .done
        move.l  a1,d0
        sub.l   a2,d0
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
.done:  rts

; "One|Two|Three" at A1 as segments: each ending with 0, an empty one after the last
put_list:
        moveq   #0,d0
        tst.b   (a0)
        beq.s   .done
        move.l  d2,-(sp)
        move.l  a1,d0
        sub.l   a2,d0
.cp:    move.b  (a0)+,d2
        beq.s   .end
        cmp.b   #'|',d2
        bne.s   .put
        moveq   #0,d2
.put:   move.b  d2,(a1)+
        bra.s   .cp
.end:   clr.b   (a1)+
        clr.b   (a1)+
        move.l  (sp)+,d2
.done:  rts

; The sheet's file chosen (A0, D1 what for): a form opened by NovaOS (as a double-click opens it,
; in a window of its own), or this one saved as it, its file from now on
fs_chosen:
        cmp.w   #S_OPEN,d1
        bne.s   .save
        moveq   #APP_OPEN|APP_REDRAW,d0
        rts
.save:  move.l  a0,-(sp)
        lea     keep,a0                         ; (its own kept, if it cannot be saved)
        lea     old_keep,a1
        bsr     fs_copy_keep
        move.l  (sp)+,a0
        lea     keep,a1
        bsr     fs_copy_keep
        bsr     save_form
        beq.s   .saved
        lea     old_keep,a0
        lea     keep,a1
        bsr     fs_copy_keep
        bra     redraw
.saved: bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0       ; (NovaOS's folders show it)
        rts

; The sheet cancelled
fs_cancelled:
        bra     redraw

; The path A0 into A1 (PATH bytes at most)
fs_copy_keep:
        move.l  d0,-(sp)
        move.w  #PATH-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
        move.l  (sp)+,d0
        rts

; The form saved → Z set if it was
save_form:
        movem.l d1-d5/a0,-(sp)
        moveq   #0,d4
        moveq   #0,d5
        bsr     serialize
        move.l  d0,d2
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        lea     filebuf,a0
        rom     ROM_WRITE
        move.l  d0,d5
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   d2,d5
        bne.s   .fail
        bsr     save_ids
        clr.w   modified
        move.l  #txt_saved,msg
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d5/a0
        tst.l   d0
        rts

; The ids of the form's controls for assembler, beside it: x.form's in x_form.i, a line for each
; control with a name and an id ("ID_PRESS equ 1"), the name in capitals, _ for what is not a letter
; or a digit
save_ids:
        movem.l d0-d4/a0-a4,-(sp)
        bsr     make_title                      ; (name_buf: the form's name)
        lea     keep,a0                         ; its path: ".form" → "_form.i"
        lea     ids_path,a1
        move.l  #PATH-8,d1
        bsr     copy_max
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        lea     -5(a1),a0
        cmp.l   #ids_path,a0
        blo.s   .named
        lea     txt_dotform,a2
        moveq   #4,d0
.ext:   move.b  (a0)+,d1
        cmp.b   (a2)+,d1
        bne.s   .named
        dbf     d0,.ext
        subq.l  #5,a1
.named: lea     txt_idsext,a0
        bsr     append
        lea     filebuf,a1                      ; the text
        lea     txt_ids1,a0
        bsr     append
        lea     name_buf,a0
        bsr     append
        lea     txt_ids2,a0
        bsr     append
        moveq   #0,d3                           ; each control
.ctl:   cmp.w   count,d3
        bhs     .write
        move.w  d3,d0
        bsr     ctl_ptr
        addq.w  #1,d3
        tst.w   M_ID(a4)
        beq.s   .ctl
        tst.b   M_NAME(a4)
        beq.s   .ctl
        move.l  a1,a2                           ; (the line's start)
        lea     txt_id,a0
        bsr     append
        lea     M_NAME(a4),a0
.letter:
        move.b  (a0)+,d0
        beq.s   .pad
        cmp.b   #'a',d0                         ; capitals
        blo.s   .upper
        cmp.b   #'z',d0
        bhi.s   .upper
        sub.b   #32,d0
.upper: cmp.b   #'0',d0                         ; a letter or a digit, or _
        blo.s   .under
        cmp.b   #'9',d0
        bls.s   .put
        cmp.b   #'A',d0
        blo.s   .under
        cmp.b   #'Z',d0
        bls.s   .put
.under: moveq   #'_',d0
.put:   move.b  d0,(a1)+
        bra.s   .letter
.pad:   move.b  #' ',(a1)+                      ; "equ" in the 17th column, or a space on
        move.l  a1,d0
        sub.l   a2,d0
        cmp.l   #16,d0
        blo.s   .pad
        lea     txt_equ,a0
        bsr     append
        moveq   #0,d0
        move.w  M_ID(a4),d0
        bsr     number
        move.b  #10,(a1)+
        bra     .ctl
.write: move.l  a1,d4
        sub.l   #filebuf,d4
        lea     ids_path,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d3
        move.l  d3,d1
        lea     filebuf,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d4/a0-a4
        rts

; The text A0 after A1: A1 left at its end (its 0)
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; Its title: its file's name, a star after it when it has changes; name_buf the name alone
make_title:
        movem.l d0-d1/a0-a1,-(sp)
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
        lea     txt_designer,a1
.named: move.l  a1,a0
        lea     name_buf,a1
        move.l  #PATH,d1
        bsr     copy_max
        lea     name_buf,a0
        lea     title,a1
        bsr     copy_max
        tst.w   modified
        beq.s   .done
        lea     title,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        move.b  #' ',(a1)+
        move.b  #'*',(a1)+
        clr.b   (a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        moveq   #0,d7                           ; the toolbox, the tool in use lit
.tool:  lea     tool_names,a0
        move.l  d7,d0
        bsr     nth_text
        moveq   #TOOL_X,d1                      ; two a row
        move.l  d7,d2
        lsr.l   #1,d2
        mulu.w  #TOOL_STEP,d2
        addq.l  #TOOL_Y,d2
        btst    #0,d7
        beq     .left
        add.l   #TOOL_COL,d1
.left:
        moveq   #TOOL_W,d3
        moveq   #TOOL_H,d4
        moveq   #0,d5
        cmp.w   tool,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUIBUTTON
        addq.w  #1,d7
        cmp.w   #TOOLS,d7
        blo.s   .tool

        bsr     area_box                        ; the area: grey round the form
        moveq   #C_STRIPE,d5
        rom     ROM_GFXFILL
        add.l   d1,d3                           ; the form and its controls, as the ROM draws them, cut
        add.l   d2,d4                           ; to it (a form wider than it is not over the properties)
        rom     ROM_GFXCLIP
        move.l  #FORM_X-1,d1                    ; the form: white, framed
        moveq   #FORM_Y-1,d2
        moveq   #0,d3
        move.w  f_w,d3
        addq.l  #2,d3
        moveq   #0,d4
        move.w  f_h,d4
        addq.l  #2,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL

        move.l  #FORM_X,d4
        moveq   #FORM_Y,d5
        bsr     serialize
        lea     filebuf,a0
        sub.l   a1,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW

        move.w  sel,d0                          ; the one chosen: framed, its corner a square
        bmi.s   .nosel
        bsr     ctl_ptr
        movem.w M_X(a4),d1-d4
        add.l   #FORM_X-1,d1
        add.l   #FORM_Y-1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        add.l   d3,d1
        add.l   d4,d2
        subq.l  #(HANDLE/2)+1,d1
        subq.l  #(HANDLE/2)+1,d2
        moveq   #HANDLE,d3
        moveq   #HANDLE,d4
        rom     ROM_GFXFILL
.nosel: moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        bsr     draw_props
        tst.w   asking
        beq     none
        bsr     draw_ask
        bra     none

; → D1–D4: the form's area, between the toolbox and the properties
area_box:
        move.l  #AREA_X,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #AREA_X+PROP_W+8,d3
        bpl.s   .wide
        moveq   #0,d3
.wide:  moveq   #0,d4
        move.w  win_h,d4
        rts

; The properties: the chosen control's, or the form's
draw_props:
        bsr     prop_x                          ; → D6 their left
        lea     txt_form,a0                     ; what they are of
        move.w  sel,d0
        bmi.s   .head
        bsr     ctl_ptr
        lea     tool_names,a0
        moveq   #0,d0
        move.b  M_KIND(a4),d0
        bsr     nth_text
.head:  move.l  d6,d1
        moveq   #10,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d7                           ; each row
.row:   bsr     row_count                       ; → D0, D1 the rows that are typed
        cmp.w   d0,d7
        bhs     .msg
        move.l  d7,d2
        mulu.w  #ROW_H,d2
        add.l   #ROWS_Y,d2
        cmp.w   d1,d7
        bhs.s   .flag
        bsr     row_label                       ; → A0
        move.l  d6,d1
        move.l  d2,-(sp)
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d2
        moveq   #-1,d5                          ; its value, in a field (being typed: the cursor)
        cmp.w   edit_row,d7
        bne.s   .shown
        lea     edit_buf,a0
        bsr     letters                         ; (its cursor, no further than its end)
        move.l  edit_cur,d5
        cmp.l   d0,d5
        bls.s   .field
        move.l  d0,d5
        bra.s   .field
.shown: bsr     row_value                       ; → A0
.field: move.l  d6,d1
        add.l   #LABEL_W,d1
        move.l  #PROP_W-LABEL_W-10,d3
        moveq   #18,d4
        rom     ROM_GUIFIELD
        bra.s   .next
.flag:  move.l  d7,d0                           ; a flag: a box ticked, or not
        sub.w   d1,d0
        lea     flag_names,a0
        bsr     nth_text
        move.l  d0,d1
        bsr     ctl_ptr_sel
        moveq   #0,d5
        btst    d1,M_FLAGS(a4)
        beq.s   .unticked
        moveq   #1,d5
.unticked:
        move.l  d6,d1
        addq.l  #4,d2
        rom     ROM_GUICHECKBOX
.next:  addq.w  #1,d7
        bra     .row
.msg:   move.l  msg,d0                          ; a message at the bottom
        beq.s   .done
        move.l  d0,a0
        move.l  d6,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #18,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; → D6: the properties' left
prop_x: moveq   #0,d6
        move.w  win_w,d6
        sub.l   #PROP_W,d6
        rts

; → D0: the rows of properties, D1: those typed (the rest flags)
row_count:
        moveq   #3,d0                           ; the form: its title, width, height
        moveq   #3,d1
        tst.w   sel
        bmi.s   .done
        moveq   #12,d0                          ; a control: name, text, id, x, y, w, h; 5 flags
        moveq   #7,d1
.done:  rts

; Row D7's name → A0
row_label:
        move.l  d0,-(sp)
        lea     form_rows,a0
        tst.w   sel
        bmi.s   .nth
        lea     ctl_rows,a0
.nth:   move.l  d7,d0
        bsr     nth_text
        move.l  (sp)+,d0
        rts

; Row D7's value → A0, as text
row_value:
        movem.l d0-d1/a1/a4,-(sp)
        tst.w   sel
        bpl.s   .ctl
        lea     f_title,a0
        tst.w   d7
        beq.s   .done
        move.w  f_w,d0
        cmp.w   #1,d7
        beq.s   .num
        move.w  f_h,d0
        bra.s   .num
.ctl:   bsr     ctl_ptr_sel
        lea     M_NAME(a4),a0
        tst.w   d7
        beq.s   .done
        lea     M_TEXT(a4),a0
        cmp.w   #1,d7
        beq.s   .done
        move.w  d7,d0                           ; id, x, y, w, h: words from M_ID on
        subq.w  #2,d0
        add.w   d0,d0
        move.w  M_ID(a4,d0.w),d0
.num:   ext.l   d0
        lea     num_buf,a1
        bsr     number
        clr.b   (a1)
        lea     num_buf,a0
.done:  movem.l (sp)+,d0-d1/a1/a4
        rts

; ── Pressed, dragged ───────────────────────────────────────────────────────

; Pressed at D1, D2
press:  move.l  d1,d5
        move.l  d2,d6
        tst.w   asking
        bne     ask_press
        bsr     commit_edit
        clr.w   mode
        clr.l   msg
        cmp.l   #AREA_X,d5                      ; the toolbox
        blt     tool_press
        bsr     prop_x
        cmp.l   d6,d5
        bge     prop_press
        move.l  d2,d6                           ; (prop_x took D6)
        sub.l   #FORM_X,d5                      ; in the form
        sub.l   #FORM_Y,d6
        move.w  tool,d0                         ; a tool: a control of its kind, there
        beq.s   .choose
        bsr     remember
        bsr     add_ctl
        clr.w   tool
        move.w  #1,mode                         ; (dragged, it moves)
        clr.w   grab_x
        clr.w   grab_y
        bra     redraw
.choose:
        move.w  sel,d0                          ; the chosen one's corner: sized
        bmi.s   .hit
        bsr     ctl_ptr
        move.w  M_X(a4),d0
        add.w   M_W(a4),d0
        sub.w   d5,d0
        move.w  d0,grab_x
        bsr     near
        bne.s   .hit
        move.w  M_Y(a4),d0
        add.w   M_H(a4),d0
        sub.w   d6,d0
        move.w  d0,grab_y
        bsr     near
        bne.s   .hit
        move.w  #2,mode
        move.w  #1,pending                      ; (kept to be undone when it changes)
        bra     redraw
.hit:   bsr     ctl_at                          ; the one there: chosen, to be moved
        move.w  d0,sel
        bmi     redraw
        bsr     ctl_ptr
        move.w  d5,d0
        sub.w   M_X(a4),d0
        move.w  d0,grab_x
        move.w  d6,d0
        sub.w   M_Y(a4),d0
        move.w  d0,grab_y
        move.w  #1,mode
        move.w  #1,pending
        bra     redraw

; Z set if D0 is within HANDLE of 0
near:   cmp.w   #HANDLE,d0
        bgt.s   .no
        cmp.w   #-HANDLE,d0
        blt.s   .no
        cmp.w   d0,d0
        rts
.no:    moveq   #1,d0
        rts

; On the toolbox (D5, D6): that tool
tool_press:
        move.l  d6,d0
        sub.l   #TOOL_Y,d0
        bmi     none
        divu.w  #TOOL_STEP,d0
        add.w   d0,d0                           ; its row, two a row
        cmp.l   #TOOL_X+TOOL_COL,d5
        blt     .first
        addq.w  #1,d0
.first: cmp.w   #TOOLS,d0
        bhs     none
        move.w  d0,tool
        move.w  #-1,sel
        bra     redraw

; On the properties (D5; D6 their left; D2 the point's y): a row typed, or a flag ticked
prop_press:
        move.l  d2,d0
        sub.l   #ROWS_Y,d0
        bmi     redraw
        divu.w  #ROW_H,d0
        and.l   #$FFFF,d0
        move.l  d0,d7
        bsr     row_count
        cmp.w   d0,d7
        bhs     redraw
        cmp.w   d1,d7
        bhs.s   .flag
        move.l  edit_cur,d0                     ; typed: its cursor where it is pressed (as it is
        bpl.s   .drawn                          ; drawn: −1 at its end)
        move.l  #$7FFF,d0
.drawn: cmp.w   edit_row,d7
        beq.s   .hit
        bsr     row_value                       ; (another: from what it is, drawn with no cursor)
        lea     edit_buf,a1
        moveq   #TEXT_MAX,d1
        bsr     copy_max
        move.w  d7,edit_row
        moveq   #-1,d0
.hit:   lea     edit_buf,a0
        move.l  d6,d1
        add.l   #LABEL_W,d1
        move.l  d5,d2
        move.l  #PROP_W-LABEL_W-10,d3
        move.l  d0,d5
        rom     ROM_GUIFIELDHIT
        move.l  d0,edit_cur
        bra     redraw
.flag:  sub.w   d1,d7
        bsr     remember
        bsr     ctl_ptr_sel
        bchg    d7,M_FLAGS(a4)
        move.w  #1,modified
        bra     redraw

; The button held (D1, D2): the chosen control moved, or sized, on the grid, within the form
drag:   tst.w   mode
        beq     none
        move.w  sel,d0
        bmi     none
        bsr     ctl_ptr
        sub.l   #FORM_X,d1
        sub.l   #FORM_Y,d2
        cmp.w   #2,mode
        beq.s   .size
        sub.w   grab_x,d1
        sub.w   grab_y,d2
        bsr     snap2
        move.w  f_w,d0                          ; within the form
        sub.w   M_W(a4),d0
        bsr     clamp1
        move.w  f_h,d0
        sub.w   M_H(a4),d0
        bsr     clamp2
        cmp.w   M_X(a4),d1
        bne.s   .moved
        cmp.w   M_Y(a4),d2
        beq     none
.moved: bsr     remember_drag
        move.w  d1,M_X(a4)
        move.w  d2,M_Y(a4)
        bra.s   .changed
.size:  add.w   grab_x,d1                       ; its new bottom right
        add.w   grab_y,d2
        sub.w   M_X(a4),d1
        sub.w   M_Y(a4),d2
        bsr     snap2
        move.w  f_w,d0
        sub.w   M_X(a4),d0
        bsr     clamp1
        move.w  f_h,d0
        sub.w   M_Y(a4),d0
        bsr     clamp2
        cmp.w   #4,d1                           ; (4 × 4 at least)
        bge.s   .wide
        moveq   #4,d1
.wide:  cmp.w   #4,d2
        bge.s   .high
        moveq   #4,d2
.high:  cmp.w   M_W(a4),d1
        bne.s   .sized
        cmp.w   M_H(a4),d2
        beq     none
.sized: bsr     remember_drag
        move.w  d1,M_W(a4)
        move.w  d2,M_H(a4)
.changed:
        move.w  #1,modified
        bra     redraw

; D1 and D2 on the grid
snap2:  addq.w  #GRID/2,d1
        and.w   #-GRID,d1
        addq.w  #GRID/2,d2
        and.w   #-GRID,d2
        rts

; D1 kept within 0 … D0 (D2 the same, clamp2)
clamp1: cmp.w   d0,d1
        ble.s   .low
        move.w  d0,d1
.low:   tst.w   d1
        bpl.s   .done
        moveq   #0,d1
.done:  rts
clamp2: cmp.w   d0,d2
        ble.s   .low
        move.w  d0,d2
.low:   tst.w   d2
        bpl.s   .done
        moveq   #0,d2
.done:  rts

; ── Keys ────────────────────────────────────────────────────────────────────

; A character typed (D1), or a key (D1 = 0, D2 = it), D3 = the keys held
key:    move.l  d3,d4
        tst.w   asking
        bne     ask_keys
        tst.w   edit_row
        bpl     edit_keys
        tst.l   d1                              ; (characters: only while typing)
        bne     none
        btst    #2,d4                           ; Alt+S saves (with Shift: as)
        beq.s   .notalt
        cmp.w   #KEY_S,d2
        bne     none
        moveq   #M_SAVE,d1
        btst    #0,d4
        beq     menu_chosen
        moveq   #M_SAVEAS,d1
        bra     menu_chosen
.notalt:
        move.w  d4,d0                           ; Cmd+Z undoes (with Shift: again); Cmd+D duplicates
        and.w   #MOD_CMD|MOD_CTRL,d0
        beq.s   .plain
        cmp.w   #KEY_Z,d2
        bne.s   .notz
        btst    #0,d4
        bne     redo
        bra     undo
.notz:  cmp.w   #KEY_O,d2                       ; Cmd+O: another form opened, in a sheet
        bne.s   .noto
        moveq   #M_OPEN,d1
        bra     menu_chosen
.noto:  cmp.w   #KEY_D,d2
        bne     none
        moveq   #M_DUP,d1
        bra     menu_chosen
.plain: cmp.w   #KEY_DELETE,d2
        beq.s   .delete
        cmp.w   #KEY_BACKSPACE,d2
        bne.s   .notdel
.delete:
        moveq   #M_DELETE,d1
        bra     menu_chosen
.notdel:
        cmp.w   #KEY_ESC,d2                     ; Esc: none chosen, the arrow
        bne.s   .notesc
        move.w  #-1,sel
        clr.w   tool
        bra     redraw
.notesc:
        moveq   #0,d0                           ; the arrows: a step (with Shift: its size)
        moveq   #0,d1
        cmp.w   #KEY_LEFT,d2
        bne.s   .notl
        moveq   #-1,d0
.notl:  cmp.w   #KEY_RIGHT,d2
        bne.s   .notr
        moveq   #1,d0
.notr:  cmp.w   #KEY_UP,d2
        bne.s   .notu
        moveq   #-1,d1
.notu:  cmp.w   #KEY_DOWN,d2
        bne.s   .notd
        moveq   #1,d1
.notd:  move.w  d0,d2
        or.w    d1,d2
        beq     none
        move.w  sel,d2
        bmi     none
        exg     d0,d2
        bsr     ctl_ptr
        exg     d0,d2
        bsr     remember
        lea     M_X(a4),a0
        btst    #0,d4
        beq.s   .step
        lea     M_W(a4),a0
.step:  add.w   d0,(a0)
        add.w   d1,2(a0)
        cmp.w   #1,M_W(a4)                      ; (a size of 1 at least, a place in the form)
        bge.s   .wok
        move.w  #1,M_W(a4)
.wok:   cmp.w   #1,M_H(a4)
        bge.s   .hok
        move.w  #1,M_H(a4)
.hok:   tst.w   M_X(a4)
        bpl.s   .xok
        clr.w   M_X(a4)
.xok:   tst.w   M_Y(a4)
        bpl.s   .yok
        clr.w   M_Y(a4)
.yok:   move.w  #1,modified
        bra     redraw

; Typing a property: Return or Tab keeps it (Tab: the next), Esc does not; the rest the field's (the
; ROM's): letters at its cursor, Left, Right, Backspace, Delete, Cmd+C, X and V
edit_keys:
        tst.l   d1
        bne.s   .field
        cmp.w   #KEY_ESC,d2
        bne.s   .notbs
        move.w  #-1,edit_row
        bra     redraw
.field: lea     edit_buf,a0
        moveq   #TEXT_MAX-1,d4
        move.l  edit_cur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,edit_cur
        bra     redraw
.notbs: cmp.w   #KEY_TAB,d2
        bne.s   .nottab
        move.w  edit_row,d7                     ; Tab: kept, and the next typed
        bsr     commit_edit
        addq.w  #1,d7
        bsr     row_count
        cmp.w   d1,d7
        blo.s   .next
        moveq   #0,d7
.next:  bsr     row_value
        lea     edit_buf,a1
        moveq   #TEXT_MAX,d1
        bsr     copy_max
        move.l  #-1,edit_cur                    ; (its cursor at its end)
        move.w  d7,edit_row
        bra     redraw
.nottab:
        cmp.w   #KEY_RETURN,d2
        beq.s   .keep
        cmp.w   #KEY_ENTER,d2
        bne     .field
.keep:  bsr     commit_edit
        bra     redraw

; The property being typed kept (edit_buf into it), if one is
commit_edit:
        movem.l d0-d1/a0-a1/a4,-(sp)
        move.w  edit_row,d0
        bmi     .done
        bsr     remember
        move.w  #-1,edit_row
        move.w  #1,modified
        lea     edit_buf,a0
        tst.w   sel
        bpl.s   .ctl
        tst.w   d0                              ; the form: its title, width, height
        bne.s   .size
        lea     f_title,a1
        moveq   #TEXT_MAX,d1
        bsr     copy_max
        bra     .done
.size:  bsr     parse                           ; → D1
        cmp.w   #40,d1
        bge.s   .big
        moveq   #40,d1
.big:   cmp.w   #1,d0
        bne.s   .height
        move.w  d1,f_w
        bra.s   .done
.height:
        move.w  d1,f_h
        bra.s   .done
.ctl:   bsr     ctl_ptr_sel
        lea     M_NAME(a4),a1                   ; its name, its text
        moveq   #NAME_MAX,d1
        tst.w   d0
        beq.s   .text
        lea     M_TEXT(a4),a1
        moveq   #TEXT_MAX,d1
        cmp.w   #1,d0
        bne.s   .word
.text:  bsr     copy_max
        bra.s   .done
.word:  move.w  d0,-(sp)                        ; id, x, y, w, h: a number
        bsr     parse
        move.w  (sp)+,d0
        subq.w  #2,d0
        add.w   d0,d0
        cmp.w   #6,d0                           ; (a size: 1 at least)
        blo.s   .put
        tst.w   d1
        bne.s   .put
        moveq   #1,d1
.put:   move.w  d1,M_ID(a4,d0.w)
.done:  movem.l (sp)+,d0-d1/a0-a1/a4
        rts

; The digits of edit_buf → D1 (0–9999)
parse:  movem.l d0/a0,-(sp)
        moveq   #0,d1
        lea     edit_buf,a0
.digit: move.b  (a0)+,d0
        beq.s   .done
        sub.b   #'0',d0
        bcs.s   .digit
        cmp.b   #9,d0
        bhi.s   .digit
        mulu.w  #10,d1
        ext.w   d0
        add.w   d0,d1
        cmp.w   #9999,d1
        bls.s   .digit
        move.w  #9999,d1
.done:  and.l   #$FFFF,d1
        movem.l (sp)+,d0/a0
        rts

; ── The menu ────────────────────────────────────────────────────────────────

; Its item D1 chosen (or its key pressed)
menu_chosen:
        bsr     commit_edit
        clr.l   msg
        cmp.w   #M_SAVE,d1
        bne.s   .notsave
        tst.b   keep                            ; (no file: its name asked)
        beq.s   .saveas
        bsr     save_form
        bra     redraw
.notsave:
        cmp.w   #M_SAVEAS,d1
        bne.s   .notsaveas
.saveas:
        lea     keep,a0                         ; a sheet, at its file (none: untitled.form)
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled_path,a0
.named: moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        lea     form_kinds,a1
        lea     txt_t_saveas,a2
        bsr     fs_start
        bra     redraw
.notsaveas:
        cmp.w   #M_OPEN,d1
        bne.s   .notopen
        lea     keep,a0                         ; a sheet, in its file's folder
        tst.b   (a0)
        bne.s   .there
        sub.l   a0,a0
.there: moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     form_kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw
.notopen:
        move.w  sel,d0                          ; the rest: on the control chosen
        bmi     beep_none
        bsr     remember
        cmp.w   #M_DELETE,d1
        bne.s   .notdel
        bsr     delete_ctl
        bra.s   .changed
.notdel:
        cmp.w   #M_DUP,d1
        bne.s   .notdup
        bsr     dup_ctl
        bra.s   .changed
.notdup:
        cmp.w   #M_FRONT,d1                     ; to the front: drawn last
        bne.s   .notfront
.front: move.w  sel,d0
        addq.w  #1,d0
        cmp.w   count,d0
        bhs.s   .changed
        bsr     swap_next
        addq.w  #1,sel
        bra.s   .front
.notfront:
        cmp.w   #M_BACK,d1                      ; to the back: drawn first
        bne     none
.back:  move.w  sel,d0
        beq.s   .changed
        subq.w  #1,d0
        bsr     swap_next
        subq.w  #1,sel
        bra.s   .back
.changed:
        move.w  #1,modified
        bra     redraw

; ── Undone and done again ──────────────────────────────────────────────────

; Before a change: the form as it is kept, to be undone (what was undone can no longer be done again)
remember:
        movem.l a2-a3,-(sp)
        clr.w   r_stack+2
        clr.w   pending
        lea     u_stack,a3
        move.l  undo_mem,a2
        bsr     snap_push
        movem.l (sp)+,a2-a3
        rts

; The first change while a control is dragged: the form kept as it was when it was pressed
remember_drag:
        tst.w   pending
        beq.s   .done
        bsr     remember
.done:  rts

; Cmd+Z: the form as it was before the last change (that kept, to be done again)
undo:   tst.w   u_stack+2
        beq     beep_none
        lea     r_stack,a3
        move.l  redo_mem,a2
        bsr     snap_push
        lea     u_stack,a3
        move.l  undo_mem,a2
        bsr     snap_pop
        bra.s   undone

; Shift+Cmd+Z: what was undone done again
redo:   tst.w   r_stack+2
        beq     beep_none
        lea     u_stack,a3
        move.l  undo_mem,a2
        bsr     snap_push
        lea     r_stack,a3
        move.l  redo_mem,a2
        bsr     snap_pop
undone: move.w  #-1,edit_row
        clr.w   mode
        clr.w   pending
        move.w  sel,d0                          ; (the one chosen, if it is still there)
        cmp.w   count,d0
        blt.s   .chosen
        move.w  #-1,sel
.chosen:
        move.w  #1,modified
        bra     redraw

; The form pushed onto the stack A3 (its first slot.w, how many.w; its snapshots at A2), the oldest
; forgotten when it is full
snap_push:
        movem.l d0/a1,-(sp)
        cmp.w   #SLOTS,2(a3)
        blo.s   .room
        addq.w  #1,(a3)                         ; full: the oldest forgotten
        cmp.w   #SLOTS,(a3)
        blo.s   .first
        clr.w   (a3)
.first: subq.w  #1,2(a3)
.room:  move.w  (a3),d0
        add.w   2(a3),d0
        cmp.w   #SLOTS,d0
        blo.s   .in
        sub.w   #SLOTS,d0
.in:    mulu.w  #SNAP,d0
        lea     (a2,d0.l),a1
        bsr     snap_take
        addq.w  #1,2(a3)
        movem.l (sp)+,d0/a1
        rts

; The last pushed onto the stack A3 (its snapshots at A2) made the form again
snap_pop:
        movem.l d0/a0,-(sp)
        subq.w  #1,2(a3)
        move.w  (a3),d0
        add.w   2(a3),d0
        cmp.w   #SLOTS,d0
        blo.s   .in
        sub.w   #SLOTS,d0
.in:    mulu.w  #SNAP,d0
        lea     (a2,d0.l),a0
        bsr     snap_put
        movem.l (sp)+,d0/a0
        rts

; The form as it is → a snapshot at A1
snap_take:
        movem.l d0/a0-a1,-(sp)
        move.w  count,(a1)+
        move.w  f_w,(a1)+
        move.w  f_h,(a1)+
        addq.l  #2,a1
        lea     f_title,a0
        moveq   #(TEXT_MAX/4)-1,d0
.title: move.l  (a0)+,(a1)+
        dbf     d0,.title
        lea     ctls,a0                         ; its controls, as many as it has
        move.w  count,d0
        mulu.w  #M_SIZE/4,d0
        bra.s   .go
.ctl:   move.l  (a0)+,(a1)+
.go:    dbf     d0,.ctl
        movem.l (sp)+,d0/a0-a1
        rts

; The form from the snapshot at A0
snap_put:
        movem.l d0/a0-a1,-(sp)
        move.w  (a0)+,count
        move.w  (a0)+,f_w
        move.w  (a0)+,f_h
        addq.l  #2,a0
        lea     f_title,a1
        moveq   #(TEXT_MAX/4)-1,d0
.title: move.l  (a0)+,(a1)+
        dbf     d0,.title
        lea     ctls,a1
        move.w  count,d0
        mulu.w  #M_SIZE/4,d0
        bra.s   .go
.ctl:   move.l  (a0)+,(a1)+
.go:    dbf     d0,.ctl
        movem.l (sp)+,d0/a0-a1
        rts

; ── Controls ────────────────────────────────────────────────────────────────

; Control D0 → A4
ctl_ptr:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #M_SIZE,d0
        lea     ctls,a4
        add.l   d0,a4
        move.l  (sp)+,d0
        rts

; The control chosen → A4
ctl_ptr_sel:
        move.l  d0,-(sp)
        move.w  sel,d0
        bsr     ctl_ptr
        move.l  (sp)+,d0
        rts

; The control at D5, D6 in the form (the last there) → D0, or −1
ctl_at: move.w  count,d0
.try:   subq.w  #1,d0
        bmi.s   .done
        bsr     ctl_ptr
        cmp.w   M_X(a4),d5
        blt.s   .try
        cmp.w   M_Y(a4),d6
        blt.s   .try
        move.w  M_X(a4),d1
        add.w   M_W(a4),d1
        cmp.w   d1,d5
        bge.s   .try
        move.w  M_Y(a4),d1
        add.w   M_H(a4),d1
        cmp.w   d1,d6
        bge.s   .try
.done:  rts

; A control of kind D0 at D5, D6 in the form (on the grid, within it), as its kind starts, chosen
add_ctl:
        cmp.w   #MAX_CTL,count
        bhs     beep
        move.w  d0,d7
        move.w  count,d0
        bsr     ctl_ptr
        move.l  a4,a0                           ; cleared
        moveq   #(M_SIZE/2)-1,d1
.clr:   clr.w   (a0)+
        dbf     d1,.clr
        move.b  d7,M_KIND(a4)
        bsr     next_id
        move.w  d0,M_ID(a4)
        move.w  d7,d0                           ; its kind's size, text and name
        subq.w  #1,d0
        mulu.w  #12,d0
        lea     kinds,a2
        add.l   d0,a2
        move.w  (a2),M_W(a4)
        move.w  2(a2),M_H(a4)
        move.l  4(a2),a0
        lea     M_TEXT(a4),a1
        moveq   #TEXT_MAX,d1
        bsr     copy_max
        move.l  8(a2),a0                        ; its name: "Button" and its id
        lea     M_NAME(a4),a1
        moveq   #NAME_MAX-6,d1
        bsr     copy_max
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        moveq   #0,d0
        move.w  M_ID(a4),d0
        bsr     number
        clr.b   (a1)
        move.w  d5,d1                           ; its place
        move.w  d6,d2
        bsr     snap2
        move.w  f_w,d0
        sub.w   M_W(a4),d0
        bsr     clamp1
        move.w  f_h,d0
        sub.w   M_H(a4),d0
        bsr     clamp2
        move.w  d1,M_X(a4)
        move.w  d2,M_Y(a4)
        move.w  count,sel
        addq.w  #1,count
        move.w  #1,modified
        rts

; → D0: an id no control has (one more than the most)
next_id:
        movem.l d1/a4,-(sp)
        moveq   #0,d1
        move.w  count,d0
.each:  subq.w  #1,d0
        bmi.s   .done
        bsr     ctl_ptr
        cmp.w   M_ID(a4),d1
        bhs.s   .each
        move.w  M_ID(a4),d1
        bra.s   .each
.done:  move.w  d1,d0
        addq.w  #1,d0
        movem.l (sp)+,d1/a4
        rts

; The control chosen out, none chosen
delete_ctl:
        move.w  sel,d0
        bsr     ctl_ptr
        move.w  count,d1                        ; those after it moved down
        sub.w   d0,d1
        subq.w  #1,d1
        mulu.w  #M_SIZE/2,d1
        bra.s   .go
.mv:    move.w  M_SIZE(a4),(a4)+
.go:    dbf     d1,.mv
        subq.w  #1,count
        move.w  #-1,sel
        rts

; The control chosen copied, a little further on, with an id of its own; the copy chosen
dup_ctl:
        cmp.w   #MAX_CTL,count
        bhs     beep
        move.w  sel,d0
        bsr     ctl_ptr
        move.l  a4,a0
        move.w  count,d0
        bsr     ctl_ptr
        moveq   #(M_SIZE/2)-1,d1
.cp:    move.w  (a0)+,(a4)+
        dbf     d1,.cp
        move.w  count,d0
        bsr     ctl_ptr
        bsr     next_id
        move.w  d0,M_ID(a4)
        addq.w  #8,M_X(a4)
        addq.w  #8,M_Y(a4)
        move.w  count,sel
        addq.w  #1,count
        rts

; Controls D0 and D0 + 1 changed round
swap_next:
        movem.l d0-d1/a0/a4,-(sp)
        bsr     ctl_ptr
        lea     M_SIZE(a4),a0
        moveq   #(M_SIZE/2)-1,d1
.sw:    move.w  (a4),d0
        move.w  (a0),(a4)+
        move.w  d0,(a0)+
        dbf     d1,.sw
        movem.l (sp)+,d0-d1/a0/a4
        rts

; ── The question when it closes with changes: Don't Save, Cancel, Save ─────

draw_ask:
        bsr     ask_box                         ; → D1, D2 its top left
        movem.l d1-d2,-(sp)
        move.l  #ASK_W,d3
        move.l  #ASK_H,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        movem.l (sp),d1-d2
        add.l   #16,d1
        add.l   #14,d2
        lea     txt_ask,a0
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        add.l   #16,d2
        lea     name_buf,a0
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #2,d7
.btn:   movem.l (sp),d1-d2
        bsr     ask_button
        moveq   #0,d5
        cmp.w   #2,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUIBUTTON
        dbf     d7,.btn
        addq.l  #8,sp
        rts

ask_box:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #ASK_W,d1
        asr.l   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #ASK_H,d2
        asr.l   #1,d2
        rts

; Button D7 (0 Don't Save, 1 Cancel, 2 Save) of the question at D1, D2 → D1 … D4, A0 its label
ask_button:
        add.l   #ASK_H-BTN_H-12,d2
        move.l  #ASK_W-12-BTN_W,d0
        lea     txt_save,a0
        cmp.w   #2,d7
        beq.s   .place
        sub.l   #BTN_W+8,d0
        lea     txt_cancel,a0
        cmp.w   #1,d7
        beq.s   .place
        moveq   #12,d0
        lea     txt_dontsave,a0
.place: add.l   d0,d1
        move.l  #BTN_W,d3
        moveq   #BTN_H,d4
        rts

ask_press:
        moveq   #2,d7
.btn:   bsr     ask_box
        bsr     ask_button
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        dbf     d7,.btn
        bra     none
.hit:   move.w  d7,d0                           ; (on into ask_answer)

; D0 = 0 Don't Save, 1 Cancel, 2 Save
ask_answer:
        clr.w   asking
        cmp.w   #1,d0
        beq     redraw
        tst.w   d0
        beq.s   .close
        bsr     save_form
        bne     redraw
.close: clr.w   modified
        moveq   #APP_CLOSE,d0
        rts

ask_keys:
        tst.l   d1
        bne     none
        moveq   #2,d0
        cmp.w   #KEY_RETURN,d2
        beq.s   ask_answer
        cmp.w   #KEY_ENTER,d2
        beq.s   ask_answer
        moveq   #1,d0
        cmp.w   #KEY_ESC,d2
        beq.s   ask_answer
        bra     none

; ── Small things ───────────────────────────────────────────────────────────

; The text D0 (from 0) of the list A0 (each ending with 0) → A0
nth_text:
        move.l  d0,-(sp)
.skip:  subq.w  #1,d0
        bmi.s   .done
.end:   tst.b   (a0)+
        bne.s   .end
        bra.s   .skip
.done:  move.l  (sp)+,d0
        rts

; → D0: the letters of A0 (not its bytes)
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

; The text A0 into A1, D1 bytes at most with its 0 (a letter not cut in two)
copy_max:
        movem.l d0-d1/a0-a1,-(sp)
        subq.l  #2,d1
        bmi.s   .end
.cp:    move.b  (a0)+,d0
        beq.s   .end
        move.b  d0,(a1)+
        dbf     d1,.cp
.cut:   move.b  -1(a1),d0                       ; cut off: not inside a letter
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .inside
        cmp.b   #$C0,d0
        bne.s   .end
.inside:
        subq.l  #1,a1
        bra.s   .cut
.end:   clr.b   (a1)
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The number D0 after A1, A1 after it
number: movem.l d0-d1/a0,-(sp)
        lea     num_end,a0
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
.cp:    move.b  (a0)+,(a1)+
        cmp.l   #num_end,a0
        blo.s   .cp
        movem.l (sp)+,d0-d1/a0
        rts

; The letter D0 (Unicode) as UTF-8 in utf_buf → D1, its bytes
utf8_encode:
        movem.l d0/d2/a0,-(sp)
        lea     utf_buf,a0
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .made
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d2
        lsr.l   #6,d2
        or.b    #$C0,d2
        move.b  d2,(a0)+
        bra.s   .last1
.three: move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #4,d2
        or.b    #$E0,d2
        move.b  d2,(a0)+
        move.l  d0,d2
        lsr.l   #6,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.last1: move.b  d0,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.made:  move.l  a0,d1
        sub.l   #utf_buf,d1
        movem.l (sp)+,d0/d2/a0
        rts

; A beep, and drawn again
beep_none:
        bsr     beep
        bra     redraw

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

; Its menu, in the menu bar while its window is in front
menu:   dc.l    txt_menu
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_DUP
        dc.l    txt_m_dup
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    0
        dc.l    0
        dc.w    M_FRONT
        dc.l    txt_m_front
        dc.w    M_BACK
        dc.l    txt_m_back
        dc.w    -1

; Is control A4's text items ("One|Two|Three": segments, options, a list, a popup)? → Z clear if so
has_items:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.b  M_KIND(a4),d0
        move.l  #(1<<FK_SEGMENTS)|(1<<FK_RADIO)|(1<<FK_LIST)|(1<<FK_POPUP),d1
        btst    d0,d1
        movem.l (sp)+,d0-d1                     ; (the flags kept)
        rts

; Each kind as it starts (FK_ 1 on): width.w, height.w, its text, its name
kinds:  dc.w    80,12
        dc.l    txt_label,txt_label
        dc.w    80,22
        dc.l    txt_button,txt_button
        dc.w    80,12
        dc.l    txt_check,txt_check
        dc.w    150,22
        dc.l    txt_segs,txt_segments
        dc.w    120,14
        dc.l    txt_empty,txt_slider
        dc.w    120,22
        dc.l    txt_empty,txt_field
        dc.w    120,22
        dc.l    txt_value,txt_stepper
        dc.w    120,80
        dc.l    txt_empty,txt_box
        dc.w    100,54
        dc.l    txt_segs,txt_radio
        dc.w    140,82
        dc.l    txt_segs,txt_list
        dc.w    120,22
        dc.l    txt_segs,txt_popup
        dc.w    120,12
        dc.l    txt_empty,txt_progress

txt_menu:       dc.b    "Form",0
txt_m_save:     dc.b    "Save",9,"Alt+S",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Alt+S",0
txt_t_open:     dc.b    "Open a Form",0
txt_t_saveas:   dc.b    "Save the Form As",0
txt_untitled_path:
                dc.b    "/untitled.form",0
form_kinds:     dc.b    ".form",0,0
txt_m_dup:      dc.b    "Duplicate",9,"Cmd+D",0
txt_m_delete:   dc.b    "Delete",9,"Delete",0
txt_m_front:    dc.b    "Bring to Front",0
txt_m_back:     dc.b    "Send to Back",0
form_exts:      dc.b    "form",0,0
tool_names:     dc.b    "Arrow",0               ; the tools: Arrow, then the kinds (FK_ 1 on)
txt_label:      dc.b    "Label",0
txt_button:     dc.b    "Button",0
txt_check:      dc.b    "Check",0
txt_segments:   dc.b    "Segments",0
txt_slider:     dc.b    "Slider",0
txt_field:      dc.b    "Field",0
txt_stepper:    dc.b    "Stepper",0
txt_box:        dc.b    "Box",0
txt_radio:      dc.b    "Radio",0
txt_list:       dc.b    "List",0
txt_popup:      dc.b    "Popup",0
txt_progress:   dc.b    "Progress",0
form_rows:      dc.b    "Title",0,"Width",0,"Height",0
ctl_rows:       dc.b    "Name",0,"Text",0,"Id",0,"X",0,"Y",0,"W",0,"H",0
flag_names:     dc.b    "Bold, default",0,"Dim",0,"Right",0,"Centre",0,"Fixed",0
txt_segs:       dc.b    "One|Two|Three",0
txt_value:      dc.b    "Value",0
txt_empty:      dc.b    0
txt_form:       dc.b    "Form",0
txt_untitled:   dc.b    "Untitled",0
txt_designer:   dc.b    "Designer",0
txt_saved:      dc.b    "Saved",0
txt_dotform:    dc.b    ".form"
txt_idsext:     dc.b    "_form.i",0
txt_ids1:       dc.b    "; ",0
txt_ids2:       dc.b    ": its controls' ids (the form designer writes this when it saves the form)",10,10,0
txt_id:         dc.b    "ID_",0
txt_equ:        dc.b    "equ     ",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_ask:        dc.b    "Save the changes before it closes?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
        even
icon_pic:       incbin  "designer_icon.bin"

        bss
old_keep:       ds.b    PATH

keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
msg:        ds.l    1                           ; a message under the properties, or 0
count:      ds.w    1                           ; the form's controls
f_w:        ds.w    1                           ; its size
f_h:        ds.w    1
sel:        ds.w    1                           ; the control chosen, −1 none (the form's own)
tool:       ds.w    1                           ; 0 the arrow, or a kind to put
mode:       ds.w    1                           ; the button held: 1 moving, 2 sizing
grab_x:     ds.w    1                           ; where it was held
grab_y:     ds.w    1
modified:   ds.w    1
edit_row:   ds.w    1                           ; the property typed, −1 none
asking:     ds.w    1                           ; closing: changes to be saved?
win_w:      ds.w    1                           ; its contents' size
win_h:      ds.w    1
title:      ds.b    PATH
name_buf:   ds.b    PATH
f_title:    ds.b    TEXT_MAX
edit_buf:   ds.b    TEXT_MAX
        even
edit_cur:   ds.l    1                           ; its cursor: before its letter edit_cur (−1 its end)
ids_path:   ds.b    PATH
num_buf:    ds.b    12
num_end:    ds.b    4
utf_buf:    ds.b    4
        even
ctls:       ds.b    MAX_CTL*M_SIZE              ; its controls, in the order they are drawn
filebuf:    ds.b    FILE_MAX                    ; the form as a file: read, drawn, saved
undo_mem:   ds.l    1                           ; the snapshots to undo …
redo_mem:   ds.l    1                           ; … and to do again (in its room, after its BSS)
u_stack:    ds.w    2                           ; their first slot, how many
r_stack:    ds.w    2
pending:    ds.w    1                           ; a control pressed: kept to be undone when it changes
        even
room:       ds.l    1                           ; the last: APP_MEMORY bytes from here are its
