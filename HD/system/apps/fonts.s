; Fonts: NovaOS's font editor, an app (see the manual's Apps): a program's own bitmap font (an .n68f)
; drawn a letter at a time, as the editor's Graphics → Font Editor draws one, the same files: 8 × 8 as
; the ROM's console's, or proportional as NovaOS's, each letter its own width, up to 16 × 32.
;
; Its letters are in a grid at the left (a click chooses one, as does typing it; the arrows the one
; beside it, the wheel scrolls), the one chosen large at the right: a click draws, or rubs out where
; it starts on a pixel, dragged on; drawn past its width (its columns faded), a proportional letter
; grows. Its buttons: Narrower and Wider, Clear (Delete), Invert, Copy and Paste (Cmd+C, Cmd+V) one
; letter into another, and Undo (Cmd+Z). Under them a text is drawn with the font, as programs draw
; it (ROM_FONTTEXT). Its menu: New 8 × 8 (the ROM's to start from), New Proportional (NovaOS's: the
; letters it lacks for you to draw), Open (Cmd+O), Save (Cmd+S), Save As (Shift+Cmd+S), in the file
; sheet; a font double-clicked opens in it. Basic draws with one: FONT LOAD 1, "name.n68f" : FONT 1.
;
; In memory the font is as its file, but two bytes a row whatever its width (so a letter may grow
; past 8); saved, one a row when they all fit.
;
; A Calamus font of the Atari ST's (a .cfn: its letters are outlines) is opened too: the host makes
; it a bitmap font so many rows high (HOST_FONTREAD: 16 at first), a new one without a file, for
; its letters to be mended by hand and saved as an .n68f. Calamus Font Taller and Shorter in the
; menu (Cmd+Up, Cmd+Down) make it again from the .cfn a row higher or lower, 6 to 32; a letter
; wider than a font's 16 pixels is narrowed to them, and the status line says how many were.
;
; Build:  rmac -p -m68040 -i../../../sdk -o fonts.app fonts.s

        include "nova68.i"

W               equ     600                     ; its contents' size
H               equ     300
PATH            equ     192
FONT_MAX        equ     17000                   ; a font two bytes a row: 16 + 256 + 256 × 32 × 2, and some
UNDO_N          equ     12                      ; steps undone
STATUS_H        equ     16
COLS            equ     16                      ; the letters a row in the grid
GRID_X          equ     6
GRID_Y          equ     6
GRID_W          equ     292
PREV_Y          equ     (H-STATUS_H-46)         ; the text drawn with it, at the bottom
PREV_H          equ     40
GRID_H          equ     (PREV_Y-GRID_Y-8)
BIG_X           equ     312                     ; the letter chosen, large
BIG_Y           equ     26
BIG_W           equ     172
BIG_H           equ     (PREV_Y-BIG_Y-8)
BTN_X           equ     (W-100)                 ; its buttons, under each other
BTN_W           equ     92
BTN_H           equ     20
BTN_STEP        equ     24
BUTTONS         equ     7

M_NEW8          equ     1                       ; its menu
M_NEWPROP       equ     2
M_OPEN          equ     3
M_SAVE          equ     4
M_SAVEAS        equ     5
M_NARROW        equ     6                       ; … to M_NARROW+6: the buttons' (as B_… below)
M_TALLER        equ     13                      ; a Calamus font made again a row taller …
M_SHORTER       equ     14                      ; … or shorter
CFN_ROWS        equ     16                      ; a Calamus font's rows at first, and the fewest and most
CFN_MIN         equ     6
CFN_MAX         equ     32
B_NARROW        equ     0                       ; the buttons
B_WIDE          equ     1
B_CLEAR         equ     2
B_INVERT        equ     3
B_COPY          equ     4
B_PASTE         equ     5
B_UNDO          equ     6
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_RED           equ     19
C_GREY          equ     21
C_STRIPE        equ     26

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (UNDO_N+2)*FONT_MAX             ; after its BSS: the font, a file's bytes, the steps undone
        dc.l    font_exts                       ; the files it opens
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPK_GRAPHICS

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
redraw: bsr     make_title
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a font, closed ────────────────────────────────────────────

; Opened: its memory shared out, NovaOS's font to start from; started again (D1 = 1), the one it had
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,font
        add.l   #FONT_MAX,a0
        move.l  a0,fbuf
        add.l   #FONT_MAX,a0
        move.l  a0,undo_mem
        clr.w   drawing
        clr.w   has_clip
        clr.w   after_save
        move.w  #CFN_ROWS,cfn_rows
        moveq   #0,d0
        bsr     new_font
        tst.l   d7
        beq.s   .new
        tst.b   keep                            ; (started again: its font)
        beq.s   .new
        lea     keep,a0
        bsr     open_font
.new:   bra     redraw

; A font given: opened (not over changes not saved)
file:   tst.w   modified
        bne.s   .busy
        move.l  d1,a0
        bsr     open_font
        bra     redraw
.busy:  move.l  #txt_savefirst,msg
        bsr     beep
        bra     redraw

; Closing: changed and not saved, asked first
close:  tst.w   modified
        beq     none
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        lea     title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Save, 2 Don't Save, 3 Cancel
        cmp.l   #2,d0
        beq     none
        cmp.l   #1,d0
        bne.s   .stay
        tst.b   font_path                       ; saved, then closed
        beq.s   .sheet
        lea     font_path,a0
        bsr     save_font
        bne.s   .stay
        bra     none
.sheet: move.w  #1,after_save
        bsr     ask_save_as
.stay:  moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: a font with a file saved, the file kept to open again
leave:  tst.w   modified
        beq.s   .kept
        tst.b   font_path
        beq.s   .kept
        lea     font_path,a0
        bsr     save_font
.kept:  lea     font_path,a0
        lea     keep,a1
        bsr     copy
        bra     none

; ── The font: read, written, new ────────────────────────────────────────────

; A new font: D0 = 1 the ROM's 8 × 8, 0 NovaOS's proportional, read from system/fonts; no file
new_font:
        movem.l d0/a0,-(sp)
        lea     txt_tmpl_prop,a0
        tst.l   d0
        beq.s   .read
        lea     txt_tmpl_8x8,a0
.read:  bsr     read_font
        beq.s   .made
        move.l  fbuf,a0                         ; (not there: an empty 8 × 8)
        move.w  #(2048/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.l  fbuf,a0
        bsr     raw_font
        bsr     fresh
.made:  clr.b   font_path
        clr.b   cfn_path
        clr.w   modified
        move.l  #txt_new_prop,msg
        tst.l   (sp)
        beq.s   .done
        move.l  #txt_new_8x8,msg
.done:  movem.l (sp)+,d0/a0
        rts

; The font A0 (a path from the drive's top) opened → Z set if it was
open_font:
        movem.l a0-a1,-(sp)
        clr.w   was_cfn
        bsr     read_font
        bne.s   .no
        tst.w   was_cfn                         ; made of a Calamus font: a new one without a file, the
        bne.s   .calamus                        ;   .cfn kept to make it again
        clr.b   cfn_path
        movem.l (sp),a0-a1
        lea     font_path,a1
        bsr     copy
        clr.w   modified
        clr.l   msg
        movem.l (sp)+,a0-a1
        cmp.w   d0,d0                           ; (Z set)
        rts
.calamus:
        clr.b   font_path
        clr.w   modified
        bsr     say_calamus
        movem.l (sp)+,a0-a1
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,a0-a1
        rts

; The status line says what the Calamus font became: "TIME__50.CFN, 16 rows (Cmd+Up taller,
; Cmd+Down shorter): 3 letters narrowed to 16 pixels"
say_calamus:
        movem.l d0/a0-a1,-(sp)
        lea     cfn_path,a0
        bsr     last_part
        lea     cfn_msg,a1
        bsr     append
        lea     txt_cfn_comma,a0
        bsr     append
        moveq   #0,d0
        move.w  cfn_rows,d0
        bsr     put_num
        lea     txt_cfn_keys,a0
        bsr     append
        moveq   #0,d0
        move.w  cfn_narrow,d0
        beq.s   .said
        lea     txt_cfn_colon,a0
        bsr     append
        bsr     put_num
        lea     txt_cfn_narrow,a0
        cmp.w   #1,d0
        bne.s   .many
        lea     txt_cfn_narrow1,a0
.many:  bsr     append
.said:  clr.b   (a1)
        move.l  #cfn_msg,msg
        movem.l (sp)+,d0/a0-a1
        rts

; The file A0 read into the font: an .n68f, or 2048 bytes of 8 × 8 (an Atari ST's, a PC's), made
; two bytes a row, or a Calamus font, made an .n68f of cfn_rows rows by the host (was_cfn set, its
; path kept) → Z set if it was (else msg says why, and the font as it was)
read_font:
        movem.l d0-d6/a0-a2,-(sp)
        move.l  fbuf,a1
        move.l  #FONT_MAX,d1
        rom     ROM_LOAD
        move.l  #txt_notfont,msg
        tst.l   d0
        ble     .no
        move.l  fbuf,a0
        cmp.l   #'CALA',(a0)                    ; a Calamus font ("CALAMUSCFN"): its outlines filled by
        bne.s   .own                            ;   the host (HOST_FONTREAD)
        cmp.l   #'MUSC',4(a0)
        bne.s   .own
        move.l  28(sp),a0                       ; (its path, as it was given)
        lea     cfn_path,a1
        cmp.l   a0,a1
        beq.s   .kept
        bsr     copy
.kept:  move.l  #cfn_path,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #FONT_MAX,HOST+HOST_ARG2
        moveq   #0,d0
        move.w  cfn_rows,d0
        move.l  d0,HOST+HOST_ARG3
        move.l  #HOST_FONTREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     .nocfn
        move.l  d0,d1                           ; (above its length: the letters narrowed)
        swap    d1
        move.w  d1,cfn_narrow
        and.l   #$FFFF,d0
        move.w  #1,was_cfn
        move.l  fbuf,a0
        bra.s   .n68f
.own:   cmp.l   #2048,d0                        ; 8 × 8 without a header
        bne.s   .n68f
        cmp.l   #'N68F',(a0)
        bne     .raw
.n68f:  move.l  d0,d6                           ; (its length)
        cmp.l   #FNT_WIDTHS,d6
        blo     .no
        cmp.l   #'N68F',(a0)
        bne     .no
        move.w  FNT_H(a0),d0
        beq     .no
        cmp.w   #32,d0
        bhi     .no
        move.w  FNT_RB(a0),d1
        beq     .no
        cmp.w   #2,d1
        bhi     .no
        moveq   #0,d2
        move.w  FNT_COUNT(a0),d2
        beq     .no
        moveq   #0,d3
        move.w  FNT_FIRST(a0),d3
        add.l   d2,d3
        cmp.l   #256,d3
        bhi     .no
        cmp.w   #16,FNT_FIXED(a0)
        bhi     .no
        move.l  d2,d3                           ; its rows: after the widths (even) …
        addq.l  #1,d3
        and.l   #$FFFE,d3
        add.l   #FNT_WIDTHS,d3
        move.l  d2,d4                           ; … so many bytes
        mulu.w  d0,d4
        mulu.w  d1,d4
        add.l   d3,d4
        cmp.l   d6,d4
        bhi     .no
        move.l  font,a1                         ; into the font: its header and widths as they are …
        move.l  d3,d4
        subq.l  #1,d4
.head:  move.b  (a0)+,(a1)+
        dbf     d4,.head
        move.l  font,a2
        move.w  #2,FNT_RB(a2)
        move.l  d2,d4                           ; … its rows two bytes each
        mulu.w  d0,d4
        subq.l  #1,d4
.row:   cmp.w   #2,d1
        beq.s   .two
        move.b  (a0)+,(a1)+
        clr.b   (a1)+
        bra.s   .next
.two:   move.b  (a0)+,(a1)+
        move.b  (a0)+,(a1)+
.next:  subq.l  #1,d4
        bpl.s   .row
        bra.s   .read
.raw:   bsr     raw_font
.read:  bsr     fresh
        clr.l   msg
        movem.l (sp)+,d0-d6/a0-a2
        cmp.w   d0,d0                           ; (Z set)
        rts
.nocfn: clr.b   cfn_path
.no:    bsr     beep
        movem.l (sp)+,d0-d6/a0-a2
        moveq   #1,d0                           ; (Z clear)
        rts

; 2048 bytes at A0, 256 letters 8 × 8 (as the ROM's console's), made the font
raw_font:
        movem.l d4/a0-a2,-(sp)
        move.l  font,a1
        move.l  #'N68F',(a1)
        move.w  #8,FNT_H(a1)
        move.w  #2,FNT_RB(a1)
        clr.w   FNT_FIRST(a1)
        move.w  #256,FNT_COUNT(a1)
        move.w  #8,FNT_FIXED(a1)
        clr.w   FNT_SPACE(a1)
        lea     FNT_WIDTHS(a1),a2
        move.w  #255,d4
.w8:    move.b  #8,(a2)+
        dbf     d4,.w8
        move.w  #2047,d4
.r8:    move.b  (a0)+,(a2)+
        clr.b   (a2)+
        dbf     d4,.r8
        movem.l (sp)+,d4/a0-a2
        rts

; A font just read: its rows found, 'A' chosen (or its first), nothing to undo
fresh:  movem.l d0-d1/a0,-(sp)
        move.l  font,a0
        moveq   #0,d0
        move.w  FNT_COUNT(a0),d0
        addq.l  #1,d0
        and.l   #$FFFE,d0
        add.l   #FNT_WIDTHS,d0
        move.l  d0,rows_off
        moveq   #'A',d0
        sub.w   FNT_FIRST(a0),d0
        bmi.s   .first
        cmp.w   FNT_COUNT(a0),d0
        blo.s   .chosen
.first: moveq   #0,d0
.chosen:
        move.w  d0,chosen
        clr.w   ucount
        clr.w   ubase
        bsr     show_chosen
        movem.l (sp)+,d0-d1/a0
        rts

; The font saved as the file A0: one byte a row if every letter is 8 wide or less → Z set if it was
save_font:
        movem.l d0-d6/a0-a2,-(sp)
        move.l  font,a1
        moveq   #0,d5                           ; its widest
        moveq   #0,d2
        move.w  FNT_COUNT(a1),d2
        move.w  FNT_FIXED(a1),d5
        bne.s   .rb
        lea     FNT_WIDTHS(a1),a2
        move.l  d2,d4
        subq.l  #1,d4
.widest:
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.l   d5,d0
        bls.s   .less
        move.l  d0,d5
.less:  dbf     d4,.widest
.rb:    moveq   #1,d6                           ; bytes a row in the file
        cmp.l   #8,d5
        bls.s   .made
        moveq   #2,d6
.made:  move.l  fbuf,a2                         ; its header and widths …
        move.l  rows_off,d4
        subq.l  #1,d4
.head:  move.b  (a1)+,(a2)+
        dbf     d4,.head
        move.l  fbuf,a0
        move.w  d6,FNT_RB(a0)
        move.l  font,a1                         ; … its rows
        add.l   rows_off,a1
        move.l  font,a0
        move.l  d2,d4
        mulu.w  FNT_H(a0),d4
        subq.l  #1,d4
.row:   move.b  (a1)+,(a2)+
        cmp.w   #2,d6
        bne.s   .one
        move.b  (a1)+,(a2)+
        bra.s   .next
.one:   addq.l  #1,a1
.next:  subq.l  #1,d4
        bpl.s   .row
        move.l  a2,d4                           ; its length
        sub.l   fbuf,d4
        move.l  28(sp),a0                       ; (its path: A0 as it came)
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d0,d2
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   d4,d2
        bne.s   .fail
        move.l  28(sp),a0
        lea     font_path,a1
        cmp.l   a0,a1
        beq.s   .same
        bsr     copy
.same:  clr.w   modified
        move.l  #txt_saved,msg
        movem.l (sp)+,d0-d6/a0-a2
        cmp.w   d0,d0                           ; (Z set)
        rts
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        movem.l (sp)+,d0-d6/a0-a2
        moveq   #1,d0
        rts

; ── A letter ────────────────────────────────────────────────────────────────

; Letter D0 (its place, from 0) → A0 = its rows (two bytes each), D1 = its width
letter: move.l  d2,-(sp)
        move.l  font,a0
        moveq   #0,d1
        move.w  FNT_FIXED(a0),d1
        bne.s   .rows
        move.b  FNT_WIDTHS(a0,d0.w),d1
.rows:  moveq   #0,d2
        move.w  d0,d2
        mulu.w  FNT_H(a0),d2
        add.l   d2,d2
        add.l   rows_off,d2
        add.l   d2,a0
        move.l  (sp)+,d2
        rts

; Letter D0's width made D1 (a proportional font's; what is past it rubbed out)
set_width:
        movem.l d0-d3/a0,-(sp)
        move.l  font,a0
        tst.w   FNT_FIXED(a0)
        bne.s   .done
        move.b  d1,FNT_WIDTHS(a0,d0.w)
        move.w  FNT_H(a0),d3
        bsr     letter
        moveq   #-1,d2                          ; (the columns kept)
        lsr.w   d1,d2
        not.w   d2
        tst.w   d1
        bne.s   .rub
        moveq   #0,d2
.rub:   subq.w  #1,d3
.row:   and.w   d2,(a0)+
        dbf     d3,.row
.done:  movem.l (sp)+,d0-d3/a0
        rts

; The pixel D1, D2 of the letter chosen → Z clear if it is drawn
pixel:  movem.l d0-d3/a0,-(sp)
        move.l  d1,d3
        move.w  chosen,d0
        bsr     letter
        move.w  (a0,d2.w*2),d0
        moveq   #15,d1                          ; (its column: bit 15 the leftmost)
        sub.w   d3,d1
        btst    d1,d0
        movem.l (sp)+,d0-d3/a0                  ; (the flags kept)
        rts

; The pixel D1, D2 of the letter chosen set (D0 = 1) or rubbed out (0); drawn past a proportional
; letter's width, it grows
set_pixel:
        movem.l d0-d5/a0,-(sp)
        move.l  d0,d4                           ; (set, or not)
        move.w  d1,d3                           ; (its column …
        move.w  d2,d5                           ; … and row)
        move.w  chosen,d0
        bsr     letter
        add.w   d5,d5
        move.w  (a0,d5.w),d2
        moveq   #15,d0
        sub.w   d3,d0
        tst.l   d4
        beq.s   .rub
        bset    d0,d2
        move.w  d2,(a0,d5.w)
        move.l  font,a0                         ; drawn past a proportional letter: it grows
        tst.w   FNT_FIXED(a0)
        bne.s   .done
        cmp.w   d3,d1
        bhi.s   .done
        addq.w  #1,d3
        move.w  chosen,d0
        move.b  d3,FNT_WIDTHS(a0,d0.w)
        bra.s   .done
.rub:   bclr    d0,d2
        move.w  d2,(a0,d5.w)
.done:  move.w  #1,modified
        movem.l (sp)+,d0-d5/a0
        rts

; Its columns shown large: its width, and a few past it (a proportional one, drawn there, grows) →
; D0; the size of a pixel there → D1
big_size:
        movem.l d2-d3/a0,-(sp)
        move.w  chosen,d0
        bsr     letter
        move.l  font,a0
        move.l  d1,d0
        tst.w   FNT_FIXED(a0)
        bne.s   .zoom
        addq.l  #3,d0
        cmp.l   #8,d0
        bhs.s   .most
        moveq   #8,d0
.most:  cmp.l   #16,d0
        bls.s   .zoom
        moveq   #16,d0
.zoom:  move.l  #BIG_W,d1                       ; as large as fits
        divu.w  d0,d1
        and.l   #$FFFF,d1
        move.l  #BIG_H,d2
        divu.w  FNT_H(a0),d2
        and.l   #$FFFF,d2
        cmp.l   d1,d2
        bhs.s   .fit
        move.l  d2,d1
.fit:   cmp.l   #24,d1
        bls.s   .done
        moveq   #24,d1
.done:  movem.l (sp)+,d2-d3/a0
        rts

; The letter chosen, as its name, its code and its width say it, into said
show_chosen:
        movem.l d0-d2/a0-a1,-(sp)
        lea     said,a1
        move.b  #'"',(a1)+
        move.l  font,a0
        moveq   #0,d0
        move.w  chosen,d0
        add.w   FNT_FIRST(a0),d0
        move.l  d0,d2
        bsr     put_utf8
        move.b  #'"',(a1)+
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.b  #'$',(a1)+
        move.l  d2,d0
        lsr.b   #4,d0
        bsr     put_hex
        move.l  d2,d0
        bsr     put_hex
        move.b  #' ',(a1)+
        move.b  #'(',(a1)+
        move.l  d2,d0
        bsr     put_num
        move.b  #')',(a1)+
        move.b  #',',(a1)+
        move.b  #' ',(a1)+
        move.w  chosen,d0
        bsr     letter
        lea     txt_missing,a0
        tst.l   d1
        beq.s   .say
        move.l  d1,d0
        bsr     put_num
        lea     txt_wide,a0
.say:   bsr     append
        movem.l (sp)+,d0-d2/a0-a1
        rts

; ── Changes, undone ─────────────────────────────────────────────────────────

; The font as it is kept, to be undone
remember:
        movem.l d0-d1/a0-a1,-(sp)
        moveq   #0,d0
        move.w  ubase,d0
        add.w   ucount,d0
        divu.w  #UNDO_N,d0
        swap    d0                              ; (the slot after the last)
        and.l   #$FFFF,d0
        cmp.w   #UNDO_N,ucount
        blo.s   .room
        addq.w  #1,ubase                        ; (full: the oldest let go)
        cmp.w   #UNDO_N,ubase
        blo.s   .slot
        clr.w   ubase
        bra.s   .slot
.room:  addq.w  #1,ucount
.slot:  lea     uchosen,a0
        move.w  chosen,(a0,d0.w*2)
        move.l  d0,d1
        mulu.l  #FONT_MAX,d1
        move.l  undo_mem,a1
        add.l   d1,a1
        move.l  font,a0
        move.w  #(FONT_MAX/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The step before back
undo:   movem.l d0-d1/a0-a1,-(sp)
        tst.w   ucount
        beq.s   .none
        subq.w  #1,ucount
        moveq   #0,d0
        move.w  ubase,d0
        add.w   ucount,d0
        divu.w  #UNDO_N,d0
        swap    d0
        and.l   #$FFFF,d0
        lea     uchosen,a0
        move.w  (a0,d0.w*2),chosen
        move.l  d0,d1
        mulu.l  #FONT_MAX,d1
        move.l  undo_mem,a0
        add.l   d1,a0
        move.l  font,a1
        move.w  #(FONT_MAX/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  #1,modified
        bsr     show_chosen
        movem.l (sp)+,d0-d1/a0-a1
        rts
.none:  bsr     beep
        movem.l (sp)+,d0-d1/a0-a1
        rts

; A button's change (D0 = B_…), as one step to undo
button: movem.l d0-d3/a0-a1,-(sp)
        cmp.w   #B_UNDO,d0
        bne.s   .notundo
        bsr     undo
        bra     .done
.notundo:
        cmp.w   #B_COPY,d0
        bne.s   .notcopy
        move.w  chosen,d0                       ; (its width and rows kept)
        bsr     letter
        move.w  d1,clip_w
        lea     clip_rows,a1
        moveq   #31,d2
.cp:    move.w  (a0)+,(a1)+
        dbf     d2,.cp
        move.w  #1,has_clip
        move.l  #txt_copied,msg
        bra     .done
.notcopy:
        cmp.w   #B_PASTE,d0
        bne.s   .change
        tst.w   has_clip
        beq     .beep
.change:
        move.l  d0,-(sp)
        bsr     remember
        move.l  (sp)+,d3
        move.l  font,a1
        move.w  FNT_H(a1),d2
        subq.w  #1,d2                           ; (its rows, less one)
        move.w  chosen,d0
        bsr     letter
        cmp.w   #B_NARROW,d3
        bne.s   .notnarrow
        tst.w   FNT_FIXED(a1)
        bne     .beep
        tst.l   d1
        beq     .beep
        subq.l  #1,d1
        bsr     set_width
        bra.s   .changed
.notnarrow:
        cmp.w   #B_WIDE,d3
        bne.s   .notwide
        tst.w   FNT_FIXED(a1)
        bne     .beep
        cmp.l   #16,d1
        bhs     .beep
        addq.l  #1,d1
        bsr     set_width
        bra.s   .changed
.notwide:
        cmp.w   #B_CLEAR,d3
        bne.s   .notclear
.clr:   clr.w   (a0)+
        dbf     d2,.clr
        bra.s   .changed
.notclear:
        cmp.w   #B_INVERT,d3
        bne.s   .paste
        moveq   #-1,d0                          ; (its columns)
        lsr.w   d1,d0
        not.w   d0
.inv:   eor.w   d0,(a0)+
        dbf     d2,.inv
        bra.s   .changed
.paste: lea     clip_rows,a1
.ps:    move.w  (a1)+,(a0)+
        dbf     d2,.ps
        move.w  chosen,d0
        move.w  clip_w,d1
        move.l  font,a0
        tst.w   FNT_FIXED(a0)
        bne.s   .changed
        move.b  d1,FNT_WIDTHS(a0,d0.w)
.changed:
        move.w  #1,modified
        bsr     show_chosen
        bra.s   .done
.beep:  bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; ── Choosing ────────────────────────────────────────────────────────────────

; Letter D0 (its place; one outside the font: not) chosen, the grid scrolled to show it
choose: movem.l d0-d2/a0,-(sp)
        move.l  font,a0
        tst.w   d0
        bmi.s   .done
        cmp.w   FNT_COUNT(a0),d0
        bhs.s   .done
        move.w  d0,chosen
        bsr     cell_size                       ; → D1, D2: a cell
        moveq   #0,d0
        move.w  chosen,d0
        divu.w  #COLS,d0                        ; (its row)
        cmp.w   grid_top,d0
        bhs.s   .below
        move.w  d0,grid_top
        bra.s   .shown
.below: move.l  #GRID_H,d1
        divu.w  d2,d1                           ; (the rows seen)
        move.w  grid_top,d2
        add.w   d1,d2
        cmp.w   d2,d0
        blo.s   .shown
        sub.w   d1,d0
        addq.w  #1,d0
        move.w  d0,grid_top
.shown: bsr     show_chosen
.done:  movem.l (sp)+,d0-d2/a0
        rts

; A cell of the grid → D1 its width (its widest letter, 4 at least, and a pixel round it), D2 its height
cell_size:
        movem.l d0/d3/a0-a1,-(sp)
        move.l  font,a0
        moveq   #0,d1
        move.w  FNT_FIXED(a0),d1
        bne.s   .h
        lea     FNT_WIDTHS(a0),a1
        move.w  FNT_COUNT(a0),d0
        subq.w  #1,d0
.widest:
        moveq   #0,d3
        move.b  (a1)+,d3
        cmp.l   d1,d3
        bls.s   .less
        move.l  d3,d1
.less:  dbf     d0,.widest
.h:     cmp.l   #4,d1
        bhs.s   .wide
        moveq   #4,d1
.wide:  addq.l  #2,d1
        moveq   #0,d2
        move.w  FNT_H(a0),d2
        addq.l  #2,d2
        movem.l (sp)+,d0/d3/a0-a1
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   bsr     draw_grid
        bsr     draw_big
        bsr     draw_buttons
        bsr     draw_preview
        bsr     draw_status
        bra     none

; The letters, COLS a row, each in its cell from grid_top's row on
draw_grid:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #GRID_X-1,d1                    ; its ground and edge
        moveq   #GRID_Y-1,d2
        move.l  #GRID_W+2,d3
        move.l  #GRID_H+2,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFRAME
        moveq   #GRID_X,d1
        moveq   #GRID_Y,d2
        move.l  #GRID_W,d3
        move.l  #GRID_H,d4
        moveq   #C_GREY,d5
        rom     ROM_GFXFILL
        moveq   #GRID_X,d1                      ; (cut to it)
        moveq   #GRID_Y,d2
        move.l  #GRID_X+GRID_W,d3
        move.l  #GRID_Y+GRID_H,d4
        rom     ROM_GFXCLIP
        bsr     cell_size
        move.l  d1,d6                           ; (a cell's width …
        move.l  d2,d7                           ; … and height)
        moveq   #0,d0                           ; each letter from the top row's first
        move.w  grid_top,d0
        mulu.w  #COLS,d0
.cell:  move.l  font,a0
        cmp.w   FNT_COUNT(a0),d0
        bhs     .done
        move.l  d0,d1                           ; its place
        divu.w  #COLS,d1
        moveq   #0,d2
        move.w  d1,d2
        sub.w   grid_top,d2
        mulu.w  d7,d2
        add.l   #GRID_Y,d2
        cmp.l   #GRID_Y+GRID_H,d2
        bhs     .done
        swap    d1
        and.l   #$FFFF,d1
        mulu.w  d6,d1
        addq.l  #GRID_X,d1
        movem.l d0-d2,-(sp)
        move.l  d6,d3                           ; its ground white (one not drawn yet: the grid's grey)
        move.l  d7,d4
        moveq   #C_WHITE,d5
        move.l  d0,-(sp)
        bsr     letter
        move.l  (sp)+,d0
        move.l  d1,-(sp)
        movem.l 4(sp),d0-d2
        tst.l   (sp)
        beq.s   .chosen
        rom     ROM_GFXFILL
.chosen:
        movem.l 4(sp),d0-d2
        cmp.w   chosen,d0                       ; the one chosen: framed
        bne.s   .shown
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
.shown: tst.l   (sp)+                           ; (not drawn yet: no letter, not its ?)
        beq.s   .skip
        movem.l (sp),d0-d2
        move.l  font,a1
        add.w   FNT_FIRST(a1),d0                ; its letter, as programs draw it
        lea     glyph_buf,a1
        bsr     put_utf8
        clr.b   (a1)
        lea     glyph_buf,a0
        move.l  font,a1
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_FONTTEXT
.skip:  movem.l (sp)+,d0-d2
        addq.l  #1,d0
        bra     .cell
.done:  moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The letter chosen, large: a square for each of its pixels (past its width faded), what it is above
draw_big:
        movem.l d0-d7/a0,-(sp)
        lea     said,a0
        move.l  #BIG_X,d1
        moveq   #8,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     big_size
        move.l  d0,d6                           ; (its columns shown …
        move.l  d1,d7                           ; … and a pixel's size)
        move.w  chosen,d0
        bsr     letter
        move.w  d1,big_w
        moveq   #0,d2                           ; each row …
.row:   move.l  font,a0
        cmp.w   FNT_H(a0),d2
        bhs     .edge
        moveq   #0,d1                           ; … each column
.col:   cmp.l   d6,d1
        bhs.s   .nextrow
        movem.l d1-d2,-(sp)
        bsr     pixel
        sne     d0
        moveq   #C_WHITE,d5                     ; (in it white, or ink; past it grey, or red)
        cmp.w   big_w,d1
        blo.s   .in
        moveq   #C_GREY,d5
.in:    tst.b   d0
        beq.s   .put
        moveq   #C_TEXT,d5
        cmp.w   big_w,d1
        blo.s   .put
        moveq   #C_RED,d5
.put:   mulu.w  d7,d1
        add.l   #BIG_X,d1
        mulu.w  d7,d2
        add.l   #BIG_Y,d2
        move.l  d7,d3
        move.l  d7,d4
        cmp.l   #4,d7                           ; (a line between them)
        blo.s   .fill
        subq.l  #1,d3
        subq.l  #1,d4
.fill:  rom     ROM_GFXFILL
        movem.l (sp)+,d1-d2
        addq.l  #1,d1
        bra.s   .col
.nextrow:
        addq.l  #1,d2
        bra.s   .row
.edge:  move.l  #BIG_X-1,d1                     ; its edge
        moveq   #BIG_Y-1,d2
        move.l  d6,d3
        mulu.w  d7,d3
        addq.l  #1,d3
        move.l  font,a0
        moveq   #0,d4
        move.w  FNT_H(a0),d4
        mulu.w  d7,d4
        addq.l  #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFRAME
        movem.l (sp)+,d0-d7/a0
        rts

; Its buttons, under each other at the right
draw_buttons:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7
.btn:   move.l  d7,d0
        bsr     button_box
        lea     button_names,a0
        move.l  (a0,d7.w*4),a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        addq.l  #1,d7
        cmp.l   #BUTTONS,d7
        blo.s   .btn
        movem.l (sp)+,d0-d7/a0
        rts

; Button D0's place → D1, D2, D3, D4
button_box:
        move.l  #BTN_X,d1
        move.l  d0,d2
        mulu.w  #BTN_STEP,d2
        add.l   #BIG_Y,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        rts

; A text drawn with the font at the bottom, as programs draw it
draw_preview:
        movem.l d0-d5/a0-a1,-(sp)
        moveq   #GRID_X-1,d1
        move.l  #PREV_Y-1,d2
        move.l  #W-(2*GRID_X)+2,d3
        moveq   #PREV_H+2,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFRAME
        moveq   #GRID_X,d1
        move.l  #PREV_Y,d2
        move.l  #W-(2*GRID_X),d3
        moveq   #PREV_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #GRID_X,d1                      ; (cut to it)
        move.l  #PREV_Y,d2
        move.l  #W-GRID_X,d3
        move.l  #PREV_Y+PREV_H,d4
        rom     ROM_GFXCLIP
        lea     txt_sample,a0
        move.l  font,a1
        moveq   #GRID_X+4,d1
        move.l  #PREV_Y+4,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_FONTTEXT
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d5/a0-a1
        rts

; The status line: a message, or what the font is
draw_status:
        movem.l d0-d5/a0-a1,-(sp)
        moveq   #0,d1
        move.l  #H-STATUS_H,d2
        move.l  #W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        move.l  msg,d0
        bne.s   .msg
        lea     line_buf,a1                     ; "Proportional, 10 rows, 224 letters"
        move.l  font,a0
        tst.w   FNT_FIXED(a0)
        bne.s   .fixed
        lea     txt_prop,a0
        bra.s   .kind
.fixed: lea     txt_fixed,a0
.kind:  bsr     append
        move.l  font,a0
        moveq   #0,d0
        move.w  FNT_H(a0),d0
        bsr     put_num
        lea     txt_rows,a0
        bsr     append
        move.l  font,a0
        moveq   #0,d0
        move.w  FNT_COUNT(a0),d0
        bsr     put_num
        lea     txt_letters,a0
        bsr     append
        clr.b   (a1)
        lea     line_buf,a0
        bra.s   .put
.msg:   move.l  d0,a0
.put:   moveq   #8,d1
        move.l  #H-STATUS_H+3,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d5/a0-a1
        rts

; ── Pressed, dragged, keys, the wheel ───────────────────────────────────────

press:  move.l  d1,d5                           ; (the point, for ROM_GUIHIT)
        move.l  d2,d6
        clr.l   msg
        clr.w   drawing
        moveq   #0,d7                           ; its buttons
.btn:   move.l  d7,d0
        bsr     button_box
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nextbtn
        move.l  d7,d0
        bsr     button
        bra     redraw
.nextbtn:
        addq.l  #1,d7
        cmp.l   #BUTTONS,d7
        blo.s   .btn
        bsr     big_at                          ; the letter large: drawn on
        bmi.s   .grid
        bsr     remember
        bsr     pixel
        seq     d0                              ; (on a pixel: rubbing out)
        and.l   #1,d0
        move.w  d0,drawing
        addq.w  #1,drawing                      ; (1 rubbing out, 2 drawing)
        bsr     set_pixel
        bsr     show_chosen
        bra     redraw
.grid:  moveq   #GRID_X,d1                      ; the grid: a letter chosen
        moveq   #GRID_Y,d2
        move.l  #GRID_W,d3
        move.l  #GRID_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        bsr     cell_size
        move.l  d5,d0
        sub.l   #GRID_X,d0
        divu.w  d1,d0
        and.l   #$FFFF,d0
        cmp.l   #COLS,d0
        bhs     none
        move.l  d6,d3
        sub.l   #GRID_Y,d3
        divu.w  d2,d3
        and.l   #$FFFF,d3
        add.w   grid_top,d3
        mulu.w  #COLS,d3
        add.l   d3,d0
        bsr     choose
        bra     redraw

; The point D5, D6 on the letter large → D1, D2 its pixel (N clear), or N set
big_at: movem.l d0/d3/a0,-(sp)
        bsr     big_size                        ; → D0 columns, D1 a pixel's size
        move.l  d1,d3
        move.l  d5,d1
        sub.l   #BIG_X,d1
        bmi.s   .out
        divu.w  d3,d1
        and.l   #$FFFF,d1
        cmp.l   d0,d1
        bhs.s   .out
        move.l  d6,d2
        sub.l   #BIG_Y,d2
        bmi.s   .out
        divu.w  d3,d2
        and.l   #$FFFF,d2
        move.l  font,a0
        cmp.w   FNT_H(a0),d2
        bhs.s   .out
        movem.l (sp)+,d0/d3/a0
        tst.l   d1                              ; (N clear)
        rts
.out:   movem.l (sp)+,d0/d3/a0
        moveq   #-1,d1                          ; (N set)
        rts

; Dragged on the letter large: drawing (or rubbing out) on
drag:   tst.w   drawing
        beq     none
        btst    #0,INP+INP_MOUSE_BTN+1          ; (let go: done)
        bne.s   .held
        clr.w   drawing
        bra     none
.held:  move.l  d1,d5
        move.l  d2,d6
        bsr     big_at
        bmi     none
        moveq   #0,d0
        move.w  drawing,d0
        subq.w  #1,d0
        bsr     set_pixel
        bsr     show_chosen
        bra     redraw

; A character typed: its letter chosen; the arrows, Delete; with Cmd: Z, S, O, C, V
key:    clr.l   msg
        btst    #3,d3
        bne     .cmd
        tst.l   d1
        beq.s   .keys
        cmp.l   #255,d1                         ; a letter: chosen, if the font has it
        bhi     none
        move.l  d1,d0
        move.l  font,a0
        sub.w   FNT_FIRST(a0),d0
        bmi     none
        bsr     choose
        bra     redraw
.keys:  move.w  chosen,d0
        cmp.w   #KEY_LEFT,d2
        bne.s   .notleft
        subq.w  #1,d0
        bra.s   .move
.notleft:
        cmp.w   #KEY_RIGHT,d2
        bne.s   .notright
        addq.w  #1,d0
        bra.s   .move
.notright:
        cmp.w   #KEY_UP,d2
        bne.s   .notup
        sub.w   #COLS,d0
        bra.s   .move
.notup: cmp.w   #KEY_DOWN,d2
        bne.s   .notdown
        add.w   #COLS,d0
.move:  bsr     choose
        bra     redraw
.notdown:
        cmp.w   #KEY_DELETE,d2
        beq.s   .clear
        cmp.w   #KEY_BACKSPACE,d2
        bne     none
.clear: moveq   #B_CLEAR,d0
        bsr     button
        bra     redraw
.cmd:   tst.l   d1                              ; (Cmd and a letter: as its key)
        beq.s   .cmdkey
        move.l  d1,d0
        or.b    #$20,d0
        moveq   #KEY_Z,d2
        cmp.b   #'z',d0
        beq.s   .cmdkey
        moveq   #KEY_S,d2
        cmp.b   #'s',d0
        beq.s   .cmdkey
        moveq   #KEY_O,d2
        cmp.b   #'o',d0
        beq.s   .cmdkey
        moveq   #KEY_C,d2
        cmp.b   #'c',d0
        beq.s   .cmdkey
        moveq   #KEY_V,d2
        cmp.b   #'v',d0
        bne     none
.cmdkey:
        moveq   #M_TALLER,d1                    ; Cmd+Up, Cmd+Down: a Calamus font taller, shorter
        cmp.w   #KEY_UP,d2
        beq     menu_chosen
        moveq   #M_SHORTER,d1
        cmp.w   #KEY_DOWN,d2
        beq     menu_chosen
        moveq   #B_UNDO,d0
        cmp.w   #KEY_Z,d2
        beq.s   .btn
        moveq   #B_COPY,d0
        cmp.w   #KEY_C,d2
        beq.s   .btn
        moveq   #B_PASTE,d0
        cmp.w   #KEY_V,d2
        beq.s   .btn
        moveq   #M_OPEN,d1
        cmp.w   #KEY_O,d2
        beq     menu_chosen
        cmp.w   #KEY_S,d2
        bne     none
        moveq   #M_SAVE,d1
        btst    #0,d3                           ; (Shift: as)
        beq     menu_chosen
        moveq   #M_SAVEAS,d1
        bra     menu_chosen
.btn:   bsr     button
        bra     redraw

; The wheel: the grid scrolled
wheel:  move.w  grid_top,d0
        add.w   d1,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.l  font,a0
        moveq   #0,d1
        move.w  FNT_COUNT(a0),d1
        add.l   #COLS-1,d1
        divu.w  #COLS,d1
        subq.w  #1,d1                           ; (its last row)
        cmp.w   d1,d0
        bls.s   .set
        move.w  d1,d0
.set:   move.w  d0,grid_top
        bra     redraw

; ── The menu, the file sheet ────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        moveq   #1,d2                           ; a Calamus font made again, a row taller or shorter
        cmp.w   #M_TALLER,d1
        beq.s   .again
        moveq   #-1,d2
        cmp.w   #M_SHORTER,d1
        beq.s   .again
        cmp.w   #M_NARROW,d1                    ; the buttons'
        blo.s   .file
        move.w  d1,d0
        sub.w   #M_NARROW,d0
        cmp.w   #BUTTONS,d0
        bhs     none
        bsr     button
        bra     redraw
.file:  cmp.w   #M_NEW8,d1
        beq.s   .new
        cmp.w   #M_NEWPROP,d1
        beq.s   .new
        cmp.w   #M_OPEN,d1
        beq     .open
        cmp.w   #M_SAVE,d1
        beq     .save
        cmp.w   #M_SAVEAS,d1
        beq     .saveas
        bra     none
.again: tst.b   cfn_path
        bne.s   .has
        move.l  #txt_nocfn,msg                  ; (none open)
        bsr     beep
        bra     redraw
.has:   add.w   cfn_rows,d2
        cmp.w   #CFN_MIN,d2
        blt.s   .asitis
        cmp.w   #CFN_MAX,d2
        bgt.s   .asitis
        move.w  d2,-(sp)
        bsr     changes_thrown                  ; (letters mended by hand are made anew: asked)
        move.w  (sp)+,d2
        tst.l   d0
        beq     redraw
        move.w  d2,cfn_rows
        lea     cfn_path,a0
        bsr     open_font
        bra     redraw
.asitis:
        bsr     say_calamus                     ; (as tall, or as short, as it gets)
        bra     redraw
.new:   move.w  d1,-(sp)
        bsr     changes_thrown
        move.w  (sp)+,d1
        tst.l   d0
        beq     redraw
        moveq   #0,d0
        cmp.w   #M_NEW8,d1
        bne.s   .make
        moveq   #1,d0
.make:  bsr     new_font
        bra     redraw
.open:  bsr     changes_thrown
        tst.l   d0
        beq     redraw
        moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     font_path,a0
        tst.b   (a0)
        bne.s   .from
        sub.l   a0,a0
.from:  lea     open_exts_dot,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw
.save:  tst.b   font_path
        beq.s   .saveas
        lea     font_path,a0
        bsr     save_font
        bne     redraw
        bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.saveas:
        bsr     ask_save_as
        bra     redraw

; Changes not saved thrown away? (asked) → D0 = 1 yes or none, 0 not
changes_thrown:
        moveq   #1,d0
        tst.w   modified
        beq.s   .done
        movem.l d1/a0-a2,-(sp)
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Throw Away, 2 Cancel
        movem.l (sp)+,d1/a0-a2
        cmp.l   #1,d0
        seq     d0
        and.l   #1,d0
.done:  rts

; The file sheet to save as (where it is, or font.n68f at the drive's top)
ask_save_as:
        movem.l d0-d1/a0-a2,-(sp)
        lea     font_path,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        lea     font_exts_dot,a1
        lea     txt_t_save,a2
        bsr     fs_start
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The file sheet's file chosen (A0, D1 what for): a font opened or saved
fs_chosen:
        cmp.w   #S_OPEN,d1
        bne.s   .save
        bsr     open_font
        bra     redraw
.save:  bsr     save_font
        bne     redraw
        tst.w   after_save                      ; (saved as it was to close: closed)
        beq.s   .saved
        clr.w   after_save
        moveq   #APP_CLOSE,d0
        rts
.saved: bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; Its window's title: its file's name (a * before it when changed)
make_title:
        movem.l a0-a1,-(sp)
        lea     title,a1
        tst.w   modified
        beq.s   .name
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
.name:  lea     font_path,a0
        bsr     last_part
        tst.b   (a0)
        bne.s   .copy
        lea     txt_title,a0
.copy:  bsr     append
        movem.l (sp)+,a0-a1
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The text A0 copied to A1 (its 0 too), PATH bytes at most; A1 left at its 0
copy:   move.l  d0,-(sp)
        move.w  #PATH-2,d0
.ch:    move.b  (a0)+,(a1)+
        dbeq    d0,.ch
        bne.s   .cut
        subq.l  #1,a1
        bra.s   .done
.cut:   clr.b   (a1)
.done:  move.l  (sp)+,d0
        rts

; The text A0 at A1 (its 0 too), A1 left at that 0
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; → A0: the path A0's last part (after its last /)
last_part:
        move.l  a1,-(sp)
        move.l  a0,a1
.scan:  tst.b   (a1)
        beq.s   .done
        cmp.b   #'/',(a1)+
        bne.s   .scan
        move.l  a1,a0
        bra.s   .scan
.done:  move.l  (sp)+,a1
        rts

; The number D0 (unsigned) at A1, A1 after it
put_num:
        movem.l d0-d1/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
.put:   move.b  (a0)+,(a1)+
        bne.s   .put
        subq.l  #1,a1
        movem.l (sp)+,d0-d1/a0
        rts

; D0's low four bits as a hex digit at A1
put_hex:
        move.l  d0,-(sp)
        and.b   #15,d0
        add.b   #'0',d0
        cmp.b   #'9',d0
        bls.s   .put
        addq.b  #7,d0
.put:   move.b  d0,(a1)+
        move.l  (sp)+,d0
        rts

; The character D0 (0–255) as UTF-8 at A1 (0 as two bytes, so that it is not the text's end)
put_utf8:
        move.l  d0,-(sp)
        cmp.w   #$80,d0
        bhs.s   .two
        tst.w   d0
        beq.s   .two
        move.b  d0,(a1)+
        bra.s   .done
.two:   lsr.w   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a1)+
        move.l  (sp),d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
.done:  move.l  (sp)+,d0
        rts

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
        clr.l   AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

; Open and Save As: the file sheet
        include "../files.s"

        data

menu:   dc.l    txt_menu
        dc.w    M_NEW8
        dc.l    txt_m_new8
        dc.w    M_NEWPROP
        dc.l    txt_m_newprop
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_TALLER
        dc.l    txt_m_taller
        dc.w    M_SHORTER
        dc.l    txt_m_shorter
        dc.w    0
        dc.l    0
        dc.w    M_NARROW+B_NARROW
        dc.l    txt_b_narrow
        dc.w    M_NARROW+B_WIDE
        dc.l    txt_b_wide
        dc.w    M_NARROW+B_CLEAR
        dc.l    txt_m_clear
        dc.w    M_NARROW+B_INVERT
        dc.l    txt_b_invert
        dc.w    M_NARROW+B_COPY
        dc.l    txt_m_copy
        dc.w    M_NARROW+B_PASTE
        dc.l    txt_m_paste
        dc.w    M_NARROW+B_UNDO
        dc.l    txt_m_undo
        dc.w    -1

button_names:
        dc.l    txt_b_narrow,txt_b_wide,txt_b_clear,txt_b_invert,txt_b_copy,txt_b_paste,txt_b_undo

font_exts:      dc.b    "n68f",0,"cfn",0,0
font_exts_dot:  dc.b    ".n68f",0,0             ; (saved as)
open_exts_dot:  dc.b    ".n68f",0,".cfn",0,0    ; (opened: a Calamus font too)
txt_title:      dc.b    "Fonts",0
txt_menu:       dc.b    "Fonts",0
txt_m_new8:     dc.b    "New 8 × 8",0
txt_m_newprop:  dc.b    "New Proportional",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_taller:   dc.b    "Calamus Font Taller",9,"Cmd+Up",0
txt_m_shorter:  dc.b    "Calamus Font Shorter",9,"Cmd+Down",0
txt_m_clear:    dc.b    "Clear the Letter",9,"Delete",0
txt_m_copy:     dc.b    "Copy the Letter",9,"Cmd+C",0
txt_m_paste:    dc.b    "Paste the Letter",9,"Cmd+V",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_b_narrow:   dc.b    "Narrower",0
txt_b_wide:     dc.b    "Wider",0
txt_b_clear:    dc.b    "Clear",0
txt_b_invert:   dc.b    "Invert",0
txt_b_copy:     dc.b    "Copy",0
txt_b_paste:    dc.b    "Paste",0
txt_b_undo:     dc.b    "Undo",0
txt_t_open:     dc.b    "Open a Font",0
txt_t_save:     dc.b    "Save the Font",0
txt_untitled:   dc.b    "/font.n68f",0
txt_tmpl_8x8:   dc.b    "/system/fonts/console.n68f",0
txt_tmpl_prop:  dc.b    "/system/fonts/novaos.n68f",0
txt_new_8x8:    dc.b    "A new font of 8 × 8, the ROM's to start from",0
txt_new_prop:   dc.b    "A new proportional font, NovaOS's to start from: draw the letters it lacks (striped)",0
txt_notfont:    dc.b    "Not a font (an .n68f, 8 × 8 of 2048 bytes, or a Calamus .cfn)",0
txt_nocfn:      dc.b    "Open a Calamus font (a .cfn) first: it is made again, a row taller or shorter",0
txt_cfn_comma:  dc.b    ", ",0
txt_cfn_keys:   dc.b    " rows (Cmd+Up taller, Cmd+Down shorter)",0
txt_cfn_colon:  dc.b    ": ",0
txt_cfn_narrow: dc.b    " letters narrowed to 16 pixels",0
txt_cfn_narrow1: dc.b   " letter narrowed to 16 pixels",0
txt_saved:      dc.b    "Saved: Basic draws with it after FONT LOAD 1, ",34,"name.n68f",34," : FONT 1",0
txt_notsaved:   dc.b    "Not saved: the drive would not take it",0
txt_savefirst:  dc.b    "Save the font first, or throw its changes away (New)",0
txt_copied:     dc.b    "Copied: Paste puts it in another letter",0
txt_missing:    dc.b    "not drawn yet: drawn as ?",0
txt_wide:       dc.b    " wide",0
txt_prop:       dc.b    "Proportional, ",0
txt_fixed:      dc.b    "Every letter one width, ",0
txt_rows:       dc.b    " rows, ",0
txt_letters:    dc.b    " letters",0
txt_ask:        dc.b    "Save the changes to the font before closing?",0
txt_ask_buttons: dc.b   "Save|Don't Save|Cancel",0
txt_asknew:     dc.b    "The font has changes not saved. Throw them away?",0
txt_asknew_buttons: dc.b "Throw Away|Cancel",0
txt_sample:     dc.b    "The quick brown fox jumps over the lazy dog. Åäö 0123456789!",0
        even
icon_pic:       incbin  "fonts_icon.bin"        ; (make_assets.py draws it)

        bss

keep:           ds.b    APP_KEEPSIZE            ; (its start: the font's file, opened again)
font:           ds.l    1                       ; its memory: the font (two bytes a row) …
fbuf:           ds.l    1                       ; … a file's bytes …
undo_mem:       ds.l    1                       ; … and the steps to undo
rows_off:       ds.l    1                       ; where its rows start in it
msg:            ds.l    1                       ; a message in the status line, or 0
chosen:         ds.w    1                       ; the letter chosen (its place, from 0)
grid_top:       ds.w    1                       ; the grid's first row shown
modified:       ds.w    1
big_w:          ds.w    1                       ; (the letter large's width, as it is drawn)
drawing:        ds.w    1                       ; the letter large being drawn on: 2, rubbed out: 1, 0 not
after_save:     ds.w    1                       ; (saved as it closed: closed then)
has_clip:       ds.w    1
clip_w:         ds.w    1                       ; a letter copied: its width, its rows
clip_rows:      ds.w    32
ubase:          ds.w    1                       ; the oldest step kept …
ucount:         ds.w    1                       ; … and the steps to undo
uchosen:        ds.w    UNDO_N                  ; (each step's letter chosen)
cfn_rows:       ds.w    1                       ; a Calamus font: the rows it is made with …
cfn_narrow:     ds.w    1                       ; … how many letters were narrowed to 16 pixels …
was_cfn:        ds.w    1                       ; … and whether the font just read was one
cfn_path:       ds.b    PATH                    ; the Calamus font it was made of, "" none
cfn_msg:        ds.b    PATH+128                ; (what the status line says of it)
font_path:      ds.b    PATH                    ; its file, "" none yet
glyph_buf:      ds.b    4
line_buf:       ds.b    256
said:           ds.b    128
num_buf:        ds.b    16
title:          ds.b    PATH+4
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
