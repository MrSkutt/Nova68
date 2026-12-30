; Write: a word processor, an app (see the manual's Apps), the first of NovaOS's office. A text starts
; in the typewriter's letters: as 1st Word's on the Atari ST each as wide as the next, ten an inch, so
; the page on the screen is the page the printer prints. Any of its letters may be in another font and
; size instead (the band's two popups, the menu Format, Shift+Cmd+. and Shift+Cmd+, a size up and down):
; write_fonts.i has them, and how the text is laid out.
;
; Text is typed onto a page 65 letters wide; a line too long goes on in the next at a space, and
; Return ends a paragraph. A paragraph is at the left, in the middle or at the right (Cmd+L, Cmd+E,
; Cmd+R, or the segments above the ruler); letters are bold, italic or underlined (Cmd+B, Cmd+I,
; Cmd+U, or the buttons B, I and U): those chosen, or those typed from there. Cmd+Z undoes, Shift+Cmd+Z
; redoes (typing or deleting on from the same place is one step). Cmd+F finds: a bar in place of the
; status line, Find and Replace (Tab between them, Return finds the next or replaces it and finds
; the next, letters' case aside), its buttons Next, Replace and All, Esc closes it; Cmd+G finds again. A page is 54 lines
; of the typewriter's, its end dashed. Text is chosen by dragging, a double-click (a word), Shift with a click or with
; the moving keys; Cmd+X, C and V cut, copy and paste (the host's clipboard, plain text), Cmd+A
; chooses all. Words not in a language's list are underlined, Cmd+K goes through them (write_spell.i). Cmd+S saves (an .n68w keeps the letters' styles and fonts, any other file is saved as plain
; text), Shift+Cmd+S saves as, Cmd+O opens an .n68w or a text, Cmd+P prints: in the printer's own
; letters, bold, italic and underlined as it has them, or with fonts in the text the page as it is on
; the screen (write_print.i), a page number under each page. Two menus in
; the bar (MENU_MORE): Write (its file, Page Setup, Print, Find) and Format (the styles and the
; paragraph's place; and Place Picture, Shift+Cmd+I), ticked as the text is where the cursor is.
;
; A picture (a drawing of Draft's, a PNG, an .n68i, or one pasted) is a letter of its own in the text, PIC_MARK, on
; a line to itself: write_picture.i has them.
;
; Unsaved changes are asked about when the window closes, and saved when NovaOS makes way for a
; program (a page without a file in a new one at the drive's top, untitled.n68w …). NovaOS keeps the
; file, the cursor and the scroll (APP_KEEP) with the window.
;
; An .n68w, big-endian:
;   0 L "N68W"   4 W 1 (its version)   6 W the line's width in letters (65)   8 L the text's length
;  12   the text (UTF-8, each paragraph ending with 10), then a byte for each of its bytes: bit 0
;       bold, 1 italic, 2 underlined; a paragraph's 10 its place in bits 4–5 (0 left, 1 middle, 2 right)
;       and a picture's (a byte 1 in the text) which one it is. Then what there is of these:
;       PAGE (its lines, header and footer), LOOK (the letters' fonts and sizes, the pictures' sizes:
;       looks_save) and PICS (the pictures' files: pics_save)
;
; Build:  rmac -p -m68040 -i../../../sdk -o write.app write.s

        include "nova68.i"

W               equ     520                     ; its contents' size, at first
H               equ     360
PATH            equ     192
TEXT_MAX        equ     $40000                  ; a text: up to 256 KB …
LINES_MAX       equ     32768                   ; … and so many lines
CLIP_MAX        equ     $10000                  ; what is pasted, at most
UNDO_MAX        equ     $200000                 ; the steps undone and redone: the text as it was, in 2 MB
U_TYPE          equ     1                       ; a change: typing …
U_DEL           equ     2                       ; … deleting …
U_OTHER         equ     3                       ; … anything else (a step of its own)
FB_ROOM         equ     64                      ; the find bar: a field's bytes, its 0 too
FB_Y            equ     2                       ; its fields and buttons: below the status line's top
FB_H            equ     14
FB_FL           equ     8                       ; "Find", its field
FB_X1           equ     34
FB_W            equ     110
FB_RL           equ     150                     ; "Replace", its field
FB_X2           equ     196
FB_NX           equ     312                     ; Next, Replace, All
FB_NW           equ     40
FB_RX           equ     356
FB_RW           equ     52
FB_AX           equ     412
FB_AW           equ     30
FB_MSG          equ     450
FILE_HEAD       equ     12
FILE_MAX        equ     (FILE_HEAD+(3*TEXT_MAX)+1024)
COLS            equ     65                      ; a line's letters, as it begins (Page Setup: cols)
COLS_MIN        equ     30
COLS_MAX        equ     75
CELL            equ     6                       ; a letter's width (STYLE_FIXED)
LINE_H          equ     12
PAGE_LINES      equ     54                      ; a page's lines
MARGIN          equ     5                       ; the paper's letters at each side, on the screen
TOOL_H          equ     30                      ; the buttons' band
RULER_H         equ     14
STATUS_H        equ     18
SB_W            equ     10
TOP_PAD         equ     10                      ; the paper above the first line
RUN_MAX         equ     400                     ; a run of letters drawn at once, its bytes at most
PRN_MARGIN      equ     10                      ; printed: an inch at the left …
PRN_TOP         equ     3                       ; … and a few lines at the top
ASK_W           equ     300
ASK_H           equ     92
BTN_W           equ     82
BTN_H           equ     22
TW_BASE         equ     9                       ; the typewriter's letters: their baseline in their line
SCREEN_DPI      equ     60                      ; the screen's pixels an inch, across
UNIT_LETTER     equ     7200                    ; … how wide they are, 72000 an inch (ten an inch)
UNIT_PX         equ     1200                    ; a pixel across the screen, so
L_SIZE          equ     $0F                     ; a letter's look: its size (sz_pt; 0: 12 points) …
L_FONT          equ     $70                     ; … and its font: 0 the typewriter's, 1 Serif, 2 Sans, then
L_SHIFT         equ     4                       ;   the text's own
NSIZES          equ     16
NFAM            equ     8
FAM_NAME        equ     24                      ; a font's name (its file's in system/fonts, without .n68o)
FL_MAX          equ     20                      ; the fonts the menu lists beside Serif and Sans
FONT_MEM        equ     $C0000                  ; the fonts read
POOL_MAX        equ     $80000                  ; the letters drawn, kept to be drawn again
SLOTS           equ     24                      ; … for so many fonts and sizes at once
SLOT_GLYPHS     equ     224                     ; a font's letters, at most
SOFT_HY         equ     $AD                     ; (a soft hyphen: not shown)
GLYPH_EM_MAX    equ     16000
MAX_EDGES       equ     2000                    ; a letter's outline
MAX_CROSS       equ     256
MAX_ACTIVE      equ     1024
MAX_FLATS       equ     1
ACC_MAX         equ     1024
BMP_MAX         equ     1024
NEAR_MAX        equ     1024                    ; the lines laid out again after a change, at most
WORDS_NOW       equ     4096                    ; a text's words are counted at once up to so many bytes
FP_X            equ     272                     ; the band's popups: the font's, the size's
FP_W            equ     112
SP_X            equ     390
SP_W            equ     50
        include "../outline.i"
B_BOLD          equ     1                       ; a letter's style
B_ITALIC        equ     2
B_UNDER         equ     4
B_STYLE         equ     7
A_MASK          equ     $30                     ; a paragraph's place, in its 10's style
A_SHIFT         equ     4

; the place in the keep block (APP_KEEP) of what NovaOS keeps: the file's path first, then
K_CUR           equ     PATH                    ; L  the cursor
K_TOP           equ     (PATH+4)                ; L  the first line shown

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16
C_RED           equ     19
C_SILVER        equ     67                      ; (these stay, whatever the look: the paper is paper)
C_BLACK         equ     76
C_SEL           equ     220                     ; light blue (the colour cube's 4, 4, 4)
C_SNOW          equ     255

; the keys it uses beyond nova68.i's
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_TAB         equ     $2B
KEY_COMMA       equ     $36
KEY_PERIOD      equ     $37
KEY_E           equ     $08
KEY_I           equ     $0C
KEY_K           equ     $0E
KEY_L           equ     $0F
KEY_P           equ     $13
KEY_R           equ     $15
KEY_U           equ     $18

; its menu's items
M_OPEN          equ     1
M_SAVE          equ     2
M_SAVEAS        equ     3
M_PRINT         equ     4
M_BOLD          equ     5
M_ITALIC        equ     6
M_UNDER         equ     7
M_LEFT          equ     8
M_MIDDLE        equ     9
M_RIGHT         equ     10
M_CUT           equ     11                      ; (its menu at the pointer)
M_COPY          equ     12
M_PASTE         equ     13
M_ALL           equ     14
M_FIND          equ     15
M_FINDNEXT      equ     16
M_SETUP         equ     17
M_LARGER        equ     18
M_SMALLER       equ     19
M_PICTURE       equ     20
M_SUGGEST       equ     96                      ; the spelling's (write_spell.i): what a word may be …
M_IGNORE        equ     104
M_LEARN         equ     105
M_SPELLNEXT     equ     106
M_SPELLOFF      equ     107                     ; … Off, the languages
M_FONT          equ     32                      ; … the fonts (do_font)
M_SIZE          equ     64                      ; … the sizes, the smallest first
SU_W            equ     380                     ; Page Setup's sheet
SU_H            equ     204
SU_LX           equ     16                      ; its labels, its fields
SU_FX           equ     86
SU_FW           equ     276
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2
S_PICTURE       equ     3

; the pictures in it (write_picture.i)
PIC_MARK        equ     1                       ; the letter in the text that is a picture
PIC_HIGH        equ     (PAGE_LINES*LINE_H)     ; how high one is at most: a page
PIC_LEAST       equ     5                       ; … and how wide at least, in hundredths of the text's width
PIC_GRIP        equ     7                       ; the corner it is made larger or smaller by
WP_MAX          equ     64                      ; so many pictures; each:
WP_KIND         equ     0                       ;   W WPK_…, 0 none
WP_W            equ     4                       ;   L its pixels across and down (a drawing: its shape)
WP_H            equ     8
WP_WIDE         equ     12                      ;   L how wide it is by itself, 72000 an inch
WP_FILE         equ     16                      ;   L its file's bytes, how many
WP_BYTES        equ     20
WP_SIZE         equ     24
WPK_LINES       equ     1                       ; a drawing's picture of lines, a PNG, an .n68i
WPK_PNG         equ     2
WPK_N68I        equ     3
WP_FILE_MAX     equ     $2000000                ; a file read, at most
WV_MAX          equ     24                      ; so many are kept as they are shown; each:
WV_PTR          equ     0                       ;   L its pixels, 0 none
WV_PIC          equ     4                       ;   L the picture
WV_W            equ     8                       ;   W its size
WV_H            equ     10
WV_USED         equ     12                      ;   L when it was shown last
WV_SIZE         equ     16
SCRAP_HEAD      equ     40                      ; the scrap's picture: an .n68i's head, whose it is, its number
PNG_MAXW        equ     1920                    ; (png.s: the largest picture, its pixels as they are)
PNG_MAXH        equ     1200
PNG_PIXELS      equ     (PNG_MAXW*PNG_MAXH)
PNG_RAW_MAX     equ     (((PNG_MAXW*8)+1)*PNG_MAXH)
PNG_TRUE        equ     1
PO_INKS         equ     15                      ; (printout.s: the inks of a page of dots)

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (3*TEXT_MAX)+(LINES_MAX*14)+4+CLIP_MAX+FILE_MAX+UNDO_MAX+FONT_MEM+POOL_MAX   ; memory after its BSS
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
redraw_only:
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ───────────────────────────────────────────

; Opened: its memory shared out; with what NovaOS kept (D1 = 1), its file read again
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,text
        add.l   #TEXT_MAX,a0
        move.l  a0,styles
        add.l   #TEXT_MAX,a0
        move.l  a0,looks
        add.l   #TEXT_MAX,a0
        move.l  a0,lines
        add.l   #LINES_MAX*4,a0
        move.l  a0,ltop
        add.l   #(LINES_MAX+1)*4,a0
        move.l  a0,lpage
        add.l   #LINES_MAX*2,a0
        move.l  a0,lalign
        add.l   #LINES_MAX,a0
        move.l  a0,lbase
        add.l   #LINES_MAX,a0
        move.l  a0,lown
        add.l   #LINES_MAX,a0
        move.l  a0,lhigh
        add.l   #LINES_MAX,a0
        move.l  a0,font_mem
        add.l   #FONT_MEM,a0
        move.l  a0,pool
        add.l   #POOL_MAX,a0
        move.l  a0,clip
        add.l   #CLIP_MAX,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,ubuf
        move.l  #txt_font,fm_menu
        bsr     list_fonts
        move.w  #-1,menu_look
        move.w  #-1,ffocus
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
        move.l  keep+K_CUR,d0                   ; where it was
        move.l  len,d1
        subq.l  #1,d1
        cmp.l   d1,d0
        bls.s   .cur
        move.l  d1,d0
.cur:   move.l  d0,cur
        move.l  d0,anchor
        move.l  keep+K_TOP,top
        bsr     take_style
        bsr     clamp_top
        bra.s   .new
.gone:  clr.b   keep                            ; (no longer there)
        bsr     empty
.new:   jsr     spell_open
        bsr     make_title
        bra     none

; No text: an empty page, no file
empty:  move.l  text,a0
        move.b  #10,(a0)
        move.l  styles,a0
        clr.b   (a0)
        move.l  looks,a0
        clr.b   (a0)
        clr.w   tlook
        clr.w   plain
        clr.w   ed_on
        lea     fam_names,a0                    ; no fonts of its own
        moveq   #((NFAM-3)*FAM_NAME/4)-1,d0
.fams:  clr.l   (a0)+
        dbf     d0,.fams
        bsr     forget_fonts
        move.l  #1,len
        clr.l   cur
        clr.l   anchor
        clr.l   top
        clr.l   top_px
        jsr     pics_forget
        clr.w   tstyle
        move.w  #-1,goal
        clr.w   modified
        clr.l   msg
        clr.l   u_top                           ; nothing to undo or redo
        move.l  #UNDO_MAX,r_bot
        clr.w   u_kind
        bsr     page_defaults
        bra     layout

; A file given (D1 its path, D2 = 1 dropped)
file:   tst.l   d2                              ; a picture dropped: at the cursor
        beq.s   .text
        move.l  d1,a0
        jsr     is_picture
        bne.s   .text
        jmp     pic_from_file
.text:  move.l  d1,a2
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
        cmp.l   #1,len                          ; no file: a new one, if there is text
        bls     none
        bsr     free_name                       ; → keep
        tst.b   keep
        beq     none
        bsr     save_doc
        beq     none
        clr.b   keep                            ; (not saved: no file after all)
        bra     none
.save:  bsr     save_doc
        bra     none

; keep: a name at the drive's top that no file has, /untitled.n68w, /untitled 2.n68w … (none, keep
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
.ext:   lea     txt_dotn68w,a0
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
        cmp.w   #4,dragging                     ; (a picture's corner held)
        bne.s   .on
        jmp     pic_tick
.on:    jsr     spell_tick                      ; (its word list, not read yet)
        bne     redraw_only
        move.l  cur,keep+K_CUR                  ; (kept where it is)
        move.l  top,keep+K_TOP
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
        divu.l  #30,d0
        and.w   #1,d0
        cmp.w   blink,d0
        beq     none
        move.w  d0,blink
        bra     redraw_only

; The menu's ticks: the style where the cursor is (the first letter chosen), its paragraph's place
ticks:  movem.l d0-d1/a0,-(sp)
        lea     mi_bold,a0
        moveq   #10-1,d1                        ; (three styles, a line, Font and Size, a line, three places)
.clear: cmp.w   #MENU_SUB,(a0)                  ; (Font and Size: menus of their own, no ticks)
        beq.s   .kept
        and.w   #$FFFF-MENU_CHECKED,(a0)
.kept:
        addq.l  #6,a0
        dbf     d1,.clear
        tst.l   text                            ; (not opened yet)
        beq.s   .done
        bsr     type_menus
        bsr     shown_style
        btst    #0,d0
        beq.s   .ital
        or.w    #MENU_CHECKED,mi_bold
.ital:  btst    #1,d0
        beq.s   .undl
        or.w    #MENU_CHECKED,mi_italic
.undl:  btst    #2,d0
        beq.s   .plc
        or.w    #MENU_CHECKED,mi_under
.plc:   move.l  cur,d0
        bsr     place_of
        mulu.w  #6,d0
        lea     mi_left,a0
        or.w    #MENU_CHECKED,(a0,d0.w)
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The style shown as the one in use → D0: what is chosen's first letter's, or what is typed's
shown_style:
        movem.l d1/a0,-(sp)
        bsr     sel_range
        beq.s   .typed
        move.l  text,a0
        cmp.b   #PIC_MARK,(a0,d0.l)
        beq.s   .typed
        move.l  styles,a0
        move.b  (a0,d0.l),d0
        and.l   #B_STYLE,d0
        bra.s   .done
.typed: moveq   #0,d0
        move.w  tstyle,d0
.done:  movem.l (sp)+,d1/a0
        rts

; ── Its places ───────────────────────────────────────────────────────────────

; From its size (win_w, win_h): the page's band, the paper, the lines it has room for
geom:   movem.l d0-d1,-(sp)
        move.w  #TOOL_H+RULER_H,page_y0
        move.w  win_h,d0
        sub.w   #STATUS_H,d0
        move.w  d0,page_y1
        sub.w   page_y0,d0
        sub.w   #TOP_PAD,d0
        cmp.w   #LINE_H,d0
        bge.s   .band
        moveq   #LINE_H,d0
.band:  move.w  d0,band
        ext.l   d0
        divs.w  #LINE_H,d0
        move.w  d0,rows
        move.w  win_w,d0
        sub.w   #SB_W,d0
        move.w  d0,area_w
        sub.w   paper_w,d0
        asr.w   #1,d0
        cmp.w   #4,d0
        bge.s   .xoff
        moveq   #4,d0
.xoff:     move.w  d0,paper_x
        add.w   #MARGIN*CELL,d0
        move.w  d0,text_x
        movem.l (sp)+,d0-d1
        rts

; Line D0's top on the screen → D1
line_y: move.l  a0,-(sp)
        move.l  ltop,a0
        move.l  top,d1
        move.l  (a0,d1.l*4),d1
        neg.l   d1
        add.l   (a0,d0.l*4),d1
        sub.l   top_px,d1
        move.l  (sp)+,a0
        add.w   page_y0,d1
        add.w   #TOP_PAD,d1
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     geom
        bsr     clamp_top
        bsr     draw_tools
        bsr     draw_ruler
        bsr     draw_page
        bsr     draw_bar
        bsr     draw_status
        tst.w   setup
        beq.s   .ask
        bsr     draw_setup
.ask:   tst.w   asking
        beq.s   .done
        bsr     draw_ask
.done:  moveq   #0,d0
        rts

; The buttons: B, I and U lit as the style in use, the paragraph's place in segments
draw_tools:
        bsr     shown_style
        move.l  d0,d7
        lea     txt_b,a0
        moveq   #8,d1
        moveq   #5,d2
        moveq   #24,d3
        moveq   #20,d4
        moveq   #0,d5
        btst    #0,d7
        sne     d5
        and.l   #1,d5
        rom     ROM_GUIBUTTON
        lea     txt_i,a0
        moveq   #34,d1
        moveq   #0,d5
        btst    #1,d7
        sne     d5
        and.l   #1,d5
        rom     ROM_GUIBUTTON
        lea     txt_u,a0
        moveq   #60,d1
        moveq   #0,d5
        btst    #2,d7
        sne     d5
        and.l   #1,d5
        rom     ROM_GUIBUTTON
        move.l  cur,d0
        bsr     place_of
        move.l  d0,d5
        lea     txt_places,a0
        moveq   #96,d1
        moveq   #5,d2
        moveq   #56,d3
        moveq   #20,d4
        rom     ROM_GUISEGMENTS
        bra     draw_popups

; The ruler over the page: a tick each letter, a longer one each fifth, the tens numbered
draw_ruler:
        moveq   #0,d6                           ; the letter
.tick:  move.w  text_x,d1
        move.w  d6,d0
        mulu.w  #CELL,d0
        add.w   d0,d1
        moveq   #TOOL_H+RULER_H-2,d2
        moveq   #1,d3
        moveq   #2,d4
        moveq   #5,d0
        move.l  d6,d5
        divu.w  d0,d5
        swap    d5
        tst.w   d5
        bne.s   .short
        moveq   #TOOL_H+RULER_H-5,d2
        moveq   #5,d4
.short: moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        move.l  d6,d0                           ; the tens: their number
        divu.w  #10,d0
        swap    d0
        tst.w   d0
        bne.s   .next
        tst.w   d6
        beq.s   .next
        move.l  d6,d0
        lea     num_buf2,a1
        bsr     number
        lea     num_buf2,a0
        subq.w  #5,d1
        moveq   #TOOL_H-1,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.next:  addq.w  #1,d6
        cmp.w   cols,d6
        bls.s   .tick
        move.w  text_x,d1                       ; the margins: marks at both ends
        subq.w  #2,d1
        moveq   #TOOL_H+RULER_H-6,d2
        moveq   #4,d3
        moveq   #3,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        move.w  cols,d0
        mulu.w  #CELL,d0
        add.w   d0,d1
        rom     ROM_GFXFILL
        moveq   #0,d1                           ; a line under it
        move.w  page_y0,d2
        subq.w  #1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; The page: the paper on its ground, the lines shown, the cursor
draw_page:
        moveq   #0,d1
        move.w  page_y0,d2
        moveq   #0,d3
        move.w  area_w,d3
        moveq   #0,d4
        move.w  page_y1,d4
        sub.w   d2,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        move.w  paper_x,d1
        move.w  paper_w,d3
        moveq   #C_SNOW,d5
        rom     ROM_GFXFILL
        subq.w  #1,d1                           ; its edges
        moveq   #1,d3
        moveq   #C_BORDER,d5
        rom     ROM_GFXFILL
        add.w   paper_w,d1
        addq.w  #1,d1
        rom     ROM_GFXFILL
        bsr     type_canvas
        bsr     page_clip
        move.l  top,d1                          ; its top: a little of the ground over it
        or.l    top_px,d1
        bne.s   .lines
        move.w  paper_x,d1
        subq.w  #1,d1
        move.w  page_y0,d2
        move.w  paper_w,d3
        addq.w  #2,d3
        moveq   #3,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
.lines: move.l  top,d7                          ; each line shown
.each:  cmp.l   nlines,d7
        bhs.s   .cursor
        move.l  d7,d0
        bsr     line_y
        cmp.w   page_y1,d1
        bge.s   .cursor
        bsr     draw_line
        jsr     spell_line
        tst.l   d7                              ; a page's first: dashed over it, the page's number
        beq.s   .on
        bsr     page_of
        move.l  d0,d1
        move.l  d7,d0
        subq.l  #1,d0
        bsr     page_of
        cmp.l   d0,d1
        beq.s   .on
        move.l  d7,d0
        bsr     page_break
.on:    addq.l  #1,d7
        bra.s   .each
.cursor:
        bsr     sel_range                       ; nothing chosen, in front: it blinks
        bne     .done
        tst.w   infront
        beq     .done
        tst.w   blink
        bne     .done
        move.l  cur,d0
        bsr     line_of
        move.l  d0,d6
        bsr     line_y
        move.l  d1,d2                           ; as tall as the letters typed, on its line's baseline
        move.l  lhigh,a0
        tst.b   (a0,d6.l)
        bne.s   .letters
        move.l  ltop,a0                         ; (beside a picture: as tall as it)
        move.l  4(a0,d6.l*4),d4
        sub.l   (a0,d6.l*4),d4
        bra.s   .high
.letters:
        move.l  lbase,a0
        moveq   #0,d0
        move.b  (a0,d6.l),d0
        add.w   d0,d2
        moveq   #LINE_H,d4
        moveq   #TW_BASE+1,d0
        move.w  tlook,d1
        beq.s   .tall
        and.w   #L_SIZE,d1
        lea     sz_pt,a0
        moveq   #0,d4
        move.b  (a0,d1.w),d4
        move.w  d4,d0
        lsl.w   #2,d0
        ext.l   d0
        divu.w  #5,d0
.tall:  sub.w   d0,d2
.high:  move.l  cur,d1
        move.l  d6,d0
        bsr     pos_x                           ; → D0
        bsr     px_of
        moveq   #0,d1
        move.w  d0,d1
        subq.w  #1,d1
        moveq   #1,d3
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
.done:  bra     all_clip

; Line D0 (D0 a page's first): a dashed line over it, and the page's number at the right
page_break:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  d0,d7
        bsr     line_y
        move.l  d1,d2
        subq.w  #2,d2
        move.w  paper_x,d6
        addq.w  #4,d6
        move.w  paper_x,d5
        add.w   paper_w,d5
        subq.w  #4,d5
        move.l  d5,-(sp)
.dash:  cmp.w   (sp),d6
        bge.s   .number
        move.w  d6,d1
        moveq   #3,d3
        moveq   #1,d4
        moveq   #C_SILVER,d5
        rom     ROM_GFXFILL
        addq.w  #6,d6
        bra.s   .dash
.number:
        addq.l  #4,sp
        move.l  d7,d0
        bsr     page_of
        addq.l  #1,d0
        lea     num_buf2,a1
        bsr     number
        lea     num_buf2,a0
        moveq   #STYLE_FIXED,d1
        rom     ROM_GFXTEXTW
        move.w  paper_x,d1
        add.w   paper_w,d1
        subq.w  #6,d1
        sub.w   d0,d1
        subq.w  #8,d2
        moveq   #C_SILVER,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The paper's band the clip, for the lines; or all the window
page_clip:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        move.w  paper_x,d1
        moveq   #0,d2
        move.w  page_y0,d2
        move.l  d1,d3
        moveq   #0,d0
        move.w  paper_w,d0
        add.l   d0,d3
        moveq   #0,d4
        move.w  page_y1,d4
        movem.w d1-d4,clip_box
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts
all_clip:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; The run in run_buf (style D6, D7 its width) at ln_x, ln_y in the typewriter's letters
draw_typed:
        movem.l d0-d7/a0,-(sp)
        moveq   #STYLE_FIXED,d4
        btst    #0,d6
        beq.s   .plain
        or.w    #STYLE_BOLD,d4
.plain: btst    #1,d6
        bne.s   .italic
        lea     run_buf,a0
        move.w  ln_x,d1
        move.w  ln_y,d2
        moveq   #C_BLACK,d3
        rom     ROM_GFXTEXT
        bra     .under
.italic:
        movem.w clip_box,d0-d3                  ; slanted: its top half a pixel to the right
        ext.l   d0
        ext.l   d1
        ext.l   d2
        ext.l   d3
        move.l  d4,-(sp)
        move.l  d0,d1
        moveq   #0,d2
        move.w  ln_y,d2
        moveq   #0,d4
        move.w  ln_y,d4
        addq.w  #5,d4
        movem.w clip_box,d0/d3                  ; (the left and the right: from the box)
        movem.w clip_box+4,d3
        ext.l   d3
        movem.w clip_box,d1
        ext.l   d1
        bsr     clip_rows
        move.l  (sp),d4
        lea     run_buf,a0
        move.w  ln_x,d1
        addq.w  #1,d1
        move.w  ln_y,d2
        moveq   #C_BLACK,d3
        rom     ROM_GFXTEXT
        moveq   #0,d2                           ; its lower half where it is
        move.w  ln_y,d2
        addq.w  #5,d2
        moveq   #0,d4
        move.w  ln_y,d4
        add.w   #LINE_H,d4
        bsr     clip_rows
        move.l  (sp)+,d4
        lea     run_buf,a0
        move.w  ln_x,d1
        move.w  ln_y,d2
        moveq   #C_BLACK,d3
        rom     ROM_GFXTEXT
        bsr     page_clip
.under: btst    #2,d6
        beq.s   .done
        move.w  ln_x,d1
        move.w  ln_y,d2
        add.w   #10,d2
        move.w  d7,d3
        moveq   #1,d4
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0
        rts

; The clip the paper's band's left and right, rows D2 to D4 (not included, within the band)
clip_rows:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        move.w  clip_box,d1
        moveq   #0,d3
        move.w  clip_box+4,d3
        cmp.w   clip_box+2,d2
        bge.s   .top
        move.w  clip_box+2,d2
.top:   cmp.w   clip_box+6,d4
        ble.s   .bottom
        move.w  clip_box+6,d4
.bottom:
        cmp.w   d2,d4
        bge.s   .set
        move.w  d2,d4
.set:   rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; The scroll bar at the right of the page
draw_bar:
        moveq   #0,d1
        move.w  area_w,d1
        moveq   #0,d2
        move.w  page_y0,d2
        moveq   #SB_W,d3
        moveq   #0,d4
        move.w  page_y1,d4
        sub.w   d2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #1,d3
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     thumb_place                     ; → D2 its top, D4 its height
        moveq   #0,d1
        move.w  area_w,d1
        addq.w  #2,d1
        moveq   #SB_W-4,d3
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
        rts

; The thumb → D2 its top, D4 its height (the lines shown of all of them)
thumb_place:
        movem.l d0-d1/d3/d5-d6,-(sp)
        moveq   #0,d6
        move.w  page_y1,d6
        sub.w   page_y0,d6                      ; the bar's height
        bsr     tall_all                        ; → D0 how tall all of it is, D5 what is shown of it
        move.l  d6,d4                           ; its height: what is shown of all
        mulu.l  d5,d4
        divul.l d0,d1:d4
        cmp.l   #16,d4
        bhs.s   .tall
        moveq   #16,d4
.tall:  cmp.l   d6,d4
        bls.s   .fits
        move.l  d6,d4
.fits:  sub.l   d5,d0                           ; how far it may go
        move.l  d6,d2
        sub.l   d4,d2
        move.l  d2,d3
        tst.l   d0
        beq.s   .top
        move.l  d0,d5
        move.l  top,d0
        bsr     y_of
        add.l   top_px,d0
        mulu.l  d0,d2
        divul.l d5,d1:d2
        cmp.l   d3,d2
        bls.s   .at
        move.l  d3,d2
        bra.s   .at
.top:   moveq   #0,d2
.at:    add.w   page_y0,d2
        movem.l (sp)+,d0-d1/d3/d5-d6
        rts

; How tall all of the text is → D0, and what is shown of it at once → D5 (pixels: D0 no less)
tall_all:
        move.l  nlines,d0
        bsr     y_of
        move.w  rows,d5
        mulu.w  #LINE_H,d5
        cmp.l   d5,d0
        bhs.s   .done
        move.l  d5,d0
.done:  rts

; The text's words → D0. A long text's are counted when it has not been changed for a moment (tick)
all_words:
        move.l  d1,-(sp)
        tst.w   words_ok
        bne.s   .known
        move.l  len,d1
        cmp.l   #WORDS_NOW,d1
        bls.s   .count
        tst.l   words_t                         ; (never counted yet: now)
        beq.s   .count
        move.l  frames,d0
        sub.l   words_t,d0
        cmp.l   #20,d0
        blo.s   .known
.count: moveq   #0,d0
        bsr     count_words
        move.l  d0,words_n
        move.w  #1,words_ok
        move.l  frames,words_t
.known: move.l  words_n,d0
        move.l  (sp)+,d1
        rts

; The status line: a message, or where the cursor is
draw_status:
        tst.w   sp_bar
        beq.s   .find
        jmp     draw_spell
.find:  tst.w   finding
        bne     draw_find
        moveq   #0,d1
        moveq   #0,d2
        move.w  page_y1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     status_buf,a1
        move.l  msg,d0
        beq.s   .where
        move.l  d0,a0
        bsr     append
        bra     .draw
.where: move.l  cur,d0                          ; Page 1 of 2   Line 3   Column 12
        bsr     line_of
        move.l  d0,d6
        lea     txt_page,a0
        bsr     append
        move.l  d6,d0
        bsr     page_of
        move.l  d0,d5
        addq.l  #1,d0
        bsr     number
        lea     txt_of,a0
        bsr     append
        move.l  nlines,d0
        subq.l  #1,d0
        bsr     page_of
        addq.l  #1,d0
        bsr     number
        lea     txt_line,a0
        bsr     append
        moveq   #0,d4                           ; (its page's first line looked for)
.first: addq.l  #1,d4
        move.l  d6,d0
        sub.l   d4,d0
        bmi.s   .counted
        bsr     page_of
        cmp.l   d5,d0
        beq.s   .first
.counted:
        move.l  d4,d0
        bsr     number
        lea     txt_column,a0
        bsr     append
        move.l  d6,d0
        bsr     x_off
        move.l  d0,d5
        move.l  cur,d1
        move.l  d6,d0
        bsr     col_of
        add.l   d5,d0
        addq.l  #1,d0
        bsr     number
        lea     txt_words,a0                    ;    Words 12 of 340 (those chosen, of all)
        bsr     append
        bsr     sel_range
        beq.s   .all
        bsr     count_words
        bsr     number
        lea     txt_of,a0
        bsr     append
.all:   bsr     all_words
        bsr     number
.draw:  lea     status_buf,a0
        moveq   #8,d1
        moveq   #0,d2
        move.w  page_y1,d2
        addq.w  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; The words from byte D0 to D1 (letters between spaces, tabs and lines' ends) → D0
count_words:
        movem.l d1-d3/a0,-(sp)
        move.l  text,a0
        add.l   d0,a0
        sub.l   d0,d1
        moveq   #0,d0
        moveq   #0,d3                           ; (in a word)
        bra.s   .next
.each:  move.b  (a0)+,d2
        cmp.b   #' ',d2
        bls.s   .gap
        tst.l   d3
        bne.s   .next
        moveq   #1,d3
        addq.l  #1,d0
        bra.s   .next
.gap:   moveq   #0,d3
.next:  subq.l  #1,d1
        bpl.s   .each
        movem.l (sp)+,d1-d3/a0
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
        add.w   #ASK_H-BTN_H-14,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        rts

; ── Pressed, dragged ─────────────────────────────────────────────────────────

press:  tst.w   asking
        bne     ask_press
        tst.w   setup
        bne     setup_press
        move.l  d1,d5                           ; the point
        move.l  d2,d6
        move.l  d3,d7                           ; the keys held
        btst    #5,d7                           ; the right button: its menu
        beq.s   .left
        jmp     spell_popup
.left:  clr.l   msg
        cmp.w   #TOOL_H,d6
        blt     tool_press
        cmp.w   page_y0,d6
        blt     none
        cmp.w   page_y1,d6
        blt.s   .page
        tst.w   sp_bar
        beq     find_press
        jmp     spell_press
.page:  move.w  #-1,ffocus                      ; (typing on the page again)
        cmp.w   area_w,d5
        bge     bar_press
        jsr     pic_press                       ; on a picture: it
        bne.s   .letters
        bsr     take_style
        bra     redraw_only
.letters:
        clr.w   sp_bar
        bsr     point_pos                       ; → D0 the byte there
        btst    #4,d7                           ; a double-click: its word
        bne.s   .word
        move.l  d0,cur
        btst    #0,d7                           ; Shift: from where it was chosen
        bne.s   .held
        move.l  d0,anchor
.held:  move.w  #1,dragging
        move.w  #-1,goal
        bsr     take_style
        bra     redraw
.word:  bsr     select_word
        move.l  anchor,word_a
        move.l  cur,word_b
        move.w  #3,dragging
        bra     redraw

; The buttons pressed: B, I, U and the paragraph's place, the font and the size
tool_press:
        bsr     popup_hit
        tst.l   d0
        beq.s   .not
        move.l  #APP_POPUP|APP_REDRAW,d0
        rts
.not:
        moveq   #8,d1
        moveq   #5,d2
        moveq   #24,d3
        moveq   #20,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     do_bold
        moveq   #34,d1
        rom     ROM_GUIHIT
        tst.l   d0
        bne     do_italic
        moveq   #60,d1
        rom     ROM_GUIHIT
        tst.l   d0
        bne     do_under
        moveq   #0,d7
.seg:   move.w  d7,d1
        mulu.w  #56,d1
        add.w   #96,d1
        moveq   #56,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .place
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .seg
        bra     none
.place: move.l  d7,d0
        bra     do_place

; The scroll bar pressed: on the thumb it is dragged, above or below it a page
bar_press:
        bsr     thumb_place
        cmp.w   d2,d6
        blt.s   .up
        add.w   d2,d4
        cmp.w   d4,d6
        bge.s   .down
        move.w  #2,dragging
        sub.w   d2,d6
        move.w  d6,grab
        bra     redraw_only
.up:    moveq   #-1,d0
        bra.s   .page
.down:  moveq   #1,d0
.page:  bsr     page_top
.clamp: bsr     clamp_top
        bra     redraw_only

; The first line shown a window further down (D0 1) or up (−1)
page_top:
        movem.l d0-d2,-(sp)
        move.l  d0,d2
        move.l  top,d0
        bsr     y_of
        add.l   top_px,d0
        move.w  rows,d1
        mulu.w  #LINE_H,d1
        tst.l   d2
        bpl.s   .down
        neg.l   d1
.down:  add.l   d1,d0
        bsr.s   top_at
        movem.l (sp)+,d0-d2
        rts

; What is D0 pixels down the text the first shown: its line (top), and as much of a picture as is past the top (top_px)
top_at: movem.l d0-d1/a0,-(sp)
        tst.l   d0
        bpl.s   .in
        moveq   #0,d0
.in:    move.l  d0,d1
        bsr     line_at_y
        move.l  d0,top
        clr.l   top_px
        move.l  lhigh,a0
        tst.b   (a0,d0.l)
        bne.s   .done
        move.l  ltop,a0
        sub.l   (a0,d0.l*4),d1
        divu.l  #LINE_H,d1
        mulu.l  #LINE_H,d1
        move.l  d1,top_px
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Scrolled a line down or up; through a picture as much of it at a time as a line is
top_down:
        movem.l d0-d1/a0,-(sp)
        move.l  top,d0
        cmp.l   nlines,d0
        bhs.s   .line
        move.l  lhigh,a0
        tst.b   (a0,d0.l)
        bne.s   .line
        move.l  ltop,a0
        move.l  4(a0,d0.l*4),d1
        sub.l   (a0,d0.l*4),d1
        add.l   #LINE_H,top_px
        cmp.l   top_px,d1
        bhi.s   .done
.line:  clr.l   top_px
        addq.l  #1,top
.done:  movem.l (sp)+,d0-d1/a0
        rts
top_up: movem.l d0-d1/a0,-(sp)
        tst.l   top_px
        beq.s   .line
        sub.l   #LINE_H,top_px
        bra.s   .done
.line:  move.l  top,d0
        beq.s   .done
        subq.l  #1,d0
        move.l  d0,top
        cmp.l   nlines,d0
        bhs.s   .done
        move.l  lhigh,a0
        tst.b   (a0,d0.l)
        bne.s   .done
        move.l  ltop,a0
        move.l  4(a0,d0.l*4),d1
        sub.l   (a0,d0.l*4),d1
        sub.l   #LINE_H,d1
        move.l  d1,top_px
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Line D0 → D0 the one a window further down (D2 1) or up (−1)
page_step:
        move.l  d1,-(sp)
        bsr     y_of
        move.w  rows,d1
        mulu.w  #LINE_H,d1
        tst.l   d2
        bpl.s   .down
        neg.l   d1
.down:  add.l   d1,d0
        bpl.s   .find
        moveq   #0,d0
.find:  bsr     line_at_y
        move.l  (sp)+,d1
        rts

; Each frame the button is held: the text chosen to the pointer (scrolled at the edges), or the thumb
drag:   move.l  d1,d5
        move.l  d2,d6
        cmp.w   #2,dragging
        beq     .thumb
        cmp.w   #4,dragging                     ; a picture's corner
        bne.s   .text
        jmp     pic_drag
.text:
        tst.w   dragging
        beq     none
        move.w  page_y0,d0                      ; at the edges: scrolled
        add.w   #TOP_PAD,d0
        cmp.w   d0,d6
        bge.s   .low
        bsr     top_up
.low:   move.w  page_y1,d0
        subq.w  #2,d0
        cmp.w   d0,d6
        blt.s   .at
        bsr     top_down
        bsr     clamp_top
.at:    bsr     point_pos
        cmp.w   #3,dragging                     ; (a word chosen: on by whole words)
        bne.s   .letter
        bsr     select_word
        move.l  word_a,d0
        cmp.l   anchor,d0
        bhs.s   .from
        move.l  d0,anchor
.from:  move.l  word_b,d0
        cmp.l   cur,d0
        bls     redraw_only
        move.l  d0,cur
        bra     redraw_only
.letter:
        cmp.l   cur,d0
        beq     redraw_only
        move.l  d0,cur
        bra     redraw_only
.thumb: sub.w   grab,d6                         ; the thumb's top where the pointer has it
        sub.w   page_y0,d6
        bpl.s   .pos
        moveq   #0,d6
.pos:   bsr     thumb_place                     ; (D4 its height)
        moveq   #0,d0
        move.w  page_y1,d0
        sub.w   page_y0,d0
        sub.w   d4,d0                           ; how far it goes
        ble     redraw_only
        ext.l   d6
        move.l  d0,d1
        bsr     tall_all
        sub.l   d5,d0
        ble     redraw_only
        mulu.l  d0,d6
        divul.l d1,d2:d6
        move.l  d6,d0
        bsr     top_at
        bsr     clamp_top
        bra     redraw_only

; The wheel: three lines a step
wheel:  muls.w  #3,d1
        beq.s   .done
        bmi.s   .up
.down:  bsr     top_down
        subq.l  #1,d1
        bne.s   .down
        bra.s   .done
.up:    bsr     top_up
        addq.l  #1,d1
        bne.s   .up
.done:  bsr     clamp_top
        bra     redraw_only

; The point D5, D6 on the page → D0 the byte at it (the nearest)
point_pos:
        movem.l d1-d3,-(sp)
        moveq   #0,d0
        move.w  d6,d0
        sub.w   page_y0,d0
        sub.w   #TOP_PAD,d0
        bpl.s   .below
        moveq   #0,d0
.below: and.l   #$FFFF,d0
        move.l  d0,d1
        move.l  top,d0
        bsr     y_of
        add.l   top_px,d0
        add.l   d1,d0
        bsr     line_at_y
        moveq   #0,d1
        move.w  d5,d1
        sub.w   text_x,d1
        bpl.s   .right
        moveq   #0,d1
.right: mulu.w  #UNIT_PX,d1
        bsr     pos_near
        movem.l (sp)+,d1-d3
        rts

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

key:    move.w  #0,dragging
        tst.w   setup
        bne     setup_key
        tst.w   asking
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
        jsr     spell_key                       ; the spelling's bar
        beq     redraw
        tst.w   ffocus                          ; typed in the find bar
        bmi.s   .page
        bsr     field_key
        beq     redraw
.page:  btst    #3,d3                           ; Cmd
        bne     cmd_key
        btst    #1,d3                           ; (Ctrl: not typed)
        bne     none
        tst.l   d1
        beq.s   .key
        cmp.l   #32,d1
        blo     none
        cmp.l   #127,d1
        beq     none
        moveq   #U_TYPE,d0
        bsr     remember
        move.l  d1,d0
        bsr     type_char
        bra     .typed
.key:   cmp.w   #KEY_RETURN,d2
        beq.s   .ret
        cmp.w   #KEY_ENTER,d2
        bne.s   .back
.ret:   moveq   #U_TYPE,d0
        bsr     remember
        bsr     new_paragraph
        bra     .typed
.back:  cmp.w   #KEY_BACKSPACE,d2
        bne.s   .del
        moveq   #U_DEL,d0
        bsr     remember
        bsr     backspace
        bra     .typed
.del:   cmp.w   #KEY_DELETE,d2
        bne.s   .tab
        moveq   #U_DEL,d0
        bsr     remember
        bsr     delete
        bra     .typed
.tab:   cmp.w   #KEY_TAB,d2
        bne.s   .esc2
        moveq   #U_TYPE,d0
        bsr     remember
        bsr     tab
.typed: move.l  cur,u_cur                       ; (typing or deleting on from here: the same step)
        bra     redraw
.esc2:  cmp.w   #KEY_ESC,d2                     ; Esc: the find bar closed
        bne.s   .move
        tst.w   finding
        beq.s   .move
        clr.w   finding
        bra     redraw
.move:  bsr     move_key                        ; Z set if it was one
        bne     none
        bra     redraw

; The moving keys (D2, D3 those held), Shift choosing → Z set if it was one
move_key:
        movem.l d0-d1/d4-d7,-(sp)
        move.l  d3,d7
        move.l  cur,d0
        bsr     line_of
        move.l  d0,d6                           ; its line
        cmp.w   #KEY_LEFT,d2
        bne.s   .right
        move.w  #-1,goal
        bsr     sel_range                       ; (something chosen, no Shift: to its start)
        beq.s   .l1
        btst    #0,d7
        bne.s   .l1
        move.l  d0,cur
        bra     .moved
.l1:    move.l  cur,d0
        beq     .moved
        bsr     prev_char
        move.l  d0,cur
        bra     .moved
.right: cmp.w   #KEY_RIGHT,d2
        bne.s   .up
        move.w  #-1,goal
        bsr     sel_range
        beq.s   .r1
        btst    #0,d7
        bne.s   .r1
        move.l  d1,cur
        bra     .moved
.r1:    move.l  cur,d0
        move.l  len,d1
        subq.l  #1,d1
        cmp.l   d1,d0
        bhs     .moved
        bsr     next_char
        move.l  d0,cur
        bra     .moved
.up:    cmp.w   #KEY_UP,d2
        bne.s   .down
        btst    #3,d7                           ; Cmd+Up: the top
        bne     .top
        tst.l   d6
        beq     .start
        subq.l  #1,d6
        bra     .vert
.down:  cmp.w   #KEY_DOWN,d2
        bne.s   .home
        btst    #3,d7                           ; Cmd+Down: the end
        bne     .end
        move.l  d6,d0
        addq.l  #1,d0
        cmp.l   nlines,d0
        bhs     .eol
        move.l  d0,d6
        bra     .vert
.home:  cmp.w   #KEY_HOME,d2
        bne.s   .endk
.start: move.w  #-1,goal
        move.l  lines,a0
        move.l  (a0,d6.l*4),cur
        bra     .moved
.endk:  cmp.w   #KEY_END,d2
        bne.s   .pgup
.eol:   move.w  #-1,goal
        move.l  d6,d0
        bsr     line_last
        move.l  d0,cur
        bra     .moved
.pgup:  cmp.w   #KEY_PAGEUP,d2
        bne.s   .pgdn
        moveq   #-1,d0
        bra.s   .page
.pgdn:  cmp.w   #KEY_PAGEDOWN,d2
        bne     .not
        moveq   #1,d0
.page:  bsr     page_top
        move.l  d2,d4
        move.l  d0,d2
        move.l  d6,d0
        bsr     page_step
        move.l  d0,d6
        move.l  d4,d2
        bra     .vert
.top:   clr.l   cur
        move.w  #-1,goal
        bra     .moved
.end:   move.l  len,d0
        subq.l  #1,d0
        move.l  d0,cur
        move.w  #-1,goal
        bra     .moved
.vert:  tst.w   goal                            ; up or down: to the column it was at
        bpl.s   .goal
        move.l  cur,d0
        bsr     line_of
        move.l  cur,d1
        bsr     pos_x
        divu.l  #UNIT_PX/10,d0                  ; (in tenths of a pixel)
        move.w  d0,goal
.goal:  moveq   #0,d1
        move.w  goal,d1
        mulu.w  #UNIT_PX/10,d1
        move.l  d6,d0
        bsr     pos_near
        move.l  d0,cur
        bsr.s   .after
        bra.s   .yes
.moved: bsr.s   .after
.yes:   moveq   #0,d0                           ; (Z set: it was one)
        movem.l (sp)+,d0-d1/d4-d7
        cmp.w   d0,d0
        rts
.not:   movem.l (sp)+,d0-d1/d4-d7
        moveq   #1,d0
        rts
.after: btst    #0,d7                           ; Shift: chosen from where it was
        bne.s   .shift
        move.l  cur,anchor
.shift: bsr     take_style
        bsr     clamp_top
        rts

; Keys with Cmd (D2 the key, D3 those held)
cmd_key:
        cmp.w   #KEY_Z,d2                       ; Cmd+Z undoes, Shift redoes
        bne.s   .f
        btst    #0,d3
        bne     do_redo
        bra     do_undo
.f:     cmp.w   #KEY_F,d2
        beq     open_find
        cmp.w   #KEY_G,d2
        beq     find_again
        cmp.w   #KEY_K,d2
        bne.s   .sv
        jmp     spell_next
.sv:
        cmp.w   #KEY_S,d2
        bne.s   .o
        btst    #0,d3
        bne     save_sheet
        bra     do_save
.o:     cmp.w   #KEY_O,d2
        beq     open_sheet
        cmp.w   #KEY_P,d2
        beq     print_doc
        cmp.w   #KEY_A,d2
        beq     do_all
        cmp.w   #KEY_X,d2
        beq     do_cut
        cmp.w   #KEY_C,d2
        beq     do_copy
        cmp.w   #KEY_V,d2
        beq     do_paste
        cmp.w   #KEY_B,d2
        beq     do_bold
        cmp.w   #KEY_I,d2
        bne.s   .u
        btst    #0,d3                           ; (Shift: a picture)
        beq     do_italic
        jmp     pic_sheet
.u:
        cmp.w   #KEY_U,d2
        beq     do_under
        moveq   #1,d0                           ; Shift+Cmd+. a size larger, Shift+Cmd+, smaller
        cmp.w   #KEY_PERIOD,d2
        beq.s   .step
        moveq   #-1,d0
        cmp.w   #KEY_COMMA,d2
        bne.s   .place
.step:  btst    #0,d3
        bne     do_step
        bra     none
.place: moveq   #0,d0
        cmp.w   #KEY_L,d2
        beq     do_place
        moveq   #1,d0
        cmp.w   #KEY_E,d2
        beq     do_place
        moveq   #2,d0
        cmp.w   #KEY_R,d2
        beq     do_place
        bsr     move_key                        ; Cmd+Up and Cmd+Down
        bne     none
        bra     redraw

; An item of its menu
menu_chosen:
        clr.l   msg
        cmp.w   #M_SUGGEST,d1
        blo.s   .open
        jmp     spell_chosen
.open:
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     do_save
        cmp.w   #M_SAVEAS,d1
        beq     save_sheet
        cmp.w   #M_PRINT,d1
        beq     print_doc
        cmp.w   #M_BOLD,d1
        beq     do_bold
        cmp.w   #M_ITALIC,d1
        beq     do_italic
        cmp.w   #M_UNDER,d1
        beq     do_under
        cmp.w   #M_CUT,d1
        beq     do_cut
        cmp.w   #M_COPY,d1
        beq     do_copy
        cmp.w   #M_PASTE,d1
        beq     do_paste
        cmp.w   #M_ALL,d1
        beq     do_all
        cmp.w   #M_FIND,d1
        beq     open_find
        cmp.w   #M_FINDNEXT,d1
        beq     find_again
        cmp.w   #M_SETUP,d1
        beq     open_setup
        cmp.w   #M_PICTURE,d1
        bne.s   .sizes
        jmp     pic_sheet
.sizes:
        moveq   #1,d0
        cmp.w   #M_LARGER,d1
        beq     do_step
        moveq   #-1,d0
        cmp.w   #M_SMALLER,d1
        beq     do_step
        cmp.w   #M_FONT,d1
        blo.s   .place
        cmp.w   #M_SIZE,d1
        bhs.s   .size
        sub.w   #M_FONT,d1
        bra     do_font
.size:  sub.w   #M_SIZE,d1
        cmp.w   #NSIZES,d1
        blo     do_size
        bra     none
.place:
        move.l  d1,d0
        sub.w   #M_LEFT,d0
        bmi     none
        cmp.w   #2,d0
        bhi     none
        bra     do_place

; ── What is done ─────────────────────────────────────────────────────────────

do_bold:
        moveq   #B_BOLD,d0
        bra.s   do_style
do_italic:
        moveq   #B_ITALIC,d0
        bra.s   do_style
do_under:
        moveq   #B_UNDER,d0
; Style bit D0 on or off: for the letters chosen (on, unless they all have it), or those typed next
do_style:
        move.l  d0,d4                           ; (the bit)
        bsr     sel_range
        bne.s   .chosen
        eor.w   d4,tstyle
        bra     redraw_only
.chosen:
        move.l  d0,-(sp)
        moveq   #U_OTHER,d0
        bsr     remember
        move.l  (sp)+,d0
        move.l  styles,a0
        move.l  text,a1
        move.l  d0,d2                           ; all of them have it?
        bra.s   .test
.all:   cmp.b   #10,(a1,d2.l)
        beq.s   .t1
        cmp.b   #PIC_MARK,(a1,d2.l)
        beq.s   .t1
        move.b  (a0,d2.l),d3
        and.b   d4,d3
        beq.s   .set
.t1:    addq.l  #1,d2
.test:  cmp.l   d1,d2
        blo.s   .all
        moveq   #0,d5                           ; they do: off
        bra.s   .apply
.set:   moveq   #-1,d5                          ; not: on
.apply: move.l  d0,d2
        bra.s   .next
.each:  cmp.b   #10,(a1,d2.l)                   ; (a paragraph's end keeps its place, no style)
        beq.s   .n1
        cmp.b   #PIC_MARK,(a1,d2.l)             ; (a picture's is which it is)
        beq.s   .n1
        move.b  (a0,d2.l),d3
        or.b    d4,d3
        tst.l   d5
        bne.s   .put
        eor.b   d4,d3
.put:   move.b  d3,(a0,d2.l)
.n1:    addq.l  #1,d2
.next:  cmp.l   d1,d2
        blo.s   .each
        move.w  #1,modified
        bsr     mark_chosen
        bsr     layout
        bsr     take_style
        bra     redraw

; The paragraphs chosen (or the cursor's) at place D0: 0 left, 1 in the middle, 2 right
do_place:
        move.l  d0,-(sp)
        moveq   #U_OTHER,d0
        bsr     remember
        move.l  (sp)+,d0
        lsl.b   #A_SHIFT,d0
        move.l  d0,d4
        bsr     sel_range
        move.l  d1,d5                           ; the last paragraph's: the one with the last letter
        cmp.l   d0,d1
        beq.s   .one
        subq.l  #1,d5
.one:   move.l  styles,a0
.para:  bsr     para_end                        ; D0 → D0 its 10
        move.b  (a0,d0.l),d1
        and.b   #$FF-A_MASK,d1
        or.b    d4,d1
        move.b  d1,(a0,d0.l)
        cmp.l   d5,d0
        bhs.s   .done
        addq.l  #1,d0
        bra.s   .para
.done:  move.w  #1,modified
        bsr     layout
        bra     redraw

; All chosen
do_all: clr.l   anchor
        move.l  len,d0
        subq.l  #1,d0
        move.l  d0,cur
        bra     redraw

; Cut, copy, paste: the host's clipboard, plain text (and the scrap, for pictures: write_picture.i)
do_cut: bsr     sel_range
        beq     beep_none
        move.l  d0,-(sp)
        moveq   #U_OTHER,d0
        bsr     remember
        move.l  (sp)+,d0
        bsr     clip_put
        bsr     del_sel
        bsr     layout
        bra     redraw
do_copy:
        bsr     sel_range
        beq     beep_none
        bsr     clip_put
        bra     redraw_only
do_paste:
        move.l  clip,HOST+HOST_ARG0
        move.l  #CLIP_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d1
        bgt.s   .letters
        jmp     pic_paste                       ; no letters there: a picture
.letters:
        cmp.l   #CLIP_MAX,d1
        bls.s   .some
        move.l  #CLIP_MAX,d1
.some:  move.l  clip,a0                         ; only letters and line ends kept
        move.l  a0,a1
        move.l  d1,d2
        bra.s   .next
.each:  move.b  (a0)+,d0
        cmp.b   #10,d0
        beq.s   .keep
        cmp.b   #9,d0
        bne.s   .ctl
        moveq   #' ',d0
.ctl:   cmp.b   #32,d0
        blo.s   .next
.keep:  move.b  d0,(a1)+
.next:  subq.l  #1,d2
        bpl.s   .each
        move.l  a1,d1
        sub.l   clip,d1
        beq     beep_none
        moveq   #0,d5
        jsr     own_match                       ; copied here, with pictures: they too
        bne.s   paste_clip
paste_own:
        moveq   #1,d5
paste_clip:                                     ; (D1 bytes in clip; D5 1: there are pictures among them)
        moveq   #U_OTHER,d0
        bsr     remember
        bsr     del_sel
        move.l  cur,d0                          ; its line ends: the place of the paragraph pasted in
        bsr     para_end
        move.l  styles,a0
        move.b  (a0,d0.l),d6
        and.b   #A_MASK,d6
        move.l  cur,d7
        move.l  clip,a0
        moveq   #0,d2
        move.w  tstyle,d2
        bsr     insert
        bne     redraw
        move.l  text,a0
        move.l  styles,a1
.ends:  cmp.l   cur,d7
        bhs.s   .pasted
        cmp.b   #10,(a0,d7.l)
        bne.s   .e1
        move.b  d6,(a1,d7.l)
.e1:    addq.l  #1,d7
        bra.s   .ends
.pasted:
        tst.l   d5
        beq.s   .laid
        jsr     own_marks
.laid:  bsr     layout
        bra     redraw

; What is chosen (D0 to D1) onto the host's clipboard
clip_put:
        movem.l d0-d1,-(sp)
        jsr     pic_copy
        bne.s   .done
        sub.l   d0,d1
        add.l   text,d0
        move.l  d0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
.done:  movem.l (sp)+,d0-d1
        rts

; The letter D0 (a code point) typed, in the style typed
type_char:
        movem.l d0-d2/a0,-(sp)
        bsr     del_sel
        bsr     utf8_encode                     ; → utf_buf, D1 its bytes
        lea     utf_buf,a0
        moveq   #0,d2
        move.w  tstyle,d2
        bsr     insert
        bsr     layout
        movem.l (sp)+,d0-d2/a0
        rts

; Tab: spaces to the next fifth letter
tab:    move.l  cur,d0
        bsr     line_of
        move.l  cur,d1
        bsr     col_of
        divu.w  #5,d0
        swap    d0
        moveq   #5,d1
        sub.w   d0,d1
        ext.l   d1
        bsr     del_sel
        lea     spaces,a0
        moveq   #0,d2
        move.w  tstyle,d2
        bsr     insert
        bra     layout

; Return: the paragraph ends here, the new one at the place it had
new_paragraph:
        bsr     del_sel
        move.l  cur,d0
        bsr     para_end
        move.l  styles,a0
        moveq   #0,d2
        move.b  (a0,d0.l),d2
        and.b   #A_MASK,d2
        lea     newline,a0
        moveq   #1,d1
        bsr     insert
        move.l  cur,d0                          ; (an empty paragraph after it: in the look typed too)
        move.l  text,a0
        cmp.b   #10,(a0,d0.l)
        bne.s   .laid
        move.l  looks,a0
        move.b  tlook+1,(a0,d0.l)
.laid:  bra     layout

; Backspace: what is chosen, or the letter before the cursor (two paragraphs one: the first's place)
backspace:
        bsr     sel_range
        bne.s   .sel
        move.l  cur,d1
        beq     beep
        move.l  d1,d0
        bsr     prev_char
        bra.s   take_out
.sel:   bsr     del_sel
        bra     layout

; Delete: what is chosen, or the letter at the cursor
delete: bsr     sel_range
        bne.s   .sel
        move.l  cur,d0
        move.l  len,d1
        subq.l  #1,d1
        cmp.l   d1,d0
        bhs     beep
        bsr     next_char
        move.l  d0,d1
        move.l  cur,d0
        bra.s   take_out
.sel:   bsr     del_sel
        bra     layout

; Bytes D0 to D1 taken out (a paragraph's end among them: the next keeps the first's place)
take_out:
        move.l  text,a0
        cmp.b   #10,(a0,d0.l)
        bne.s   .out
        move.l  styles,a1
        move.b  (a1,d0.l),d2
        and.b   #A_MASK,d2
        move.l  d0,-(sp)
        move.l  d1,d0
        bsr     para_end
        move.b  (a1,d0.l),d3
        and.b   #$FF-A_MASK,d3
        or.b    d2,d3
        move.b  d3,(a1,d0.l)
        move.l  (sp)+,d0
.out:   bsr     remove
        bra     layout

; ── The text ─────────────────────────────────────────────────────────────────

; What is chosen → D0 its start, D1 its end; Z set if nothing is
sel_range:
        move.l  cur,d0
        move.l  anchor,d1
        cmp.l   d1,d0
        bls.s   .ordered
        exg     d0,d1
.ordered:
        cmp.l   d0,d1
        rts

; What is chosen taken out (the cursor where it started)
del_sel:
        movem.l d0-d1,-(sp)
        bsr     sel_range
        beq.s   .none
        move.l  len,d0                          ; (the last paragraph's end stays)
        subq.l  #1,d0
        cmp.l   d0,d1
        bls.s   .end
        move.l  d0,d1
.end:   bsr     sel_range
        bsr     take_out_plain
.none:  movem.l (sp)+,d0-d1
        rts
take_out_plain:
        move.l  len,-(sp)
        subq.l  #1,(sp)
        cmp.l   (sp)+,d1
        bls.s   .ok
        move.l  len,d1
        subq.l  #1,d1
.ok:    bra     remove

; Bytes D1 at A0 put in at the cursor, each in style D2 and the look typed → Z set if there was room (a beep if
; not)
insert: movem.l d0-d5/a0-a3,-(sp)
        move.l  len,d0
        add.l   d1,d0
        cmp.l   #TEXT_MAX,d0
        bhi     .full
        clr.w   words_ok
        move.l  cur,d0
        bsr     ed_put
        move.l  a0,a3                           ; A3 them
        move.l  d1,d4                           ; D4 how many
        move.l  len,d1
        sub.l   cur,d1                          ; those after them moved on
        lea     text,a2
        moveq   #3-1,d5
.table: move.l  (a2)+,a0
        add.l   cur,a0
        lea     (a0,d4.l),a1
        bsr     bytes_up
        dbf     d5,.table
        move.l  text,a0                         ; they put in
        add.l   cur,a0
        move.l  styles,a1
        add.l   cur,a1
        move.l  looks,a2
        add.l   cur,a2
        move.w  tlook,d5
        move.l  d4,d3
        bra.s   .cnext
.copy:  move.b  (a3)+,(a0)+
        move.b  d2,(a1)+
        move.b  d5,(a2)+
.cnext: subq.l  #1,d3
        bpl.s   .copy
        add.l   d4,len
        add.l   d4,cur
        move.l  cur,anchor
        move.w  #1,modified
        movem.l (sp)+,d0-d5/a0-a3
        cmp.w   d0,d0                           ; (Z set)
        rts
.full:  bsr     beep
        move.l  #txt_full,msg
        movem.l (sp)+,d0-d5/a0-a3
        moveq   #1,d0                           ; (Z clear; D0 changed)
        rts

; Bytes D0 to D1 (not included) taken out; the cursor at D0
remove: movem.l d0-d5/a0-a2,-(sp)
        move.l  d1,d2
        sub.l   d0,d2                           ; how many
        ble.s   .done
        clr.w   words_ok
        bsr     ed_cut
        move.l  d1,d3
        move.l  len,d1
        sub.l   d3,d1                           ; those after them moved back
        lea     text,a2
        moveq   #3-1,d5
.table: move.l  (a2)+,a1
        lea     (a1,d3.l),a0
        add.l   d0,a1
        bsr     bytes_down
        dbf     d5,.table
        sub.l   d2,len
        move.l  d0,cur
        move.l  d0,anchor
        move.w  #1,modified
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts

; Byte D0 → D0 the letter before it
prev_char:
        movem.l d1/a0,-(sp)
        move.l  text,a0
.back:  tst.l   d0
        beq.s   .done
        subq.l  #1,d0
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.done:  movem.l (sp)+,d1/a0
        rts

; Byte D0 → D0 the letter after it
next_char:
        movem.l d1/a0,-(sp)
        move.l  text,a0
.on:    addq.l  #1,d0
        cmp.l   len,d0
        bhs.s   .done
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .on
.done:  movem.l (sp)+,d1/a0
        rts

; Byte D0 → D0 its paragraph's end (its 10)
para_end:
        move.l  a0,-(sp)
        move.l  text,a0
.find:  cmp.b   #10,(a0,d0.l)
        beq.s   .done
        addq.l  #1,d0
        cmp.l   len,d0
        blo.s   .find
        move.l  len,d0
        subq.l  #1,d0
.done:  move.l  (sp)+,a0
        rts

; Byte D0 → D0 its paragraph's place (0 left, 1 middle, 2 right)
place_of:
        move.l  a0,-(sp)
        bsr     para_end
        move.l  styles,a0
        move.b  (a0,d0.l),d0
        and.l   #A_MASK,d0
        lsr.b   #A_SHIFT,d0
        cmp.b   #2,d0
        bls.s   .done
        moveq   #0,d0
.done:  move.l  (sp)+,a0
        rts

; The style typed from the cursor on: the letter's before it (in its paragraph), else the one at it
take_style:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  text,a0
        move.l  styles,a1
        move.l  looks,a2
        move.l  cur,d0
        beq.s   .at
        cmp.b   #10,-1(a0,d0.l)
        beq.s   .at
        subq.l  #1,d0
        bra.s   .take
.at:    cmp.b   #10,(a0,d0.l)
        bne.s   .take
        clr.w   tstyle                          ; (an empty paragraph's: its look)
        bra.s   .look
.take:  cmp.b   #PIC_MARK,(a0,d0.l)             ; (a picture has neither: what is after it)
        bne.s   .letter
        clr.w   tstyle
        addq.l  #1,d0
        cmp.b   #PIC_MARK,(a0,d0.l)
        bne.s   .look
        clr.w   tlook
        bra.s   .done
.letter:
        moveq   #0,d1
        move.b  (a1,d0.l),d1
        and.w   #B_STYLE,d1
        move.w  d1,tstyle
.look:  moveq   #0,d1
        move.b  (a2,d0.l),d1
        move.w  d1,tlook
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; The word at byte D0 chosen (letters to the spaces at each side)
select_word:
        movem.l d0-d2/a0,-(sp)
        move.l  text,a0
        move.l  d0,d1
.left:  tst.l   d0
        beq.s   .right
        move.b  -1(a0,d0.l),d2
        cmp.b   #' ',d2
        beq.s   .right
        cmp.b   #10,d2
        beq.s   .right
        subq.l  #1,d0
        bra.s   .left
.right: move.b  (a0,d1.l),d2
        cmp.b   #' ',d2
        beq.s   .done
        cmp.b   #10,d2
        beq.s   .done
        addq.l  #1,d1
        cmp.l   len,d1
        blo.s   .right
.done:  move.l  d0,anchor
        move.l  d1,cur
        move.w  #-1,goal
        movem.l (sp)+,d0-d2/a0
        rts

; Line D0 → D0 its start, D1 its end (the next one's start)
line_span:
        move.l  a0,-(sp)
        move.l  lines,a0
        move.l  d0,d1
        addq.l  #1,d1
        cmp.l   nlines,d1
        blo.s   .next
        move.l  len,d1
        bra.s   .start
.next:  move.l  (a0,d1.l*4),d1
.start: move.l  (a0,d0.l*4),d0
        move.l  (sp)+,a0
        rts

; Line D0 → D0 the last byte the cursor may be at in it (before its last letter, or its 10)
line_last:
        move.l  d1,-(sp)
        bsr     line_span
        move.l  d1,d0
        subq.l  #1,d0
        move.l  (sp)+,d1
        rts

; Byte D0 → D0 its line
line_of:
        movem.l d1-d3/a0,-(sp)
        move.l  lines,a0
        moveq   #0,d1                           ; (the lines from D1 to D2, it among them)
        move.l  nlines,d2
.half:  move.l  d2,d3
        sub.l   d1,d3
        cmp.l   #1,d3
        bls.s   .found
        lsr.l   #1,d3
        add.l   d1,d3
        cmp.l   (a0,d3.l*4),d0
        blo.s   .lower
        move.l  d3,d1
        bra.s   .half
.lower: move.l  d3,d2
        bra.s   .half
.found: move.l  d1,d0
        movem.l (sp)+,d1-d3/a0
        rts

; Line D0, byte D1 in it → D0 its letter in the line
col_of: movem.l d1-d3/a0,-(sp)
        move.l  lines,a0
        move.l  (a0,d0.l*4),d2
        move.l  text,a0
        moveq   #0,d0
.count: cmp.l   d1,d2
        bhs.s   .done
        move.b  (a0,d2.l),d3
        and.b   #$C0,d3
        cmp.b   #$80,d3
        beq.s   .on
        addq.l  #1,d0
.on:    addq.l  #1,d2
        bra.s   .count
.done:  movem.l (sp)+,d1-d3/a0
        rts

; Line D0 → D0 how many letters its place puts before it (in the middle, or at the right)
x_off:  movem.l d1-d4/a0,-(sp)
        move.l  lalign,a0
        moveq   #0,d4
        move.b  (a0,d0.l),d4
        beq.s   .left
        bsr     line_span                       ; its letters, without the spaces after them
        move.l  text,a0
.trim:  cmp.l   d0,d1
        bls.s   .count
        move.b  -1(a0,d1.l),d2
        cmp.b   #10,d2
        beq.s   .cut
        cmp.b   #' ',d2
        bne.s   .count
.cut:   subq.l  #1,d1
        bra.s   .trim
.count: moveq   #0,d3
.each:  cmp.l   d1,d0
        bhs.s   .counted
        move.b  (a0,d0.l),d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        beq.s   .on
        addq.l  #1,d3
.on:    addq.l  #1,d0
        bra.s   .each
.counted:
        moveq   #0,d0
        move.w  cols,d0
        sub.l   d3,d0
        bpl.s   .room
        moveq   #0,d0
.room:  cmp.b   #2,d4
        beq.s   .done
        lsr.l   #1,d0
        bra.s   .done
.left:  moveq   #0,d0
.done:  movem.l (sp)+,d1-d4/a0
        rts

; The first line shown, as far as it may go; and the cursor in sight after a change
clamp_top:
        movem.l d0-d3/a0,-(sp)
        bsr     max_top                         ; → D0, D1
        move.l  top,d2
        cmp.l   d2,d0
        bgt.s   .low
        blt.s   .far
        cmp.l   top_px,d1
        bge.s   .low
.far:   move.l  d0,top
        move.l  d1,top_px
.low:   move.l  top,d2
        bpl.s   .in
        clr.l   top
        clr.l   top_px
        bra.s   .done
.in:    tst.l   top_px                          ; (a picture still, and as tall?)
        beq.s   .done
        move.l  lhigh,a0
        tst.b   (a0,d2.l)
        bne.s   .not
        move.l  ltop,a0
        move.l  4(a0,d2.l*4),d3
        sub.l   (a0,d2.l*4),d3
        cmp.l   top_px,d3
        bhi.s   .done
.not:   clr.l   top_px
.done:  movem.l (sp)+,d0-d3/a0
        rts

; After a change: the cursor in sight, its title as it is, the cursor not blinking
changed:
        movem.l d0-d3,-(sp)
        move.l  frames,t0
        clr.w   blink
        bsr     make_title
        move.l  cur,d0
        bsr     line_of
        cmp.l   top,d0
        bgt.s   .below
        beq.s   .first
        move.l  d0,top
        clr.l   top_px
        bra.s   .shown
.first: move.l  d0,d1                           ; (the first, a picture: all of it, if there is room)
        addq.l  #1,d0
        bsr     y_of
        exg     d0,d1
        bsr     y_of
        sub.l   d0,d1
        moveq   #0,d3
        move.w  band,d3
        cmp.l   d3,d1
        bhi.s   .shown
        clr.l   top_px
        bra.s   .shown
.below: move.l  d0,d2                           ; as far down as it takes to show all of its line
        addq.l  #1,d0
        bsr     y_of
        move.l  d0,d1
        moveq   #0,d3
        move.w  band,d3
.down:  move.l  top,d0
        cmp.l   d2,d0
        bge.s   .shown
        bsr     y_of
        add.l   top_px,d0
        neg.l   d0
        add.l   d1,d0
        cmp.l   d3,d0
        ble.s   .shown
        bsr     top_down
        bra.s   .down
.shown: bsr     clamp_top
        movem.l (sp)+,d0-d3
        rts

; ── Undone, redone ──────────────────────────────────────────────────────────

; Before a change of kind D0 (U_TYPE, U_DEL, U_OTHER): the text as it is kept to come back to (and
; nothing to redo), unless it goes on with the change before: typing or deleting on from where it was
remember:
        movem.l d0-d2/a0,-(sp)
        cmp.w   #U_OTHER,d0
        beq.s   .keep
        cmp.w   u_kind,d0
        bne.s   .keep
        move.l  cur,d1
        cmp.l   u_cur,d1
        bne.s   .keep
        cmp.l   anchor,d1                       ; (something chosen: a step of its own)
        beq.s   .done
.keep:  move.w  d0,u_kind
        move.l  fbuf,a0
        bsr     snap_write
        move.l  #UNDO_MAX,r_bot
        bsr     push_undo
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The text as it is (its length, the cursor, where the choice starts, its bytes, their styles, their looks) at A0
snap_write:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  len,(a0)+
        move.l  cur,(a0)+
        move.l  anchor,(a0)+
        move.l  a0,a1
        move.l  len,d1
        lea     text,a2
        moveq   #3-1,d0
.table: move.l  (a2)+,a0
        bsr     bytes_down
        add.l   d1,a1
        dbf     d0,.table
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The text put back as it was kept at A0
snap_read:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  (a0)+,len
        move.l  (a0)+,cur
        move.l  (a0)+,anchor
        move.l  len,d1
        lea     text,a2
        moveq   #3-1,d0
.table: move.l  (a2)+,a1
        bsr     bytes_down
        add.l   d1,a0
        dbf     d0,.table
        clr.w   words_ok
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The text kept at A0 → D2 its bytes
snap_size:
        move.l  (a0),d2
        mulu.l  #3,d2
        add.l   #12,d2
        rts

; The text kept at A0 onto the steps undone: after the others, its size after it (the oldest
; dropped to make room; none kept if it is larger than all of it)
push_undo:
        movem.l d0-d2/a0-a1,-(sp)
        bsr     snap_size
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
        move.l  d2,d1
        bsr     bytes_down
        add.l   d2,a1
        move.l  d2,(a1)
        addq.l  #4,d2
        add.l   d2,u_top
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The text kept at A0 onto the steps to redo: before the others, from the top down, its size first
push_redo:
        movem.l d0-d2/a0-a1,-(sp)
        bsr     snap_size
.room:  move.l  r_bot,d0
        sub.l   d2,d0
        subq.l  #4,d0
        cmp.l   u_top,d0
        bge.s   .fits
        tst.l   u_top
        beq.s   .done
        bsr     drop_oldest
        bra.s   .room
.fits:  move.l  d0,r_bot
        move.l  ubuf,a1
        add.l   d0,a1
        move.l  d2,(a1)+
        move.l  d2,d1
        bsr     bytes_down
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The oldest step undone forgotten (the rest moved down)
drop_oldest:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  ubuf,a0
        bsr     snap_size
        addq.l  #4,d2                           ; (its size after it)
        move.l  ubuf,a1
        lea     (a1,d2.l),a0
        move.l  u_top,d0
        sub.l   d2,d0
        move.l  d0,u_top
        move.l  d0,d1
        bsr     bytes_down
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Cmd+Z: the text as it was before the last step (as it is now, to be redone)
do_undo:
        tst.l   u_top
        beq     beep_none
        move.l  fbuf,a0                         ; (as it is, aside)
        bsr     snap_write
        move.l  ubuf,a1                         ; the last step's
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

; Shift+Cmd+Z: the step undone last done again
do_redo:
        cmp.l   #UNDO_MAX,r_bot
        beq     beep_none
        move.l  fbuf,a0
        bsr     snap_write
        move.l  ubuf,a0
        add.l   r_bot,a0
        move.l  (a0)+,d2
        add.l   d2,r_bot
        addq.l  #4,r_bot
        bsr     snap_read
        move.l  fbuf,a0
        bsr     push_undo
undone: clr.w   u_kind                          ; (what is typed next: a step of its own)
        move.w  #1,modified
        move.w  #-1,goal
        bsr     layout
        bsr     take_style
        bsr     changed
        bra     redraw

; ── Found, replaced ─────────────────────────────────────────────────────────

; Cmd+F: the find bar, what is chosen (a line of it) to be found
open_find:
        clr.w   sp_bar
        move.w  #1,finding
        clr.w   ffocus
        bsr     sel_range
        beq.s   .cur
        move.l  d1,d2
        sub.l   d0,d2
        cmp.l   #FB_ROOM-1,d2
        bhs.s   .cur
        move.l  text,a0
        add.l   d0,a0
        lea     find_buf,a1
        subq.l  #1,d2
.cp:    move.b  (a0)+,d0
        cmp.b   #10,d0
        beq.s   .cur
        cmp.b   #PIC_MARK,d0
        beq.s   .cur
        move.b  d0,(a1)+
        dbf     d2,.cp
        clr.b   (a1)
.cur:   lea     find_buf,a0
        bsr     letters
        move.w  d0,fcur0
        bra     redraw

; Cmd+G: found again (the bar opened if there is nothing to find)
find_again:
        tst.b   find_buf
        beq     open_find
        bsr     find_next
        bra     redraw

; A key for the find bar's field in use (D1–D3 as EV_KEY gives it) → Z set if it was the bar's
field_key:
        movem.l d0-d5/a0,-(sp)
        tst.l   d1
        bne.s   .field
        cmp.w   #KEY_ESC,d2                     ; Esc closes it
        bne.s   .tab
        clr.w   finding
        move.w  #-1,ffocus
        bra.s   .took
.tab:   cmp.w   #KEY_TAB,d2                     ; Tab: the other field
        bne.s   .ret
        eor.w   #1,ffocus
        bra.s   .took
.ret:   cmp.w   #KEY_RETURN,d2                  ; Return: the next found, or replaced and the next
        beq.s   .go
        cmp.w   #KEY_ENTER,d2
        bne.s   .field
.go:    tst.w   ffocus
        bne.s   .repl
        bsr     find_next
        bra.s   .took
.repl:  bsr     replace_one
        bra.s   .took
.field: lea     find_buf,a0
        moveq   #0,d5
        move.w  fcur0,d5
        tst.w   ffocus
        beq.s   .f0
        lea     repl_buf,a0
        move.w  fcur1,d5
.f0:    ext.l   d5
        moveq   #FB_ROOM,d4
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi.s   .not
        tst.w   ffocus
        bne.s   .c1
        move.w  d0,fcur0
        bra.s   .took
.c1:    move.w  d0,fcur1
.took:  movem.l (sp)+,d0-d5/a0
        cmp.w   d0,d0                           ; (Z set)
        rts
.not:   movem.l (sp)+,d0-d5/a0
        moveq   #1,d0                           ; (Z clear; D0 changed)
        rts

; The letters of the UTF-8 at A0 → D0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.each:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .each
        addq.l  #1,d0
        bra.s   .each
.done:  movem.l (sp)+,d1/a0
        rts

; The find bar pressed (D5, D6 the point): a field to type in, Next, Replace, All
find_press:
        tst.w   finding
        beq     none
        moveq   #FB_X1,d1
        bsr     .hit
        bne.s   .f2
        clr.w   ffocus
        lea     find_buf,a0
        move.w  fcur0,d4
        bsr     .at
        move.w  d0,fcur0
        bra     redraw
.f2:    move.l  #FB_X2,d1
        bsr     .hit
        bne.s   .next
        move.w  #1,ffocus
        lea     repl_buf,a0
        move.w  fcur1,d4
        bsr     .at
        move.w  d0,fcur1
        bra     redraw
.next:  move.l  #FB_NX,d1
        moveq   #FB_NW,d3
        bsr     .btn
        bne.s   .rp
        bsr     find_next
        bra     redraw
.rp:    move.l  #FB_RX,d1
        moveq   #FB_RW,d3
        bsr     .btn
        bne.s   .all
        bsr     replace_one
        bra     redraw
.all:   move.l  #FB_AX,d1
        moveq   #FB_AW,d3
        bsr     .btn
        bne     none
        bsr     replace_all
        bra     redraw
.hit:   moveq   #FB_W,d3                        ; (the field at D1: Z set if pressed)
.btn:   moveq   #0,d2
        move.w  page_y1,d2
        addq.w  #FB_Y,d2
        moveq   #FB_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        seq     d0                              ; (pressed: 0, Z set)
        tst.b   d0
        rts
.at:    move.l  d5,d2                           ; (where in the field at D1: its letter)
        moveq   #FB_W,d3
        move.w  d4,d5
        ext.l   d5
        rom     ROM_GUIFIELDHIT
        move.l  d2,d5
        rts

; What is found (find_buf) next, from what is chosen on (round from the start again): chosen, and
; in sight; a beep and "Not found" if it is nowhere
find_next:
        movem.l d0-d4,-(sp)
        bsr     find_len
        beq.s   .none
        bsr     sel_range                       ; from the end of what is chosen
        move.l  d1,d4
        move.l  d4,d0
        move.l  len,d2
        bsr     scan
        bpl.s   .found
        moveq   #0,d0                           ; (round from the start)
        move.l  d4,d2
        add.l   d3,d2
        bsr     scan
        bmi.s   .none
.found: move.l  d0,anchor
        add.l   d3,d0
        move.l  d0,cur
        move.w  #-1,goal
        bsr     take_style
        bsr     changed
        clr.l   msg
        bra.s   .done
.none:  bsr     beep
        move.l  #txt_notfound,msg
.done:  movem.l (sp)+,d0-d4
        rts

; find_buf's bytes → D3 (Z set: none)
find_len:
        move.l  a0,-(sp)
        lea     find_buf,a0
        moveq   #-1,d3
.nb:     addq.l  #1,d3
        tst.b   (a0)+
        bne.s   .nb
        move.l  (sp)+,a0
        tst.l   d3
        rts

; The first byte from D0 where what is found (D3 bytes) is, ending before D2 → D0 (−1: none, N set)
scan:   move.l  d2,-(sp)
        sub.l   d3,d2                           ; (its last start)
.each:  cmp.l   d2,d0
        bgt.s   .none
        cmp.l   len,d0
        bge.s   .none
        bsr     match_at
        beq.s   .yes
        addq.l  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.yes:   move.l  (sp)+,d2
        tst.l   d0
        rts

; Has the text what is found (D3 bytes) at byte D0, letters' case aside? → Z set if it has
match_at:
        movem.l d0-d6/a1-a2,-(sp)
        move.l  d0,d6
        add.l   d3,d6
        cmp.l   len,d6
        bhi.s   .no
        move.l  text,a1
        add.l   d0,a1
        lea     find_buf,a2
        moveq   #0,d4                           ; the bytes before (the text's, the found's)
        moveq   #0,d5
        move.l  d3,d2
        subq.l  #1,d2
.each:  move.b  (a1)+,d0                        ; the text's byte, small (D4 the one before)
        move.b  d0,d6
        bsr     fold
        move.b  d6,d4
        move.b  d0,d1
        move.b  (a2)+,d0                        ; the found's (D5 the one before)
        move.b  d0,d6
        exg     d4,d5
        bsr     fold
        move.b  d6,d4
        exg     d4,d5
        cmp.b   d0,d1
        bne.s   .no
        dbf     d2,.each
        movem.l (sp)+,d0-d6/a1-a2
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,d0-d6/a1-a2
        moveq   #1,d1                           ; (Z clear)
        rts

; The byte D0 (D4 the byte before it) as a small letter: A–Z, and À–Þ in UTF-8 (after $C3)
fold:   cmp.b   #'A',d0
        blo.s   .c3
        cmp.b   #'Z',d0
        bhi.s   .c3
        add.b   #32,d0
        rts
.c3:    cmp.b   #$C3,d4
        bne.s   .done
        cmp.b   #$80,d0
        blo.s   .done
        cmp.b   #$9E,d0
        bhi.s   .done
        cmp.b   #$97,d0                         ; (× is not a letter)
        beq.s   .done
        add.b   #$20,d0
.done:  rts

; Replace: what is chosen, if it is what is found, replaced; then the next found
replace_one:
        movem.l d0-d3,-(sp)
        bsr     find_len
        beq.s   .next
        bsr     sel_range
        move.l  d1,d2
        sub.l   d0,d2
        cmp.l   d3,d2
        bne.s   .next
        bsr     match_at
        bne.s   .next
        moveq   #U_OTHER,d0
        bsr     remember
        bsr     sel_range
        bsr     replace_at
        bsr     layout
.next:  bsr     find_next
        movem.l (sp)+,d0-d3
        rts

; Bytes D0 to D1 replaced by repl_buf (or the text A0), in the style and the look of the first → Z set if there was
; room; the cursor after it
replace_at:
        move.l  a0,-(sp)
        lea     repl_buf,a0
        bsr.s   replace_by
        move.l  (sp)+,a0                        ; (Z as it was)
        rts
replace_by:
        movem.l d0-d2/a0,-(sp)
        move.l  a0,-(sp)
        move.l  styles,a0
        moveq   #0,d2
        move.b  (a0,d0.l),d2
        and.b   #B_STYLE,d2
        move.w  tlook,-(sp)
        move.l  looks,a0
        move.b  (a0,d0.l),tlook+1
        bsr     remove
        move.l  2(sp),a0                        ; (over the look kept there)
        moveq   #-1,d1
.nb:     addq.l  #1,d1
        tst.b   (a0,d1.l)
        bne.s   .nb
        bsr     insert
        sne     d1
        move.w  (sp)+,tlook
        addq.l  #4,sp
        tst.b   d1                              ; (Z as insert had it)
        movem.l (sp)+,d0-d2/a0
        rts

; All: what is found replaced everywhere, a step undone at once; "N replaced"
replace_all:
        movem.l d0-d5/a0-a1,-(sp)
        bsr     find_len
        beq.s   .none
        moveq   #0,d0                           ; is it there at all?
        move.l  len,d2
        bsr     scan
        bmi.s   .none
        moveq   #U_OTHER,d0
        bsr     remember
        moveq   #0,d4                           ; D4 where to look on from, D5 how many
        moveq   #0,d5
.each:  move.l  d4,d0
        move.l  len,d2
        bsr     scan
        bmi.s   .done
        move.l  d0,d1
        add.l   d3,d1
        bsr     replace_at
        bne.s   .done                           ; (no room)
        move.l  cur,d4
        addq.l  #1,d5
        cmp.l   #TEXT_MAX,d5
        blo.s   .each
.done:  move.l  cur,anchor
        bsr     layout
        bsr     changed
        lea     rep_msg,a1                      ; "N replaced"
        move.l  d5,d0
        bsr     number
        lea     txt_replaced,a0
        bsr     append
        move.l  #rep_msg,msg
        bra.s   .out
.none:  bsr     beep
        move.l  #txt_notfound,msg
.out:   movem.l (sp)+,d0-d5/a0-a1
        rts

; The find bar, in place of the status line: Find and Replace, Next, Replace and All, a message after
draw_find:
        moveq   #0,d1
        moveq   #0,d2
        move.w  page_y1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d6
        move.w  page_y1,d6                      ; D6 its top
        lea     txt_find,a0
        moveq   #FB_FL,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_replace,a0
        move.l  #FB_RL,d1
        rom     ROM_GFXTEXT
        lea     find_buf,a0
        moveq   #FB_X1,d1
        moveq   #0,d5
        move.w  fcur0,d5
        tst.w   ffocus
        beq.s   .c0
        moveq   #-1,d5
.c0:    bsr.s   .field
        lea     repl_buf,a0
        move.l  #FB_X2,d1
        moveq   #0,d5
        move.w  fcur1,d5
        cmp.w   #1,ffocus
        beq.s   .c1
        moveq   #-1,d5
.c1:    bsr.s   .field
        lea     txt_next,a0
        move.l  #FB_NX,d1
        moveq   #FB_NW,d3
        bsr.s   .button
        lea     txt_replace,a0
        move.l  #FB_RX,d1
        moveq   #FB_RW,d3
        bsr.s   .button
        lea     txt_all,a0
        move.l  #FB_AX,d1
        moveq   #FB_AW,d3
        bsr.s   .button
        move.l  msg,d0
        beq.s   .done
        move.l  d0,a0
        move.l  #FB_MSG,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts
.field: move.l  d6,d2
        addq.l  #FB_Y,d2
        moveq   #FB_W,d3
        moveq   #FB_H,d4
        rom     ROM_GUIFIELD
        rts
.button:
        move.l  d6,d2
        addq.l  #FB_Y,d2
        moveq   #FB_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        rts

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
        sub.l   a1,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw_only

; The sheet's file chosen (A0, D1 what for): opened (here if this one is empty and has no file, an
; .n68w in a window of its own otherwise); or the text saved as it
fs_chosen:
        cmp.w   #S_PICTURE,d1
        bne.s   .text
        jmp     pic_from_file
.text:  cmp.w   #S_OPEN,d1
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
.other: bsr     is_n68w                         ; an .n68w: NovaOS opens it in a window of its own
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

; The text saved as new_path, its file from now on (or the one it had, if it cannot be)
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

; Whether the path A0 ends with .n68w → Z set if it does
is_n68w:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; (its 0)
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #5,d0
        blo.s   .no
        lea     -5(a1),a0
        lea     txt_dotn68w,a1
.cmp:   move.b  (a0)+,d0
        beq.s   .yes
        cmp.b   #'A',d0
        blo.s   .low
        cmp.b   #'Z',d0
        bhi.s   .low
        add.b   #'a'-'A',d0
.low:   cmp.b   (a1)+,d0
        beq.s   .cmp
.no:    moveq   #1,d0
        bra.s   .done
.yes:   tst.b   (a1)
        bne.s   .no
        moveq   #0,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The file keep names read: an .n68w as it is, any other as text (a line a paragraph) → Z set if it was
load_doc:
        movem.l d1-d4/a0-a2,-(sp)
        lea     keep,a0
        jsr     wp_load                         ; (all of it, its pictures too, in memory of its own)
        bmi.s   .part
        move.l  wp_file,doc_at
        bra.s   .have
.part:  move.l  fbuf,a1                         ; (too large: as much of it as a text can be)
        move.l  a1,doc_at
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .fail
.have:  move.l  d0,d3                           ; its size
        bsr     empty
        move.l  doc_at,a0
        cmp.l   #FILE_HEAD,d3
        blo     .text
        cmp.l   #"N68W",(a0)
        bne     .text
        move.w  6(a0),d0                        ; its line's letters
        bsr     set_cols
        move.l  8(a0),d1                        ; its text's length
        beq     .fail
        cmp.l   #TEXT_MAX-1,d1
        bhi     .fail
        move.l  d1,d2
        add.l   d2,d2
        add.l   #FILE_HEAD,d2
        cmp.l   d3,d2
        bhi     .fail
        lea     FILE_HEAD(a0),a1                ; the text, then its styles
        move.l  text,a2
        move.l  d1,d2
        bra.s   .tn
.tc:    move.b  (a1)+,(a2)+
.tn:    subq.l  #1,d2
        bpl.s   .tc
        move.l  styles,a2
        move.l  d1,d2
        bra.s   .sn
.sc:    move.b  (a1)+,(a2)+
.sn:    subq.l  #1,d2
        bpl.s   .sc
        move.l  looks,a2                        ; (the typewriter's, unless it says others)
        move.l  d1,d2
        bra.s   .ln
.lc:    clr.b   (a2)+
.ln:    subq.l  #1,d2
        bpl.s   .lc
        move.l  d1,d2                           ; after them: PAGE, its spacing, its header and footer
        add.l   d2,d2
        add.l   #FILE_HEAD+5,d2
        cmp.l   d3,d2
        bhi.s   .nopage
        cmp.b   #'P',(a1)
        bne.s   .nopage
        cmp.b   #'A',1(a1)
        bne.s   .nopage
        cmp.b   #'G',2(a1)
        bne.s   .nopage
        cmp.b   #'E',3(a1)
        bne.s   .nopage
        move.l  a1,-(sp)
        add.l   d3,(sp)                         ; (its end, past which nothing is read)
        move.l  d2,d0
        sub.l   #5,d0
        sub.l   d0,(sp)
        addq.l  #4,a1
        moveq   #0,d0
        move.b  (a1)+,d0
        cmp.w   #2,d0
        bls.s   .sp
        moveq   #0,d0
.sp:    move.w  d0,spacing
        lea     hdr_buf,a2
        bsr     .hf
        lea     ftr_buf,a2
        bsr     .hf
        addq.l  #4,sp
.nopage:
        move.l  d1,len
        move.l  doc_at,a2                       ; after that, its letters' fonts and sizes, its pictures
        add.l   d3,a2
        bsr     looks_load                      ; → A1 after them
        jsr     pics_load
        bra     .ended
.hf:    moveq   #FB_ROOM-2,d0                   ; a 0-ended text at A1 (no further than the end pushed before) → A2
.hfc:   cmp.l   4(sp),a1
        bhs.s   .hfe
        move.b  (a1)+,(a2)
        beq.s   .hfd
        addq.l  #1,a2
        dbf     d0,.hfc
.hfe:   clr.b   (a2)
.hfd:   rts
.text:  move.l  text,a1                         ; a text: its letters, a 10 a line, tabs as spaces
        move.l  styles,a2
        moveq   #0,d1                           ; its length
        moveq   #0,d2                           ; the line's letter
.byte:  subq.l  #1,d3
        bmi.s   .read
        cmp.l   #TEXT_MAX-9,d1
        bhs.s   .cutoff
        move.b  (a0)+,d0
        cmp.b   #9,d0
        beq.s   .tab
        cmp.b   #10,d0
        beq.s   .put
        cmp.b   #32,d0
        blo.s   .byte                           ; (CR and the rest left out)
        move.b  d0,d4
        and.b   #$C0,d4
        cmp.b   #$80,d4
        beq.s   .put
        addq.l  #1,d2
.put:   move.b  d0,(a1)+
        clr.b   (a2)+
        addq.l  #1,d1
        cmp.b   #10,d0
        bne.s   .byte
        moveq   #0,d2
        bra.s   .byte
.tab:   moveq   #' ',d0                         ; to the next eighth letter
        move.b  d0,(a1)+
        clr.b   (a2)+
        addq.l  #1,d1
        addq.l  #1,d2
        move.l  d2,d4
        and.l   #7,d4
        bne.s   .tab
        bra.s   .byte
.cutoff:
        move.l  #txt_cutoff,msg
.read:  move.l  d1,len
        move.l  looks,a1
        bra.s   .cn
.cl:    clr.b   (a1)+
.cn:    subq.l  #1,d1
        bpl.s   .cl
.ended: move.l  text,a1                         ; its last paragraph ended
        move.l  len,d1
        beq.s   .add
        cmp.b   #10,-1(a1,d1.l)
        beq.s   .laid
.add:   move.b  #10,(a1,d1.l)
        move.l  styles,a1
        clr.b   (a1,d1.l)
        move.l  looks,a1
        clr.b   (a1,d1.l)
        addq.l  #1,len
.laid:  clr.w   modified
        clr.l   cur
        clr.l   anchor
        clr.l   top
        clr.l   top_px
        bsr     take_style
        bsr     layout
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  jsr     wp_drop
        movem.l (sp)+,d1-d4/a0-a2
        tst.l   d0
        rts

; The text saved as keep names it: an .n68w with its styles, any other name as plain text → Z set
; if it was (a beep and a message if not)
save_doc:
        movem.l d1-d3/a0,-(sp)
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .fail
        move.l  d0,d3
        lea     keep,a0
        bsr     is_n68w
        bne     .text
        lea     file_head,a0                    ; its head: "N68W", 1, its line's letters, its length
        move.w  cols,6(a0)
        move.l  len,8(a0)
        move.l  d3,d1
        moveq   #FILE_HEAD,d2
        rom     ROM_WRITE
        cmp.l   #FILE_HEAD,d0
        bne     .close
        move.l  d3,d1
        move.l  text,a0
        move.l  len,d2
        rom     ROM_WRITE
        cmp.l   len,d0
        bne.s   .close
        move.l  d3,d1
        move.l  styles,a0
        move.l  len,d2
        rom     ROM_WRITE
        cmp.l   len,d0
        bne.s   .close
        bsr     page_block                      ; its page's settings, if they are not the usual
        tst.l   d2
        beq.s   .looks
        move.l  d3,d1
        rom     ROM_WRITE
        cmp.l   d2,d0
        bne.s   .close
.looks: bsr     looks_save                      ; its letters' fonts and sizes, if they have any
        tst.l   d0
        bne.s   .close
        jsr     pics_save                       ; its pictures
        tst.l   d0
        bne.s   .close
        move.l  len,d0
        bra.s   .close
.text:  jsr     pic_none                        ; (without its pictures) → D2
        move.l  d3,d1
        move.l  fbuf,a0
        rom     ROM_WRITE
        move.l  #txt_plain,msg
        cmp.l   d2,d0
        bne.s   .close
        move.l  len,d0
.close: move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   len,d1
        bne.s   .fail
        clr.w   modified
        cmp.l   #txt_plain,msg
        beq.s   .saved
        move.l  #txt_saved,msg
.saved: bsr     make_title
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0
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
        lea     txt_write,a1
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

; ── Printed ──────────────────────────────────────────────────────────────────

; Each page on the printer: a few lines over it, an inch at the left, its lines as they are on the
; screen (bold, italic and underlined as ESC/P has them), its number under it, and fed out
print_doc:
        movem.l d0-d2/a1,-(sp)                  ; Print's sheet first (ROM_PRINTASK: the printer, the pages, the copies)
        moveq   #0,d1
        moveq   #0,d2
        sub.l   a1,a1
        rom     ROM_PRINTASK
        tst.l   d0
        movem.l (sp)+,d0-d2/a1                  ; (the flags as they are)
        bne.s   .pask
        jmp     none                            ; (Cancel)
.pask:  bsr     any_font                        ; (letters in fonts: printed as they are, write_print.i)
        beq.s   .typed
        jsr     print_pages
        bne     .laid
        move.w  #1,plain                        ; (no memory for that: in the printer's own letters, laid out so)
        bsr     layout
.typed:
        lea     prn_reset,a0
        bsr     prn_str
        moveq   #0,d7                           ; the line
        clr.w   prn_page
.page:  addq.w  #1,prn_page
        lea     prn_crlf,a0                     ; over it: a line, its header (or another), a line
        bsr     prn_str
        lea     hdr_buf,a0
        bsr     prn_centred
        lea     prn_crlf,a0
        bsr     prn_str
        move.w  spacing,d0                      ; its lines as far apart as it says
        beq.s   .single
        lea     prn_spacings,a0
        move.l  (a0,d0.w*4),a0
        bsr     prn_str
.single:
        moveq   #0,d6                           ; its lines
        lea     page_lines,a0
        move.w  (a0,d0.w*2),d5                  ; D5 how many
.line:  cmp.l   nlines,d7
        bhs.s   .foot
        cmp.w   d5,d6
        bhs.s   .foot
        move.l  lhigh,a0
        tst.b   (a0,d7.l)
        beq.s   .picture
        move.l  d7,d0
        bsr     prn_line
        addq.l  #1,d7
        addq.w  #1,d6
        bra.s   .line
.picture:
        move.l  d7,d0
        jsr     pic_line                        ; → D1 the lines it takes
        tst.w   d6
        beq.s   .fits
        move.w  d6,d0
        add.w   d1,d0
        cmp.w   d5,d0                           ; no room for it: the next page's first
        bhi.s   .foot
.fits:  jsr     prn_picture
        add.w   d1,d6
        addq.l  #1,d7
        bra.s   .line
.foot:  move.w  d5,d0                           ; (a short last page's lines made up, so its foot is in its place)
        sub.w   d6,d0
        bra.s   .fn
.fill:  lea     prn_crlf,a0
        bsr     prn_str
.fn:    dbf     d0,.fill
        tst.w   spacing                         ; its footer, in the middle under it
        beq.s   .foot1
        lea     prn_single,a0
        bsr     prn_str
.foot1: lea     prn_crlf,a0
        bsr     prn_str
        bsr     prn_str
        lea     ftr_buf,a0
        bsr     prn_centred
        lea     prn_ff,a0                       ; (fed out)
        bsr     prn_str
        cmp.l   nlines,d7
        blo     .page
        tst.w   plain
        beq.s   .laid
        clr.w   plain
        bsr     layout
.laid:  lea     keep,a0                         ; printed under its name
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
        bra     redraw_only

; The header or footer at A0 to the printer, in the middle of the line, # its page's number; nothing
; but the line's end if it is empty
prn_centred:
        movem.l d0-d2/a0-a2,-(sp)
        lea     hf_buf,a1                       ; # made the number
.each:  move.b  (a0)+,d0
        beq.s   .made
        cmp.b   #'#',d0
        bne.s   .put
        moveq   #0,d0
        move.w  prn_page,d0
        bsr     number
        bra.s   .each
.put:   move.b  d0,(a1)+
        cmp.l   #hf_buf+FB_ROOM+16,a1
        blo.s   .each
.made:  clr.b   (a1)
        lea     prn_buf,a1
        tst.b   hf_buf
        beq.s   .end
        lea     hf_buf,a0
        bsr     letters
        moveq   #0,d1
        move.w  cols,d1
        sub.l   d0,d1
        bpl.s   .half
        moveq   #0,d1
.half:  lsr.l   #1,d1
        add.w   prn_margin,d1
        bra.s   .pn
.pad:   move.b  #' ',(a1)+
.pn:    dbf     d1,.pad
        lea     hf_buf,a0
        bsr     append
.end:   move.b  #13,(a1)+
        move.b  #10,(a1)+
        clr.b   (a1)
        lea     prn_buf,a0
        bsr     prn_str
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The page's settings as they always are: single lines, no header, its number in the footer
page_defaults:
        move.l  d0,-(sp)
        moveq   #COLS,d0
        bsr     set_cols
        move.l  (sp)+,d0
        clr.w   spacing
        clr.b   hdr_buf
        movem.l a0-a1,-(sp)
        lea     txt_footer0,a0
        lea     ftr_buf,a1
.c:     move.b  (a0)+,(a1)+
        bne.s   .c
        movem.l (sp)+,a0-a1
        rts

; A line's letters D0 (others: 65): the paper as wide on the screen, the margin printed (the line in
; the middle of the 85 letters of a sheet's width)
set_cols:
        movem.l d0-d1,-(sp)
        cmp.w   #COLS_MIN,d0
        blo.s   .std
        cmp.w   #COLS_MAX,d0
        bls.s   .ok
.std:   moveq   #COLS,d0
.ok:    move.w  d0,cols
        moveq   #2*MARGIN,d1
        add.w   d0,d1
        mulu.w  #CELL,d1
        move.w  d1,paper_w
        moveq   #85,d1
        sub.w   d0,d1
        lsr.w   #1,d1
        move.w  d1,prn_margin
        movem.l (sp)+,d0-d1
        rts

; The page's settings as a file has them (after its styles) → A0 them, D2 their bytes (0: as always)
page_block:
        movem.l d0/a1,-(sp)
        moveq   #0,d2
        tst.w   spacing
        bne.s   .make
        tst.b   hdr_buf
        bne.s   .make
        lea     ftr_buf,a0
        lea     txt_footer0,a1
.same:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .make
        tst.b   d0
        bne.s   .same
        bra.s   .done
.make:  lea     page_buf,a1
        move.b  #'P',(a1)+
        move.b  #'A',(a1)+
        move.b  #'G',(a1)+
        move.b  #'E',(a1)+
        move.b  spacing+1,(a1)+
        lea     hdr_buf,a0
.h:     move.b  (a0)+,(a1)+
        bne.s   .h
        lea     ftr_buf,a0
.f:     move.b  (a0)+,(a1)+
        bne.s   .f
        move.l  a1,d2
        sub.l   #page_buf,d2
.done:  lea     page_buf,a0
        movem.l (sp)+,d0/a1
        rts

; ── Page Setup ──────────────────────────────────────────────────────────────
; A sheet over it: its header and footer (# is a page's number), and how far apart its lines are printed

open_setup:
        lea     hdr_buf,a0                      ; (as they were, should it be cancelled)
        lea     su_keep,a1
        move.w  #(2*FB_ROOM)-1,d0
.keep:  move.b  (a0)+,(a1)+
        dbf     d0,.keep
        move.w  spacing,su_spacing
        move.w  cols,su_cols
        move.w  #1,setup
        clr.w   su_focus
        lea     hdr_buf,a0
        bsr     letters
        move.w  d0,su_cur0
        lea     ftr_buf,a0
        bsr     letters
        move.w  d0,su_cur1
        bra     redraw_only

; Its box → D1, D2 its top left
setup_box:
        moveq   #0,d1
        move.w  win_w,d1
        sub.w   #SU_W,d1
        asr.w   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #SU_H,d2
        asr.w   #1,d2
        rts

draw_setup:
        bsr     setup_box
        movem.l d1-d2,-(sp)
        move.l  #SU_W,d3
        move.l  #SU_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp),d1-d2
        lea     txt_setup,a0
        add.w   #SU_LX,d1
        add.w   #12,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d7                           ; the two fields
.field: movem.l (sp),d1-d2
        move.l  d7,d0
        mulu.w  #26,d0
        add.w   d0,d2
        add.w   #38,d2
        movem.l d1-d2,-(sp)
        add.w   #SU_LX,d1
        addq.w  #3,d2
        lea     txt_header,a0
        tst.w   d7
        beq.s   .lab
        lea     txt_footer,a0
.lab:   moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d2
        add.w   #SU_FX,d1
        move.l  #SU_FW,d3
        moveq   #FB_H+2,d4
        lea     hdr_buf,a0
        moveq   #0,d5
        move.w  su_cur0,d5
        tst.w   d7
        beq.s   .f0
        lea     ftr_buf,a0
        move.w  su_cur1,d5
.f0:    cmp.w   su_focus,d7
        beq.s   .f1
        moveq   #-1,d5
.f1:    rom     ROM_GUIFIELD
        addq.w  #1,d7
        cmp.w   #2,d7
        blo     .field
        movem.l (sp),d1-d2                      ; (a word on #)
        add.w   #SU_FX,d1
        add.w   #38+52+2,d2
        lea     txt_hash,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp),d1-d2                      ; how far apart: three of them, one chosen
        add.w   #SU_LX,d1
        add.w   #38+52+24,d2
        lea     txt_spacing,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d7
.radio: bsr     su_radio                        ; → D1, D2, A0
        moveq   #0,d5
        cmp.w   spacing,d7
        bne.s   .r0
        moveq   #1,d5
.r0:    rom     ROM_GUIRADIO
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .radio
        movem.l (sp),d1-d2                      ; the line's letters: four of them
        add.w   #SU_LX,d1
        add.w   #38+52+24+26,d2
        lea     txt_width,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d7
.wradio:
        bsr     su_wradio                       ; → D1, D2, A0, D3 its letters
        moveq   #0,d5
        cmp.w   cols,d3
        bne.s   .w0
        moveq   #1,d5
.w0:    rom     ROM_GUIRADIO
        addq.w  #1,d7
        cmp.w   #4,d7
        blo.s   .wradio
        moveq   #0,d7
.button:
        bsr     su_button                       ; → D1–D4, A0
        moveq   #0,d5                           ; (OK the one Return presses)
        tst.w   d7
        bne.s   .b1
        moveq   #1,d5
.b1:    rom     ROM_GUIBUTTON
        addq.w  #1,d7
        cmp.w   #2,d7
        blo.s   .button
        addq.l  #8,sp
        rts

; Its radio D7 (0 single, 1 one and a half, 2 double) → D1, D2 its place, A0 its label
su_radio:
        bsr     setup_box
        add.w   #SU_FX,d1
        move.w  d7,d0
        mulu.w  #84,d0
        add.w   d0,d1
        add.w   #38+52+22,d2
        lea     su_spacings,a0
        move.l  (a0,d7.w*4),a0
        rts

; Its width D7 (0–3) → D1, D2 its place, A0 its label, D3 its letters
su_wradio:
        bsr     setup_box
        add.w   #SU_FX,d1
        move.w  d7,d0
        mulu.w  #70,d0
        add.w   d0,d1
        add.w   #38+52+22+26,d2
        lea     su_widths,a0
        moveq   #0,d3
        move.w  (a0,d7.w*2),d3
        lea     su_wlabels,a0
        move.l  (a0,d7.w*4),a0
        rts

; Its button D7 (0 OK, 1 Cancel) → D1–D4 its place, A0 its label
su_button:
        bsr     setup_box
        add.w   #SU_W-(2*(BTN_W+8)),d1
        move.w  d7,d0
        mulu.w  #BTN_W+8,d0
        add.w   d0,d1
        add.w   #SU_H-BTN_H-14,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        lea     txt_ok,a0
        tst.w   d7
        beq.s   .done
        lea     txt_cancel,a0
.done:  rts

; A press on it (D1, D2): a field to type in, how far apart, OK or Cancel
setup_press:
        move.l  d1,d5
        move.l  d2,d6
        moveq   #0,d7                           ; the fields
.field: bsr     setup_box
        add.w   #SU_FX,d1
        move.l  d7,d0
        mulu.w  #26,d0
        add.w   d0,d2
        add.w   #38,d2
        move.l  #SU_FW,d3
        moveq   #FB_H+2,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nf
        move.l  d5,d2                           ; the letter pressed: its cursor there
        moveq   #-1,d5                          ; (its cursor as it was drawn)
        cmp.w   su_focus,d7
        bne.s   .drawn
        moveq   #0,d5
        move.w  su_cur0,d5
        tst.w   d7
        beq.s   .drawn
        move.w  su_cur1,d5
.drawn: move.w  d7,su_focus
        lea     hdr_buf,a0
        tst.w   d7
        beq.s   .h0
        lea     ftr_buf,a0
.h0:    rom     ROM_GUIFIELDHIT
        tst.l   d0
        bpl.s   .cur
        bsr     letters                         ; (past its end: there)
.cur:   tst.w   su_focus
        bne.s   .c1
        move.w  d0,su_cur0
        bra     redraw_only
.c1:    move.w  d0,su_cur1
        bra     redraw_only
.nf:    addq.w  #1,d7
        cmp.w   #2,d7
        blo     .field
        moveq   #0,d7                           ; how far apart
.radio: bsr     su_radio
        moveq   #60,d3
        moveq   #14,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nr
        move.w  d7,spacing
        bsr     layout
        bra     redraw_only
.nr:    addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .radio
        moveq   #0,d7                           ; the line's letters
.wradio:
        bsr     su_wradio
        move.l  d3,-(sp)
        moveq   #56,d3
        moveq   #14,d4
        rom     ROM_GUIHIT
        move.l  (sp)+,d3
        tst.l   d0
        beq.s   .nw
        move.l  d3,d0
        bsr     set_cols
        bsr     layout
        bsr     geom
        bra     redraw_only
.nw:    addq.w  #1,d7
        cmp.w   #4,d7
        blo.s   .wradio
        moveq   #0,d7                           ; the buttons
.button:
        bsr     su_button
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nb
        tst.w   d7
        beq     setup_ok
        bra     setup_cancel
.nb:    addq.w  #1,d7
        cmp.w   #2,d7
        blo.s   .button
        bra     none

; A key on it: typed in its field, Tab the other, Return OK, Esc Cancel
setup_key:
        tst.l   d1
        bne.s   .field
        cmp.w   #KEY_RETURN,d2
        beq     setup_ok
        cmp.w   #KEY_ENTER,d2
        beq     setup_ok
        cmp.w   #KEY_ESC,d2
        beq     setup_cancel
        cmp.w   #KEY_TAB,d2
        bne.s   .field
        eor.w   #1,su_focus
        bra     redraw_only
.field: lea     hdr_buf,a0
        moveq   #0,d5
        move.w  su_cur0,d5
        tst.w   su_focus
        beq.s   .f0
        lea     ftr_buf,a0
        move.w  su_cur1,d5
.f0:    moveq   #FB_ROOM,d4
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        tst.w   su_focus
        bne.s   .c1
        move.w  d0,su_cur0
        bra     redraw_only
.c1:    move.w  d0,su_cur1
        bra     redraw_only

setup_ok:
        clr.w   setup
        move.w  #1,modified                     ; (changed, should it differ)
        bsr     make_title
        bra     redraw_only
setup_cancel:
        clr.w   setup
        lea     su_keep,a0
        lea     hdr_buf,a1
        move.w  #(2*FB_ROOM)-1,d0
.back:  move.b  (a0)+,(a1)+
        dbf     d0,.back
        move.w  su_spacing,spacing
        moveq   #0,d0
        move.w  su_cols,d0
        bsr     set_cols
        bsr     layout
        bsr     geom
        bra     redraw_only

; Line D0 to the printer: the margin, its place's spaces, its letters with their styles
prn_line:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  d0,d7
        lea     prn_buf,a1
        move.w  prn_margin,d1
        subq.w  #1,d1
.margin:
        move.b  #' ',(a1)+
        dbf     d1,.margin
        bsr     x_off
        bra.s   .pn
.pad:   move.b  #' ',(a1)+
.pn:    subq.l  #1,d0
        bpl.s   .pad
        move.l  d7,d0
        bsr     line_span
        move.l  text,a2
        move.l  styles,a3
        moveq   #0,d5                           ; the printer's style
.char:  cmp.l   d1,d0
        bhs.s   .done
        move.b  (a2,d0.l),d2
        cmp.b   #10,d2
        beq.s   .done
        move.b  (a3,d0.l),d6
        and.b   #B_STYLE,d6
        bsr     prn_style
        move.b  d2,(a1)+
        addq.l  #1,d0
        cmp.l   #prn_buf+RUN_MAX-16,a1
        blo.s   .char
.done:  moveq   #0,d6                           ; plain at its end
        bsr     prn_style
        move.b  #13,(a1)+
        move.b  #10,(a1)+
        clr.b   (a1)
        lea     prn_buf,a0
        bsr     prn_str
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The printer's style D5 made D6: ESC E / F bold, ESC 4 / 5 italic, ESC - 1 / 0 underlined, at A1
prn_style:
        move.b  d5,d3
        eor.b   d6,d3
        beq.s   .same
        btst    #0,d3
        beq.s   .ital
        move.b  #27,(a1)+
        move.b  #'F',(a1)
        btst    #0,d6
        beq.s   .bld
        move.b  #'E',(a1)
.bld:     addq.l  #1,a1
.ital:  btst    #1,d3
        beq.s   .undl
        move.b  #27,(a1)+
        move.b  #'5',(a1)
        btst    #1,d6
        beq.s   .ital2
        move.b  #'4',(a1)
.ital2:    addq.l  #1,a1
.undl:  btst    #2,d3
        beq.s   .set
        move.b  #27,(a1)+
        move.b  #'-',(a1)+
        move.b  #'0',(a1)
        btst    #2,d6
        beq.s   .undl2
        move.b  #'1',(a1)
.undl2:    addq.l  #1,a1
.set:   move.b  d6,d5
.same:  rts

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

; The code point D0 as UTF-8 in utf_buf → D1 its bytes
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

; Open and Save As: the file sheet
        include "../files.s"
        include "write_fonts.i"
        include "../outline.s"
        include "write_picture.i"
        include "../vector.s"
        include "../png.s"
        include "../printout.s"
        include "write_print.i"
        include "write_spell.i"

        data

menu:   dc.l    txt_menu
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    M_SETUP
        dc.l    txt_m_setup
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    0
        dc.l    0
        dc.w    M_FIND
        dc.l    txt_m_find
        dc.w    M_FINDNEXT
        dc.l    txt_m_findnext
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    sp_menu
        dc.w    M_SPELLNEXT
        dc.l    txt_m_spell
        dc.w    MENU_MORE                       ; Format: beside it in the bar
        dc.l    txt_mt_format
mi_bold:
        dc.w    M_BOLD
        dc.l    txt_m_bold
mi_italic:
        dc.w    M_ITALIC
        dc.l    txt_m_italic
mi_under:
        dc.w    M_UNDER
        dc.l    txt_m_under
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    fm_menu
        dc.w    MENU_SUB
        dc.l    sz_menu
        dc.w    0
        dc.l    0
mi_left:
        dc.w    M_LEFT
        dc.l    txt_m_left
        dc.w    M_MIDDLE
        dc.l    txt_m_middle
        dc.w    M_RIGHT
        dc.l    txt_m_right
        dc.w    0
        dc.l    0
        dc.w    M_PICTURE
        dc.l    txt_m_picture
        dc.w    -1

; The sizes: a menu beside Format's, and the band's popup (type_menus ticks the one in use)
sz_menu:        dc.l    txt_size
sz_items:
        dc.w    M_SIZE+0
        dc.l    txt_s8
        dc.w    M_SIZE+1
        dc.l    txt_s9
        dc.w    M_SIZE+2
        dc.l    txt_s10
        dc.w    M_SIZE+3
        dc.l    txt_s11
        dc.w    M_SIZE+4
        dc.l    txt_s12
        dc.w    M_SIZE+5
        dc.l    txt_s14
        dc.w    M_SIZE+6
        dc.l    txt_s16
        dc.w    M_SIZE+7
        dc.l    txt_s18
        dc.w    M_SIZE+8
        dc.l    txt_s20
        dc.w    M_SIZE+9
        dc.l    txt_s24
        dc.w    M_SIZE+10
        dc.l    txt_s28
        dc.w    M_SIZE+11
        dc.l    txt_s32
        dc.w    M_SIZE+12
        dc.l    txt_s36
        dc.w    M_SIZE+13
        dc.l    txt_s48
        dc.w    M_SIZE+14
        dc.l    txt_s60
        dc.w    M_SIZE+15
        dc.l    txt_s72
        dc.w    0
        dc.l    0
        dc.w    M_LARGER
        dc.l    txt_m_larger
        dc.w    M_SMALLER
        dc.l    txt_m_smaller
        dc.w    -1

; Its menu at the pointer (APP_POPUP)
popup:  dc.w    M_CUT
        dc.l    txt_m_cut
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    0
        dc.l    0
        dc.w    M_BOLD
        dc.l    txt_m_bold
        dc.w    M_ITALIC
        dc.l    txt_m_italic
        dc.w    M_UNDER
        dc.l    txt_m_under
        dc.w    0
        dc.l    0
        dc.w    M_ALL
        dc.l    txt_m_all
        dc.w    -1

file_head:
        dc.l    "N68W"
        dc.w    1,COLS
        dc.l    0
spaces: dc.b    "     "
newline:
        dc.b    10
txt_menu:       dc.b    "Write",0
txt_mt_format:  dc.b    "Format",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_print:    dc.b    "Print",9,"Cmd+P",0
txt_m_bold:     dc.b    "Bold",9,"Cmd+B",0
txt_m_find:     dc.b    "Find",9,"Cmd+F",0
txt_m_findnext: dc.b    "Find Next",9,"Cmd+G",0
txt_find:       dc.b    "Find",0
txt_replace:    dc.b    "Replace",0
txt_next:       dc.b    "Next",0
txt_all:        dc.b    "All",0
txt_notfound:   dc.b    "Not found",0
txt_words:      dc.b    "   Words ",0
txt_replaced:   dc.b    " replaced",0
txt_m_italic:   dc.b    "Italic",9,"Cmd+I",0
txt_m_under:    dc.b    "Underline",9,"Cmd+U",0
txt_m_left:     dc.b    "Left",9,"Cmd+L",0
txt_m_middle:   dc.b    "Centre",9,"Cmd+E",0
txt_m_right:    dc.b    "Right",9,"Cmd+R",0
txt_m_cut:      dc.b    "Cut",9,"Cmd+X",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_m_all:      dc.b    "Select All",9,"Cmd+A",0
txt_b:          dc.b    "B",0
txt_i:          dc.b    "I",0
txt_u:          dc.b    "U",0
txt_places:     dc.b    "Left",0,"Centre",0,"Right",0,0
txt_page:       dc.b    "Page ",0
txt_of:         dc.b    " of ",0
txt_line:       dc.b    "   Line ",0
txt_column:     dc.b    "   Column ",0
txt_write:      dc.b    "Write",0
txt_star:       dc.b    " *",0
txt_untitled:   dc.b    "untitled.n68w",0
txt_untitled_path:
                dc.b    "/untitled.n68w",0
txt_newname:    dc.b    "/untitled",0
txt_dotn68w:    dc.b    ".n68w",0
txt_t_open:     dc.b    "Open a Text",0
txt_t_saveas:   dc.b    "Save the Text As",0
txt_saved:      dc.b    "Saved",0
txt_plain:      dc.b    "Saved as plain text (no bold, italic or places)",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_notread:    dc.b    "Could not be read",0
txt_savefirst:  dc.b    "Save this one first, or open it in a new window",0
txt_cutoff:     dc.b    "Only its first 256 KB is here",0
txt_full:       dc.b    "No room for more",0
txt_noprinter:  dc.b    "No printer here",0
txt_ask:        dc.b    "Save the changes before it closes?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
prn_reset:      dc.b    27,"@",0
prn_single:     dc.b    27,"2",0                ; 1/6 inch a line
prn_half:       dc.b    27,"A",18,0             ; 18/72
prn_double:     dc.b    27,"A",24,0             ; 24/72
prn_ff:         dc.b    12,0
txt_m_setup:    dc.b    "Page Setup...",0
txt_setup:      dc.b    "Page Setup",0
txt_header:     dc.b    "Header",0
txt_footer:     dc.b    "Footer",0
txt_footer0:    dc.b    "- # -",0
txt_hash:       dc.b    "# is the page's number",0
txt_spacing:    dc.b    "Lines",0
txt_width:      dc.b    "Width",0
txt_w50:        dc.b    "50",0
txt_w60:        dc.b    "60",0
txt_w65:        dc.b    "65",0
txt_w75:        dc.b    "75",0
txt_single:     dc.b    "Single",0
txt_onehalf:    dc.b    "1.5",0
txt_twice:      dc.b    "Double",0
txt_ok:         dc.b    "OK",0
        even
prn_spacings:   dc.l    prn_single,prn_half,prn_double
su_spacings:    dc.l    txt_single,txt_onehalf,txt_twice
su_wlabels:     dc.l    txt_w50,txt_w60,txt_w65,txt_w75
su_widths:      dc.w    50,60,65,75
page_lines:     dc.w    PAGE_LINES,(PAGE_LINES*2)/3,PAGE_LINES/2
prn_crlf:       dc.b    13,10,0
sz_pt:          dc.b    12,8,9,10,11,14,16,18,20,24,28,32,36,48,60,72           ; a look's size in points …
sz_base:        dc.b    11,7,8,9,10,13,15,17,19,22,26,30,33,45,56,67            ; … its line above its baseline,
                dc.b    4,3,3,3,4,4,5,5,5,7,8,9,11,13,16,20                     ;   and below it (look_tall)
ink_ramp:       dc.b    0,41,53,67,43,54,52,52,45,45,148,148,112,40,40,76,76    ; how black a pixel is: on paper …
sel_ramp:       dc.b    0,66,43,54,184,52,45,45,148,148,112,112,112,40,40,76,76 ; … and on what is chosen
txt_look:       dc.b    "LOOK"
txt_font:       dc.b    "Font",0
txt_size:       dc.b    "Size",0
txt_m_larger:   dc.b    "Larger",9,"Shift+Cmd+.",0
txt_m_smaller:  dc.b    "Smaller",9,"Shift+Cmd+,",0
txt_s8:         dc.b    "8",0
txt_s9:         dc.b    "9",0
txt_s10:        dc.b    "10",0
txt_s11:        dc.b    "11",0
txt_s12:        dc.b    "12",0
txt_s14:        dc.b    "14",0
txt_s16:        dc.b    "16",0
txt_s18:        dc.b    "18",0
txt_s20:        dc.b    "20",0
txt_s24:        dc.b    "24",0
txt_s28:        dc.b    "28",0
txt_s32:        dc.b    "32",0
txt_s36:        dc.b    "36",0
txt_s48:        dc.b    "48",0
txt_s60:        dc.b    "60",0
txt_s72:        dc.b    "72",0
txt_typewriter: dc.b    "Typewriter",0
txt_serif:      dc.b    "Serif",0
txt_sans:       dc.b    "Sans",0
txt_serif_f:    dc.b    "serif",0
txt_sans_f:     dc.b    "sans",0
txt_ubold:      dc.b    "_bold",0
txt_n68o:       dc.b    ".n68o",0
fonts_dir:      dc.b    "/system/fonts/",0
fonts_folder:   dc.b    "/system/fonts",0
txt_fontsfull:  dc.b    "This text has five fonts of its own already",0
exts:           dc.b    "n68w",0,0
save_kinds:     dc.b    ".n68w",0,".txt",0,0
        even
icon_pic:       incbin  "write_icon.bin"

        bss

keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
prn_path:   ds.b    264                         ; a printout's path
text:       ds.l    1                           ; the text (in room) …
styles:     ds.l    1                           ; … a style for each of its bytes …
looks:      ds.l    1                           ; … and a look: its font and its size (the three in this order) …
lines:      ds.l    1                           ; … where each line starts …
lalign:     ds.l    1                           ; … its paragraph's place …
lbase:      ds.l    1                           ; … its baseline, from its top …
lown:       ds.l    1                           ; … whether it has letters in fonts …
lhigh:      ds.l    1                           ; … its height (the five in this order) …
ltop:       ds.l    1                           ; … how far down the text it is (after the last: all of it) …
lpage:      ds.l    1                           ; … its page …
clip:       ds.l    1                           ; … what is pasted …
fbuf:       ds.l    1                           ; … a file, as it is read …
ubuf:       ds.l    1                           ; … and the steps undone (from the bottom) and to redo (from the top)
u_top:      ds.l    1                           ; the steps undone: their bytes
r_bot:      ds.l    1                           ; the steps to redo: from here to UNDO_MAX
u_cur:      ds.l    1                           ; where typing or deleting goes on in the same step
u_kind:     ds.w    1                           ; the last step's kind (U_TYPE …, 0 none)
finding:    ds.w    1                           ; the find bar shown
ffocus:     ds.w    1                           ; its field typed in: 0 Find, 1 Replace, −1 none
fcur0:      ds.w    1                           ; the fields' cursors (letters)
fcur1:      ds.w    1
setup:      ds.w    1                           ; Page Setup's sheet open
su_focus:   ds.w    1                           ; its field typed in: 0 Header, 1 Footer
su_cur0:    ds.w    1
su_cur1:    ds.w    1
su_spacing: ds.w    1                           ; as it was
su_cols:    ds.w    1
cols:       ds.w    1                           ; a line's letters (COLS_MIN–COLS_MAX)
paper_w:    ds.w    1                           ; the paper's width on the screen
prn_margin: ds.w    1                           ; the margin printed, in letters
spacing:    ds.w    1                           ; its lines printed: 0 single, 1 one and a half, 2 double
prn_page:   ds.w    1                           ; the page being printed (1 the first)
hdr_buf:    ds.b    FB_ROOM                     ; (the two one after the other)
ftr_buf:    ds.b    FB_ROOM
su_keep:    ds.b    2*FB_ROOM
hf_buf:     ds.b    FB_ROOM+32
page_buf:   ds.b    (2*FB_ROOM)+8
find_buf:   ds.b    FB_ROOM
repl_buf:   ds.b    FB_ROOM
rep_msg:    ds.b    24
len:        ds.l    1                           ; its bytes (its last a 10)
cur:        ds.l    1                           ; the cursor: a byte
anchor:     ds.l    1                           ; where what is chosen starts (cur: nothing)
nlines:     ds.l    1
top:        ds.l    1                           ; the first line shown
top_px:     ds.l    1                           ; … a picture: how much of it is past the top
doc_at:     ds.l    1                           ; its file read
msg:        ds.l    1
frames:     ds.l    1
t0:         ds.l    1
sel0:       ds.l    1                           ; (what is chosen, as a line is drawn)
sel1:       ds.l    1
tstyle:     ds.w    1                           ; the style typed
goal:       ds.w    1                           ; the column Up and Down keep to (−1 none)
modified:   ds.w    1
asking:     ds.w    1
closing:    ds.w    1
word_a:     ds.l    1                           ; the word a double-click chose
word_b:     ds.l    1
dragging:   ds.w    1                           ; 1 the text, 2 the thumb, 3 the text by whole words
grab:       ds.w    1
blink:      ds.w    1
infront:    ds.w    1
win_w:      ds.w    1
win_h:      ds.w    1
page_y0:    ds.w    1
page_y1:    ds.w    1
rows:       ds.w    1                           ; the lines there is room for, of the typewriter's
band:       ds.w    1                           ; … and that room, in pixels
area_w:     ds.w    1
paper_x:    ds.w    1
text_x:     ds.w    1
clip_box:   ds.w    4                           ; the paper's band: left, top, right, bottom
ln_x:       ds.w    1
ln_y:       ds.w    1
ln_top:     ds.w    1
ln_h:       ds.w    1
ln_u:       ds.l    1                           ; where across it a letter is (72000 an inch)
ln_stop:    ds.l    1
run_u:      ds.l    1
la_room:    ds.l    1                           ; layout's: how much a page holds, how wide a line is
la_wide:    ds.l    1
la_para:    ds.l    1
la_end:     ds.l    1                           ; … up to here, in so many lines
la_max:     ds.l    1
la_len:     ds.l    1                           ; … the text's bytes as it was laid out
w_lines:    ds.l    1                           ; … the tables it makes (lines …)
w_align:    ds.l    1
w_base:     ds.l    1
w_own:      ds.l    1
w_high:     ds.l    1
near_lines: ds.b    NEAR_MAX*8
ed_from:    ds.l    1                           ; what has changed since
ed_to:      ds.l    1
ed_on:      ds.w    1
words_ok:   ds.w    1                           ; its words counted, as it is
words_n:    ds.l    1
words_t:    ds.l    1
tlook:      ds.w    1                           ; the look typed
plain:      ds.w    1                           ; laid out as if all letters were the typewriter's (printed so)
ch_font:    ds.w    1                           ; what new_look changes
ch_size:    ds.w    1
ch_step:    ds.w    1
menu_look:  ds.w    1                           ; the look its menus have ticked
lk_key:     ds.w    1                           ; the letters measured and drawn (use_key)
lk_pt:      ds.w    1
lk_fat:     ds.w    1
fam_names:  ds.b    (NFAM-3)*FAM_NAME           ; the text's own fonts
fam_have:   ds.b    NFAM                        ; … and which are read (or looked for)
look_buf:   ds.b    8+((NFAM-3)*FAM_NAME)
font_path:  ds.b    PATH
        even
font_mem:   ds.l    1
fmem_at:    ds.l    1
fonts:      ds.b    2*NFAM*FN_SIZE              ; each font's upright and its bold
fl_n:       ds.w    1                           ; the fonts there are (list_fonts)
fl_names:   ds.b    FL_MAX*FAM_NAME
sym_ent:    ds.b    128
fm_menu:    ds.l    1                           ; the menu of them
fm_items:   ds.b    ((3+FL_MAX)*6)+2
; the letters drawn (outline.s)
pool:       ds.l    1
pool_at:    ds.l    1
lay_font:   ds.l    1
gl_em:      ds.l    1
cv_base:    ds.l    1
cv_bpl:     ds.l    1
ramp_at:    ds.l    1
sx:         ds.l    1
sy:         ds.l    1
cx:         ds.l    1
cy:         ds.l    1
qx:         ds.l    1
qy:         ds.l    1
ex:         ds.l    1
ey:         ds.l    1
lx:         ds.l    1
ly:         ds.l    1
q_n:        ds.l    1
e_top:      ds.l    1
e_bot:      ds.l    1
e_left:     ds.l    1
e_right:    ds.l    1
edge_at:    ds.l    1
ras_dest:   ds.l    1
ras_end:    ds.l    1
ras_row:    ds.l    1
pic_bm:     ds.l    1
lay_slant:  ds.w    1
gl_font:    ds.w    1
gl_hol:     ds.w    1
gl_rot:     ds.w    1
gl_cos:     ds.w    1
gl_sin:     ds.w    1
clip_l:     ds.w    1
clip_t:     ds.w    1
clip_r:     ds.w    1
clip_b:     ds.w    1
base_px:    ds.w    1
under_max:  ds.w    1
ac_n:       ds.w    1
gb_left:    ds.w    1
gb_top:     ds.w    1
gb_w:       ds.w    1
gb_h:       ds.w    1
nedges:     ds.w    1
nflats:     ds.w    1
flat_keep:  ds.w    1
open_c:     ds.w    1
ras_x0:     ds.w    1
ras_y0:     ds.w    1
ras_w:      ds.w    1
ras_h:      ds.w    1
ras_mode:   ds.w    1
acc_min:    ds.w    1
acc_max:    ds.w    1
pic_dw:     ds.w    1
pic_colour: ds.w    1
under_rev:  ds.b    256
slots:      ds.b    SLOTS*SL_SIZE
edges:      ds.b    MAX_EDGES*E_SIZE
cross:      ds.b    (MAX_CROSS+1)*8
eorder:     ds.l    MAX_EDGES
active:     ds.l    MAX_ACTIVE
acc:        ds.b    ACC_MAX+8
flats:      ds.l    3
title:      ds.b    80
name_buf:   ds.b    80
new_path:   ds.b    PATH
old_path:   ds.b    PATH
utf_buf:    ds.b    8
num_buf:    ds.b    12
num_buf2:   ds.b    12
status_buf: ds.b    160
run_buf:    ds.b    RUN_MAX
prn_buf:    ds.b    RUN_MAX
        even
room:                                           ; APP_MEMORY from here: the text and the rest
