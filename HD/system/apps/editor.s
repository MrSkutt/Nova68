; Editor: NovaOS's text editor, an app (see the manual's Apps).
;
; NovaOS opens it for texts (the kinds its header's APP_TYPES lists, and any file opened as text:
; File's Open as Text, or a source double-clicked with Cmd, Ctrl or Alt), a window for each file.
; The lines are numbered; text is typed in, chosen by dragging, a double-click (a word), Shift with
; a click or the moving keys, and saved, built and run with Devpac's keys:
;
;   Alt+S saves (a text without a file, or Shift+Alt+S: a sheet comes down to name it and choose
;   its folder, files.s), Cmd+O opens another in a sheet, Alt+A assembles (saved first, its first
;   error shown at its line), Alt+X runs,
;   Alt+F finds (a field in the status line: the text is found as it is typed, Return finds the
;   next, Shift+Return the one before, Esc is done, every place it is lit), Alt+N finds the next
;   again (Shift+Alt+N the one before), Alt+G goes to a line, Alt+T and Alt+B to the top and the
;   end, Alt+L aligns the columns (the lines chosen, or all: as the Mac editor's Align Columns),
;   Ctrl+Y takes a line out. Cmd+X, C and V cut, copy and paste (the clipboard is the host's,
;   shared by every window), Cmd+A chooses all, Cmd+Z undoes and Shift+Cmd+Z does again; NovaOS's
;   Edit menu does the same, and so does the right button (or Ctrl+click) on the text: its menu
;   has Undo, Redo, Cut, Copy, Paste, Select All and Find. The Text menu in the menu bar has the rest.
;
; Unsaved changes are asked about when the window closes, and saved when NovaOS makes way for a
; program (a text without a file in a new one at the drive's top, untitled.txt, untitled 2.txt …,
; which the window has when it comes back). NovaOS keeps the file, the cursor and the scroll (APP_KEEP) with the window.
;
; Build:  rmac -p -m68040 -i../../../sdk -o editor.app editor.s

        include "nova68.i"

W               equ     500                     ; its contents' size, at first
H               equ     268
PATH            equ     192                     ; a path, at most
TEXT_MAX        equ     $100000                 ; a text: up to 1 MB …
LINES_MAX       equ     32768                   ; … and so many lines
UNDO_MAX        equ     $20000                  ; its edits kept, to be undone
CLIP_MAX        equ     $40000                  ; the clipboard, as much as is pasted
TEXT_COLS       equ     200                     ; a line's columns shown
TEXT_BUF        equ     (TEXT_COLS*4)+16        ; … as bytes: four a column at most, a tab's spaces, the 0
LINE_H          equ     11
MONO_W          equ     6                       ; a letter (STYLE_FIXED)
FONT_H          equ     10
NUM_W           equ     (5*MONO_W)              ; the numbers' column
TEXT_X          equ     (NUM_W+14)              ; the letters' left
SB_W            equ     10                      ; the scroll bar
STATUS_H        equ     16                      ; the status line
FIELD_W         equ     200                     ; its field, to find or go to a line
FIND_MAX        equ     60
ASK_W           equ     300                     ; the question when it closes with changes
ASK_H           equ     92
BTN_W           equ     82
BTN_H           equ     22
REPEAT_FIRST    equ     20                      ; frames before a held scroll bar repeats
REPEAT_NEXT     equ     4

; the place in the keep block (APP_KEEP) of what NovaOS keeps: the file's path first, then
K_LINE          equ     PATH                    ; L  the cursor's line
K_COL           equ     (PATH+4)                ; L  its byte in it
K_SCROLL        equ     (PATH+8)                ; L  the scroll

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TITLEOFF      equ     4
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_ACCENTLIGHT   equ     10
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16
C_STRIPE        equ     26
C_BORDER        equ     5
C_YELLOW        equ     36

; the keys it uses beyond nova68.i's
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E

; its menu's items
M_SAVE          equ     1
M_ASSEMBLE      equ     2
M_RUN           equ     3
M_FIND          equ     4
M_NEXT          equ     5
M_PREV          equ     6
M_GOTO          equ     7
M_SAVEAS        equ     8
M_OPEN          equ     9
M_PRINT         equ     10
M_UNDO          equ     11                      ; (its menu at the pointer)
M_REDO          equ     12
M_CUT           equ     13
M_COPY          equ     14
M_PASTE         equ     15
M_ALL           equ     16
M_ALIGN         equ     32                      ; Align Columns (not the pointer's menu's)
KEY_L           equ     $0F
KEY_P           equ     $13
NAME_MAX        equ     (PATH-2)                ; a name to save as, its bytes at most (/ before it)
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    TEXT_MAX+(LINES_MAX*4)+UNDO_MAX+CLIP_MAX    ; memory after its BSS
        dc.l    text_exts                       ; the files it opens
        dc.l    icon_pic                        ; its icon
        dc.l    menu                            ; its menu
        dc.l    keep                            ; what NovaOS keeps for it
        dc.l    APPF_SIZE|APPF_DOCS|APPF_RIGHT|APPK_DEVELOP  ; sized; a window for each file; the right button

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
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
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ───────────────────────────────────────────

; Opened: its memory shared out; with what NovaOS kept (D1 = 1), its file read again
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,text
        add.l   #TEXT_MAX,a0
        move.l  a0,lines
        add.l   #LINES_MAX*4,a0
        move.l  a0,undo
        add.l   #UNDO_MAX,a0
        move.l  a0,clip
        move.w  #W,win_w
        move.w  #H,win_h
        move.w  #-1,lit
        bsr     empty
        tst.l   d7
        beq.s   .new
        tst.b   keep
        beq.s   .new
        bsr     load_text
        bne.s   .gone
        move.l  keep+K_LINE,d0                  ; where it was
        moveq   #0,d1
        move.w  count,d1
        subq.l  #1,d1
        cmp.l   d1,d0
        bls.s   .line
        move.l  d1,d0
.line:  move.l  d0,cline
        bsr     line_bounds
        sub.l   d0,d1
        move.l  keep+K_COL,d0
        cmp.l   d1,d0
        bls.s   .col
        move.l  d1,d0
.col:   move.l  d0,ccol
        move.l  keep+K_SCROLL,scroll
        bra.s   .new
.gone:  clr.b   keep                            ; (no longer there)
        bsr     empty
.new:   bsr     make_title
        bra     none

; No text: an empty one, no file
empty:  clr.l   textlen
        move.l  lines,a0
        clr.l   (a0)
        move.w  #1,count
        clr.l   cline
        clr.l   ccol
        clr.w   goal
        clr.l   scroll
        clr.w   modified
        clr.w   hassel
        clr.l   ucur
        clr.l   utop
        clr.w   utype
        clr.w   ro
        clr.w   cut
        clr.w   crlf
        rts

; A file given (D1 its path, D2 = 1 dropped, D3 a line to show or 0)
file:   move.l  d1,a2
        move.l  d3,d7
        lea     keep,a0                         ; the one it has: only the line
        move.l  a2,a1
        bsr     same_text
        beq.s   .line
        tst.l   d2                              ; dropped: only on a window without a file
        beq.s   .take
        tst.b   keep
        bne     beep_none
.take:  tst.w   modified
        bne     beep_none
        move.l  a2,a0
        lea     keep,a1
        bsr     copy
        bsr     load_text
        beq.s   .read
        clr.b   keep
        bsr     empty
        bsr     make_title
        bsr     beep
        bra     redraw
.read:  clr.l   msg
.line:  tst.l   d7
        beq.s   .shown
        move.l  d7,d0
        subq.l  #1,d0
        bsr     go_line
.shown: bsr     make_title
        bra     redraw

; Its window closes: with changes, asked first (and kept open)
close:  tst.w   modified
        beq     none
        move.w  #1,asking
        clr.w   bar
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved
leave:  tst.w   modified
        beq     none
        tst.b   keep
        bne.s   .save
        tst.l   textlen                         ; no file: a new one, if there is text
        beq     none
        bsr     free_name                       ; → keep
        tst.b   keep
        beq     none
        bsr     save_text
        beq     none
        clr.b   keep                            ; (not saved: no file after all)
        bra     none
.save:  bsr     save_text
        bra     none

; keep: a name at the drive's top that no file has, /untitled.txt, /untitled 2.txt … (none, keep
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
.ext:   lea     txt_dottxt,a0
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

; Each frame: the cursor blinks in the window in front (D1 = 1)
tick:   addq.l  #1,frames
        move.w  d1,d2
        cmp.w   infront,d2
        beq.s   .same
        move.w  d2,infront
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only
.same:  tst.w   d2
        beq     none
        move.l  frames,d0
        sub.l   t0,d0
        divu.l  #30,d0                          ; (.l: a word is full after nine hours)
        and.w   #1,d0
        cmp.w   blink,d0
        beq     none
        move.w  d0,blink
        moveq   #APP_REDRAW,d0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     clamp_scroll
        bsr     text_box                        ; → D3, D4 its size
        moveq   #0,d1
        moveq   #0,d2
        rom     ROM_GFXCLIP
        moveq   #0,d1                           ; the numbers' column
        moveq   #0,d2
        move.l  d4,d6
        move.l  #NUM_W+8,d3
        move.l  d6,d4
        moveq   #C_STRIPE,d5
        rom     ROM_GFXFILL
        move.l  scroll,d7                       ; the first line seen, and how much of it is above
        divul.l #LINE_H,d5:d7
        moveq   #4,d6
        sub.w   d5,d6                           ; its top
.line:  cmp.w   count,d7
        bhs     .lines
        bsr     text_box
        cmp.w   d4,d6
        bge     .lines
        cmp.w   lit,d7                          ; the line an error is on, or gone to: lit
        bne.s   .unlit
        moveq   #0,d1
        move.w  d6,d2
        subq.w  #1,d2
        moveq   #LINE_H,d4
        moveq   #C_ACCENTLIGHT,d5
        rom     ROM_GFXFILL
.unlit: lea     line_buf,a1                     ; its number, right-aligned
        move.l  d7,d0
        addq.l  #1,d0
        moveq   #5,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
.space: cmp.b   #'0',(a0)
        bne.s   .num
        tst.b   1(a0)
        beq.s   .num
        move.b  #' ',(a0)+
        bra.s   .space
.num:   lea     line_buf,a0
        moveq   #3,d1
        move.w  d6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        bsr     found_line                      ; (what is found lit)
        bsr     sel_line                        ; (its chosen part lit)
        bsr     text_line
        lea     text_buf,a0
        move.l  #TEXT_X,d1
        move.w  d6,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        cmp.l   cline,d7                        ; the cursor's line: the cursor
        bne.s   .nocursor
        bsr     text_cursor
.nocursor:
        add.w   #LINE_H,d6
        addq.w  #1,d7
        bra     .line
.lines: bsr     scroll_bar
        bsr     status
        tst.w   asking
        beq.s   .kept
        bsr     draw_ask
.kept:  move.l  cline,keep+K_LINE               ; kept, as NovaOS keeps it
        move.l  ccol,keep+K_COL
        move.l  scroll,keep+K_SCROLL
        bra     none

; → D3, D4: the text's size (without the scroll bar and the status line)
text_box:
        moveq   #0,d3
        move.w  win_w,d3
        sub.w   #SB_W,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #STATUS_H,d4
        rts

; The cursor, on the line at D6, in the window in front
text_cursor:
        movem.l d0-d5,-(sp)
        tst.w   infront
        beq.s   .done
        tst.w   blink
        bne.s   .done
        tst.w   bar
        bne.s   .done
        tst.w   asking
        bne.s   .done
        bsr     cursor_col
        cmp.w   #TEXT_COLS,d0
        bhs.s   .done
        mulu.w  #MONO_W,d0
        add.w   #TEXT_X,d0
        move.l  d0,d1
        move.w  d6,d2
        subq.w  #1,d2
        moveq   #2,d3
        moveq   #LINE_H,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d5
        rts

; The status line: where the cursor is and a message, or the field that is typed in
status: bsr     text_box
        move.l  d4,d7                           ; its top: a line, its grey below
        moveq   #0,d1
        moveq   #0,d2
        move.w  win_w,d3
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        moveq   #0,d1
        move.l  d7,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        addq.w  #1,d2
        moveq   #STATUS_H-1,d4
        moveq   #C_TITLEOFF,d5
        rom     ROM_GFXFILL
        tst.w   bar
        bne     .bar
        add.w   #(STATUS_H-FONT_H)/2,d7         ; the letters' top
        lea     line_buf,a1                     ; "Line 12, column 5"
        lea     txt_line,a0
        bsr     append
        move.l  cline,d0
        addq.l  #1,d0
        bsr     number
        lea     txt_col,a0
        bsr     append
        bsr     cursor_col
        and.l   #$FFFF,d0
        addq.l  #1,d0
        bsr     number
        lea     line_buf,a0
        moveq   #8,d1
        move.l  d7,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  msg,d0                          ; a message after it
        beq.s   .done
        move.l  d0,a0
        move.l  #140,d1
        moveq   #C_TEXT,d3
        rom     ROM_GFXTEXT
.done:  rts
.bar:   move.l  d7,d6                           ; "Find:", "Line:" or "Save as:", the field after it
        add.w   #(STATUS_H-FONT_H)/2,d7
        lea     txt_find,a0
        cmp.w   #1,bar
        beq.s   .label
        lea     txt_saveas,a0
        cmp.w   #3,bar
        beq.s   .label
        lea     txt_goto,a0
.label: moveq   #8,d1
        move.l  d7,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  d0,d1
        addq.l  #8,d1
        move.l  d1,d5
        lea     field,a0
        move.l  d6,d2
        addq.l  #1,d2
        move.l  #FIELD_W,d3
        moveq   #STATUS_H-1,d4
        bsr     field_letters                   ; → D0, its letters: the cursor no further on
        move.l  d5,d1
        move.l  fcur,d5
        cmp.l   d0,d5
        bls.s   .incur
        move.l  d0,d5
.incur:
        tst.w   infront
        bne.s   .cursor
        moveq   #-1,d5
.cursor:
        rom     ROM_GUIFIELD
        add.l   #FIELD_W+10,d1                  ; what it does, or a message
        move.l  d7,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        lea     txt_findhelp,a0
        cmp.w   #1,bar
        beq.s   .help
        lea     txt_savehelp,a0
        cmp.w   #3,bar
        beq.s   .help
        lea     txt_gotohelp,a0
.help:  move.l  msg,d0
        beq.s   .say
        move.l  d0,a0
        moveq   #C_TEXT,d3
.say:   rom     ROM_GFXTEXT
        rts

; → D0, the letters in the field (not its bytes)
field_letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        lea     field,a0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; The scroll bar, at the text's right (outside the text's clip: the whole window's)
scroll_bar:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        bsr     text_box
        move.l  d3,d1
        moveq   #0,d2
        moveq   #SB_W,d3
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        bsr     thumb_place                     ; → D2 its top, D4 its height
        beq.s   .done
        movem.l d2/d4,-(sp)
        bsr     text_box
        move.l  d3,d1
        movem.l (sp)+,d2/d4
        addq.l  #2,d1
        addq.l  #2,d2
        moveq   #SB_W-4,d3
        subq.l  #4,d4
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
.done:  rts

; → D2 = the thumb's top, D4 = its height, D6 = the height shown, D7 = all of it (pixels); Z set
; if it all shows, and there is no thumb
thumb_place:
        movem.l d0-d1/d3,-(sp)
        bsr     text_box
        move.l  d4,d6
        bsr     content_h
        move.l  d0,d7
        moveq   #0,d2
        moveq   #0,d4
        cmp.l   d6,d7
        ble.s   .none
        move.l  d6,d4                           ; its height: shown² / all
        mulu.l  d6,d4
        divul.l d7,d4
        cmp.l   #16,d4
        bge.s   .th
        moveq   #16,d4
.th:    move.l  d6,d2                           ; its top: scroll · (shown − thumb) / (all − shown)
        sub.l   d4,d2
        ble.s   .none
        mulu.l  scroll,d2
        move.l  d7,d0
        sub.l   d6,d0
        divul.l d0,d2
        moveq   #1,d0                           ; Z clear
        bra.s   .done
.none:  moveq   #0,d2
        moveq   #0,d0                           ; Z set
.done:  movem.l (sp)+,d0-d1/d3
        rts

; → D0, the height of all its lines
content_h:
        moveq   #0,d0
        move.w  count,d0
        mulu.w  #LINE_H,d0
        addq.l  #8,d0
        rts

; The scroll kept within the text
clamp_scroll:
        movem.l d0/d3-d4,-(sp)
        bsr     text_box
        bsr     content_h
        sub.l   d4,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.l   scroll,d0
        bge.s   .least
        move.l  d0,scroll
.least: tst.l   scroll
        bpl.s   .done
        clr.l   scroll
.done:  movem.l (sp)+,d0/d3-d4
        rts

; Line D7 into text_buf: tabs out to every eighth column, at most TEXT_COLS
text_line:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  lines,a0
        move.l  d7,d0
        and.l   #$FFFF,d0
        lsl.l   #2,d0
        move.l  text,a1
        add.l   (a0,d0.l),a1
        move.l  text,a2
        add.l   textlen,a2
        lea     text_buf,a0
        moveq   #0,d2                           ; the column
.char:  cmp.l   a2,a1
        bhs.s   .end
        cmp.w   #TEXT_COLS,d2
        bhs.s   .end
        cmp.l   #text_buf+(TEXT_COLS*4)+4,a0    ; (bytes that take no column, as a binary file's, never
        bhs.s   .end                            ; past its end)
        move.b  (a1)+,d0
        cmp.b   #10,d0
        beq.s   .end
        cmp.b   #13,d0
        beq.s   .char
        cmp.b   #9,d0
        bne.s   .notab
.tab:   move.b  #' ',(a0)+
        addq.w  #1,d2
        move.w  d2,d1
        and.w   #7,d1
        bne.s   .tab
        bra.s   .char
.notab: move.b  d0,(a0)+
        and.b   #$C0,d0                         ; a later byte of a UTF-8 letter takes no column
        cmp.b   #$80,d0
        beq.s   .char
        addq.w  #1,d2
        bra.s   .char
.end:   clr.b   (a0)
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Columns D4 (from) to D5 (to, not included) of the line at D6 lit in colour D3
lit_cols:
        movem.l d0-d5,-(sp)
        sub.w   d4,d5
        ble.s   .done
        move.w  d3,d0
        moveq   #0,d1
        move.w  d4,d1
        mulu.w  #MONO_W,d1
        add.w   #TEXT_X,d1
        move.w  d6,d2
        subq.w  #1,d2
        moveq   #0,d3
        move.w  d5,d3
        mulu.w  #MONO_W,d3
        moveq   #LINE_H,d4
        move.w  d0,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d5
        rts

; The chosen part of line D7 (its top at D6) lit behind its letters
sel_line:
        movem.l d0-d6,-(sp)
        bsr     sel_range
        beq.s   .done
        move.l  d0,d4                           ; the choice: from …
        move.l  d1,d5                           ; … to
        move.l  d7,d0
        bsr     line_bounds                     ; this line: its start, its end
        cmp.l   d0,d5
        bls.s   .done
        cmp.l   d1,d4
        bhi.s   .done
        move.l  d0,d6
        moveq   #0,d3                           ; on past its end: its line break lit too
        cmp.l   d1,d5
        bls.s   .inside
        move.l  d1,d5
        moveq   #1,d3
.inside:
        sub.l   d6,d4
        bpl.s   .from
        moveq   #0,d4
.from:  sub.l   d6,d5
        move.l  d7,d0                           ; the columns: from …
        move.l  d4,d1
        bsr     col_at
        move.w  d0,d4
        move.l  d7,d0                           ; … to
        move.l  d5,d1
        bsr     col_at
        add.w   d3,d0
        move.w  d0,d5
        moveq   #C_SEPARATOR,d3                 ; grey behind, the light accent in front
        tst.w   infront
        beq.s   .back
        moveq   #C_ACCENTLIGHT,d3
.back:  move.l  24(sp),d6                       ; (the line's top)
        bsr     lit_cols
.done:  movem.l (sp)+,d0-d6
        rts

; While the field finds: each place on line D7 (its top at D6) where its text is, lit
found_line:
        movem.l d0-d7/a0/a2-a4,-(sp)
        cmp.w   #1,bar
        bne.s   .done
        moveq   #0,d2
        move.w  find_len,d2
        beq.s   .done
        move.l  d7,d0
        bsr     line_bounds
        move.l  d0,a2                           ; the line's start …
        move.l  d1,a3                           ; … and end
        move.l  d0,a4                           ; the place tried
        move.l  text,a0
.at:    move.l  a4,d0
        add.l   d2,d0
        cmp.l   a3,d0
        bhi.s   .done
        move.l  a4,d0
        bsr     matches
        bne.s   .next
        move.l  a4,d1                           ; its columns: from …
        sub.l   a2,d1
        move.l  d7,d0
        bsr     col_at
        move.l  d0,d4
        move.l  a4,d1                           ; … to
        add.l   d2,d1
        sub.l   a2,d1
        move.l  d7,d0
        bsr     col_at
        move.l  d0,d5
        moveq   #C_YELLOW,d3
        bsr     lit_cols
        add.l   d2,a4
        bra.s   .at
.next:  addq.l  #1,a4
        bra.s   .at
.done:  movem.l (sp)+,d0-d7/a0/a2-a4
        rts

; The question when the window closes with changes: Don't Save, Cancel, Save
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
        moveq   #2,d7                           ; the buttons
.btn:   movem.l (sp),d1-d2
        bsr     ask_button                      ; → D1 … D4, A0
        moveq   #0,d5
        cmp.w   #2,d7
        bne.s   .plain
        moveq   #1,d5
.plain: rom     ROM_GUIBUTTON
        dbf     d7,.btn
        addq.l  #8,sp
        rts

; → D1, D2: the question's top left, in the middle of the window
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

; Button D7 (0 Don't Save, 1 Cancel, 2 Save) of the question at D1, D2 → D1 … D4 its place, A0
; its label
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

; ── Pressed, dragged, scrolled ─────────────────────────────────────────────

; Pressed on the status line at D5: in its field (after "Find:", "Line:" or "Save as:", as it is
; drawn) the cursor there
status_press:
        tst.w   bar
        beq     none
        lea     txt_find,a0
        cmp.w   #1,bar
        beq.s   .label
        lea     txt_saveas,a0
        cmp.w   #3,bar
        beq.s   .label
        lea     txt_goto,a0
.label: moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d1
        add.l   #16,d1                          ; (8 before it, 8 after)
        lea     field,a0
        move.l  d5,d2
        move.l  #FIELD_W,d3
        move.l  fcur,d5                         ; (as it is drawn: −1 at its end)
        bpl.s   .hit
        move.l  #$7FFF,d5
.hit:   rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        clr.w   fresh                           ; (typed in now, not in place of it)
        bra     redraw_only

; Pressed at D1, D2 (D3: Shift, a double-click …)
press:  move.l  d1,d5
        move.l  d2,d6
        move.l  d3,d7
        clr.w   dragging
        tst.w   asking
        bne     ask_press
        bsr     text_box
        cmp.l   d4,d6                           ; the status line: its field's cursor where it is
        bge     status_press                    ; pressed (the field stays as it is)
        btst    #5,d7                           ; the right button (MOD_RIGHT): its menu
        bne     right_press
        clr.w   bar
        cmp.l   d3,d5                           ; the scroll bar
        bge     bar_press
        clr.w   utype
        move.w  #-1,lit
        clr.l   msg
        btst    #0,d7                           ; Shift: chosen from where the cursor was
        beq.s   .plain
        bsr     sel_start
        move.l  d5,d0
        move.l  d6,d1
        bsr     text_pos
        bra.s   .drag
.plain: move.l  d5,d0
        move.l  d6,d1
        bsr     text_pos
        bsr     cur_offset
        move.l  d0,anchor
        move.w  #1,hassel
        btst    #4,d7                           ; a double-click: the word
        beq.s   .drag
        bsr     select_word
.drag:  move.w  #1,dragging
        bsr     sel_tidy
        bra     redraw

; The right button (or Ctrl+click) on the text: the cursor there unless on what is chosen, then
; the menu: Undo, Redo, Cut, Copy, Paste, Select All, Find
right_press:
        cmp.l   d3,d5                           ; (not on the scroll bar)
        bge     none
        clr.w   dragging
        bsr     cur_offset
        move.l  d0,d4                           ; where the cursor was
        move.l  d5,d0
        move.l  d6,d1
        bsr     text_pos
        bsr     sel_range                       ; something chosen: kept if pressed on it
        beq.s   .moved
        move.l  d0,d2
        bsr     cur_offset
        cmp.l   d2,d0
        blo.s   .out
        cmp.l   d1,d0
        bhi.s   .out
        move.l  d4,d0                           ; on it: the cursor back
        bsr     set_cursor
        bra.s   .menu
.out:   clr.w   hassel
.moved: bsr     cursor_col
        move.w  d0,goal
.menu:  bsr     changed
        lea     popup,a0
        move.l  #APP_POPUP|APP_REDRAW,d0       ; (the cursor drawn where it is now)
        rts

; On the scroll bar (D6 its y): the thumb dragged, a page above or below it, again while held
bar_press:
        move.l  d6,d5                           ; the pointer's y (thumb_place gives D6 another)
        bsr     thumb_place                     ; → D2 its top, D4 its height
        beq     none
        sub.l   d2,d5
        bmi.s   .above
        cmp.l   d4,d5
        bge.s   .below
        move.w  #2,dragging                     ; on the thumb: where on it
        move.w  d5,drag_dy
        bra     none
.above: moveq   #-1,d0
        bra.s   .page
.below: moveq   #1,d0
.page:  move.w  d0,page_dir
        move.w  #3,dragging
        bsr     page_scroll
        move.l  frames,d0
        add.l   #REPEAT_FIRST,d0
        move.l  d0,repeat_at
        bra     redraw_only                     ; (not scrolled back to the cursor)

; A page up (page_dir −1) or down (1)
page_scroll:
        movem.l d3-d4,-(sp)
        bsr     text_box
        sub.l   #LINE_H,d4
        tst.w   page_dir
        bpl.s   .down
        neg.l   d4
.down:  add.l   d4,scroll
        bsr     clamp_scroll
        movem.l (sp)+,d3-d4
        rts

; The pointer at D1, D2 with the button held, after a press
drag:   move.l  d1,d5
        move.l  d2,d6
        move.w  dragging,d0
        cmp.w   #1,d0
        beq.s   text_drag
        cmp.w   #2,d0
        beq     thumb_drag
        cmp.w   #3,d0
        beq     page_drag
        bra     none

; Chosen to the pointer, the text scrolling when it is above or below it
text_drag:
        bsr     cur_offset
        move.l  d0,d7                           ; (where the cursor was)
        move.l  scroll,a4
        bsr     text_box
        tst.l   d6                              ; above the text: up a line
        bpl.s   .notabove
        move.l  scroll,d0
        sub.l   #LINE_H,d0
        bpl.s   .up
        moveq   #0,d0
.up:    move.l  d0,scroll
        moveq   #0,d6
        bra.s   .placed
.notabove:
        cmp.l   d4,d6                           ; below it: down a line
        blt.s   .placed
        add.l   #LINE_H,scroll
        bsr     clamp_scroll
        move.l  d4,d6
        subq.l  #1,d6
.placed:
        move.l  d5,d0
        move.l  d6,d1
        bsr     text_pos
        bsr     cur_offset
        cmp.l   d7,d0
        bne.s   .moved
        cmp.l   scroll,a4
        beq     none
        bra     redraw_only
.moved: move.w  #1,hassel
        bsr     sel_tidy
        bra     redraw

; The thumb dragged to the pointer (D6)
thumb_drag:
        move.l  d6,d5                           ; the pointer's y
        bsr     thumb_place                     ; → D2, D4, D6 shown, D7 all
        beq     none
        moveq   #0,d0
        move.w  drag_dy,d0
        sub.l   d0,d5                           ; the thumb's new top
        bpl.s   .top
        moveq   #0,d5
.top:   move.l  d6,d1                           ; as far as it goes
        sub.l   d4,d1
        cmp.l   d1,d5
        ble.s   .end
        move.l  d1,d5
.end:   sub.l   d6,d7                           ; scroll = top · (all − shown) / (shown − thumb)
        mulu.l  d7,d5
        divul.l d1,d5
        cmp.l   scroll,d5
        beq     none
        move.l  d5,scroll
        bsr     clamp_scroll
        bra     redraw_only

; Held above or below the thumb: a page at a time, until the thumb reaches the pointer (D6)
page_drag:
        move.l  d6,d5
        move.l  frames,d0
        cmp.l   repeat_at,d0
        blo     none
        add.l   #REPEAT_NEXT,d0
        move.l  d0,repeat_at
        bsr     thumb_place
        beq     none
        tst.w   page_dir
        bpl.s   .below
        cmp.l   d2,d5
        bge     none
        bra.s   .move
.below: add.l   d4,d2
        cmp.l   d2,d5
        blt     none
.move:  bsr     page_scroll
        bra     redraw_only

; Drawn again, the cursor as it was
redraw_only:
        moveq   #APP_REDRAW,d0
        rts

; The wheel: D1 steps, three lines each
wheel:  muls.w  #3*LINE_H,d1
        move.l  scroll,d0
        add.l   d1,scroll
        bsr     clamp_scroll
        cmp.l   scroll,d0
        beq     none
        bra     redraw_only

; A press on the question (D5, D6)
ask_press:
        moveq   #2,d7
.btn:   bsr     ask_box
        bsr     ask_button
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        dbf     d7,.btn
        bra     none
.hit:   move.w  d7,d0
        bra     ask_answer

; The question answered: D0 = 0 Don't Save, 1 Cancel, 2 Save
ask_answer:
        clr.w   asking
        cmp.w   #1,d0
        beq     redraw_only
        tst.w   d0
        beq.s   .close
        tst.b   keep                            ; no file: its name asked, closed when it is saved
        bne.s   .save
        move.w  #1,closing
        bra     save_sheet
.save:  bsr     save_text
        bne     redraw
.close: clr.w   modified
        moveq   #APP_CLOSE,d0
        rts

; ── Keys ────────────────────────────────────────────────────────────────────

; A character typed (D1), or a key (D1 = 0, D2 = it), D3 = Cmd, Ctrl, Alt, Shift
key:    move.l  d3,d4
        tst.w   asking
        bne     ask_keys
        tst.w   bar
        bne     bar_keys
        tst.l   d1
        beq     keys
        move.l  d1,d0                           ; a character
        btst    #3,d4                           ; with Cmd: not typed
        bne     none
        move.w  d4,d1
        and.w   #MOD_CTRL|MOD_ALT,d1
        cmp.w   #MOD_CTRL,d1                    ; with Ctrl (and not AltGr's Alt): not typed
        beq     none
        cmp.l   #9,d0
        beq.s   .type
        cmp.l   #32,d0
        blo     none
        cmp.l   #127,d0
        beq     none
        cmp.l   #128,d0
        blo.s   .type
        cmp.w   #MOD_ALT,d1                     ; Alt alone and a letter beyond ASCII: Alt's key
        beq     none                            ; (Option+A is å), a command, not typed
.type:  bsr     locked
        bne     redraw
        move.w  #-1,lit
        clr.l   msg
        moveq   #1,d1                           ; typing: undone with the typing before it
        bsr     ed_group
        bsr     sel_delete
        bsr     ed_type
        bsr     cursor_col
        move.w  d0,goal
        bra     redraw

; The keys: moving (with Shift choosing), Return, Backspace, Delete; with Cmd or Ctrl Z, X, C, V,
; A and Y; with Alt Devpac's
keys:   move.l  d2,d0
        and.l   #$FFFF,d0
        moveq   #0,d6                           ; up or down: the column kept
        move.w  #-1,lit
        clr.l   msg
        move.w  d4,d1
        and.w   #MOD_CTRL|MOD_ALT,d1
        cmp.w   #MOD_CTRL|MOD_ALT,d1            ; AltGr: a letter, typed
        beq     none
        bsr     is_move_key                     ; moving: with Shift choosing, without no longer
        bne.s   .notmove
        btst    #0,d4
        beq.s   .unchoose
        bsr     sel_start
        bra.s   .move
.unchoose:
        clr.w   hassel
.move:  clr.w   utype
        move.w  d4,d1
        bsr     ed_move
        bsr     sel_tidy
        bra     goal_kept
.notmove:
        btst    #3,d4
        bne     cmd_key
        btst    #1,d4
        bne     cmd_key
        btst    #2,d4
        bne     alt_key
        moveq   #2,d1                           ; an edit of its own, to be undone
        cmp.w   #KEY_RETURN,d0
        beq.s   .newline
        cmp.w   #KEY_ENTER,d0
        bne.s   .notret
.newline:
        bsr     locked
        bne     redraw
        bsr     ed_group
        bsr     sel_delete
        bsr     ed_newline
        bra     goal_kept
.notret:
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notbs
        bsr     locked
        bne     redraw
        bsr     ed_group
        bsr     sel_delete
        bne     goal_kept
        bsr     ed_back
        bra     goal_kept
.notbs: cmp.w   #KEY_DELETE,d0
        bne     none
        bsr     locked
        bne     redraw
        bsr     ed_group
        bsr     sel_delete
        bne     goal_kept
        bsr     ed_del
        bra     goal_kept

; Cmd or Ctrl: Z undoes (with Shift: again); X, C, V the clipboard; A all; Y a line out
cmd_key:
        cmp.w   #KEY_O,d0                       ; O: another text opened, in a sheet
        beq     open_sheet
        cmp.w   #KEY_P,d0                       ; P: printed
        beq     print_text
        moveq   #2,d1
        bsr     ed_group
        cmp.w   #KEY_Z,d0
        bne.s   .notz
        btst    #0,d4
        bne.s   .redo
        bsr     ed_undo
        bra.s   .done
.redo:  bsr     ed_redo
        bra.s   .done
.notz:  cmp.w   #KEY_C,d0
        bne.s   .notc
        bsr     ed_copy
        bra.s   .done
.notc:  cmp.w   #KEY_X,d0
        bne.s   .notx
        bsr     locked
        bne.s   .done
        bsr     ed_copy
        beq.s   .done
        bsr     sel_delete
        bra.s   .done
.notx:  cmp.w   #KEY_V,d0
        bne.s   .notv
        bsr     locked
        bne.s   .done
        bsr     ed_paste
        bra.s   .done
.notv:  cmp.w   #KEY_A,d0
        bne.s   .nota
        clr.l   anchor                          ; all of it
        move.w  #1,hassel
        move.l  textlen,d0
        bsr     set_cursor
        bra.s   .done
.nota:  cmp.w   #KEY_Y,d0
        bne     none
        bsr     locked
        bne.s   .done
        bsr     ed_delline
.done:  bra     goal_kept

; Alt: Devpac's keys
alt_key:
        lea     alt_keys(pc),a0
.find:  move.w  (a0)+,d2
        beq     none
        move.w  (a0)+,d3
        cmp.w   d2,d0
        bne.s   .find
        tst.w   d3                              ; T the top, B the end
        bpl.s   .menu
        clr.w   hassel
        moveq   #0,d0
        cmp.w   #-1,d3
        beq.s   .top
        moveq   #1,d0
.top:   bsr     ed_top_end
        bra     goal_kept
.menu:  cmp.w   #M_SAVE,d3                      ; Shift+Alt+S: Save As
        bne.s   .notsave
        btst    #0,d4
        beq.s   .do
        moveq   #M_SAVEAS,d3
        bra.s   .do
.notsave:
        cmp.w   #M_NEXT,d3                      ; Shift+Alt+N: the one before
        bne.s   .do
        btst    #0,d4
        beq.s   .do
        moveq   #M_PREV,d3
.do:    move.l  d3,d1
        bra     menu_chosen

; Devpac's Alt keys: the key, then the menu's item (−1 the top, −2 the end)
alt_keys:
        dc.w    KEY_A,M_ASSEMBLE
        dc.w    KEY_X,M_RUN
        dc.w    KEY_S,M_SAVE
        dc.w    KEY_F,M_FIND
        dc.w    KEY_N,M_NEXT
        dc.w    KEY_G,M_GOTO
        dc.w    KEY_L,M_ALIGN
        dc.w    KEY_T,-1
        dc.w    KEY_B,-2
        dc.w    0

; After a key: the column kept for up and down (unless it moved up or down), drawn again
goal_kept:
        tst.w   d6
        bne     redraw
        bsr     cursor_col
        move.w  d0,goal
        bra     redraw

; The question asked: Return saves, Esc cancels
ask_keys:
        tst.l   d1
        bne     none
        moveq   #2,d0
        cmp.w   #KEY_RETURN,d2
        beq     ask_answer
        cmp.w   #KEY_ENTER,d2
        beq     ask_answer
        moveq   #1,d0
        cmp.w   #KEY_ESC,d2
        beq     ask_answer
        bra     none

; ── The field in the status line: finding, going to a line ────────────────

; Opened: D0 = 1 find (the text found last, all of it chosen), 2 a line, 3 a name to save as (its
; file's, or untitled.txt, all chosen)
open_bar:
        move.w  d0,bar
        move.l  #-1,fcur                        ; (its cursor at its end)
        clr.l   msg
        clr.w   fresh
        clr.w   replace
        clr.b   field
        cmp.w   #3,d0
        bne.s   .notname
        lea     keep,a0
        tst.b   (a0)
        bne.s   .name
        lea     txt_untitled,a0
.name:  lea     field,a1
        bsr     copy
        move.w  #1,fresh
        rts
.notname:
        cmp.w   #1,d0
        bne.s   .done
        lea     find_text,a0
        lea     field,a1
        bsr     copy
        move.w  #1,fresh                        ; (typing replaces it)
        bsr     sel_range                       ; found from the start of what is chosen
        bne.s   .from
        bsr     cur_offset
.from:  move.l  d0,find_from
.done:  rts

; The keys while it is open: Return does it, Esc closes it; the rest the field's (the ROM's): letters
; at its cursor, Left, Right, Backspace, Delete, Cmd+C, X and V
bar_keys:
        tst.l   d1
        beq     .key
        btst    #3,d4                           ; (with Cmd: the field's, Cmd+C, X, V; Ctrl alone: not typed)
        bne     .field
        move.w  d4,d0
        and.w   #MOD_CTRL|MOD_ALT,d0
        cmp.w   #MOD_CTRL,d0
        beq     none
        cmp.l   #32,d1
        blo     none
        cmp.l   #127,d1
        beq     none
        cmp.w   #3,bar                          ; a name: only ASCII
        bne.s   .notname
        cmp.l   #127,d1
        bhi     none
.notname:
        cmp.w   #2,bar                          ; a line: only its digits
        bne.s   .put
        cmp.l   #'0',d1
        blo     none
        cmp.l   #'9',d1
        bhi     none
.put:   tst.w   fresh                           ; (what it was opened with: replaced)
        beq.s   .field
        clr.b   field
        clr.l   fcur
.field: clr.w   fresh
        lea     field,a0
        move.l  #FIND_MAX+1,d4
        cmp.w   #3,bar
        bne.s   .room
        move.l  #NAME_MAX+1,d4
.room:  move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        move.l  d0,d1
        and.l   #$FFFF,d0
        move.l  d0,fcur
        btst    #GFK_CHANGED,d1
        bne     field_changed
        bra     redraw_only
.key:   clr.w   fresh
        cmp.w   #KEY_ESC,d2
        bne.s   .notesc
        clr.w   bar
        clr.w   closing
        clr.l   msg
        bra     redraw_only
.notesc:
        cmp.w   #KEY_RETURN,d2
        beq.s   .doit
        cmp.w   #KEY_ENTER,d2
        bne.s   .field
.doit:  cmp.w   #3,bar
        beq     save_as
        cmp.w   #1,bar
        bne.s   .line
        moveq   #1,d0                           ; the next (with Shift: the one before)
        btst    #0,d4
        beq.s   .dir
        moveq   #-1,d0
.dir:   bsr     find_next
        bra     redraw
.line:  lea     field,a0                        ; go to a line
        moveq   #0,d0
.digit: moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .number
        sub.b   #'0',d1
        mulu.w  #10,d0
        add.l   d1,d0
        cmp.l   #65535,d0
        blo.s   .digit
.number:
        clr.w   bar
        tst.l   d0
        beq     redraw
        subq.l  #1,d0
        bsr     go_line
        bra     redraw

; ── The file sheet (files.s) ───────────────────────────────────────────────────

; Save As: a sheet, at its file (none: untitled.txt at the drive's top)
save_sheet:
        clr.w   bar
        clr.l   msg
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        lea     txt_untitled_path,a0
.file:  moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        sub.l   a1,a1
        lea     txt_t_saveas,a2
        bsr     fs_start
        bra     redraw_only

; Open: a sheet, in its file's folder (another text opened: in a window of its own)
open_sheet:
        clr.w   bar
        clr.l   msg
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        sub.l   a1,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw_only

; The sheet's file chosen (A0, D1 what for): opened by NovaOS, in its own window; or the text
; saved as it (the sheet asked before replacing one)
fs_chosen:
        cmp.w   #S_OPEN,d1
        bne.s   .save
        moveq   #APP_EDIT|APP_REDRAW,d0
        rts
.save:  lea     new_path,a1
        bsr     copy
        bra     save_to

; The sheet cancelled: not closed after all
fs_cancelled:
        clr.w   closing
        bra     redraw_only

; The name in the field (from the drive's top, as NovaOS's paths: / first): the text saved as it
; (Return again when another file has that name), the window closed after it if it was closing
save_as:
        lea     field,a0
.slash: cmp.b   #'/',(a0)                       ; (its own / first, whatever was typed)
        bne.s   .named
        addq.l  #1,a0
        bra.s   .slash
.named: tst.b   (a0)
        beq     beep_none
        lea     new_path,a1
        move.b  #'/',(a1)+
        bsr     copy
        lea     new_path,a0
        lea     keep,a1
        bsr     same_text
        beq     save_to
        tst.w   replace
        bne     save_to
        lea     new_path,a0                     ; there already: asked
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     save_to
        move.l  d0,d1
        rom     ROM_CLOSE
        move.w  #1,replace
        bsr     beep
        move.l  #txt_exists,msg
        bra     redraw_only
; The text saved as new_path, its file from now on (or the one it had, if it cannot be)
save_to:
        lea     keep,a0                         ; (its own name kept, if it cannot be saved)
        lea     old_path,a1
        bsr     copy
        lea     new_path,a0
        lea     keep,a1
        bsr     copy
        bsr     save_text
        beq.s   .saved
        lea     old_path,a0
        lea     keep,a1
        bsr     copy
        bsr     make_title
        bra     redraw_only
.saved: clr.w   bar
        clr.w   replace
        tst.w   closing
        bne.s   .close
        bsr     changed
        moveq   #APP_REDRAW|APP_RELOAD,d0       ; (NovaOS's folders show it)
        rts
.close: clr.w   closing
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts

; The field changed: finding, the text found as it is typed, from where it started
field_changed:
        clr.w   replace
        clr.l   msg
        cmp.w   #1,bar
        bne     redraw_only
        bsr     take_find
        tst.w   find_len
        beq     redraw_only
        move.l  find_from,d6
        moveq   #1,d0
        bsr     find_from_d6
        bra     redraw

; The field's text kept as the text to find, and as lower case for finding
take_find:
        lea     field,a0
        lea     find_text,a1
        bsr     copy
        lea     field,a0
        lea     find_low,a1
        moveq   #0,d1
.low:   move.b  (a0)+,d0
        beq.s   .lowed
        bsr     lower
        move.b  d0,(a1)+
        addq.w  #1,d1
        bra.s   .low
.lowed: move.w  d1,find_len
        rts

; D0 as lower case (A–Z)
lower:  cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #32,d0
.done:  rts

; Z set if the text to find is at D0 in the text (A0), in any case
matches:
        movem.l d0-d2/a1,-(sp)
        lea     find_low,a1
        moveq   #0,d1
.cmp:   cmp.w   find_len,d1
        bhs.s   .yes
        cmp.l   textlen,d0
        bhs.s   .no
        move.b  (a0,d0.l),d2
        exg     d0,d2
        bsr     lower
        exg     d0,d2
        cmp.b   (a1,d1.w),d2
        bne.s   .no
        addq.l  #1,d0
        addq.w  #1,d1
        bra.s   .cmp
.yes:   cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d1
.done:  movem.l (sp)+,d0-d2/a1
        rts

; The text to find, after the cursor (D0 = 1) or before what is chosen (−1), round past the end:
; chosen there; not there, a beep
find_next:
        movem.l d0-d1,-(sp)
        tst.w   find_len
        beq.s   .ask
        tst.l   d0
        bmi.s   .back
        bsr     cur_offset                      ; from after the cursor's place
        move.l  d0,d6
        bsr     sel_range
        beq.s   .fwd
        move.l  d0,d6
.fwd:   addq.l  #1,d6
        moveq   #1,d0
        bra.s   .go
.back:  bsr     sel_range                       ; from before what is chosen
        bne.s   .before
        bsr     cur_offset
.before:
        move.l  d0,d6
        subq.l  #1,d6
        moveq   #-1,d0
.go:    bsr     find_from_d6
        movem.l (sp)+,d0-d1
        rts
.ask:   moveq   #1,d0                           ; nothing to find yet: asked
        bsr     open_bar
        movem.l (sp)+,d0-d1
        rts

; The text to find from D6 on, the way D0 (1 on, −1 back), every place once
find_from_d6:
        movem.l d0-d7/a0,-(sp)
        move.l  d0,d7
        move.l  text,a0
        move.l  textlen,d4
        beq.s   .none
        move.l  d4,d3                           ; every place once
.try:   tst.l   d6
        bpl.s   .notneg
        move.l  d4,d6
        subq.l  #1,d6
.notneg:
        cmp.l   d4,d6
        blo.s   .in
        moveq   #0,d6
.in:    move.l  d6,d0
        bsr     matches
        beq.s   .found
        add.l   d7,d6
        subq.l  #1,d3
        bpl.s   .try
.none:  bsr     beep
        move.l  #txt_notfound,msg
        bra.s   .done
.found: move.l  d6,anchor                       ; what was found, chosen
        move.w  #1,hassel
        move.l  d6,d0
        moveq   #0,d1
        move.w  find_len,d1
        add.l   d1,d0
        bsr     set_cursor
        bsr     cursor_col
        move.w  d0,goal
        move.w  #-1,lit
.done:  movem.l (sp)+,d0-d7/a0
        rts

; To line D0 (from 0): the cursor at its start, the line lit, a few lines above it showing
go_line:
        movem.l d0-d1,-(sp)
        moveq   #0,d1
        move.w  count,d1
        subq.l  #1,d1
        cmp.l   d1,d0
        bls.s   .there
        move.l  d1,d0
.there: move.l  d0,cline
        clr.l   ccol
        clr.w   goal
        clr.w   hassel
        move.w  d0,lit
        subq.l  #4,d0
        bpl.s   .top
        moveq   #0,d0
.top:   mulu.w  #LINE_H,d0
        move.l  d0,scroll
        move.w  #1,shown                        ; (not scrolled to the cursor again)
        movem.l (sp)+,d0-d1
        rts

; ── The menu ────────────────────────────────────────────────────────────────

; Its item D1 chosen (or its key pressed)
; Print: the text on the machine's printer (its name bold at the top, its long lines broken by the
; printer, the page fed out at the end): a PDF in /Printouts; the printout opened, so that the
; Printer shows it printed
print_text:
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
        lea     prn_head,a0
        bsr     prn_str
        lea     keep,a0                         ; its name
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0                  ; ("untitled.txt": the printout untitled)
.named: move.l  a0,a2
.last:  tst.b   (a0)
        beq.s   .name
        cmp.b   #'/',(a0)+
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.name:  move.l  a2,a0
        bsr     prn_str
        lea     prn_title,a0
        bsr     prn_str
        move.l  text,HOST+HOST_ARG0             ; the text, as it is (UTF-8: the printer takes it)
        move.l  textlen,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        lea     prn_end,a0
        bsr     prn_str
        move.l  a2,HOST+HOST_ARG0               ; printed under its name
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
        bra     redraw

; The text A0 (zero-terminated) to the printer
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

menu_chosen:
        clr.l   msg
        cmp.w   #M_ALIGN,d1
        bne.s   .notalign
        bsr     ed_align
        bra     redraw
.notalign:
        cmp.w   #M_UNDO,d1                      ; the menu at the pointer: as Cmd and its key
        blo.s   .bar
        lea     popup_keys,a0
        add.w   d1,d1
        move.w  -2*M_UNDO(a0,d1.w),d0
        moveq   #MOD_CMD,d4
        cmp.w   #M_REDO*2,d1
        bne.s   .key
        moveq   #MOD_CMD|MOD_SHIFT,d4
.key:   moveq   #0,d6
        bra     cmd_key
.bar:
        cmp.w   #M_SAVE,d1
        bne.s   .notsave
        tst.b   keep                            ; no file: its name asked
        beq.s   .saveas
        bsr     save_text
        bra     redraw
.notsave:
        cmp.w   #M_SAVEAS,d1
        bne.s   .notsaveas
.saveas:
        clr.w   closing
        bra     save_sheet
.notsaveas:
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_PRINT,d1
        beq     print_text
        cmp.w   #M_FIND,d1
        bne.s   .notfind
        moveq   #1,d0
        bsr     open_bar
        bra     redraw_only
.notfind:
        cmp.w   #M_GOTO,d1
        bne.s   .notgoto
        moveq   #2,d0
        bsr     open_bar
        bra     redraw_only
.notgoto:
        cmp.w   #M_NEXT,d1
        bne.s   .notnext
        moveq   #1,d0
        bsr     find_next
        bra     redraw
.notnext:
        cmp.w   #M_PREV,d1
        bne.s   .notprev
        moveq   #-1,d0
        bsr     find_next
        bra     redraw
.notprev:
        move.l  d1,d7                           ; assemble or run: a source, saved first
        lea     keep,a0
        bsr     is_source
        bne     beep_none
        tst.w   modified
        beq.s   .saved
        bsr     save_text
        bne     redraw
.saved: bsr     build
        bne     redraw
        cmp.w   #M_RUN,d7
        beq.s   .run
        move.l  #txt_built,msg
        bra     redraw
.run:   lea     keep,a0                         ; NovaOS runs it
        moveq   #APP_RUN,d0
        rts

; The source (keep) built into the program beside it, if that is older → Z set if it is; its
; first error's line lit, the cursor on it, the error in the status line
build:  movem.l d1-d2/a0-a1,-(sp)
        move.w  #-1,lit
        move.l  #keep,HOST+HOST_ARG0
        move.l  #build_msg,HOST+HOST_ARG1
        move.l  #HOST_BUILD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bra.s   .check
.wait:  rom     ROM_WAITVBL                     ; built as the frame goes on: asked again after it
        move.l  #HOST_BUILT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
.check: cmp.l   #1,d0
        beq.s   .wait
        tst.l   d0
        beq.s   .done
        bsr     beep
        move.l  #txt_cannotbuild,msg
        cmp.l   #ERR_BUILD,d0
        bne.s   .failed
        lea     build_msg+4,a0                  ; its first error, in the status line
        lea     err_buf,a1
        moveq   #90,d1
.cp:    move.b  (a0)+,d2
        beq.s   .cut
        cmp.b   #10,d2
        beq.s   .cut
        cmp.b   #13,d2
        beq.s   .cut
        move.b  d2,(a1)+
        dbf     d1,.cp
.cut:   clr.b   (a1)
        move.l  #err_buf,msg
        move.l  build_msg,d0                    ; its line, from 1
        beq.s   .failed
        subq.l  #1,d0
        bsr     go_line
.failed:
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/a0-a1
        tst.l   d0
        rts

; Z set if the path A0 is a source that can be built: .bas or .s
is_source:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; its 0
        lea     -2(a1),a0
        cmp.l   #keep,a0
        blo.s   .no
        cmp.b   #'.',(a0)+
        bne.s   .bas
        move.b  (a0),d0
        bsr     lower
        cmp.b   #'s',d0
        beq.s   .done
.bas:   lea     -4(a1),a0
        cmp.l   #keep,a0
        blo.s   .no
        cmp.b   #'.',(a0)+
        bne.s   .no
        moveq   #2,d1
        lea     txt_bas,a1
.cmp:   move.b  (a0)+,d0
        bsr     lower
        cmp.b   (a1)+,d0
        bne.s   .no
        dbf     d1,.cmp
        cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Its file ────────────────────────────────────────────────────────────────

; The file keep names read, and where its lines start → Z set if it was read
load_text:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     empty
        lea     keep,a0
        move.l  text,a1
        move.l  #TEXT_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .fail
        move.l  d0,textlen
        cmp.l   #TEXT_MAX,d0                    ; (as large as there is room for: perhaps cut off,
        blo.s   .room                           ; not to be changed, nor saved over the file)
        move.w  #1,ro
        move.w  #1,cut
.room:  bsr     scan_lines
        move.w  #-1,lit
        clr.l   msg
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The text saved → D0 = 0 and Z set if it was (−1, a beep and a message if not)
save_text:
        movem.l d1-d3/a0,-(sp)
        tst.w   cut                             ; only its first part read: the file is more
        bne.s   .cut
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  text,a0
        move.l  textlen,d2
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   textlen,d1
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        bsr     make_title
        moveq   #0,d0
        bra.s   .done
.cut:   bsr     beep
        move.l  #txt_cut,msg
        moveq   #-1,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0
        tst.l   d0
        rts

; Its title: its file's name, a star after it when it has changes; name_buf the name alone
make_title:
        movem.l d0/a0-a1,-(sp)
        lea     keep,a0                         ; the last part of its path
        move.l  a0,a1
.find:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a0,a1
        bra.s   .find
.found: tst.b   (a1)
        bne.s   .named
        lea     txt_editor,a1
.named: move.l  a1,a0
        lea     name_buf,a1
        bsr     copy
        lea     name_buf,a0
        lea     title,a1
        bsr     copy
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
.done:  movem.l (sp)+,d0/a0-a1
        rts

; After a change: the cursor showing (scrolled to it), its title as it is, the cursor not blinking
changed:
        move.l  frames,t0
        clr.w   blink
        bsr     make_title
        tst.w   shown
        bne.s   .shown
        bsr     ed_show
.shown: clr.w   shown
        rts

; Scrolled so that the cursor shows
ed_show:
        movem.l d0-d4,-(sp)
        bsr     text_box
        move.l  cline,d0
        mulu.w  #LINE_H,d0                      ; its line's top
        move.l  scroll,d1
        cmp.l   d1,d0
        bhs.s   .below
        move.l  d0,scroll
        bra.s   .clamp
.below: add.l   #LINE_H+8,d0                    ; its bottom
        add.l   d4,d1
        cmp.l   d1,d0
        bls.s   .clamp
        sub.l   d4,d0
        move.l  d0,scroll
.clamp: bsr     clamp_scroll
        movem.l (sp)+,d0-d4
        rts

; Z clear (and a beep, and why) if the text cannot be changed: too large
locked: move.l  d0,-(sp)
        tst.w   ro
        beq.s   .free
        move.l  #txt_toolarge,msg
        bsr     beep
        move.l  (sp)+,d0
        andi.b  #$FB,ccr                        ; (Z clear)
        rts
.free:  move.l  (sp)+,d0
        ori.b   #4,ccr                          ; (Z set)
        rts

; ── The text: its lines, the cursor ────────────────────────────────────────

; Its lines found again: where each starts (after every LF a line, an empty one at the end after a
; last LF), whether they end with CR LF, and whether there are too many to edit
scan_lines:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  text,a0
        move.l  a0,a2
        move.l  a0,d0
        add.l   textlen,d0                      ; the end
        move.l  lines,a1
        clr.l   (a1)+
        moveq   #1,d2
        clr.w   crlf
.scan:  cmp.l   a0,d0
        bls.s   .counted
        cmp.b   #10,(a0)+
        bne.s   .scan
        cmp.w   #LINES_MAX,d2
        bhs.s   .toomany
        move.l  a0,d1
        sub.l   a2,d1
        move.l  d1,(a1)+                        ; a line after it
        addq.w  #1,d2
        cmp.w   #2,d2                           ; the first: CR LF?
        bne.s   .scan
        cmp.l   #2,d1
        blo.s   .scan
        cmp.b   #13,-2(a0)
        bne.s   .scan
        move.w  #1,crlf
        bra.s   .scan
.toomany:
        move.w  #1,ro
.counted:
        move.w  d2,count
        movem.l (sp)+,d0-d2/a0-a2
        rts

; Line D0 → D0 = where it starts, D1 = where its letters end (before its CR LF)
line_bounds:
        movem.l d2/a0-a1,-(sp)
        and.l   #$FFFF,d0
        move.l  lines,a0
        move.l  d0,d2
        lsl.l   #2,d2
        addq.w  #1,d0
        cmp.w   count,d0
        blo.s   .inside
        move.l  textlen,d1                      ; the last: to the end
        bra.s   .start
.inside:
        move.l  4(a0,d2.l),d1                   ; the next one's start, less its LF
        subq.l  #1,d1
.start: move.l  (a0,d2.l),d0
        cmp.l   d0,d1                           ; less a CR before it
        bls.s   .done
        move.l  text,a1
        cmp.b   #13,-1(a1,d1.l)
        bne.s   .done
        subq.l  #1,d1
.done:  movem.l (sp)+,d2/a0-a1
        rts

; → D0, the cursor's place in the text
cur_offset:
        move.l  d1,-(sp)
        move.l  cline,d0
        bsr     line_bounds
        add.l   ccol,d0
        move.l  (sp)+,d1
        rts

; The cursor to the place D0 in the text
set_cursor:
        movem.l d0-d4/a0,-(sp)
        move.l  lines,a0
        moveq   #0,d1                           ; the last line that starts at it or before, among
        moveq   #0,d2                           ; D1 … D2 − 1
        move.w  count,d2
.half:  move.l  d2,d3
        sub.l   d1,d3
        cmp.l   #1,d3
        bls.s   .found
        move.l  d1,d3
        add.l   d2,d3
        lsr.l   #1,d3
        move.l  d3,d4
        lsl.l   #2,d4
        cmp.l   (a0,d4.l),d0
        blo.s   .lower
        move.l  d3,d1
        bra.s   .half
.lower: move.l  d3,d2
        bra.s   .half
.found: move.l  d1,cline
        lsl.l   #2,d1
        sub.l   (a0,d1.l),d0
        move.l  d0,ccol
        movem.l (sp)+,d0-d4/a0
        rts

; → D0, the cursor's column on the screen (tabs to every eighth, a UTF-8 letter one)
cursor_col:
        move.l  d1,-(sp)
        move.l  cline,d0
        move.l  ccol,d1
        bsr     col_at
        move.l  (sp)+,d1
        rts

; Line D0, D1 bytes into it → D0, their column on the screen
col_at:
        movem.l d1-d3/a0,-(sp)
        move.l  d1,d3
        bsr     line_bounds
        move.l  text,a0
        add.l   d0,a0
        moveq   #0,d0
        bra.s   .next
.byte:  move.b  (a0)+,d1
        cmp.b   #9,d1
        bne.s   .notab
        addq.w  #8,d0
        and.w   #$FFF8,d0
        bra.s   .next
.notab: cmp.b   #13,d1
        beq.s   .next
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .next
        addq.w  #1,d0
.next:  subq.l  #1,d3
        bpl.s   .byte
        and.l   #$FFFF,d0
        movem.l (sp)+,d1-d3/a0
        rts

; Line D0, column D1 on the screen → D0, the byte in the line nearest before it
col_offset:
        movem.l d1-d5/a0,-(sp)
        move.l  d1,d5                           ; the column wanted
        bsr     line_bounds
        move.l  text,a0
        add.l   d0,a0
        move.l  d1,d4
        sub.l   d0,d4                           ; its bytes
        moveq   #0,d0                           ; the byte
        moveq   #0,d3                           ; its column
.char:  cmp.l   d4,d0
        bhs.s   .done
        cmp.w   d5,d3
        bhs.s   .done
        move.b  (a0,d0.l),d1
        cmp.b   #9,d1
        bne.s   .notab
        move.w  d3,d2                           ; a tab: past the column, stop before it
        addq.w  #8,d2
        and.w   #$FFF8,d2
        cmp.w   d5,d2
        bhi.s   .done
        move.w  d2,d3
        addq.l  #1,d0
        bra.s   .char
.notab: addq.l  #1,d0                           ; a letter: all its bytes
.cont:  cmp.l   d4,d0
        bhs.s   .one
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .one
        addq.l  #1,d0
        bra.s   .cont
.one:   addq.w  #1,d3
        bra.s   .char
.done:  movem.l (sp)+,d1-d5/a0
        rts

; D0, D1 in the text (its box) → the cursor there
text_pos:
        movem.l d0-d5,-(sp)
        move.l  d0,d4
        move.l  d1,d5
        sub.l   #TEXT_X,d4                      ; from the letters' left
        subq.l  #4,d5
        add.l   scroll,d5
        bpl.s   .line
        moveq   #0,d5
.line:  divu.w  #LINE_H,d5
        and.l   #$FFFF,d5
        moveq   #0,d0
        move.w  count,d0
        subq.l  #1,d0
        cmp.l   d0,d5
        bls.s   .inside
        move.l  d0,d5
.inside:
        move.l  d5,cline
        add.l   #MONO_W/2,d4                    ; the column nearest
        bpl.s   .col
        moveq   #0,d4
.col:   divu.w  #MONO_W,d4
        moveq   #0,d1
        move.w  d4,d1
        move.w  d1,goal
        move.l  d5,d0
        bsr     col_offset
        move.l  d0,ccol
        movem.l (sp)+,d0-d5
        rts

; D1 bytes at A0 moved D4 on (from the end, as they overlap)
move_up:
        movem.l d1-d2/a0-a1,-(sp)
        lea     (a0,d1.l),a0
        lea     (a0,d4.l),a1
        move.l  d1,d2
        and.w   #3,d2
        bra.s   .bgo
.byt:   move.b  -(a0),-(a1)
.bgo:   dbf     d2,.byt
        lsr.l   #2,d1
        bra.s   .lgo
.lng:   move.l  -(a0),-(a1)
.lgo:   subq.l  #1,d1
        bpl.s   .lng
        movem.l (sp)+,d1-d2/a0-a1
        rts

; D1 bytes at A0 moved D4 back
move_down:
        movem.l d1-d2/a0-a1,-(sp)
        move.l  a0,a1
        sub.l   d4,a1
        move.l  d1,d2
        lsr.l   #2,d1
        bra.s   .lgo
.lng:   move.l  (a0)+,(a1)+
.lgo:   subq.l  #1,d1
        bpl.s   .lng
        and.w   #3,d2
        bra.s   .bgo
.byt:   move.b  (a0)+,(a1)+
.bgo:   dbf     d2,.byt
        movem.l (sp)+,d1-d2/a0-a1
        rts

; The lines after line D1 start D0 bytes later (or earlier)
shift_lines:
        movem.l d1-d2/a0,-(sp)
        move.l  lines,a0
        addq.l  #1,d1
        moveq   #0,d2
        move.w  count,d2
        sub.l   d1,d2
        ble.s   .done
        lsl.l   #2,d1
        add.l   d1,a0
.add:   add.l   d0,(a0)+
        subq.l  #1,d2
        bne.s   .add
.done:  movem.l (sp)+,d1-d2/a0
        rts

; ── Edits ───────────────────────────────────────────────────────────────────

; D0 bytes from A0 into the text at the cursor, the cursor after them
ed_insert:
        movem.l d0-d4/a0-a2,-(sp)
        move.l  d0,d4                           ; how many
        bsr     locked
        bne     .done
        move.l  textlen,d1
        add.l   d4,d1
        cmp.l   #TEXT_MAX,d1
        bhi     .full
        move.l  a0,a1                           ; nor more lines than there is room for (a text
        move.l  d4,d1                           ; with too many cannot be changed, and an undo
        moveq   #0,d2                           ; would be lost)
        move.w  count,d2
        bra.s   .lfgo
.lfc:   cmp.b   #10,(a1)+
        bne.s   .lfgo
        addq.l  #1,d2
.lfgo:  subq.l  #1,d1
        bpl.s   .lfc
        cmp.l   #LINES_MAX,d2
        bhi     .full
        move.l  a0,a2                           ; the bytes
        bsr     cur_offset
        move.l  d0,d3                           ; where they go
        move.l  text,a0                         ; what is after it moved on
        move.l  textlen,d1
        sub.l   d3,d1
        add.l   d3,a0
        bsr     move_up
        move.l  text,a1                         ; the new ones
        add.l   d3,a1
        move.l  d4,d1
        bra.s   .cpgo
.cp:    move.b  (a2)+,(a1)+
.cpgo:  subq.l  #1,d1
        bpl.s   .cp
        add.l   d4,textlen
        moveq   #1,d0                           ; kept, to be undone
        move.l  d3,d1
        move.l  d4,d2
        move.l  text,a0
        add.l   d3,a0
        bsr     undo_record
        sub.l   d4,a2                           ; a LF among them: the lines found again; else
        move.l  d4,d1                           ; those after this one start later
        moveq   #0,d2
.lf:    subq.l  #1,d1
        bmi.s   .nolf
        cmp.b   #10,(a2)+
        bne.s   .lf
        moveq   #1,d2
.nolf:  tst.w   d2
        beq.s   .shift
        bsr     scan_lines
        bra.s   .placed
.shift: move.l  cline,d1
        move.l  d4,d0
        bsr     shift_lines
.placed:
        move.l  d3,d0
        add.l   d4,d0
        bsr     set_cursor
        move.w  #1,modified
        bra.s   .done
.full:  bsr     beep
        move.l  #txt_toolarge,msg
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; The text from D0 to before D1 taken out, the cursor at D0
ed_delete:
        movem.l d0-d5/a0,-(sp)
        cmp.l   d0,d1
        bls     .done
        move.l  d0,d3                           ; from
        move.l  d1,d5                           ; to
        bsr     locked
        bne     .done
        move.l  d5,d4
        sub.l   d3,d4                           ; how many
        move.l  text,a0                         ; a LF among them?
        moveq   #0,d2
        move.l  d3,d0
.lf:    cmp.l   d5,d0
        bhs.s   .move
        cmp.b   #10,(a0,d0.l)
        beq.s   .haslf
        addq.l  #1,d0
        bra.s   .lf
.haslf: moveq   #1,d2
.move:  movem.l d0-d2/a0,-(sp)                  ; what goes, kept to be undone
        moveq   #2,d0
        move.l  d3,d1
        move.l  d4,d2
        add.l   d3,a0
        bsr     undo_record
        movem.l (sp)+,d0-d2/a0
        tst.w   d2                              ; (the cursor's line, while the lines are as they were)
        bne.s   .moved
        move.l  d3,d0
        bsr     set_cursor
.moved: add.l   d5,a0                           ; what is after them moved back
        move.l  textlen,d1
        sub.l   d5,d1
        bsr     move_down
        sub.l   d4,textlen
        tst.w   d2
        beq.s   .shift
        bsr     scan_lines
        bra.s   .placed
.shift: move.l  cline,d1
        move.l  d4,d0
        neg.l   d0
        bsr     shift_lines
.placed:
        move.l  d3,d0
        bsr     set_cursor
        move.w  #1,modified
.done:  movem.l (sp)+,d0-d5/a0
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
.three: cmp.l   #$10000,d0
        bhs.s   .four
        move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #4,d2
        or.b    #$E0,d2
        move.b  d2,(a0)+
        bra.s   .last2
.four:  move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #8,d2
        lsr.l   #2,d2
        or.b    #$F0,d2
        move.b  d2,(a0)+
        move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #4,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.last2: move.l  d0,d2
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

; The letter D0 typed
ed_type:
        movem.l d0-d1/a0,-(sp)
        bsr     utf8_encode
        lea     utf_buf,a0
        move.l  d1,d0
        bsr     ed_insert
        movem.l (sp)+,d0-d1/a0
        rts

; Return: a new line, as far in as the one it leaves
ed_newline:
        movem.l d0-d2/a0-a1,-(sp)
        lea     ind_buf,a1
        tst.w   crlf
        beq.s   .lf
        move.b  #13,(a1)+
.lf:    move.b  #10,(a1)+
        move.l  cline,d0                        ; its spaces and tabs, up to the cursor
        bsr     line_bounds
        move.l  text,a0
        add.l   d0,a0
        move.l  ccol,d1
        moveq   #60,d2
.ind:   subq.l  #1,d1
        bmi.s   .made
        move.b  (a0)+,d0
        cmp.b   #9,d0
        beq.s   .keep
        cmp.b   #' ',d0
        bne.s   .made
.keep:  move.b  d0,(a1)+
        subq.w  #1,d2
        bne.s   .ind
.made:  move.l  a1,d0
        lea     ind_buf,a0
        sub.l   a0,d0
        bsr     ed_insert
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Backspace: the letter before the cursor out, or the line joined to the one before
ed_back:
        movem.l d0-d2/a0,-(sp)
        bsr     cur_offset
        move.l  d0,d2                           ; to
        tst.l   ccol
        bne.s   .letter
        move.l  cline,d0
        beq.s   .done
        subq.l  #1,d0
        bsr     line_bounds                     ; where the line before ends
        move.l  d1,d0
        bra.s   .cut
.letter:
        move.l  text,a0
        move.l  d2,d0
.back:  subq.l  #1,d0
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1                         ; inside a letter: further back
        beq.s   .back
.cut:   move.l  d2,d1
        bsr     ed_delete
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Delete: the letter after the cursor out, or the next line joined to this
ed_del:
        movem.l d0-d3/a0,-(sp)
        move.l  cline,d0
        bsr     line_bounds
        move.l  d0,d2
        add.l   ccol,d2                         ; from
        cmp.l   d1,d2
        blo.s   .letter
        move.l  cline,d0                        ; at its end: its line break, if a line follows
        addq.l  #1,d0
        cmp.w   count,d0
        bhs.s   .done
        lsl.l   #2,d0
        move.l  lines,a0
        move.l  (a0,d0.l),d1
        bra.s   .cut
.letter:
        move.l  text,a0
        move.l  d2,d0
.fwd:   addq.l  #1,d0
        cmp.l   d1,d0
        bhs.s   .end
        move.b  (a0,d0.l),d3
        and.b   #$C0,d3
        cmp.b   #$80,d3
        beq.s   .fwd
.end:   move.l  d0,d1
.cut:   move.l  d2,d0
        bsr     ed_delete
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Ctrl+Y: the cursor's line out
ed_delline:
        movem.l d0-d2/a0,-(sp)
        move.l  lines,a0
        move.l  cline,d2
        move.l  d2,d0
        lsl.l   #2,d0
        move.l  (a0,d0.l),d0                    ; from its start …
        move.l  d2,d1
        addq.l  #1,d1
        cmp.w   count,d1
        bhs.s   .last
        lsl.l   #2,d1
        move.l  (a0,d1.l),d1                    ; … to the next one's
        bra.s   .cut
.last:  tst.l   d2                              ; the last: to the end, and the break before it
        beq.s   .whole
        move.l  d2,d0
        subq.l  #1,d0
        bsr     line_bounds
        move.l  d1,d0
.whole: move.l  textlen,d1
.cut:   bsr     ed_delete
        movem.l (sp)+,d0-d2/a0
        rts

; The cursor a letter back, or to the end of the line before
ed_left:
        movem.l d0-d1/a0,-(sp)
        tst.l   ccol
        bne.s   .letter
        move.l  cline,d0
        beq.s   .done
        subq.l  #1,d0
        move.l  d0,cline
        bsr     line_bounds
        sub.l   d0,d1
        move.l  d1,ccol
        bra.s   .done
.letter:
        bsr     cur_offset
        move.l  text,a0
.back:  subq.l  #1,d0
        subq.l  #1,ccol
        beq.s   .done
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The cursor a letter on, or to the start of the next line
ed_right:
        movem.l d0-d2/a0,-(sp)
        move.l  cline,d0
        bsr     line_bounds
        move.l  d0,d2
        add.l   ccol,d2
        cmp.l   d1,d2
        blo.s   .letter
        move.l  cline,d0
        addq.l  #1,d0
        cmp.w   count,d0
        bhs.s   .done
        move.l  d0,cline
        clr.l   ccol
        bra.s   .done
.letter:
        move.l  text,a0
.fwd:   addq.l  #1,d2
        addq.l  #1,ccol
        cmp.l   d1,d2
        bhs.s   .done
        move.b  (a0,d2.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .fwd
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The cursor D0 lines up (−) or down, to the column it was in
ed_vert:
        movem.l d0-d1,-(sp)
        add.l   cline,d0
        bpl.s   .top
        moveq   #0,d0
.top:   moveq   #0,d1
        move.w  count,d1
        subq.l  #1,d1
        cmp.l   d1,d0
        ble.s   .bottom
        move.l  d1,d0
.bottom:
        move.l  d0,cline
        moveq   #0,d1
        move.w  goal,d1
        bsr     col_offset
        move.l  d0,ccol
        movem.l (sp)+,d0-d1
        rts

; → D0, the lines a page holds, less one
ed_page:
        movem.l d3-d4,-(sp)
        bsr     text_box
        move.l  d4,d0
        divu.w  #LINE_H,d0
        and.l   #$FFFF,d0
        subq.l  #1,d0
        bgt.s   .done
        moveq   #1,d0
.done:  movem.l (sp)+,d3-d4
        rts

; The cursor to the start (D0 = 0) or the end (1) of its line
ed_home_end:
        movem.l d0-d1,-(sp)
        tst.w   d0
        bne.s   .end
        clr.l   ccol
        bra.s   .done
.end:   move.l  cline,d0
        bsr     line_bounds
        sub.l   d0,d1
        move.l  d1,ccol
.done:  movem.l (sp)+,d0-d1
        rts

; The cursor to the top (D0 = 0) or the end (1) of the text
ed_top_end:
        move.l  d0,-(sp)
        tst.w   d0
        bne.s   .end
        clr.l   cline
        clr.l   ccol
        bra.s   .done
.end:   move.l  textlen,d0
        bsr     set_cursor
.done:  move.l  (sp)+,d0
        rts

; Z set if the key D0 moves the cursor
is_move_key:
        cmp.w   #KEY_LEFT,d0
        beq.s   .yes
        cmp.w   #KEY_RIGHT,d0
        beq.s   .yes
        cmp.w   #KEY_UP,d0
        beq.s   .yes
        cmp.w   #KEY_DOWN,d0
        beq.s   .yes
        cmp.w   #KEY_HOME,d0
        beq.s   .yes
        cmp.w   #KEY_END,d0
        beq.s   .yes
        cmp.w   #KEY_PAGEUP,d0
        beq.s   .yes
        cmp.w   #KEY_PAGEDOWN,d0
.yes:   rts

; The cursor moved by the key D0 (Cmd or Ctrl in D1: to the ends) → D6 = 1 if up or down
ed_move:
        movem.l d0-d1,-(sp)
        moveq   #0,d6
        and.w   #MOD_CTRL|MOD_CMD,d1
        bne.s   .far
        cmp.w   #KEY_LEFT,d0
        bne.s   .notleft
        bsr     ed_left
        bra     .done
.notleft:
        cmp.w   #KEY_RIGHT,d0
        bne.s   .notright
        bsr     ed_right
        bra     .done
.notright:
        cmp.w   #KEY_HOME,d0
        bne.s   .nothome
        moveq   #0,d0
        bsr     ed_home_end
        bra.s   .done
.nothome:
        cmp.w   #KEY_END,d0
        bne.s   .notend
        moveq   #1,d0
        bsr     ed_home_end
        bra.s   .done
.notend:
        moveq   #1,d6                           ; up and down: the column kept
        cmp.w   #KEY_UP,d0
        bne.s   .notup
        moveq   #-1,d0
        bra.s   .vert
.notup: cmp.w   #KEY_DOWN,d0
        bne.s   .notdown
        moveq   #1,d0
        bra.s   .vert
.notdown:
        move.w  d0,d1
        bsr     ed_page
        cmp.w   #KEY_PAGEUP,d1
        bne.s   .vert
        neg.l   d0
.vert:  bsr     ed_vert
        bra.s   .done
.far:   moveq   #0,d1                           ; Cmd: up the top, down the end, left and right the line's
        cmp.w   #KEY_UP,d0
        beq.s   .ends
        moveq   #1,d1
        cmp.w   #KEY_DOWN,d0
        beq.s   .ends
        moveq   #0,d1
        cmp.w   #KEY_LEFT,d0
        beq.s   .line
        moveq   #1,d1
        cmp.w   #KEY_RIGHT,d0
        bne.s   .done
.line:  move.l  d1,d0
        bsr     ed_home_end
        bra.s   .done
.ends:  move.l  d1,d0
        bsr     ed_top_end
.done:  movem.l (sp)+,d0-d1
        rts

; ── Choosing, the clipboard, undo ──────────────────────────────────────────

; The chosen text → D0 from, D1 to; Z set if none is chosen
sel_range:
        tst.w   hassel
        beq.s   .none
        bsr     cur_offset
        move.l  anchor,d1
        cmp.l   d0,d1
        beq.s   .none
        bhi.s   .order
        exg     d0,d1
.order: tst.l   d1                              ; (Z clear: D1 is more than D0)
        rts
.none:  cmp.w   d0,d0
        rts

; Choosing starts where the cursor is, unless it has already started
sel_start:
        tst.w   hassel
        bne.s   .done
        move.l  d0,-(sp)
        bsr     cur_offset
        move.l  d0,anchor
        move.w  #1,hassel
        move.l  (sp)+,d0
.done:  rts

; Nothing chosen any more if the cursor is back where choosing started
sel_tidy:
        move.l  d0,-(sp)
        bsr     cur_offset
        cmp.l   anchor,d0
        bne.s   .done
        clr.w   hassel
.done:  move.l  (sp)+,d0
        rts

; The chosen text out → Z clear if there was some
sel_delete:
        movem.l d0-d1,-(sp)
        bsr     sel_range
        beq.s   .none
        clr.w   hassel
        bsr     ed_delete
        moveq   #1,d0
        bra.s   .out
.none:  clr.w   hassel
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d1
        rts

; Z set if the byte D0 is part of a word (a letter, a digit, _ or ., or of a letter beyond ASCII)
word_char:
        cmp.b   #$80,d0
        bhs.s   .yes
        cmp.b   #'_',d0
        beq.s   .yes
        cmp.b   #'.',d0
        beq.s   .yes
        cmp.b   #'0',d0
        blo.s   .no
        cmp.b   #'9',d0
        bls.s   .yes
        cmp.b   #'A',d0
        blo.s   .no
        cmp.b   #'Z',d0
        bls.s   .yes
        cmp.b   #'a',d0
        blo.s   .no
        cmp.b   #'z',d0
        bls.s   .yes
.no:    cmp.b   #$FF,d0                         ; (Z clear: below $80 here, so not $FF)
        rts
.yes:   cmp.b   d0,d0
        rts

; The word at the cursor chosen (a double-click)
select_word:
        movem.l d0-d4/a0,-(sp)
        move.l  cline,d0
        bsr     line_bounds
        move.l  d0,d3                           ; the line's start and end
        move.l  d1,d4
        bsr     cur_offset
        move.l  text,a0
        move.l  d0,d1                           ; back to the word's start …
.back:  cmp.l   d3,d1
        bls.s   .start
        move.b  -1(a0,d1.l),d0
        bsr     word_char
        bne.s   .start
        subq.l  #1,d1
        bra.s   .back
.start: move.l  d1,d2
        bsr     cur_offset                      ; … on to its end
        move.l  d0,d1
.fwd:   cmp.l   d4,d1
        bhs.s   .end
        move.b  (a0,d1.l),d0
        bsr     word_char
        bne.s   .end
        addq.l  #1,d1
        bra.s   .fwd
.end:   cmp.l   d2,d1
        beq.s   .done
        move.l  d2,anchor
        move.w  #1,hassel
        move.l  d1,d0
        bsr     set_cursor
.done:  movem.l (sp)+,d0-d4/a0
        rts

; An edit of kind D1 begins (1 typing: one undo with the typing just before; 2 anything else)
ed_group:
        cmp.w   #1,d1
        bne.s   .new
        cmp.w   utype,d1
        beq.s   .same
.new:   addq.w  #1,ugroup
.same:  move.w  d1,utype
        rts

; An edit kept, to be undone: D0 = 1 bytes went in, 2 came out, at D1, D2 of them, A0 them. A
; record: kind.w, group.w, place.l, bytes.l, the bytes (even), then its size.l
undo_record:
        movem.l d0-d5/a0-a1,-(sp)
        tst.w   undoing
        bne     .done
        move.l  d2,d3
        addq.l  #1,d3
        and.l   #-2,d3
        add.l   #16,d3                          ; its size
        move.l  ucur,d4
        add.l   d3,d4
        cmp.l   #UNDO_MAX,d4
        bls.s   .room
        clr.l   ucur                            ; no room: what was kept forgotten
        clr.l   utop
        cmp.l   #UNDO_MAX,d3
        bhi.s   .done                           ; (too large to be undone)
.room:  move.l  undo,a1
        add.l   ucur,a1
        move.w  d0,(a1)+
        move.w  ugroup,(a1)+
        move.l  d1,(a1)+
        move.l  d2,(a1)+
        move.l  d2,d5
        bra.s   .cpgo
.cp:    move.b  (a0)+,(a1)+
.cpgo:  subq.l  #1,d5
        bpl.s   .cp
        move.l  d2,d5
        and.l   #1,d5
        add.l   d5,a1
        move.l  d3,(a1)+
        add.l   d3,ucur
        move.l  ucur,utop                       ; (what was undone can no longer be done again)
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; Cmd+Z: the last edit undone (all of what one key or command did)
ed_undo:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  undo,a1
        move.l  ucur,d0
        beq     .none
        move.l  -4(a1,d0.l),d1
        sub.l   d1,d0
        move.w  2(a1,d0.l),d4                   ; its group
        move.w  #1,undoing
.rec:   move.l  ucur,d0
        beq.s   .undone
        move.l  -4(a1,d0.l),d1
        sub.l   d1,d0
        cmp.w   2(a1,d0.l),d4
        bne.s   .undone
        move.l  d0,ucur
        lea     (a1,d0.l),a0
        move.l  4(a0),d1
        move.l  8(a0),d2
        cmp.w   #1,(a0)
        bne.s   .wasout
        move.l  d1,d0                           ; it went in: out again
        add.l   d2,d1
        bsr     ed_delete
        bra.s   .rec
.wasout:
        move.l  d1,d0                           ; it came out: in again
        bsr     set_cursor
        lea     12(a0),a0
        move.l  d2,d0
        bsr     ed_insert
        bra.s   .rec
.undone:
        clr.w   undoing
        clr.w   hassel
        clr.w   utype
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; Shift+Cmd+Z: what was undone done again
ed_redo:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  undo,a1
        move.l  ucur,d0
        cmp.l   utop,d0
        bhs     .none
        move.w  2(a1,d0.l),d4                   ; its group
        move.w  #1,undoing
.rec:   move.l  ucur,d0
        cmp.l   utop,d0
        bhs.s   .redone
        lea     (a1,d0.l),a0
        cmp.w   2(a0),d4
        bne.s   .redone
        move.l  8(a0),d2                        ; its size
        move.l  d2,d3
        addq.l  #1,d3
        and.l   #-2,d3
        add.l   #16,d3
        add.l   d3,ucur
        move.l  4(a0),d1
        cmp.w   #1,(a0)
        bne.s   .wasout
        move.l  d1,d0                           ; in again
        bsr     set_cursor
        lea     12(a0),a0
        move.l  d2,d0
        bsr     ed_insert
        bra.s   .rec
.wasout:
        move.l  d1,d0                           ; out again
        add.l   d2,d1
        bsr     ed_delete
        bra.s   .rec
.redone:
        clr.w   undoing
        clr.w   hassel
        clr.w   utype
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; Cmd+C: the chosen text onto the clipboard (the host's) → Z clear if there was some
ed_copy:
        movem.l d0-d1,-(sp)
        bsr     sel_range
        beq.s   .none
        sub.l   d0,d1
        add.l   text,d0
        move.l  d0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        moveq   #1,d0
        bra.s   .out
.none:  bsr     beep
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d1
        rts

; Cmd+V: the clipboard in place of what is chosen
ed_paste:
        movem.l d0/a0,-(sp)
        move.l  clip,HOST+HOST_ARG0
        move.l  #CLIP_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .none
        cmp.l   #CLIP_MAX,d0
        bhi.s   .large
        bsr     sel_delete
        move.l  clip,a0
        bsr     ed_insert
        bra.s   .done
.large: move.l  #txt_toolarge,msg
.none:  bsr     beep
.done:  movem.l (sp)+,d0/a0
        rts

; Align Columns (Alt+L, the Text menu): the lines chosen, or all of them, put in Devpac's columns, as
; the Mac editor's Align Columns puts them (the host does it: HOST_ALIGNASM): labels at the start,
; instructions at 8, operands at 16, comments where most are. One step to undo; the cursor stays on
; its line
ed_align:
        movem.l d0-d6/a0-a1,-(sp)
        bsr     locked
        bne     .done
        moveq   #0,d3                           ; the lines: all of them …
        move.l  textlen,d5
        bsr     sel_range
        beq.s   .range
        move.l  text,a0                         ; … or those the choice is on: from its first's start
        move.l  d0,d3
.back:  tst.l   d3
        beq.s   .end
        cmp.b   #10,-1(a0,d3.l)
        beq.s   .end
        subq.l  #1,d3
        bra.s   .back
.end:   move.l  d1,d5                           ; to its last's end (one it ends at the start of: not)
        cmp.l   d3,d5
        bls.s   .on
        cmp.b   #10,-1(a0,d5.l)
        bne.s   .on
        subq.l  #1,d5
        bra.s   .cr
.on:    cmp.l   textlen,d5
        bhs.s   .cr
        cmp.b   #10,(a0,d5.l)
        beq.s   .cr
        addq.l  #1,d5
        bra.s   .on
.cr:    cmp.l   d3,d5                           ; (not its CR)
        bls.s   .range
        cmp.b   #13,-1(a0,d5.l)
        bne.s   .range
        subq.l  #1,d5
.range: move.l  d5,d4
        sub.l   d3,d4                           ; its bytes
        beq     .done
        move.l  d4,d1                           ; room for them aligned (spaces put in)
        add.l   d1,d1
        add.l   #4096,d1
        move.l  d1,d6
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .full
        move.l  d0,a1
        move.l  text,d0
        add.l   d3,d0
        move.l  d0,HOST+HOST_ARG0
        move.l  d4,HOST+HOST_ARG1
        move.l  a1,HOST+HOST_ARG2
        move.l  d6,HOST+HOST_ARG3
        move.l  #HOST_ALIGNASM,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d6
        bmi.s   .fail
        cmp.l   d1,d6
        bhi.s   .fail
        cmp.l   d4,d6                           ; as it was: nothing changed
        bne.s   .change
        move.l  text,a0
        add.l   d3,a0
        move.l  a1,-(sp)
        move.l  d4,d0
.same:  cmpm.b  (a0)+,(a1)+
        bne.s   .differ
        subq.l  #1,d0
        bne.s   .same
        move.l  (sp)+,a1
        move.l  #txt_alignedyet,msg
        bra.s   .free
.differ:
        move.l  (sp)+,a1
.change:
        move.l  cline,-(sp)                     ; (the cursor's line)
        moveq   #3,d1                           ; (one step to undo: taken out and put in)
        bsr     ed_group
        clr.w   hassel
        move.l  d3,d0
        move.l  d5,d1
        bsr     ed_delete
        move.l  a1,a0
        move.l  d6,d0
        bsr     ed_insert
        move.l  (sp)+,d0                        ; the cursor back on its line, at its start
        cmp.w   count,d0
        blo.s   .line
        move.w  count,d0
        subq.w  #1,d0
.line:  bsr     line_bounds
        bsr     set_cursor
        move.l  #txt_aligned,msg
        bra.s   .free
.fail:  bsr     beep
        move.l  #txt_toolarge,msg
.free:  move.l  a1,a0
        rom     ROM_MEMFREE
        bra.s   .done
.full:  bsr     beep
        move.l  #txt_toolarge,msg
.done:  movem.l (sp)+,d0-d6/a0-a1
        rts

; ── Small things ───────────────────────────────────────────────────────────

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

; The number D0 as D1 digits (leading zeros) at A1, A1 after them
digits: movem.l d0-d2,-(sp)
        add.l   d1,a1
        move.l  a1,-(sp)
        subq.w  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  (sp)+,a1
        movem.l (sp)+,d0-d2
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


; The keys the items of its menu at the pointer are (from M_UNDO on)
popup_keys:
        dc.w    KEY_Z,KEY_Z,KEY_X,KEY_C,KEY_V,KEY_A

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
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    0
        dc.l    0
        dc.w    M_ASSEMBLE
        dc.l    txt_m_assemble
        dc.w    M_RUN
        dc.l    txt_m_run
        dc.w    0
        dc.l    0
        dc.w    M_FIND
        dc.l    txt_m_find
        dc.w    M_NEXT
        dc.l    txt_m_next
        dc.w    M_PREV
        dc.l    txt_m_prev
        dc.w    M_GOTO
        dc.l    txt_m_goto
        dc.w    0
        dc.l    0
        dc.w    M_ALIGN
        dc.l    txt_m_align
        dc.w    -1

; Its menu at the pointer (APP_POPUP)
popup:  dc.w    M_UNDO
        dc.l    txt_m_undo
        dc.w    M_REDO
        dc.l    txt_m_redo
        dc.w    0
        dc.l    0
        dc.w    M_CUT
        dc.l    txt_m_cut
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    0
        dc.l    0
        dc.w    M_ALL
        dc.l    txt_m_all
        dc.w    M_FIND
        dc.l    txt_m_find
        dc.w    -1

txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_m_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_m_cut:      dc.b    "Cut",9,"Cmd+X",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_m_all:      dc.b    "Select All",9,"Cmd+A",0
txt_menu:       dc.b    "Text",0
txt_m_save:     dc.b    "Save",9,"Alt+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Alt+S",0
txt_saveas:     dc.b    "Save as:",0
txt_savehelp:   dc.b    "Return: save   Esc: not",0
txt_exists:     dc.b    "There is one: Return replaces it",0
txt_untitled:   dc.b    "untitled.txt",0
txt_untitled_path:
                dc.b    "/untitled.txt",0
txt_t_open:     dc.b    "Open a Text",0
txt_t_saveas:   dc.b    "Save the Text As",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_print:    dc.b    "Print",9,"Cmd+P",0
txt_noprinter:  dc.b    "No printer here",0
prn_head:       dc.b    27,"@",27,"E",0                 ; (its name bold at the top …
prn_title:      dc.b    27,"F",13,10,13,10,0            ; … a line under it)
prn_end:        dc.b    13,10,12,0                      ; (the page fed out)
txt_newname:    dc.b    "/untitled",0
txt_dottxt:     dc.b    ".txt",0
txt_m_assemble: dc.b    "Assemble",9,"Alt+A",0
txt_m_run:      dc.b    "Run",9,"Alt+X",0
txt_m_find:     dc.b    "Find",9,"Alt+F",0
txt_m_next:     dc.b    "Find Next",9,"Alt+N",0
txt_m_prev:     dc.b    "Find Previous",9,"Shift+Alt+N",0
txt_m_goto:     dc.b    "Go to Line",9,"Alt+G",0
txt_m_align:    dc.b    "Align Columns",9,"Alt+L",0
txt_aligned:    dc.b    "Columns aligned (Cmd+Z undoes it)",0
txt_alignedyet: dc.b    "The columns are aligned already",0
text_exts:      dc.b    "txt",0,"i",0,"inc",0,"md",0,"asm",0,0
txt_editor:     dc.b    "Editor",0
txt_star:       dc.b    " *",0
txt_line:       dc.b    "Line ",0
txt_col:        dc.b    ", column ",0
txt_find:       dc.b    "Find:",0
txt_goto:       dc.b    "Line:",0
txt_findhelp:   dc.b    "Return: next   Shift+Return: back   Esc: done",0
txt_gotohelp:   dc.b    "Return: go there   Esc: not",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_built:      dc.b    "Built",0
txt_cannotbuild:
                dc.b    "Could not be built",0
txt_notfound:   dc.b    "Not found",0
txt_toolarge:   dc.b    "Too large to be changed",0
txt_cut:        dc.b    "Only its first megabyte is here: not saved",0
txt_ask:        dc.b    "Save the changes before it closes?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
txt_bas:        dc.b    "bas"
        even
icon_pic:       incbin  "editor_icon.bin"

        bss

keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
prn_path:   ds.b    264                         ; a printout's path
text:       ds.l    1                           ; the text (in room) …
lines:      ds.l    1                           ; … where each line starts …
undo:       ds.l    1                           ; … its edits …
clip:       ds.l    1                           ; … and the clipboard pasted
textlen:    ds.l    1
scroll:     ds.l    1                           ; how far it is scrolled, pixels
cline:      ds.l    1                           ; the cursor: its line …
ccol:       ds.l    1                           ; … and its byte in it
anchor:     ds.l    1                           ; where choosing started
msg:        ds.l    1                           ; a message in the status line, or 0
ucur:       ds.l    1                           ; the end of the edits done …
utop:       ds.l    1                           ; … and of those undone, to be done again
frames:     ds.l    1
t0:         ds.l    1                           ; its last change: the cursor shows from then
repeat_at:  ds.l    1                           ; a held scroll bar: its next page
find_from:  ds.l    1                           ; where finding started
count:      ds.w    1                           ; its lines
cut:        ds.w    1                           ; only its first TEXT_MAX bytes read
goal:       ds.w    1                           ; the column up and down keep to
modified:   ds.w    1
crlf:       ds.w    1                           ; its lines end with CR LF
ro:         ds.w    1                           ; too large to be changed
hassel:     ds.w    1                           ; text chosen
ugroup:     ds.w    1                           ; the edit's number: one undo undoes all of it
utype:      ds.w    1                           ; what the last edit was (1 typing)
undoing:    ds.w    1
lit:        ds.w    1                           ; a line lit (an error's, one gone to), −1 none
win_w:      ds.w    1                           ; its contents' size
win_h:      ds.w    1
infront:    ds.w    1
blink:      ds.w    1
dragging:   ds.w    1                           ; the button held: 1 choosing, 2 the thumb, 3 pages
drag_dy:    ds.w    1
page_dir:   ds.w    1
bar:        ds.w    1                           ; the status line's field: 1 find, 2 a line, 3 a name, 0 none
        even
fcur:       ds.l    1                           ; its cursor: before its letter fcur (−1 its end)
replace:    ds.w    1                           ; the name is another file's: Return again replaces it
closing:    ds.w    1                           ; its name asked as it closes: closed once saved
new_path:   ds.b    PATH                        ; (the name to save as …
old_path:   ds.b    PATH                        ; … and its own, kept if that fails)
fresh:      ds.w    1                           ; its text all chosen: typing replaces it
find_len:   ds.w    1
asking:     ds.w    1                           ; closing: changes to be saved?
shown:      ds.w    1                           ; scrolled already, not to the cursor
title:      ds.b    PATH
name_buf:   ds.b    PATH
line_buf:   ds.b    PATH
num_buf:    ds.b    12
utf_buf:    ds.b    4
field:      ds.b    PATH+4
find_text:  ds.b    FIND_MAX+4
find_low:   ds.b    FIND_MAX+4
ind_buf:    ds.b    80
err_buf:    ds.b    96
build_msg:  ds.b    256
text_buf:   ds.b    TEXT_BUF
        even
room:       ds.l    1                           ; the last: APP_MEMORY bytes from here are its
