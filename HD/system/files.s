;  The file sheet: Open, Save As and the like in an app's own window, a sheet that comes down from
;  its top: the drive's folders a folder at a time, with Up and where it is, its files of the kinds
;  asked for, and to save as, a name typed. Paint, the editor and the form designer include it.
;
;  The app starts it, and sends it everything while it is open:
;
;    fs_start   D0 = FS_OPEN or FS_SAVE, D1 = what it is for (the app's own number, given back),
;               A0 = a path to start from ("/…": a folder's ending with /, a file's: its folder, and
;               to save, its name in the field) or 0 (the drive's top), A1 = the kinds shown
;               (".png",0,".n68i",0,0, the first put after a name typed without one) or 0 (all),
;               A2 = its title
;    fs_on      W, not 0 while it is open: at the start of its event routine,
;                       tst.w fs_on / bne fs_event
;
;  and needs from it:
;
;    fs_app     the app's own event routine, where fs_event sends what it does not take: drawing
;               (the sheet over what the app drew), ticks, closing, NovaOS making way
;    fs_chosen  A0 = the path chosen (from the drive's top, "/…"), D1 = what for → D0 = the answer
;
;  In it Up and Down choose, Return opens a folder or chooses a file (Save: saves as the name
;  typed; the first letter typed replaces the name given, as does Backspace), a double-click does too, Esc cancels, Backspace (Open) or Cmd+Up goes up a folder,
;  letters typed (Open) choose the first name they start; the wheel scrolls. Saved over a file of
;  that name: asked first (Save again replaces it). A folder dropped on the window: there.

FS_OPEN         equ     1
FS_SAVE         equ     2
FS_MAX          equ     400                     ; a folder's entries shown, at most
FS_ENT          equ     64                      ; each as HOST_DIRINFO gives it: size.l, time.l, name
FS_PATH         equ     192
FS_NAME         equ     64
FS_ROW          equ     16
FS_WMAX         equ     480                     ; the sheet: at most so large
FS_HMAX         equ     340
FS_PAD          equ     12
FS_BTN_W        equ     80
FS_UP_W         equ     40
FS_ICONS        equ     11264                   ; NovaOS's small icons in system/icons.bin (16 × 16)
FS_NICONS       equ     11
FS_I_FOLDER     equ     1
FS_I_FILE       equ     8
FS_C_WHITE      equ     2                       ; NovaOS's palette
FS_C_BORDER     equ     5
FS_C_BORDERDARK equ     6
FS_C_TEXT       equ     7
FS_C_TEXTDIM    equ     8
FS_C_SEPARATOR  equ     12
FS_C_TRACK      equ     15
FS_C_THUMB      equ     16
FS_C_GROUND     equ     4                       ; (its inside: a window's title bar's)
FS_KEY_HOME     equ     $4A
FS_KEY_END      equ     $4D
FS_KEY_PGUP     equ     $4B
FS_KEY_PGDN     equ     $4E

; ── Started ──────────────────────────────────────────────────────────────────

fs_start:
        movem.l d0-d2/a0-a3,-(sp)
        move.w  d0,fs_on
        move.w  d1,fs_for
        move.l  a1,fs_kinds
        move.l  a2,fs_title
        clr.l   fs_msg
        clr.w   fs_confirm
        clr.w   fs_typed
        clr.b   fs_name
        move.w  #1,fs_fresh                     ; (the name given: typing replaces it)
        move.l  #-1,fs_cur                      ; (its cursor at its end)
        move.w  #'/'<<8,fs_dir                  ; ("/" and its 0)
        cmp.l   #0,a0
        beq.s   .read
        lea     fs_dir,a1                       ; the path: its folder, "/" first …
        move.w  #FS_PATH-3,d1
        cmp.b   #'/',(a0)
        beq.s   .cp
        move.b  #'/',(a1)+
.cp:    move.b  (a0)+,(a1)+
        dbeq    d1,.cp
        clr.b   (a1)
        lea     fs_dir,a0                       ; … and a file's name (the part after the last /)
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .cut
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.cut:   move.l  a2,a0
        lea     fs_name,a1
        moveq   #FS_NAME-2,d1
.nm:    move.b  (a0)+,(a1)+
        dbeq    d1,.nm
        clr.b   (a1)
        clr.b   (a2)
        cmp.w   #FS_SAVE,fs_on                  ; (to open: no name, the file chosen)
        beq.s   .read
        lea     fs_name,a0
        lea     fs_want,a1
        moveq   #FS_NAME-2,d1
.want:  move.b  (a0)+,(a1)+
        dbeq    d1,.want
        clr.b   fs_name
.read:  bsr     fs_load_icons
        bsr     fs_read
        clr.b   fs_want
        movem.l (sp)+,d0-d2/a0-a3
        rts

; The folder fs_dir read: its folders, and its files of the kinds shown; one that cannot be read,
; the drive's top instead. fs_want chosen, if it is there
fs_read:
        movem.l d0-d3/a0-a2,-(sp)
.again: clr.w   fs_n
        clr.w   fs_top
        clr.w   fs_typed                        ; (letters typed: anew)
        move.w  #-1,fs_sel
        lea     fs_ent,a2
        moveq   #0,d2
.entry: cmp.w   #FS_MAX,fs_n
        bhs.s   .done
        move.l  #fs_dir,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  a2,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .end
        addq.l  #1,d2
        tst.l   (a2)                            ; a folder: always
        bmi.s   .keep
        lea     8(a2),a0
        bsr     fs_shown
        bne.s   .entry
.keep:  lea     fs_want,a0                      ; the one to choose
        lea     8(a2),a1
        bsr     fs_same
        bne.s   .next
        move.w  fs_n,fs_sel
.next:  lea     FS_ENT(a2),a2
        addq.w  #1,fs_n
        bra.s   .entry
.end:   tst.l   d2                              ; not there: the drive's top
        bne.s   .done
        tst.l   d0
        bpl.s   .done
        cmp.w   #'/'<<8,fs_dir
        beq.s   .done
        move.w  #'/'<<8,fs_dir
        bra     .again
.done:  bsr     fs_show_sel
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Z set if the file A0 is of a kind shown (or all are)
fs_shown:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  fs_kinds,d0
        beq.s   .yes
        move.l  d0,a1
        move.l  a0,a2                           ; its last .
        sub.l   a0,a0
.dot:   move.b  (a2)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .dot
        lea     -1(a2),a0
        bra.s   .dot
.ended: cmp.l   #0,a0
        beq.s   .no
.kind:  tst.b   (a1)
        beq.s   .no
        bsr     fs_same
        beq.s   .yes
.skip:  tst.b   (a1)+
        bne.s   .skip
        bra.s   .kind
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; NovaOS's small icons, once
fs_load_icons:
        tst.w   fs_iconsread
        bne.s   .done
        movem.l d0-d4/a0,-(sp)
        move.w  #1,fs_iconsread
        lea     fs_iconsfile,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .out
        move.l  d0,d4
        move.l  d4,d1
        move.l  #FS_ICONS,d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        move.l  d4,d1
        lea     fs_icons,a0
        move.l  #FS_NICONS*256,d2
        rom     ROM_READ
        move.l  d4,d1
        rom     ROM_CLOSE
.out:   movem.l (sp)+,d0-d4/a0
.done:  rts

; ── Its events ───────────────────────────────────────────────────────────────

fs_event:
        cmp.l   #EV_DRAW,d0
        beq     fs_drawn
        cmp.l   #EV_PRESS,d0
        beq     fs_press
        cmp.l   #EV_KEY,d0
        beq     fs_key
        cmp.l   #EV_SCROLL,d0
        beq     fs_wheel
        cmp.l   #EV_FILE,d0
        beq     fs_file
        cmp.l   #EV_DRAG,d0
        beq.s   fs_none
        cmp.l   #EV_MENU,d0
        beq.s   fs_none
        bra     fs_app                          ; ticks, closing, leaving: the app's
fs_none:
        moveq   #0,d0
        rts
fs_redraw:
        moveq   #APP_REDRAW,d0
        rts

; Drawn: the app first, the sheet over it
fs_drawn:
        movem.l d1-d2,-(sp)
        bsr     fs_app
        movem.l (sp)+,d1-d2
        move.l  d0,-(sp)
.wait:  btst    #0,BLT+BLT_CMD+3                ; (the blitter done with what the app drew)
        bne.s   .wait
        move.w  d1,fs_ww
        move.w  d2,fs_wh
        bsr     fs_layout
        bsr     fs_draw
        move.l  (sp)+,d0
        rts

; Cancelled: closed, nothing done
fs_cancel:
        clr.w   fs_on
        bra.s   fs_redraw

; The path made and given to the app (fs_chosen), the sheet closed
fs_done:
        clr.w   fs_on
        lea     fs_path,a0
        moveq   #0,d1
        move.w  fs_for,d1
        bsr     fs_chosen
        or.l    #APP_REDRAW,d0
        rts

; A folder dropped on the window: there; a file: its folder, it chosen (to save: its name typed)
fs_file:
        lea     fs_name,a0                      ; (the name typed: kept if a folder is dropped)
        lea     fs_line,a1
.keep:  move.b  (a0)+,(a1)+
        bne.s   .keep
        move.l  d1,a0
        moveq   #0,d0
        move.w  fs_on,d0
        moveq   #0,d1
        move.w  fs_for,d1
        move.l  fs_kinds,a1
        move.l  fs_title,a2
        move.l  fs_msg,-(sp)
        bsr     fs_start
        move.l  (sp)+,fs_msg
        tst.b   fs_name
        bne     fs_redraw
        lea     fs_line,a0
        lea     fs_name,a1
.back:  move.b  (a0)+,(a1)+
        bne.s   .back
        bra     fs_redraw

; ── Laid out and drawn ─────────────────────────────────────────────────────────

; Its places, from the window's size (fs_ww, fs_wh)
fs_layout:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.w  fs_ww,d0
        sub.w   #24,d0
        cmp.w   #FS_WMAX,d0
        bls.s   .wide
        move.w  #FS_WMAX,d0
.wide:  move.w  d0,fs_w
        moveq   #0,d1
        move.w  fs_ww,d1
        sub.w   d0,d1
        lsr.w   #1,d1
        move.w  d1,fs_x
        clr.w   fs_y
        move.w  fs_wh,d0
        subq.w  #8,d0
        cmp.w   #FS_HMAX,d0
        bls.s   .high
        move.w  #FS_HMAX,d0
.high:  move.w  d0,fs_h
        move.w  #36,d0                          ; the folder's bar: under the title (and the name)
        cmp.w   #FS_SAVE,fs_on
        bne.s   .bar
        move.w  #64,d0
.bar:   move.w  d0,fs_bary
        add.w   #28,d0                          ; the list: under it, to the buttons
        move.w  d0,fs_ly
        move.w  fs_h,d1
        sub.w   d0,d1
        sub.w   #44,d1
        divu.w  #FS_ROW,d1
        tst.w   d1
        bgt.s   .rows
        moveq   #1,d1
.rows:  cmp.w   fs_rows,d1                      ; (other rows than when the folder was read: the one chosen
        beq.s   .same                           ;   seen among them)
        move.w  d1,fs_rows
        bsr     fs_show_sel
.same:  movem.l (sp)+,d0-d1
        rts

; D0 = a place in the sheet (its y from the sheet's top) → D2 the window's
fs_y_of:
        moveq   #0,d2
        move.w  fs_y,d2
        add.w   d0,d2
        rts

; What the app drew beside the sheet and under it, faded: three pixels of four the window's colour
; (every other row all of it, the rows between every other pixel). It is not to be pressed while the
; sheet is open, and a strip of a toolbar beside it looked like part of it; half of them left a
; light scroll bar a bright chessboard in a dark look
fs_veil:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,a2                           ; the window's pixels …
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,d7                           ; … so many bytes a line
        move.b  TH_WINDOW(a5),d6
        moveq   #0,d1                           ; at its left …
        moveq   #0,d2
        moveq   #0,d3
        move.w  fs_x,d3
        subq.w  #1,d3
        moveq   #0,d4
        move.w  fs_h,d4
        addq.w  #3,d4
        bsr     .part
        move.w  fs_x,d1                         ; … at its right …
        add.w   fs_w,d1
        addq.w  #3,d1
        move.w  fs_ww,d3
        sub.w   d1,d3
        bsr     .part
        moveq   #0,d1                           ; … and under it
        move.w  d4,d2
        move.w  fs_ww,d3
        move.w  fs_wh,d4
        sub.w   d2,d4
        bsr     .part
        movem.l (sp)+,d0-d7/a0-a2
        rts
.part:  movem.l d1-d5,-(sp)                     ; D1, D2, D3 × D4 of it
        tst.w   d3
        ble.s   .none
        tst.w   d4
        ble.s   .none
        move.l  d2,d0
        mulu.w  d7,d0
        lea     (a2,d0.l),a0
        add.l   d1,a0
        subq.w  #1,d4
.row:   move.l  a0,a1
        btst    #0,d2                           ; an odd row: all of it
        beq.s   .even
        move.w  d3,d5
        subq.w  #1,d5
.all:   move.b  d6,(a1)+
        dbf     d5,.all
        bra.s   .next
.even:  move.w  d1,d0                           ; an even one: its odd pixels
        not.w   d0
        and.w   #1,d0
        add.w   d0,a1
        move.w  d3,d5
        sub.w   d0,d5
        addq.w  #1,d5
        lsr.w   #1,d5
        beq.s   .next
        subq.w  #1,d5
.dot:   move.b  d6,(a1)
        addq.l  #2,a1
        dbf     d5,.dot
.next:  add.l   d7,a0
        addq.w  #1,d2
        dbf     d4,.row
.none:  movem.l (sp)+,d1-d5
        rts

fs_draw:
        movem.l d0-d7/a0-a5,-(sp)
        sub.l   a0,a0
        rom     ROM_GUITHEME
        move.l  d0,a5
        moveq   #0,d1                           ; (all of the window)
        moveq   #0,d2
        moveq   #0,d3
        move.w  fs_ww,d3
        moveq   #0,d4
        move.w  fs_wh,d4
        rom     ROM_GFXCLIP
        bsr     fs_veil
        moveq   #0,d1                           ; its shadow, its edge, its inside
        move.w  fs_x,d1
        subq.w  #1,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  fs_w,d3
        addq.w  #4,d3
        moveq   #0,d4
        move.w  fs_h,d4
        addq.w  #3,d4
        moveq   #FS_C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d1
        move.w  fs_x,d1
        moveq   #-1,d2
        moveq   #0,d3
        move.w  fs_w,d3
        moveq   #0,d4
        move.w  fs_h,d4
        addq.w  #1,d4
        moveq   #FS_C_BORDERDARK,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        moveq   #0,d2
        subq.l  #2,d3
        subq.l  #1,d4
        moveq   #FS_C_GROUND,d5
        rom     ROM_GFXFILL
        move.l  fs_title,a0                     ; its title
        moveq   #12,d0
        bsr     fs_y_of
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD,d1
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        cmp.w   #FS_SAVE,fs_on                  ; the name, to save as
        bne.s   .nofield
        lea     fs_t_name,a0
        moveq   #36,d0
        bsr     fs_y_of
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD,d1
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     fs_field_place                  ; → D1 … D4
        lea     fs_name,a0
        bsr     fs_letters                      ; → D5: its end, or the cursor before it
        cmp.l   fs_cur,d5
        bls.s   .cursor
        move.l  fs_cur,d5
.cursor:
        rom     ROM_GUIFIELD
.nofield:
        bsr     fs_up_place                     ; Up, and where it is
        lea     fs_t_up,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     fs_where
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD+FS_UP_W+8,d1
        moveq   #0,d3
        move.w  fs_x,d3
        add.w   fs_w,d3
        sub.w   #FS_PAD,d3
        moveq   #0,d4
        move.w  fs_wh,d4
        moveq   #0,d2
        rom     ROM_GFXCLIP
        lea     fs_line,a0
        moveq   #0,d0
        move.w  fs_bary,d0
        addq.w  #5,d0
        bsr     fs_y_of
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1                           ; (the folder's name was cut to its place: no more)
        moveq   #0,d2
        moveq   #0,d3
        move.w  fs_ww,d3
        moveq   #0,d4
        move.w  fs_wh,d4
        rom     ROM_GFXCLIP
        bsr     fs_list_place                   ; the list: its edge
        subq.l  #1,d1
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        moveq   #FS_C_BORDER,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #FS_C_WHITE,d5
        rom     ROM_GFXFILL
        add.l   d1,d3                           ; (its rows cut to it)
        add.l   d2,d4
        rom     ROM_GFXCLIP
        moveq   #0,d6                           ; its rows
.row:   move.w  fs_top,d7
        add.w   d6,d7
        cmp.w   fs_n,d7
        bhs     .rowsdone
        bsr     fs_list_place
        moveq   #0,d0
        move.w  d6,d0
        mulu.w  #FS_ROW,d0
        add.l   d0,d2
        moveq   #FS_ROW,d4
        moveq   #0,d5
        btst    #0,d6
        beq.s   .plain
        moveq   #2,d5
.plain: cmp.w   fs_sel,d7
        bne.s   .ground
        moveq   #1,d5
.ground:
        lea     fs_t_blank,a0
        rom     ROM_GUILISTROW
        move.l  d5,-(sp)
        move.w  d7,d0                           ; its icon …
        mulu.w  #FS_ENT,d0
        lea     fs_ent,a4
        add.l   d0,a4
        lea     8(a4),a0
        bsr     fs_icon_of                      ; → A0
        movem.l d1-d2,-(sp)
        addq.l  #4,d1
        moveq   #16,d3
        moveq   #16,d4
        rom     ROM_GFXPICTURE
        movem.l (sp)+,d1-d2
        lea     8(a4),a0                        ; … and its name (a folder's without its /)
        lea     fs_line,a1
        moveq   #FS_NAME-2,d0
.cp:    move.b  (a0)+,d3
        beq.s   .named
        cmp.b   #'/',d3
        beq.s   .named
        move.b  d3,(a1)+
        dbf     d0,.cp
.named: clr.b   (a1)
        lea     fs_line,a0
        add.l   #24,d1
        addq.l  #3,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        move.l  (sp)+,d5
        cmp.w   #1,d5
        bne.s   .text
        move.b  TH_ONACCENT(a5),d3
.text:  moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d6
        cmp.w   fs_rows,d6
        blo     .row
.rowsdone:
        tst.w   fs_n                            ; an empty folder: said so
        bne.s   .some
        bsr     fs_list_place
        add.l   #24,d1
        addq.l  #4,d2
        lea     fs_t_empty,a0
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.some:  moveq   #0,d1                           ; (the whole window again)
        moveq   #0,d2
        moveq   #0,d3
        move.w  fs_ww,d3
        moveq   #0,d4
        move.w  fs_wh,d4
        rom     ROM_GFXCLIP
        bsr     fs_draw_place                   ; where it is in the folder: a thin bar
        moveq   #1,d7                           ; the buttons: Cancel, and Open or Save
.btn:   bsr     fs_button_place                 ; → D1 … D4, A0
        moveq   #0,d5
        move.w  d7,d5
        rom     ROM_GUIBUTTON
        dbf     d7,.btn
        move.l  fs_msg,d0                       ; a message, at the bottom left
        beq.s   .out
        move.l  d0,a0
        moveq   #0,d0
        move.w  fs_h,d0
        sub.w   #26,d0
        bsr     fs_y_of
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD,d1
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.out:   movem.l (sp)+,d0-d7/a0-a5
        rts

; The list's thin bar at its right, if it holds more than is seen
fs_draw_place:
        movem.l d0-d7,-(sp)
        moveq   #0,d6
        move.w  fs_n,d6
        moveq   #0,d7
        move.w  fs_rows,d7
        cmp.l   d7,d6
        ble.s   .done
        bsr     fs_list_place
        add.l   d3,d1
        addq.l  #2,d1
        moveq   #4,d3
        moveq   #FS_C_TRACK,d5
        rom     ROM_GFXFILL
        move.l  d4,d0                           ; its thumb: rows / n of it, at top / n
        mulu.l  d7,d0
        divu.l  d6,d0
        cmp.l   #8,d0
        bge.s   .big
        moveq   #8,d0
.big:   moveq   #0,d3
        move.w  fs_top,d3
        mulu.l  d4,d3
        divu.l  d6,d3
        add.l   d3,d2
        move.l  d0,d4
        moveq   #4,d3
        moveq   #FS_C_THUMB,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7
        rts

; → D1 … D4: the name's field
fs_field_place:
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD+48,d1
        moveq   #32,d0
        bsr     fs_y_of
        moveq   #0,d3
        move.w  fs_w,d3
        sub.w   #(FS_PAD*2)+48,d3
        moveq   #20,d4
        rts

; → D1 … D4: Up
fs_up_place:
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD,d1
        moveq   #0,d0
        move.w  fs_bary,d0
        bsr     fs_y_of
        moveq   #FS_UP_W,d3
        moveq   #20,d4
        rts

; → D1 … D4: the list's rows
fs_list_place:
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   #FS_PAD,d1
        moveq   #0,d0
        move.w  fs_ly,d0
        bsr     fs_y_of
        moveq   #0,d3
        move.w  fs_w,d3
        sub.w   #(FS_PAD*2)+8,d3
        moveq   #0,d4
        move.w  fs_rows,d4
        mulu.w  #FS_ROW,d4
        rts

; Button D7 (0 Cancel, 1 Open or Save, the default) → D1 … D4 its place, A0 its label
fs_button_place:
        moveq   #0,d1
        move.w  fs_x,d1
        add.w   fs_w,d1
        sub.w   #FS_PAD+FS_BTN_W,d1
        moveq   #0,d0
        move.w  fs_h,d0
        sub.w   #32,d0
        bsr     fs_y_of
        moveq   #FS_BTN_W,d3
        moveq   #22,d4
        lea     fs_t_open,a0
        cmp.w   #FS_SAVE,fs_on
        bne.s   .ok
        lea     fs_t_save,a0
.ok:    tst.w   d7
        bne.s   .done
        sub.l   #FS_BTN_W+8,d1
        lea     fs_t_cancel,a0
.done:  rts

; fs_line: where it is, "Nova HD / Music / Mods"
fs_where:
        movem.l d0/a0-a1,-(sp)
        lea     fs_line,a1
        lea     fs_t_drive,a0
.drive: move.b  (a0)+,(a1)+
        bne.s   .drive
        subq.l  #1,a1
        lea     fs_dir+1,a0
.part:  tst.b   (a0)
        beq.s   .done
        move.b  #' ',(a1)+
        move.b  #'/',(a1)+
        move.b  #' ',(a1)+
.name:  move.b  (a0)+,d0
        beq.s   .done
        cmp.b   #'/',d0
        beq.s   .part
        move.b  d0,(a1)+
        bra.s   .name
.done:  clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
        rts

; The name A0 → A0: its small icon (a folder's, or by its kind)
fs_icon_of:
        movem.l d0-d3/a1-a2,-(sp)
        move.l  a0,a1
        sub.l   a2,a2                           ; its last .
.end:   move.b  (a1)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a1,a2
        bra.s   .end
.ended: moveq   #FS_I_FOLDER,d3
        cmp.b   #'/',-2(a1)
        beq.s   .done
        moveq   #FS_I_FILE,d3
        cmp.l   #0,a2
        beq.s   .done
        lea     fs_kinds_icons,a1               ; "ext",0, its icon … 0
.kind:  tst.b   (a1)
        beq.s   .done
        move.l  a2,a0
.cmp:   move.b  (a0)+,d0
        bsr     fs_lower
        move.b  (a1)+,d2
        cmp.b   d0,d2
        bne.s   .skip
        tst.b   d2
        bne.s   .cmp
        move.b  (a1),d3                         ; the same: its icon
        bra.s   .done
.skip:  tst.b   d2
        beq.s   .next
.rest:  tst.b   (a1)+
        bne.s   .rest
.next:  addq.l  #1,a1
        bra.s   .kind
.done:  and.l   #$FF,d3
        lsl.l   #8,d3
        lea     fs_icons,a0
        add.l   d3,a0
        movem.l (sp)+,d0-d3/a1-a2
        rts

; ── Pressed, typed, scrolled ──────────────────────────────────────────────────

; Pressed at D1, D2 (D3 the keys held: MOD_DOUBLE a double-click's second)
fs_press:
        move.l  d1,d5
        move.l  d2,d6
        move.w  d3,fs_mods
        bsr     fs_up_place                     ; Up
        rom     ROM_GUIHIT
        tst.l   d0
        bne     fs_up
        moveq   #1,d7                           ; Cancel, Open or Save
.btn:   bsr     fs_button_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .button
        dbf     d7,.btn
        cmp.w   #FS_SAVE,fs_on                  ; to save, the name: its cursor where it is pressed
        bne.s   .notname
        bsr     fs_field_place
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notname
        lea     fs_name,a0
        move.l  d5,d2
        move.l  fs_cur,d5                       ; (as it is drawn: −1 at its end)
        bpl.s   .hit
        move.l  #$7FFF,d5
.hit:   rom     ROM_GUIFIELDHIT
        move.l  d0,fs_cur
        clr.w   fs_fresh                        ; (typed in now, not in place of it)
        bra     fs_redraw
.notname:
        bsr     fs_list_place                   ; a row
        rom     ROM_GUIHIT
        tst.l   d0
        beq     fs_none
        move.l  d6,d0
        sub.l   d2,d0
        divu.w  #FS_ROW,d0
        add.w   fs_top,d0
        cmp.w   fs_n,d0
        bhs     fs_none
        btst    #4,fs_mods+1                    ; (MOD_DOUBLE) the second click on it: opened
        beq.s   .choose
        cmp.w   fs_sel,d0
        beq     fs_enter
.choose:
        move.w  d0,fs_sel
        bsr     fs_chosen_name
        bra     fs_redraw
.button:
        tst.w   d7
        beq     fs_cancel
        bra     fs_ok

; Keys: D1 a character, or 0 and D2 a key; D3 those held
fs_key: tst.l   d1
        beq     .key
        btst    #3,d3                           ; (with Cmd: not typed; to save, the name's Cmd+C, X, V)
        beq.s   .letter
        cmp.w   #FS_SAVE,fs_on
        beq     .field
        bra     fs_none
.letter:
        cmp.l   #32,d1
        blo     fs_none
        cmp.w   #FS_SAVE,fs_on
        beq     .typed
        lea     fs_type,a0                      ; to open: the first name the letters typed start
        move.l  SYS+SYS_FRAME_COUNT,d0          ; (a second after the last: anew)
        sub.l   fs_typeat,d0
        cmp.l   #60,d0
        blo.s   .more
        clr.w   fs_typed
.more:  move.l  SYS+SYS_FRAME_COUNT,fs_typeat
        move.w  fs_typed,d2
        cmp.w   #15,d2
        bhs     fs_none
        move.l  d1,d0
        bsr     fs_lower
        move.b  d0,(a0,d2.w)
        addq.w  #1,d2
        move.w  d2,fs_typed
        clr.b   (a0,d2.w)
        moveq   #0,d0
        lea     fs_ent+8,a1
.find:  cmp.w   fs_n,d0
        bhs     fs_redraw
        move.l  a1,a2
        lea     fs_type,a0
.start: move.b  (a0)+,d1
        beq.s   .found
        move.b  (a2)+,d2
        exg     d0,d2
        bsr     fs_lower
        exg     d0,d2
        cmp.b   d1,d2
        beq.s   .start
        lea     FS_ENT(a1),a1
        addq.w  #1,d0
        bra.s   .find
.found: move.w  d0,fs_sel
        bsr     fs_show_sel
        bra     fs_redraw
.typed: cmp.l   #'/',d1                         ; to save: into the name (no / in it)
        beq     fs_none
        tst.w   fs_fresh                        ; (the name given: replaced)
        beq.s   .field
        clr.w   fs_fresh
        clr.b   fs_name
        clr.l   fs_cur
.field: lea     fs_name,a0                      ; the name's keys (the ROM's field): letters at its
        moveq   #FS_NAME-11,d4                  ; cursor, Left, Right, Backspace, Delete, Cmd+C, X, V
        move.l  fs_cur,d5                       ; (room for its kind too)
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     fs_none
        and.l   #$FFFF,d0
        move.l  d0,fs_cur
        clr.w   fs_fresh
        clr.w   fs_confirm
        clr.l   fs_msg
        bra     fs_redraw
.key:   cmp.w   #KEY_ESC,d2
        beq     fs_cancel
        cmp.w   #KEY_RETURN,d2
        beq     fs_ok
        cmp.w   #KEY_ENTER,d2
        beq     fs_ok
        cmp.w   #FS_SAVE,fs_on                  ; to save: the name's keys (the list's the rest)
        bne.s   .list
        cmp.w   #KEY_LEFT,d2
        beq.s   .field
        cmp.w   #KEY_RIGHT,d2
        beq.s   .field
        cmp.w   #KEY_DELETE,d2
        beq.s   .field
        cmp.w   #KEY_BACKSPACE,d2
        beq.s   .bsname
        btst    #3,d3
        beq.s   .list
        cmp.w   #KEY_C,d2
        beq     .field
        cmp.w   #KEY_X,d2
        beq     .field
        cmp.w   #KEY_V,d2
        beq     .field
        bra.s   .list
.bsname:
        tst.w   fs_fresh                        ; Backspace on the name given: all of it
        beq     .field
        clr.w   fs_fresh
        clr.b   fs_name
        clr.l   fs_cur
        bra     fs_redraw
.list:  moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq     .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        beq     .move
        moveq   #-1,d0
        swap    d0
        clr.w   d0                              ; (far: to the first)
        cmp.w   #FS_KEY_HOME,d2
        beq     .move
        move.l  #$7FFF,d0
        cmp.w   #FS_KEY_END,d2
        beq     .move
        moveq   #0,d0
        move.w  fs_rows,d0
        cmp.w   #FS_KEY_PGDN,d2
        beq     .move
        neg.l   d0
        cmp.w   #FS_KEY_PGUP,d2
        beq     .move
        cmp.w   #KEY_BACKSPACE,d2
        bne     fs_none
        bra     fs_up                           ; to open: up a folder
.move:  btst    #3,d3                           ; Cmd+Up: up a folder, Cmd+Down: into it
        beq.s   .step
        cmp.w   #KEY_UP,d2
        beq     fs_up
        cmp.w   #KEY_DOWN,d2
        bne.s   .step
        move.w  fs_sel,d0
        bpl     fs_enter
        bra     fs_none
.step:  tst.w   fs_n
        beq     fs_none
        move.w  fs_sel,d1
        bpl.s   .from
        moveq   #-1,d1
        tst.l   d0
        bpl.s   .from
        move.w  fs_n,d1
.from:  ext.l   d1
        add.l   d0,d1
        bpl.s   .low
        moveq   #0,d1
.low:   moveq   #0,d2
        move.w  fs_n,d2
        subq.l  #1,d2
        cmp.l   d2,d1
        ble.s   .high
        move.l  d2,d1
.high:  move.w  d1,fs_sel
        bsr     fs_show_sel
        bsr     fs_chosen_name
        bra     fs_redraw

; The wheel: three rows a step
fs_wheel:
        muls.w  #3,d1
        add.w   fs_top,d1
        bsr     fs_set_top
        bra     fs_redraw

; Up a folder (at the drive's top: nothing)
fs_up:  lea     fs_dir,a0
        tst.b   1(a0)
        beq     fs_none
        bsr     fs_length
        lea     -1(a0,d0.l),a1                  ; (its last /)
.back:  cmp.b   #'/',-1(a1)
        beq.s   .cut
        subq.l  #1,a1
        bra.s   .back
.cut:   lea     fs_want,a2                      ; the folder it was in: chosen there
.cp:    move.b  (a1)+,(a2)+
        bne.s   .cp
        lea     fs_dir,a0
        bsr     fs_length
        lea     -1(a0,d0.l),a1
.cut2:  cmp.b   #'/',-1(a1)
        beq.s   .there
        subq.l  #1,a1
        bra.s   .cut2
.there: clr.b   (a1)
        clr.l   fs_msg
        clr.w   fs_confirm
        bsr     fs_read
        clr.b   fs_want
        bra     fs_redraw

; Entry D0 opened: a folder: into it; a file: chosen (to save: its name, and saved)
fs_enter:
        move.w  d0,fs_sel
        mulu.w  #FS_ENT,d0
        lea     fs_ent,a2
        add.l   d0,a2
        tst.l   (a2)
        bpl.s   .file
        lea     8(a2),a0                        ; a folder: its name (and its /) after the path,
        bsr     fs_length                       ; if it has room
        move.l  d0,d1
        lea     fs_dir,a0
        bsr     fs_length
        add.l   d0,d1
        cmp.l   #FS_PATH-2,d1
        bhs     fs_none
        add.l   d0,a0
        lea     8(a2),a1
.cp:    move.b  (a1)+,(a0)+
        bne.s   .cp
        clr.l   fs_msg
        clr.w   fs_confirm
        bsr     fs_read
        bra     fs_redraw
.file:  bsr     fs_chosen_name
        cmp.w   #FS_SAVE,fs_on
        beq     fs_ok
        lea     8(a2),a0
        bra     fs_path_done

; Open or Save pressed (or Return): a folder chosen is opened; to open, the file chosen; to save,
; the name typed (its kind added if it has none, asked first if there is such a file)
fs_ok:  move.w  fs_sel,d0
        bmi.s   .nosel
        move.w  d0,d1
        mulu.w  #FS_ENT,d1
        lea     fs_ent,a2
        add.l   d1,a2
        tst.l   (a2)                            ; a folder: into it (to save: if no name is typed)
        bpl.s   .nosel
        cmp.w   #FS_SAVE,fs_on
        bne     fs_enter
        tst.b   fs_name
        beq     fs_enter
.nosel: cmp.w   #FS_SAVE,fs_on
        beq.s   .save
        move.w  fs_sel,d0
        bpl     fs_enter
        bsr     fs_beep
        bra     fs_none
.save:  tst.b   fs_name
        bne.s   .named
        bsr     fs_beep
        bra     fs_none
.named: lea     fs_name,a0                      ; its kind: the first shown, if it has none
        move.l  a0,a1
.dot:   move.b  (a1)+,d0
        beq.s   .nodot
        cmp.b   #'.',d0
        bne.s   .dot
        bra.s   .kinded
.nodot: move.l  fs_kinds,d0
        beq.s   .kinded
        move.l  d0,a0
        subq.l  #1,a1
.add:   move.b  (a0)+,(a1)+
        bne.s   .add
.kinded:
        tst.w   fs_confirm                      ; there already: asked first
        bne.s   .write
        lea     fs_ent+8,a1
        moveq   #0,d0
.each:  cmp.w   fs_n,d0
        bhs.s   .write
        tst.l   -8(a1)
        bmi.s   .next
        lea     fs_name,a0
        bsr     fs_same
        beq.s   .there
.next:  lea     FS_ENT(a1),a1
        addq.w  #1,d0
        bra.s   .each
.there: move.w  #1,fs_confirm
        move.w  d0,fs_sel
        move.l  #fs_t_exists,fs_msg
        bsr     fs_beep
        bra     fs_redraw
.write: lea     fs_name,a0
; the folder's path and the name A0: the path chosen
fs_path_done:
        lea     fs_path,a1
        lea     fs_dir,a2
.dir:   move.b  (a2)+,(a1)+
        bne.s   .dir
        subq.l  #1,a1
.name:  move.b  (a0)+,(a1)+
        bne.s   .name
        bra     fs_done

; The entry chosen, to save: a file's name into the field
fs_chosen_name:
        movem.l d0/a0-a1,-(sp)
        cmp.w   #FS_SAVE,fs_on
        bne.s   .done
        move.w  fs_sel,d0
        bmi.s   .done
        mulu.w  #FS_ENT,d0
        lea     fs_ent,a0
        add.l   d0,a0
        tst.l   (a0)
        bmi.s   .done
        addq.l  #8,a0
        lea     fs_name,a1
        moveq   #FS_NAME-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
        move.w  #1,fs_fresh
        clr.w   fs_confirm
        clr.l   fs_msg
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The row chosen seen: the list scrolled to it
fs_show_sel:
        move.l  d1,-(sp)
        tst.w   fs_rows                         ; (not laid out yet: then)
        beq.s   .done
        move.w  fs_sel,d1
        bmi.s   .done
        cmp.w   fs_top,d1
        blt.s   .set
        sub.w   fs_rows,d1
        addq.w  #1,d1
        cmp.w   fs_top,d1
        ble.s   .done
.set:   bsr     fs_set_top
.done:  move.l  (sp)+,d1
        rts

; The list's first row seen: D1, within what there is
fs_set_top:
        movem.l d0-d1,-(sp)
        move.w  fs_n,d0
        sub.w   fs_rows,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.w   d0,d1
        ble.s   .least
        move.w  d0,d1
.least: tst.w   d1
        bpl.s   .set
        moveq   #0,d1
.set:   move.w  d1,fs_top
        movem.l (sp)+,d0-d1
        rts

; ── Small things ───────────────────────────────────────────────────────────────

; Z set if the names A0 and A1 are the same, small and capital letters alike
fs_same:
        movem.l d0-d1/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d0
        bsr     fs_lower
        move.b  d0,d1
        move.b  (a1)+,d0
        bsr     fs_lower
        cmp.b   d0,d1
        bne.s   .done
        tst.b   d0
        bne.s   .cmp
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

fs_lower:
        cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #32,d0
.done:  rts

; → D0: the bytes of the text A0
fs_length:
        move.l  a0,-(sp)
        moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .byte
        move.l  (sp)+,a0
        rts

; → D5: the letters (not bytes) of the text A0
fs_letters:
        movem.l d0/a0,-(sp)
        moveq   #0,d5
.byte:  move.b  (a0)+,d0
        beq.s   .done
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .byte
        addq.l  #1,d5
        bra.s   .byte
.done:  movem.l (sp)+,d0/a0
        rts

; The character D0 (Unicode) as UTF-8 at A1, A1 after it
fs_utf8:
        cmp.l   #$80,d0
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

; A short sound: something cannot be done
fs_beep:
        movem.l d0/a0,-(sp)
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

fs_kinds_icons:                                 ; the kinds' icons, as NovaOS's
        dc.b    "n68",0,2,"app",0,2,"bas",0,3,"s",0,4,"i",0,4,"asm",0,4,"inc",0,4,"py",0,4
        dc.b    "txt",0,5,"md",0,5,"cfg",0,5,"form",0,5,"png",0,6,"jpg",0,6,"n68i",0,6
        dc.b    "gif",0,6,"n68s",0,7,"mod",0,7,"xm",0,7,"amostrk",0,7,"ym",0,7,"sid",0,7
        dc.b    "wav",0,7,"mp3",0,7,0
fs_iconsfile:   dc.b    "/system/icons.bin",0
fs_t_drive:     dc.b    "Nova HD",0
fs_t_name:      dc.b    "Name:",0
fs_t_up:        dc.b    "Up",0
fs_t_open:      dc.b    "Open",0
fs_t_save:      dc.b    "Save",0
fs_t_cancel:    dc.b    "Cancel",0
fs_t_blank:     dc.b    0
fs_t_empty:     dc.b    "Nothing here",0
fs_t_exists:    dc.b    "There is one of that name: Save again replaces it",0
        even

        bss

fs_on:          ds.w    1
fs_for:         ds.w    1
fs_kinds:       ds.l    1
fs_title:       ds.l    1
fs_msg:         ds.l    1
fs_typeat:      ds.l    1
fs_confirm:     ds.w    1
fs_mods:        ds.w    1
fs_fresh:       ds.w    1
fs_typed:       ds.w    1
fs_n:           ds.w    1
fs_sel:         ds.w    1
fs_top:         ds.w    1
fs_rows:        ds.w    1
fs_ww:          ds.w    1
fs_wh:          ds.w    1
fs_x:           ds.w    1
fs_y:           ds.w    1
fs_w:           ds.w    1
fs_h:           ds.w    1
fs_bary:        ds.w    1
fs_ly:          ds.w    1
fs_iconsread:   ds.w    1
fs_dir:         ds.b    FS_PATH
fs_name:        ds.b    FS_NAME
        even
fs_cur:         ds.l    1                       ; the name's cursor: before its letter fs_cur (−1 its end)
fs_want:        ds.b    FS_NAME
fs_type:        ds.b    16
fs_line:        ds.b    FS_PATH+64
fs_path:        ds.b    FS_PATH+FS_NAME
        even
fs_icons:       ds.b    FS_NICONS*256
fs_ent:         ds.b    FS_MAX*FS_ENT

        text
