; Show: slides, an app (see the manual's Apps), one of NovaOS's office: a talk as slides, each a
; title and a text under it, shown one after the other with the window as large as the screen has
; room for. The letters are the outline fonts (system/fonts/*.n68o), drawn here at any size with
; smooth edges, so a slide is the same in its miniature, in the window and shown.
;
; The slides are miniatures in the strip at the left (a click chooses one; Page Up and Page Down,
; the wheel, and Up and Down while nothing is typed in, the one before and after). The slide chosen
; is large beside them: a click in its title or its text types there (the arrows, Home and End move
; the cursor; Esc leaves it). In the text Return starts a new line, Tab makes the line a point under
; the one above (Shift+Tab, or Backspace at its start, takes it back). In the title Return and Tab
; go to the text.
;
; The bar: New Slide (Cmd+N: after the one chosen), the slide's layout (Title: a title page, its
; text under the title, both in the middle; Bullets: the title at the top, each line a point; Text:
; the same without the points), Play (F5), the show's theme (its colours: Paper, Night, Slate, Sand,
; Forest) and Serif (its letters Serif, else Sans). The menu has Duplicate Slide (Cmd+D), Delete
; Slide (Cmd+Backspace), Move Up and Move Down (Cmd+Up, Cmd+Down) too.
;
; Play shows the slides from the one chosen: Space, Return, Right, Down or a click the next (after
; the last it ends), Left, Up or Backspace the one before, Esc ends it.
;
; A slide may have a picture (show_picture.i): Picture… (Cmd+I) puts a PNG or an .n68i there, Paste
; Picture (Cmd+V) what was copied in Paint, Solid, Folio or Calc, Remove Picture takes it away. It
; fills a slide with nothing else on it, or what there is under the title; it is beside a text, and
; above the title on a title page.
;
; Cmd+S saves, Shift+Cmd+S saves as, Cmd+O opens: a .show is a text, a line a line of a slide
; ("--- bullets" starts one, "# " is its title, "! " its picture's file, "- " a point, "  - " a point
; under it, "| " a line of text), so that the editor reads and writes one too.
;
; Build:  rmac -p -m68040 -i../../../sdk -o show.app show.s

        include "nova68.i"

W               equ     600                     ; its contents' size, at first
H               equ     330
PATH            equ     192
BAR_H           equ     32
STRIP_W         equ     104
FOOT_H          equ     18
TH_W            equ     80                      ; a miniature
TH_H            equ     60
TH_X            equ     18
TH_Y            equ     (BAR_H+8)
TH_PITCH        equ     72
NEW_X           equ     8                       ; the bar's controls
NEW_W           equ     72
LAY_X           equ     88
LAY_W           equ     54
PLAY_X          equ     258
PLAY_W          equ     50
THEME_X         equ     316
THEME_W         equ     116
SERIF_X         equ     442
SERIF_W         equ     70
THEMES          equ     5

SLIDES_MAX      equ     60
TITLE_MAX       equ     160
BODY_MAX        equ     1600
S_LAYOUT        equ     0                       ; W  L_…
S_TITLE         equ     2                       ; its title (Latin-1, ending with 0)
S_BODY          equ     (2+TITLE_MAX)           ; its text: lines with a 10 between, a 9 first: a point under
S_PICTURE       equ     (2+TITLE_MAX+BODY_MAX)  ; its picture's file (UTF-8, ending with 0), none: 0
PICTURE_MAX     equ     160
SLIDE           equ     (S_PICTURE+PICTURE_MAX)
L_TITLE         equ     0
L_BULLETS       equ     1
L_TEXT          equ     2

; a font (an .n68o read)
FN_DATA         equ     0                       ; L  its file in memory, 0 none
FN_LUT          equ     4                       ; 256 W: where each letter is in its table, −1 none
FN_SIZE         equ     (4+512)
FONT_MAX        equ     $12000                  ; a font's file, at most

; the letters drawn, kept: a picture each (a byte a pixel, 0–4: how much of it is ink)
G_W             equ     0
G_H             equ     2
G_LEFT          equ     4                       ; its left column from the pen
G_TOP           equ     6                       ; its top row above the baseline
G_DATA          equ     8
GC_SLOTS        equ     2048
GC_FULL         equ     1500
POOL            equ     $180000
SCAN_MAX        equ     2048                    ; a letter's rows × 4, at most
CROSS           equ     31                      ; an outline's crossings of a row, at most
BUCKET          equ     64
GW_MAX          equ     1000

; a row of the slide shown large, for the cursor and the pointer
R_FIELD         equ     0
R_START         equ     2
R_END           equ     4
R_X             equ     6
R_Y             equ     8
R_H             equ     10
R_SIZE          equ     12
R_FONT          equ     14
ROW             equ     16
ROWS_MAX        equ     96

FILE_MAX        equ     $30000
LINE_MAX        equ     400

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_BLACK         equ     76

KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_TAB         equ     $2B
KEY_F5          equ     $3E
KEY_I           equ     $0C

M_OPEN          equ     1
M_SAVE          equ     2
M_SAVEAS        equ     3
M_NEW           equ     4
M_DUP           equ     5
M_DEL           equ     6
M_UP            equ     7
M_DOWN          equ     8
M_PLAY          equ     9
M_PICTURE       equ     10
M_PASTE         equ     11
M_NOPICTURE     equ     12
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2
S_PICTURES      equ     3

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    ((4*FONT_MAX)+(SCAN_MAX*BUCKET)+FILE_MAX+(GC_SLOTS*8)+POOL)
        dc.l    exts
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPK_OFFICE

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
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_CLOSE,d0
        beq     closed
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: its memory shared out, the fonts read, an empty show (or the one NovaOS kept)
open:   move.l  d1,d7
        move.w  #W,win_w
        move.w  #H,win_h
        lea     room,a0
        move.l  a0,font_mem
        add.l   #4*FONT_MAX,a0
        move.l  a0,buckets
        add.l   #SCAN_MAX*BUCKET,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,gtable
        add.l   #GC_SLOTS*8,a0
        move.l  a0,pool
        bsr     load_fonts
        bsr     gc_flush
        bsr     new_doc
        tst.l   d7
        beq.s   .new
        tst.b   keep
        beq.s   .new
        bsr     load_doc
        beq.s   .new
        clr.b   keep
        bsr     new_doc
.new:   tst.l   fonts+FN_DATA
        bne.s   .titled
        move.l  #txt_nofonts,msg
.titled:
        bsr     make_title
        bra     none

; A file opened with it: that show
file:   move.l  d1,a0
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq.s   .read
        clr.b   keep
        bsr     new_doc
        bsr     beep
        move.l  #txt_notread,msg
.read:  bsr     make_title
        bra     redraw

; An empty show: a slide, a title page
new_doc:
        movem.l d0/a2,-(sp)
        bsr     pics_forget
        move.w  #1,count
        clr.w   cur
        clr.w   theme
        clr.w   serif
        clr.w   strip_top
        clr.w   field
        clr.w   caret
        clr.w   modified
        clr.w   playing
        moveq   #0,d0
        bsr     slide_at
        bsr     clear_slide
        movem.l (sp)+,d0/a2
        rts

; Slide D0 → A2
slide_at:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.l  #SLIDE,d0
        lea     slides,a2
        add.l   d0,a2
        move.l  (sp)+,d0
        rts

; The slide chosen → A2
cur_slide:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  cur,d0
        bsr     slide_at
        move.l  (sp)+,d0
        rts

; Slide A2 emptied (a title page)
clear_slide:
        movem.l d0/a0,-(sp)
        move.l  a2,a0
        move.w  #(SLIDE/2)-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        movem.l (sp)+,d0/a0
        rts

; The field typed in → A3 its text, D4 its room; Z set if there is none
field_ptr:
        move.l  a2,-(sp)
        bsr     cur_slide
        sub.l   a3,a3
        moveq   #0,d4
        cmp.w   #1,field
        bne.s   .body
        lea     S_TITLE(a2),a3
        move.l  #TITLE_MAX,d4
.body:  cmp.w   #2,field
        bne.s   .done
        lea     S_BODY(a2),a3
        move.l  #BODY_MAX,d4
.done:  move.l  (sp)+,a2
        rts

; ── Fonts ────────────────────────────────────────────────────────────────────

; The four fonts read (Sans, Sans bold, Serif, Serif bold): each letter below 256 found at once
load_fonts:
        movem.l d0-d3/d6/a0-a3,-(sp)
        lea     font_names,a2
        lea     fonts,a3
        move.l  font_mem,a1
        moveq   #3,d6
.font:  clr.l   FN_DATA(a3)
        move.l  a2,a0
        move.l  #FONT_MAX,d1
        move.l  a1,-(sp)
        rom     ROM_LOAD
        move.l  (sp)+,a1
        cmp.l   #16,d0
        blt.s   .next
        cmp.l   #"N68O",(a1)
        bne.s   .next
        move.l  a1,FN_DATA(a3)
        lea     FN_LUT(a3),a0
        move.w  #255,d0
.clear: move.w  #-1,(a0)+
        dbf     d0,.clear
        moveq   #0,d2
        move.w  14(a1),d2                       ; its letters
        lea     16(a1),a0
        moveq   #0,d1
.each:  cmp.l   d2,d1
        bhs.s   .next
        moveq   #0,d0
        move.w  (a0),d0
        cmp.w   #256,d0
        bhs.s   .skip
        move.w  d1,FN_LUT(a3,d0.l*2)
.skip:  addq.l  #8,a0
        addq.l  #1,d1
        bra.s   .each
.next:  add.l   #FONT_MAX,a1
        lea     FN_SIZE(a3),a3
.name:  tst.b   (a2)+
        bne.s   .name
        dbf     d6,.font
        movem.l (sp)+,d0-d3/d6/a0-a3
        rts

; The font D0 (0–3) at D1 pixels an em from now on
set_font:
        movem.l d0-d2/a0,-(sp)
        tst.l   d1
        bgt.s   .min
        moveq   #1,d1
.min:   cmp.l   #400,d1
        bls.s   .max
        move.l  #400,d1
.max:   move.w  d0,gl_fidx
        move.w  d1,gl_size
        lea     fonts,a0
        mulu    #FN_SIZE,d0
        add.l   d0,a0
        move.l  a0,gl_font
        move.l  d1,d0                           ; a font unit in pixels, 16.16
        swap    d0
        clr.w   d0
        divu.l  #1000,d0
        move.l  d0,gl_k
        clr.w   gl_asc
        move.l  FN_DATA(a0),d2
        beq.s   .done
        move.l  d2,a0
        moveq   #0,d0
        move.w  8(a0),d0
        mulu.l  d1,d0
        add.l   #500,d0
        divu.l  #1000,d0
        move.w  d0,gl_asc
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The letter D0 → A0 its entry in the font's table (W code, W advance, L outline), 0 none
gl_entry:
        move.l  gl_font,a0
        tst.l   FN_DATA(a0)
        beq.s   .none
        and.l   #255,d0
        move.w  FN_LUT(a0,d0.l*2),d0
        bmi.s   .none
        and.l   #$FFFF,d0
        move.l  FN_DATA(a0),a0
        lea     16(a0,d0.l*8),a0
        rts
.none:  sub.l   a0,a0
        rts

; The letter D0 → D0 how far the pen goes on (pixels, 16.16)
adv16:  move.l  a0,-(sp)
        bsr     gl_entry
        move.l  a0,d0
        beq.s   .done
        moveq   #0,d0
        move.w  2(a0),d0
        mulu.l  gl_k,d0
.done:  move.l  (sp)+,a0
        rts

; The text from A0 to A1 → D0 its width (pixels)
width_to:
        movem.l d1/a0,-(sp)
        moveq   #0,d1
.char:  cmp.l   a1,a0
        bhs.s   .done
        moveq   #0,d0
        move.b  (a0)+,d0
        bsr     adv16
        add.l   d0,d1
        bra.s   .char
.done:  add.l   #$8000,d1
        clr.w   d1
        swap    d1
        move.l  d1,d0
        movem.l (sp)+,d1/a0
        rts

; All the letters kept forgotten
gc_flush:
        movem.l d0/a0,-(sp)
        move.l  gtable,a0
        move.w  #(GC_SLOTS*2)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        clr.w   gc_n
        clr.l   pool_at
        movem.l (sp)+,d0/a0
        rts

; The letter D0 in the font at its size → A0 its picture (0: nothing to draw), drawn if it is not kept
glyph_get:
        movem.l d0-d3/a1,-(sp)
        and.l   #255,d0
        move.l  d0,d3
        moveq   #0,d1
        move.w  gl_fidx,d1
        swap    d1
        lsl.l   #8,d1
        moveq   #0,d2
        move.w  gl_size,d2
        lsl.l   #8,d2
        or.l    d2,d1
        or.l    d3,d1                           ; what it is kept as
        bsr     gc_slot
        beq.s   .make
        move.l  4(a1),a0
        bra.s   .done
.make:  cmp.w   #GC_FULL,gc_n
        blo.s   .room
        bsr     gc_flush
.room:  move.l  d3,d0
        bsr     raster                          ; (it may forget them all, for room)
        bsr     gc_slot                         ; its place, now
        move.l  d1,(a1)
        move.l  a0,4(a1)
        addq.w  #1,gc_n
.done:  movem.l (sp)+,d0-d3/a1
        rts

; What is kept as D1 → A1 its place, Z set if it is not there (A1: the free place for it)
gc_slot:
        movem.l d0/d2,-(sp)
        move.l  d1,d0
        mulu.l  #$9E3779B1,d0
        swap    d0
        and.l   #GC_SLOTS-1,d0
.probe: move.l  gtable,a1
        lea     (a1,d0.l*8),a1
        move.l  (a1),d2
        beq.s   .free
        cmp.l   d1,d2
        beq.s   .found
        addq.l  #1,d0
        and.l   #GC_SLOTS-1,d0
        bra.s   .probe
.found: movem.l (sp)+,d0/d2
        and.b   #$FB,ccr                        ; (Z clear)
        rts
.free:  movem.l (sp)+,d0/d2
        or.b    #4,ccr                          ; (Z set)
        rts

; A font unit D0 → D0 sixteenths of a pixel at the size, rounded down
s16:    muls.w  gl_size,d0
        lsl.l   #4,d0
        add.l   #1000*65536,d0                  ; (above 0, to round down)
        divu.l  #1000,d0
        sub.l   #65536,d0
        rts

; A point of the outline at A0 (font units, y up) → D0, D1 in the letter's picture (1/16 pixel, y
; down); A0 after it
pt:     move.w  (a0)+,d0
        ext.l   d0
        bsr     s16
        move.l  r_left,d1
        lsl.l   #4,d1
        sub.l   d1,d0
        move.l  d0,-(sp)
        move.w  (a0)+,d0
        ext.l   d0
        bsr     s16
        move.l  r_top,d1
        lsl.l   #4,d1
        sub.l   d0,d1
        move.l  (sp)+,d0
        rts

; The letter D0 drawn at the font's size → A0 its picture in the pool, 0 if it has no ink (or no room).
; Its outline's edges cross each quarter row of pixels where they do; between the crossings the
; row is inside by the outline's winding, and a pixel is as dark as it is covered.
raster: movem.l d0-d7/a1-a5,-(sp)
        bsr     gl_entry
        move.l  a0,d0
        beq     .none
        move.l  4(a0),d0
        move.l  gl_font,a1
        move.l  FN_DATA(a1),a1
        lea     (a1,d0.l),a0                    ; its outline: its box first
        move.w  (a0)+,d0
        ext.l   d0
        bsr     s16
        asr.l   #4,d0
        move.l  d0,r_left
        move.w  (a0)+,d0
        ext.l   d0
        bsr     s16
        asr.l   #4,d0
        move.l  d0,d6                           ; its bottom row (above the baseline)
        move.w  (a0)+,d0
        ext.l   d0
        bsr     s16
        add.l   #15,d0
        asr.l   #4,d0
        sub.l   r_left,d0
        move.l  d0,r_w
        ble     .none
        cmp.l   #GW_MAX,d0
        bhi     .none
        lsl.l   #4,d0
        move.l  d0,r_w16
        move.w  (a0)+,d0
        ext.l   d0
        bsr     s16
        add.l   #15,d0
        asr.l   #4,d0
        move.l  d0,r_top
        sub.l   d6,d0
        move.l  d0,r_h
        ble     .none
        cmp.l   #SCAN_MAX/4,d0
        bhi     .none
        lsl.l   #2,d0                           ; its quarter rows: no crossings yet
        move.l  buckets,a1
.empty: clr.w   (a1)
        lea     BUCKET(a1),a1
        subq.l  #1,d0
        bne.s   .empty
        clr.w   r_open
.cmd:   move.w  (a0)+,d0
        beq     .ends
        cmp.w   #1,d0
        beq   .start
        cmp.w   #2,d0
        beq   .line
        bsr     pt                              ; a curve: through here …
        move.l  d0,r_cx
        move.l  d1,r_cy
        bsr     pt                              ; … to there, as 8 lines
        move.l  d0,r_ex
        move.l  d1,r_ey
        move.l  r_x,r_px
        move.l  r_y,r_py
        moveq   #1,d7
.seg:   moveq   #8,d0
        sub.l   d7,d0
        move.l  d0,d1
        mulu    d0,d1                           ; (8 − i)²
        move.l  d0,d2
        mulu    d7,d2
        add.l   d2,d2                           ; 2 i (8 − i)
        move.l  d7,d3
        mulu    d7,d3                           ; i²
        move.l  r_x,d4
        muls.l  d1,d4
        move.l  r_cx,d5
        muls.l  d2,d5
        add.l   d5,d4
        move.l  r_ex,d5
        muls.l  d3,d5
        add.l   d5,d4
        add.l   #32,d4
        asr.l   #6,d4
        move.l  r_y,d5
        muls.l  d1,d5
        move.l  r_cy,d6
        muls.l  d2,d6
        add.l   d6,d5
        move.l  r_ey,d6
        muls.l  d3,d6
        add.l   d6,d5
        add.l   #32,d5
        asr.l   #6,d5
        move.l  r_px,d0
        move.l  r_py,d1
        move.l  d4,d2
        move.l  d5,d3
        bsr     edge
        move.l  d4,r_px
        move.l  d5,r_py
        addq.l  #1,d7
        cmp.l   #8,d7
        bls     .seg
        move.l  r_ex,r_x
        move.l  r_ey,r_y
        bra     .cmd
.start: bsr     .close                          ; a contour starts: the one before it closed
        bsr     pt
        move.l  d0,r_x
        move.l  d1,r_y
        move.l  d0,r_sx
        move.l  d1,r_sy
        move.w  #1,r_open
        bra     .cmd
.line:  bsr     pt
        move.l  d0,d2
        move.l  d1,d3
        move.l  r_x,d0
        move.l  r_y,d1
        bsr     edge
        move.l  d2,r_x
        move.l  d3,r_y
        bra     .cmd
.close: tst.w   r_open
        beq.s   .closed
        move.l  r_x,d0
        move.l  r_y,d1
        move.l  r_sx,d2
        move.l  r_sy,d3
        bsr     edge
.closed:
        rts
.ends:  bsr     .close
        move.l  r_w,d0                          ; its picture: room for it
        mulu.l  r_h,d0
        add.l   #G_DATA+1,d0
        and.l   #$FFFFFFFE,d0
        cmp.l   #POOL,d0
        bhi     .none
        move.l  d0,d1
        add.l   pool_at,d1
        cmp.l   #POOL,d1
        bls.s   .fits
        bsr     gc_flush
        move.l  d0,d1
.fits:  move.l  pool,a4
        add.l   pool_at,a4
        move.l  d1,pool_at
        move.l  r_w,d0
        move.w  d0,G_W(a4)
        move.l  r_h,d0
        move.w  d0,G_H(a4)
        move.l  r_left,d0
        move.w  d0,G_LEFT(a4)
        move.l  r_top,d0
        move.w  d0,G_TOP(a4)
        lea     G_DATA(a4),a5
        moveq   #0,d7                           ; a row of pixels
.frow:  cmp.l   r_h,d7
        bhs     .filled
        lea     acc,a1
        move.l  r_w,d0
.zero:  clr.w   (a1)+
        dbf     d0,.zero
        moveq   #0,d6                           ; its quarter
.fsub:  move.l  d7,d0
        lsl.l   #2,d0
        add.l   d6,d0
        lsl.l   #6,d0
        move.l  buckets,a0
        add.l   d0,a0
        moveq   #0,d5
        move.w  (a0)+,d5
        beq     .fnext
        moveq   #1,d0                           ; its crossings from the left
.s1:    cmp.l   d5,d0
        bhs.s   .sorted
        move.w  (a0,d0.l*2),d2
        move.l  d0,d1
.s2:    tst.l   d1
        beq.s   .s3
        move.w  -2(a0,d1.l*2),d3
        cmp.w   d2,d3
        bls.s   .s3
        move.w  d3,(a0,d1.l*2)
        subq.l  #1,d1
        bra.s   .s2
.s3:    move.w  d2,(a0,d1.l*2)
        addq.l  #1,d0
        bra.s   .s1
.sorted:
        moveq   #0,d4                           ; the winding
        moveq   #0,d0
.w1:    cmp.l   d5,d0
        bhs.s   .fnext
        moveq   #0,d2
        move.w  (a0,d0.l*2),d2
        move.l  d4,d3
        lsr.l   #1,d2
        bcs.s   .plus
        subq.l  #1,d4
        bra.s   .w2
.plus:  addq.l  #1,d4
.w2:    tst.l   d3
        bne.s   .in
        move.l  d2,d1                           ; inside from here
        bra.s   .w3
.in:    tst.l   d4
        bne.s   .w3
        bsr     span                            ; … to here
.w3:    addq.l  #1,d0
        bra.s   .w1
.fnext: addq.l  #1,d6
        cmp.l   #4,d6
        blo     .fsub
        lea     acc,a1
        move.l  r_w,d0
        subq.l  #1,d0
.level: moveq   #0,d1
        move.w  (a1)+,d1
        addq.l  #8,d1
        lsr.l   #4,d1
        cmp.l   #4,d1
        bls.s   .lok
        moveq   #4,d1
.lok:   move.b  d1,(a5)+
        dbf     d0,.level
        addq.l  #1,d7
        bra     .frow
.filled:
        move.l  a4,a0
        bra.s   .done
.none:  sub.l   a0,a0
.done:  movem.l (sp)+,d0-d7/a1-a5
        rts

; The row's pixels from D1 to D2 (1/16 pixel) covered a quarter more
span:   movem.l d0-d3/a1,-(sp)
        cmp.l   d1,d2
        bls.s   .done
        lea     acc,a1
        move.l  d1,d0
        lsr.l   #4,d0
        move.l  d2,d3
        lsr.l   #4,d3
        cmp.l   d0,d3
        bne.s   .wide
        sub.l   d1,d2
        add.w   d2,(a1,d0.l*2)
        bra.s   .done
.wide:  and.l   #15,d1
        neg.l   d1
        add.l   #16,d1
        add.w   d1,(a1,d0.l*2)
        addq.l  #1,d0
.mid:   cmp.l   d3,d0
        bhs.s   .last
        add.w   #16,(a1,d0.l*2)
        addq.l  #1,d0
        bra.s   .mid
.last:  and.l   #15,d2
        add.w   d2,(a1,d3.l*2)
.done:  movem.l (sp)+,d0-d3/a1
        rts

; An edge of the outline from D0, D1 to D2, D3 (1/16 pixel): where it crosses each quarter row,
; and which way (none if it is level)
edge:   movem.l d0-d7/a0,-(sp)
        cmp.l   d1,d3
        beq     .done
        bgt.s   .down
        exg     d0,d2
        exg     d1,d3
        moveq   #0,d7                           ; (upwards)
        bra.s   .top
.down:  moveq   #1,d7
.top:   move.l  d1,d4                           ; the first quarter row at or below its top …
        addq.l  #1,d4
        asr.l   #2,d4
        bpl.s   .n0
        moveq   #0,d4
.n0:    move.l  d3,d5                           ; … and the last above its bottom
        subq.l  #3,d5
        asr.l   #2,d5
        move.l  r_h,d6
        lsl.l   #2,d6
        subq.l  #1,d6
        cmp.l   d6,d5
        ble.s   .n1
        move.l  d6,d5
.n1:    sub.l   d0,d2
        sub.l   d1,d3
.each:  cmp.l   d5,d4
        bgt.s   .done
        move.l  d4,d6
        lsl.l   #2,d6
        addq.l  #2,d6
        sub.l   d1,d6
        muls.l  d2,d6
        divs.l  d3,d6
        add.l   d0,d6
        bpl.s   .x0
        moveq   #0,d6
.x0:    cmp.l   r_w16,d6
        ble.s   .x1
        move.l  r_w16,d6
.x1:    add.l   d6,d6
        or.l    d7,d6
        move.l  buckets,a0
        move.l  d4,-(sp)
        lsl.l   #6,d4
        add.l   d4,a0
        move.l  (sp)+,d4
        move.l  d5,-(sp)
        moveq   #0,d5
        move.w  (a0),d5
        cmp.w   #CROSS,d5
        bhs.s   .full
        move.w  d6,2(a0,d5.l*2)
        addq.w  #1,(a0)
.full:  move.l  (sp)+,d5
        addq.l  #1,d4
        bra.s   .each
.done:  movem.l (sp)+,d0-d7/a0
        rts

; The letter D0 drawn with its pen at D1 across and its baseline at D2 down (on the canvas, in the
; clip), in the ink
glyph_draw:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  d1,d6
        move.l  d2,d7
        bsr     glyph_get
        move.l  a0,d0
        beq     .done
        move.w  G_LEFT(a0),d0
        ext.l   d0
        add.l   d0,d6
        move.w  G_TOP(a0),d0
        ext.l   d0
        sub.l   d0,d7
        moveq   #0,d4
        move.w  G_W(a0),d4
        moveq   #0,d5
        move.w  G_H(a0),d5
        lea     G_DATA(a0),a1
        lea     blend,a2
        moveq   #0,d3
.row:   cmp.l   d5,d3
        bhs     .done
        move.l  d7,d0
        add.l   d3,d0
        cmp.l   clip_y0,d0
        blt.s   .next
        cmp.l   clip_y1,d0
        bge     .done
        mulu.l  cv_stride,d0
        move.l  cv_ptr,a3
        add.l   d0,a3
        move.l  d3,d0
        mulu.l  d4,d0
        lea     (a1,d0.l),a0
        moveq   #0,d2
.col:   cmp.l   d4,d2
        bhs.s   .next
        moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .clear
        move.l  d6,d1
        add.l   d2,d1
        cmp.l   clip_x0,d1
        blt.s   .clear
        cmp.l   clip_x1,d1
        bge.s   .clear
        move.b  (a2,d0.l),(a3,d1.l)
.clear: addq.l  #1,d2
        bra.s   .col
.next:  addq.l  #1,d3
        bra     .row
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The colour at A0 (the cube's red and green 0–5, blue 0–4) → D0 the palette's
cube_idx:
        move.l  d1,-(sp)
        moveq   #0,d0
        move.b  (a0),d0
        mulu    #30,d0
        moveq   #0,d1
        move.b  1(a0),d1
        mulu    #5,d1
        add.l   d1,d0
        moveq   #0,d1
        move.b  2(a0),d1
        add.l   d1,d0
        add.l   #76,d0
        move.l  (sp)+,d1
        rts

; The ink from now on: the colour at A0 on the slide's ground (D1 ≠ 0: pale, half of it), a
; letter's edges the colours between them
set_ink:
        movem.l d0-d6/a0-a2,-(sp)
        lea     ink_bg,a1
        lea     ink_fg,a2
        moveq   #2,d6
.half:  moveq   #0,d0
        move.b  (a0,d6.l),d0
        tst.l   d1
        beq.s   .whole
        moveq   #0,d2
        move.b  (a1,d6.l),d2
        add.l   d2,d0
        addq.l  #1,d0
        lsr.l   #1,d0
.whole: move.b  d0,(a2,d6.l)
        dbf     d6,.half
        moveq   #1,d5                           ; the levels between
.level: lea     mix,a0
        moveq   #2,d6
.chan:  moveq   #0,d0
        move.b  (a2,d6.l),d0
        moveq   #0,d2
        move.b  (a1,d6.l),d2
        sub.l   d2,d0
        muls.l  d5,d0
        add.l   d0,d0
        addq.l  #4,d0
        asr.l   #3,d0
        add.l   d2,d0
        move.b  d0,(a0,d6.l)
        dbf     d6,.chan
        bsr     cube_idx
        lea     blend,a0
        move.b  d0,(a0,d5.l)
        addq.l  #1,d5
        cmp.l   #4,d5
        bls.s   .level
        movem.l (sp)+,d0-d6/a0-a2
        rts

; ── A slide drawn ────────────────────────────────────────────────────────────

; The canvas, to draw letters on
get_canvas:
        movem.l d0-d1,-(sp)
        moveq   #0,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_ptr
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_stride
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_w
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_h
        movem.l (sp)+,d0-d1
        rts

; D0 thousandths of the slide's height → D0 pixels (1 at least)
pm:     mulu    sl_h,d0
        divu.l  #1000,d0
        bne.s   .done
        moveq   #1,d0
.done:  rts

; Where a row of the text at A0 ends, D2 pixels wide at most → A1 its end, A3 where the next starts,
; D0 its width, D1 = 1 if the paragraph ends with it (at its 10 or 0)
fit:    movem.l d2-d6/a2,-(sp)
        swap    d2
        clr.w   d2
        moveq   #0,d3                           ; the pen
        sub.l   a2,a2                           ; the last space
        moveq   #0,d5
        move.l  a0,a1
.next:  moveq   #0,d0
        move.b  (a1),d0
        beq.s   .end
        cmp.b   #10,d0
        beq.s   .end
        bsr     adv16
        move.l  d3,d4
        add.l   d0,d4
        cmp.l   d2,d4
        bls.s   .fits
        cmp.l   a0,a1
        beq.s   .fits                           ; (a letter a row at least)
        move.l  a2,d6
        beq.s   .hard
        move.l  a2,a1                           ; ends at the last space, the next after it
        lea     1(a2),a3
        move.l  d5,d0
        bra.s   .more
.hard:  move.l  a1,a3
        move.l  d3,d0
.more:  moveq   #0,d1
        bra.s   .done
.fits:  cmp.b   #' ',(a1)
        bne.s   .char
        move.l  a1,a2
        move.l  d3,d5
.char:  move.l  d4,d3
        addq.l  #1,a1
        bra.s   .next
.end:   move.l  a1,a3
        move.l  d3,d0
        moveq   #1,d1
.done:  add.l   #$8000,d0
        clr.w   d0
        swap    d0
        movem.l (sp)+,d2-d6/a2
        rts

; A paragraph of the text at A0 drawn in the font and the ink: from p_x, p_w wide, its rows from p_y
; down (p_lh each; p_y after them), in the middle if p_align. With rec its rows are noted, for the
; cursor (p_field, p_base its text's start) → A0 its end (its 10 or 0)
para:   movem.l d0-d7/a1-a4,-(sp)
.row:   moveq   #0,d2
        move.w  p_w,d2
        bsr     fit
        move.l  d1,d7
        move.w  p_x,d4
        tst.w   p_align
        beq.s   .left
        move.w  p_w,d5
        sub.w   d0,d5
        asr.w   #1,d5
        add.w   d5,d4
.left:  tst.w   rec
        beq.s   .draw
        bsr     record
.draw:  move.l  a0,a4
        moveq   #0,d5
        move.w  d4,d5
        swap    d5                              ; the pen, 16.16
.char:  cmp.l   a1,a4
        bhs.s   .rowdone
        moveq   #0,d0
        move.b  (a4)+,d0
        move.l  d0,d6
        move.l  d5,d1
        add.l   #$8000,d1
        swap    d1
        ext.l   d1
        move.w  p_y,d2
        add.w   gl_asc,d2
        ext.l   d2
        bsr     glyph_draw
        move.l  d6,d0
        bsr     adv16
        add.l   d0,d5
        bra.s   .char
.rowdone:
        move.w  p_lh,d0
        add.w   d0,p_y
        move.l  a3,a0
        tst.l   d7
        beq     .row
        movem.l (sp)+,d0-d7/a1-a4
        rts

; The row from A0 to A1, drawn from D4 across, noted
record: movem.l d0/a2,-(sp)
        moveq   #0,d0
        move.w  rows_n,d0
        cmp.w   #ROWS_MAX,d0
        bhs.s   .full
        lea     rows,a2
        lsl.l   #4,d0
        add.l   d0,a2
        move.w  p_field,R_FIELD(a2)
        move.l  a0,d0
        sub.l   p_base,d0
        move.w  d0,R_START(a2)
        move.l  a1,d0
        sub.l   p_base,d0
        move.w  d0,R_END(a2)
        move.w  d4,R_X(a2)
        move.w  p_y,R_Y(a2)
        move.w  p_lh,R_H(a2)
        move.w  gl_size,R_SIZE(a2)
        move.w  gl_fidx,R_FONT(a2)
        addq.w  #1,rows_n
.full:  movem.l (sp)+,d0/a2
        rts

; The show's font, D0 = 1 its bold → D0 the font (0–3)
doc_font:
        tst.w   serif
        beq.s   .done
        addq.l  #2,d0
.done:  rts

; The line height for the size D1: D0 hundredths of it → p_lh
line_h: mulu    d1,d0
        divu    #100,d0
        move.w  d0,p_lh
        rts

; Slide A2 drawn at sl_x, sl_y, sl_w wide and sl_h high: its ground in the theme's colour, its title
; and its text as its layout has them. With rec (the one shown large) its rows are noted.
draw_slide:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d1                           ; drawn within it, and within the canvas
        move.w  sl_x,d1
        ext.l   d1
        bpl.s   .x0
        moveq   #0,d1
.x0:    move.w  sl_y,d2
        ext.l   d2
        bpl.s   .y0
        moveq   #0,d2
.y0:    move.w  sl_x,d3
        add.w   sl_w,d3
        ext.l   d3
        cmp.l   cv_w,d3
        ble.s   .x1
        move.l  cv_w,d3
.x1:    move.w  sl_y,d4
        add.w   sl_h,d4
        ext.l   d4
        cmp.l   cv_h,d4
        ble.s   .y1
        move.l  cv_h,d4
.y1:    cmp.l   d1,d3
        ble     .out
        cmp.l   d2,d4
        ble     .out
        move.l  d1,clip_x0
        move.l  d2,clip_y0
        move.l  d3,clip_x1
        move.l  d4,clip_y1
        rom     ROM_GFXCLIP
        lea     themes,a4
        moveq   #0,d0
        move.w  theme,d0
        mulu    #12,d0
        add.l   d0,a4
        move.b  (a4),ink_bg
        move.b  1(a4),ink_bg+1
        move.b  2(a4),ink_bg+2
        move.l  a4,a0
        bsr     cube_idx
        move.l  d0,d5
        bsr     .whole
        rom     ROM_GFXFILL
        lea     9(a4),a0
        bsr     cube_idx
        move.w  d0,c_accent
        move.w  sl_w,d0                         ; its margins
        mulu    #70,d0
        divu    #1000,d0
        move.w  d0,sl_m
        bsr     pic_place
        cmp.w   #3,sl_pic                       ; a picture alone: all there is
        bne.s   .words
        bsr     .whole
        bsr     pic_draw
.words: tst.w   S_LAYOUT(a2)
        beq     .page

        ; the title at the top, a line under it, the text below
        moveq   #88,d0
        bsr     pm
        move.l  d0,d1
        moveq   #1,d0
        bsr     doc_font
        bsr     set_font
        moveq   #112,d0
        bsr     line_h
        lea     3(a4),a0
        moveq   #0,d1
        bsr     set_ink
        bsr     .margins
        moveq   #60,d0
        bsr     pm
        add.w   sl_y,d0
        move.w  d0,p_y
        clr.w   p_align
        bsr     .title
        cmp.w   #3,sl_pic
        beq     .drawn
        moveq   #12,d0
        bsr     pm
        add.w   p_y,d0
        move.w  d0,d2
        ext.l   d2
        moveq   #8,d0
        bsr     pm
        move.l  d0,d4
        moveq   #0,d1
        move.w  p_x,d1
        moveq   #0,d3
        move.w  p_w,d3
        moveq   #0,d5
        move.w  c_accent,d5
        rom     ROM_GFXFILL
        moveq   #45,d0
        bsr     pm
        add.w   d2,d0
        move.w  d0,p_y
        tst.w   sl_pic                          ; its picture: under that, or the right half of it
        beq.s   .nopic
        moveq   #0,d2
        move.w  p_y,d2
        ext.l   d2
        move.l  #950,d0
        bsr     pm
        move.l  d0,d4
        add.w   sl_y,d4
        ext.l   d4
        sub.l   d2,d4
        moveq   #0,d1
        move.w  p_x,d1
        ext.l   d1
        moveq   #0,d3
        move.w  p_w,d3
        cmp.w   #1,sl_pic
        bne.s   .pic
        add.l   d3,d1
        mulu.w  #48,d3
        divu.w  #100,d3
        ext.l   d3
        sub.l   d3,d1
.pic:   bsr     pic_draw
.nopic: lea     S_BODY(a2),a0
        move.l  a0,p_base
        move.w  #2,p_field
.line:  moveq   #0,d6                           ; a line: under the one above?
.tabs:  cmp.b   #9,(a0)
        bne.s   .level
        addq.l  #1,a0
        moveq   #1,d6
        bra.s   .tabs
.level: moveq   #52,d0
        tst.l   d6
        beq.s   .size
        moveq   #44,d0
.size:  bsr     pm
        move.l  d0,d1
        move.l  d0,d7                           ; (its size)
        moveq   #0,d0
        bsr     doc_font
        bsr     set_font
        moveq   #125,d0
        bsr     line_h
        bsr     .margins
        cmp.w   #1,sl_pic
        bne.s   .broad
        move.w  p_w,d0                          ; (beside the picture)
        mulu.w  #49,d0
        divu.w  #100,d0
        move.w  d0,p_w
.broad: tst.l   d6
        beq.s   .in
        move.w  d7,d0
        add.w   d0,p_x
        sub.w   d0,p_w
.in:    cmp.w   #L_BULLETS,S_LAYOUT(a2)
        bne.s   .plain
        tst.b   (a0)                            ; its point: a square (none before an empty line)
        beq.s   .nopoint
        cmp.b   #10,(a0)
        beq.s   .nopoint
        movem.l d6-d7/a0,-(sp)
        move.l  d7,d3
        mulu    #28,d3
        divu    #100,d3
        ext.l   d3
        tst.l   d6
        beq.s   .big
        mulu    #70,d3
        divu    #100,d3
        ext.l   d3
.big:   tst.l   d3
        bne.s   .dot
        moveq   #1,d3
.dot:   move.l  d3,d4
        moveq   #0,d1
        move.w  p_x,d1
        move.l  d7,d0
        lsr.l   #3,d0
        add.l   d0,d1
        moveq   #0,d2
        move.w  p_lh,d2
        sub.l   d4,d2
        lsr.l   #1,d2
        add.w   p_y,d2
        ext.l   d2
        moveq   #0,d5
        move.w  c_accent,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d6-d7/a0
.nopoint:
        move.w  d7,d0                           ; the text after its point
        mulu    #80,d0
        divu    #100,d0
        add.w   d0,p_x
        sub.w   d0,p_w
.plain: move.l  a0,-(sp)
        lea     6(a4),a0
        moveq   #0,d1
        bsr     set_ink
        move.l  (sp)+,a0
        bsr     para
        move.w  d7,d0                           ; a little room between the lines
        mulu    #30,d0
        divu    #100,d0
        add.w   d0,p_y
        tst.b   (a0)
        beq.s   .body
        addq.l  #1,a0
        bra     .line
.body:  bsr     .hint
        bra     .drawn

        ; a title page: the title in the middle, its text under it, a band at the foot
.page:  cmp.w   #3,sl_pic
        beq     .band
        move.l  #955,d0
        bsr     pm
        move.l  d0,d2
        moveq   #0,d4
        move.w  sl_h,d4
        sub.l   d2,d4
        add.w   sl_y,d2
        ext.l   d2
        moveq   #0,d1
        move.w  sl_x,d1
        ext.l   d1
        moveq   #0,d3
        move.w  sl_w,d3
        moveq   #0,d5
        move.w  c_accent,d5
        rom     ROM_GFXFILL
.band:  moveq   #125,d0
        bsr     pm
        move.l  d0,d1
        moveq   #1,d0
        bsr     doc_font
        bsr     set_font
        moveq   #112,d0
        bsr     line_h
        lea     3(a4),a0
        moveq   #0,d1
        bsr     set_ink
        bsr     .margins
        tst.w   sl_pic                          ; its picture above the title
        beq.s   .middle
        cmp.w   #3,sl_pic
        beq.s   .middle
        moveq   #50,d0
        bsr     pm
        move.l  d0,d2
        add.w   sl_y,d2
        ext.l   d2
        move.l  #460,d0
        bsr     pm
        move.l  d0,d4
        moveq   #0,d1
        move.w  p_x,d1
        ext.l   d1
        moveq   #0,d3
        move.w  p_w,d3
        bsr     pic_draw
        move.l  #540,d0
        bra.s   .at
.middle:
        move.l  #300,d0
.at:    bsr     pm
        add.w   sl_y,d0
        move.w  d0,p_y
        move.w  #1,p_align
        bsr     .title
        cmp.w   #3,sl_pic
        beq     .drawn
        moveq   #30,d0
        bsr     pm
        add.w   d0,p_y
        moveq   #58,d0
        bsr     pm
        move.l  d0,d1
        moveq   #0,d0
        bsr     doc_font
        bsr     set_font
        moveq   #125,d0
        bsr     line_h
        lea     6(a4),a0
        moveq   #0,d1
        bsr     set_ink
        lea     S_BODY(a2),a0
        move.l  a0,p_base
        move.w  #2,p_field
.sub:   cmp.b   #9,(a0)
        bne.s   .subline
        addq.l  #1,a0
        bra.s   .sub
.subline:
        bsr     para
        tst.b   (a0)
        beq.s   .subbed
        addq.l  #1,a0
        bra.s   .sub
.subbed:
        bsr     .hint
.drawn: moveq   #0,d1                           ; the canvas whole again
        moveq   #0,d2
        move.l  cv_w,d3
        move.l  cv_h,d4
        rom     ROM_GFXCLIP
.out:   movem.l (sp)+,d0-d7/a0-a4
        rts

; (the slide's place, for a fill)
.whole: moveq   #0,d1
        move.w  sl_x,d1
        ext.l   d1
        moveq   #0,d2
        move.w  sl_y,d2
        ext.l   d2
        moveq   #0,d3
        move.w  sl_w,d3
        moveq   #0,d4
        move.w  sl_h,d4
        rts

; (text from margin to margin)
.margins:
        move.w  sl_x,d0
        add.w   sl_m,d0
        move.w  d0,p_x
        move.w  sl_w,d0
        sub.w   sl_m,d0
        sub.w   sl_m,d0
        move.w  d0,p_w
        rts

; (the title; an empty one, shown large and not typed in: "Title", pale)
.title: lea     S_TITLE(a2),a0
        move.l  a0,p_base
        move.w  #1,p_field
        move.w  p_y,-(sp)
        bsr     para
        tst.w   rec
        beq.s   .titled
        tst.b   S_TITLE(a2)
        bne.s   .titled
        cmp.w   #1,field
        beq.s   .titled
        cmp.w   #3,sl_pic
        beq.s   .titled
        move.w  p_y,d7
        move.w  (sp),p_y
        clr.w   rec
        lea     3(a4),a0
        moveq   #1,d1
        bsr     set_ink
        lea     txt_hint_title,a0
        bsr     para
        move.w  #1,rec
        move.w  d7,p_y
.titled:
        addq.l  #2,sp
        rts

; (an empty text, shown large and not typed in: "Text", pale, in its first row)
.hint:  tst.w   rec
        beq.s   .hinted
        tst.b   S_BODY(a2)
        bne.s   .hinted
        cmp.w   #2,field
        beq.s   .hinted
        cmp.w   #2,sl_pic                       ; (its picture is there)
        beq.s   .hinted
        lea     rows,a3                         ; (its row: the last noted)
        moveq   #0,d0
        move.w  rows_n,d0
        beq.s   .hinted
        subq.l  #1,d0
        lsl.l   #4,d0
        add.l   d0,a3
        move.w  R_Y(a3),p_y
        clr.w   rec
        lea     6(a4),a0
        moveq   #1,d1
        bsr     set_ink
        lea     txt_hint_text,a0
        bsr     para
        move.w  #1,rec
.hinted:
        rts

; ── The window ───────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     get_canvas
        tst.w   playing
        bne     draw_play
        bsr     geom
        bsr     draw_bar
        bsr     draw_strip
        bsr     draw_main
        bsr     draw_foot
        moveq   #0,d0
        rts

; Where the slide chosen is shown large (m_x, m_y, m_w, m_h), and the miniatures from the first that
; keeps the one chosen in sight
geom:   movem.l d0-d3,-(sp)
        moveq   #0,d0
        move.w  win_w,d0
        sub.l   #STRIP_W+24,d0                  ; the room across …
        moveq   #0,d1
        move.w  win_h,d1
        sub.l   #BAR_H+FOOT_H+20,d1             ; … and down
        cmp.l   #24,d1
        bge.s   .high
        moveq   #24,d1
.high:  cmp.l   #32,d0
        bge.s   .wide
        moveq   #32,d0
.wide:  move.l  d0,d2                           ; 4 : 3 in it
        mulu    #3,d2
        lsr.l   #2,d2
        cmp.l   d1,d2
        bls.s   .fits
        move.l  d1,d2
.fits:  move.l  d2,d3
        lsl.l   #2,d3
        divu    #3,d3
        ext.l   d3
        move.w  d3,m_w
        move.w  d2,m_h
        sub.l   d3,d0
        asr.l   #1,d0
        add.l   #STRIP_W+12,d0
        move.w  d0,m_x
        sub.l   d2,d1
        asr.l   #1,d1
        add.l   #BAR_H+10,d1
        move.w  d1,m_y
        moveq   #0,d0                           ; the miniatures there is room for
        move.w  win_h,d0
        sub.l   #TH_Y+FOOT_H+TH_H,d0
        bpl.s   .some
        moveq   #0,d0
.some:  divu    #TH_PITCH,d0
        addq.w  #1,d0
        move.w  d0,strip_n
        move.w  cur,d1
        cmp.w   strip_top,d1
        bhs.s   .below
        move.w  d1,strip_top
.below: move.w  strip_top,d2
        add.w   d0,d2
        cmp.w   d2,d1
        blo.s   .seen
        move.w  d1,d2
        sub.w   d0,d2
        addq.w  #1,d2
        move.w  d2,strip_top
.seen:  movem.l (sp)+,d0-d3
        rts

; The bar: New Slide, the slide's layout, Play, the theme, Serif
draw_bar:
        lea     txt_new,a0
        moveq   #NEW_X,d1
        moveq   #5,d2
        moveq   #NEW_W,d3
        moveq   #22,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     cur_slide
        lea     txt_layouts,a0
        moveq   #LAY_X,d1
        moveq   #5,d2
        moveq   #LAY_W,d3
        moveq   #22,d4
        moveq   #0,d5
        move.w  S_LAYOUT(a2),d5
        rom     ROM_GUISEGMENTS
        lea     txt_play,a0
        move.l  #PLAY_X,d1
        moveq   #5,d2
        moveq   #PLAY_W,d3
        moveq   #22,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     theme_name
        move.l  #THEME_X,d1
        moveq   #5,d2
        moveq   #THEME_W,d3
        moveq   #22,d4
        rom     ROM_GUISTEPPER
        lea     txt_serif,a0
        move.l  #SERIF_X,d1
        moveq   #10,d2
        moveq   #0,d5
        move.w  serif,d5
        rom     ROM_GUICHECKBOX
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; The theme's name → A0
theme_name:
        move.l  d0,-(sp)
        lea     txt_themes,a0
        move.w  theme,d0
        beq.s   .done
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bne.s   .skip
.done:  move.l  (sp)+,d0
        rts

; The miniatures: each slide small, its number before it, a frame round the one chosen
draw_strip:
        move.l  #STRIP_W-1,d1
        moveq   #BAR_H,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.l   #BAR_H+FOOT_H,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        clr.w   rec
        moveq   #0,d7
        move.w  strip_top,d7
        moveq   #TH_Y,d6
.each:  cmp.w   count,d7
        bhs     .done
        move.l  d6,d0
        add.l   #TH_H+FOOT_H,d0
        cmp.w   win_h,d0
        bgt     .done
        move.l  d7,d0                           ; its number
        addq.l  #1,d0
        lea     num,a1
        bsr     dec
        clr.b   (a1)
        lea     num,a0
        moveq   #3,d1
        move.l  d6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  d7,d0
        bsr     slide_at
        move.w  #TH_X,sl_x
        move.w  d6,sl_y
        move.w  #TH_W,sl_w
        move.w  #TH_H,sl_h
        bsr     draw_slide
        moveq   #TH_X-1,d1
        move.l  d6,d2
        subq.l  #1,d2
        moveq   #TH_W+2,d3
        moveq   #TH_H+2,d4
        moveq   #C_BORDER,d5
        cmp.w   cur,d7
        bne.s   .frame
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        subq.l  #1,d1
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
.frame: rom     ROM_GFXFRAME
        addq.l  #1,d7
        add.l   #TH_PITCH,d6
        bra     .each
.done:  rts

; The slide chosen, large, on the desk: its rows noted, the cursor in the field typed in
draw_main:
        move.l  #STRIP_W,d1
        moveq   #BAR_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #STRIP_W,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.l   #BAR_H+FOOT_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        bsr     cur_slide
        move.w  m_x,sl_x
        move.w  m_y,sl_y
        move.w  m_w,sl_w
        move.w  m_h,sl_h
        clr.w   rows_n
        move.w  #1,rec
        bsr     draw_slide
        clr.w   rec
        moveq   #0,d1                           ; a line round it
        move.w  m_x,d1
        subq.l  #1,d1
        moveq   #0,d2
        move.w  m_y,d2
        subq.l  #1,d2
        moveq   #0,d3
        move.w  m_w,d3
        addq.l  #2,d3
        moveq   #0,d4
        move.w  m_h,d4
        addq.l  #2,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        tst.w   field
        beq.s   .done
        tst.w   blink
        bne.s   .done
        bsr     caret_row                       ; → A3 its row, D0 its x
        beq.s   .done
        move.l  d0,d1
        moveq   #0,d2
        move.w  R_Y(a3),d2
        moveq   #0,d3
        move.w  R_SIZE(a3),d3
        lsr.l   #4,d3
        addq.l  #1,d3
        moveq   #0,d4
        move.w  R_H(a3),d4
        lea     themes,a0
        moveq   #0,d0
        move.w  theme,d0
        mulu    #12,d0
        lea     6(a0,d0.l),a0
        bsr     cube_idx
        move.l  d0,d5
        rom     ROM_GFXFILL
.done:  rts

; The foot: which slide of how many, and what there is to say
draw_foot:
        lea     line,a1
        lea     txt_slide,a0
        bsr     append
        moveq   #0,d0
        move.w  cur,d0
        addq.l  #1,d0
        bsr     dec
        lea     txt_of,a0
        bsr     append
        moveq   #0,d0
        move.w  count,d0
        bsr     dec
        move.l  msg,d0
        beq.s   .said
        lea     txt_gap,a0
        bsr     append
        move.l  d0,a0
        bsr     append
.said:  clr.b   (a1)
        lea     line,a0
        moveq   #8,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #FOOT_H-4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; Shown: the slide alone, as large as the window has room for, black round it
draw_play:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
        moveq   #0,d0
        move.w  win_w,d0
        moveq   #0,d1
        move.w  win_h,d1
        move.l  d0,d2
        mulu    #3,d2
        lsr.l   #2,d2
        cmp.l   d1,d2
        bls.s   .fits
        move.l  d1,d2
.fits:  move.l  d2,d3
        lsl.l   #2,d3
        divu    #3,d3
        ext.l   d3
        move.w  d3,sl_w
        move.w  d2,sl_h
        sub.l   d3,d0
        asr.l   #1,d0
        move.w  d0,sl_x
        sub.l   d2,d1
        asr.l   #1,d1
        move.w  d1,sl_y
        clr.w   rec
        bsr     cur_slide
        bsr     draw_slide
        moveq   #0,d0
        rts

; ── The cursor ───────────────────────────────────────────────────────────────

; The cursor's row → A3 (the last of the field's rows it is in), D0 where it is across; Z set if
; it is in none
caret_row:
        movem.l d1-d4/a0-a2,-(sp)
        sub.l   a3,a3
        lea     rows,a0
        moveq   #0,d1
        move.w  rows_n,d1
        beq.s   .looked
        move.w  field,d2
        move.w  caret,d3
.each:  cmp.w   R_FIELD(a0),d2
        bne.s   .next
        cmp.w   R_START(a0),d3
        blo.s   .next
        cmp.w   R_END(a0),d3
        bhi.s   .next
        move.l  a0,a3
.next:  lea     ROW(a0),a0
        subq.l  #1,d1
        bne.s   .each
.looked:
        move.l  a3,d0
        beq.s   .none
        moveq   #0,d0
        move.w  R_FONT(a3),d0
        moveq   #0,d1
        move.w  R_SIZE(a3),d1
        bsr     set_font
        move.l  a3,a2
        bsr     field_ptr                       ; (A3 its text)
        move.l  a3,a0
        moveq   #0,d0
        move.w  R_START(a2),d0
        add.l   d0,a0
        move.l  a3,a1
        moveq   #0,d0
        move.w  caret,d0
        add.l   d0,a1
        bsr     width_to
        add.w   R_X(a2),d0
        ext.l   d0
        move.l  a2,a3
        movem.l (sp)+,d1-d4/a0-a2
        and.b   #$FB,ccr
        rts
.none:  movem.l (sp)+,d1-d4/a0-a2
        or.b    #4,ccr
        rts

; The cursor in the row A2, at D5 across (the nearer side of the letter there); its field typed in
row_caret:
        movem.l d0-d3/a0-a3,-(sp)
        move.w  R_FIELD(a2),field
        moveq   #0,d0
        move.w  R_FONT(a2),d0
        moveq   #0,d1
        move.w  R_SIZE(a2),d1
        bsr     set_font
        bsr     field_ptr
        move.l  a3,a0
        moveq   #0,d0
        move.w  R_START(a2),d0
        add.l   d0,a0
        move.l  a3,a1
        moveq   #0,d0
        move.w  R_END(a2),d0
        add.l   d0,a1
        moveq   #0,d2
        move.w  R_X(a2),d2
        swap    d2                              ; the pen
        move.l  d5,d3
        swap    d3
        clr.w   d3                              ; the point, 16.16
.char:  cmp.l   a1,a0
        bhs.s   .here
        moveq   #0,d0
        move.b  (a0),d0
        bsr     adv16
        move.l  d0,d1
        lsr.l   #1,d1
        add.l   d2,d1
        cmp.l   d3,d1
        bgt.s   .here
        add.l   d0,d2
        addq.l  #1,a0
        bra.s   .char
.here:  sub.l   a3,a0
        move.w  a0,caret
        clr.w   blink
        movem.l (sp)+,d0-d3/a0-a3
        rts

; A press at D5, D6 on the slide shown large: the cursor there, in the row nearest
hit_rows:
        movem.l d0-d3/a0/a2,-(sp)
        sub.l   a2,a2
        move.l  #$7FFF,d3
        lea     rows,a0
        moveq   #0,d1
        move.w  rows_n,d1
        beq.s   .done
.each:  moveq   #0,d0
        move.w  R_H(a0),d0
        lsr.l   #1,d0
        add.w   R_Y(a0),d0
        ext.l   d0
        sub.l   d6,d0
        bpl.s   .far
        neg.l   d0
.far:   cmp.l   d3,d0
        bhs.s   .next
        move.l  d0,d3
        move.l  a0,a2
.next:  lea     ROW(a0),a0
        subq.l  #1,d1
        bne.s   .each
        move.l  a2,d0
        beq.s   .done
        bsr     row_caret
.done:  movem.l (sp)+,d0-d3/a0/a2
        rts

; Up (D0 = −1) or Down (1): the cursor in the row above or below, as far across
caret_updown:
        movem.l d0-d5/a2-a3,-(sp)
        move.l  d0,d4
        bsr     caret_row
        beq.s   .done
        move.l  d0,d5
        move.l  a3,a2
        tst.l   d4
        bmi.s   .up
        lea     ROW(a2),a2
        lea     rows,a3
        moveq   #0,d0
        move.w  rows_n,d0
        lsl.l   #4,d0
        add.l   d0,a3
        cmp.l   a3,a2
        bhs.s   .done
        bra.s   .same
.up:    lea     rows,a3
        cmp.l   a3,a2
        bls.s   .done
        lea     -ROW(a2),a2
.same:  move.w  R_FIELD(a2),d0
        cmp.w   field,d0
        bne.s   .done
        bsr     row_caret
.done:  movem.l (sp)+,d0-d5/a2-a3
        rts

; ── Typing ───────────────────────────────────────────────────────────────────

; The letter D0 typed at the cursor (a beep if there is no room)
type_char:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  d0,d2
        bsr     field_ptr
        move.l  a3,d0
        beq.s   .done
        move.l  a3,a0
.end:   tst.b   (a0)+
        bne.s   .end
        move.l  a0,d0
        sub.l   a3,d0                           ; its bytes with its 0
        cmp.l   d4,d0
        blo.s   .room
        bsr     beep
        bra.s   .done
.room:  subq.l  #1,a0                           ; (its 0)
        moveq   #0,d0
        move.w  caret,d0
        lea     (a3,d0.l),a1
.shift: move.b  (a0),1(a0)
        cmp.l   a1,a0
        bls.s   .put
        subq.l  #1,a0
        bra.s   .shift
.put:   move.b  d2,(a1)
        addq.w  #1,caret
        bsr     touched
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; The letter at D0 in the field taken away
remove_at:
        movem.l d0/d4/a0/a2-a3,-(sp)
        move.l  d0,-(sp)
        bsr     field_ptr
        move.l  (sp)+,d0
        lea     (a3,d0.l),a0
        tst.b   (a0)
        beq.s   .done
.close: move.b  1(a0),(a0)+
        bne.s   .close
        bsr     touched
.done:  movem.l (sp)+,d0/d4/a0/a2-a3
        rts

; Changed: its title says so, the cursor seen
touched:
        move.w  #1,modified
        clr.w   blink
        clr.l   msg
        bra     make_title

; The start of the cursor's line → D0 (its place in the text), A0 there
line_start:
        movem.l d4/a2-a3,-(sp)
        bsr     field_ptr
        moveq   #0,d0
        move.w  caret,d0
.back:  tst.l   d0
        beq.s   .found
        cmp.b   #10,-1(a3,d0.l)
        beq.s   .found
        subq.l  #1,d0
        bra.s   .back
.found: lea     (a3,d0.l),a0
        movem.l (sp)+,d4/a2-a3
        rts

; ── Keys ─────────────────────────────────────────────────────────────────────

key:    clr.w   closing
        tst.w   playing
        bne     play_key
        btst    #3,d3                           ; Cmd
        bne     cmd_key
        btst    #1,d3
        bne     none
        cmp.w   #KEY_F5,d2
        beq     play
        cmp.w   #KEY_PAGEUP,d2
        beq     slide_up
        cmp.w   #KEY_PAGEDOWN,d2
        beq     slide_down
        tst.w   field
        bne.s   .typing
        cmp.w   #KEY_UP,d2                      ; nothing typed in: the slides
        beq     slide_up
        cmp.w   #KEY_DOWN,d2
        beq     slide_down
        cmp.w   #KEY_RETURN,d2
        beq.s   .title
        tst.l   d1                              ; a letter: its title typed in too, the letter the
        beq     none                            ; first of it (typing did nothing till Return or a
        cmp.l   #32,d1                          ; click)
        blo     none
        cmp.l   #127,d1
        beq     none
        movem.l d1-d3,-(sp)
        move.w  #1,field
        bsr     caret_end
        movem.l (sp)+,d1-d3
        bra.s   .typing
.title: move.w  #1,field                        ; Return: its title typed in, at its end
        bsr     caret_end
        bra     redraw
.typing:
        tst.l   d1
        beq.s   .key
        cmp.l   #32,d1
        blo.s   .key
        cmp.l   #127,d1
        beq.s   .key
        move.l  d1,d0
        cmp.l   #256,d0
        blo.s   .latin
        moveq   #'-',d0                         ; (dashes: a hyphen; what the fonts lack: ?)
        cmp.l   #$2013,d1
        beq.s   .latin
        cmp.l   #$2014,d1
        beq.s   .latin
        moveq   #'?',d0
.latin: bsr     type_char
        bra     redraw
.key:   cmp.w   #KEY_ESC,d2
        bne.s   .ret
        clr.w   field
        bra     redraw
.ret:   cmp.w   #KEY_RETURN,d2
        beq.s   .return
        cmp.w   #KEY_ENTER,d2
        bne.s   .tab
.return:
        cmp.w   #1,field
        beq.s   .totext
        bsr     line_start                      ; a new line, under the one above if this one is
        move.b  (a0),d7
        moveq   #10,d0
        bsr     type_char
        cmp.b   #9,d7
        bne     redraw
        moveq   #9,d0
        bsr     type_char
        bra     redraw
.totext:
        move.w  #2,field
        bsr     caret_end
        bra     redraw
.tab:   cmp.w   #KEY_TAB,d2
        bne.s   .back
        cmp.w   #1,field
        beq.s   .totext
        bsr     line_start
        btst    #0,d3
        bne.s   .untab
        cmp.b   #9,(a0)                         ; Tab: a point under the one above
        beq     none
        move.w  caret,d7
        move.w  d0,caret
        moveq   #9,d0
        bsr     type_char
        addq.w  #1,d7
        move.w  d7,caret
        bra     redraw
.untab: cmp.b   #9,(a0)                         ; Shift+Tab: back
        bne     none
        cmp.w   caret,d0
        bhs.s   .first
        subq.w  #1,caret
.first: bsr     remove_at
        bra     redraw
.back:  cmp.w   #KEY_BACKSPACE,d2
        bne.s   .del
        moveq   #0,d0
        move.w  caret,d0
        beq     none
        subq.l  #1,d0
        move.w  d0,caret
        bsr     remove_at
        bra     redraw
.del:   cmp.w   #KEY_DELETE,d2
        bne.s   .left
        bsr     field_ptr
        moveq   #0,d0
        move.w  caret,d0
        cmp.b   #10,(a3,d0.l)                   ; (a line's end: the next line's tab goes with it)
        bne.s   .one
        cmp.b   #9,1(a3,d0.l)
        bne.s   .one
        bsr     remove_at
.one:   bsr     remove_at
        bra     redraw
.left:  clr.w   blink
        cmp.w   #KEY_LEFT,d2
        bne.s   .right
        tst.w   caret
        beq     none
        subq.w  #1,caret
        bsr     field_ptr                       ; (never before a line's tab)
        moveq   #0,d0
        move.w  caret,d0
        beq     redraw
        cmp.b   #9,(a3,d0.l)
        bne     redraw
        subq.w  #1,caret
        bra     redraw
.right: cmp.w   #KEY_RIGHT,d2
        bne.s   .up
        bsr     field_ptr
        moveq   #0,d0
        move.w  caret,d0
        tst.b   (a3,d0.l)
        beq     none
        addq.w  #1,caret
        cmp.b   #9,1(a3,d0.l)
        bne     redraw
        addq.w  #1,caret
        bra     redraw
.up:    cmp.w   #KEY_UP,d2
        bne.s   .down
        moveq   #-1,d0
        bsr     caret_updown
        bra     redraw
.down:  cmp.w   #KEY_DOWN,d2
        bne.s   .home
        moveq   #1,d0
        bsr     caret_updown
        bra     redraw
.home:  cmp.w   #KEY_HOME,d2
        bne.s   .end
        bsr     caret_row
        beq     none
        move.w  R_START(a3),caret
        bra     redraw
.end:   cmp.w   #KEY_END,d2
        bne     none
        bsr     caret_row
        beq     none
        move.w  R_END(a3),caret
        bra     redraw

; The cursor at the end of the field typed in
caret_end:
        movem.l d4/a0/a2-a3,-(sp)
        bsr     field_ptr
        move.l  a3,a0
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #1,a0
        sub.l   a3,a0
        move.w  a0,caret
        clr.w   blink
        movem.l (sp)+,d4/a0/a2-a3
        rts

; A key with Cmd
cmd_key:
        cmp.w   #KEY_O,d2
        beq     open_sheet
        cmp.w   #KEY_S,d2
        bne.s   .n
        btst    #0,d3
        bne     save_sheet
        bra     do_save
.n:     cmp.w   #KEY_N,d2
        beq     new_slide
        cmp.w   #KEY_D,d2
        beq     dup_slide
        cmp.w   #KEY_BACKSPACE,d2
        beq     del_slide
        cmp.w   #KEY_UP,d2
        beq     move_up
        cmp.w   #KEY_DOWN,d2
        beq     move_down
        cmp.w   #KEY_RETURN,d2
        beq     play
        cmp.w   #KEY_I,d2
        beq     pic_choose
        cmp.w   #KEY_V,d2
        beq     pic_paste
        bra     none

; ── The slides ───────────────────────────────────────────────────────────────

slide_up:
        tst.w   cur
        beq     none
        subq.w  #1,cur
        clr.w   field
        bra     redraw

slide_down:
        move.w  cur,d0
        addq.w  #1,d0
        cmp.w   count,d0
        bhs     none
        move.w  d0,cur
        clr.w   field
        bra     redraw

; Room for a slide after the one chosen: those after it moved on → Z set if there is none (a beep)
make_room:
        movem.l d0-d1/a0-a1,-(sp)
        cmp.w   #SLIDES_MAX,count
        blo.s   .room
        bsr     beep
        move.l  #txt_full,msg
        movem.l (sp)+,d0-d1/a0-a1
        or.b    #4,ccr
        rts
.room:  moveq   #0,d0
        move.w  count,d0
        bsr     slide_at
        move.l  a2,a0                           ; (the end of the last)
        lea     SLIDE(a0),a1
        moveq   #0,d0
        move.w  count,d0
        sub.w   cur,d0
        subq.l  #1,d0
        mulu.l  #SLIDE,d0
        beq.s   .moved
.move:  move.b  -(a0),-(a1)
        subq.l  #1,d0
        bne.s   .move
.moved: addq.w  #1,count
        movem.l (sp)+,d0-d1/a0-a1
        and.b   #$FB,ccr
        rts

; New Slide: after the one chosen, a title and points, its title typed in
new_slide:
        bsr     make_room
        beq     redraw
        addq.w  #1,cur
        bsr     cur_slide
        bsr     clear_slide
        move.w  #L_BULLETS,S_LAYOUT(a2)
        move.w  #1,field
        clr.w   caret
        bsr     touched
        bra     redraw

; Duplicate Slide: the same again after it
dup_slide:
        bsr     make_room
        beq     redraw
        bsr     cur_slide
        move.l  a2,a0
        lea     SLIDE(a2),a1
        move.w  #SLIDE-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        addq.w  #1,cur
        clr.w   field
        bsr     touched
        bra     redraw

; Delete Slide: the one chosen away (the only one: emptied)
del_slide:
        clr.w   field
        cmp.w   #1,count
        bne.s   .more
        bsr     cur_slide
        bsr     clear_slide
        bsr     touched
        bra     redraw
.more:  bsr     cur_slide
        move.l  a2,a1
        lea     SLIDE(a2),a0
        moveq   #0,d0
        move.w  count,d0
        sub.w   cur,d0
        subq.l  #1,d0
        mulu.l  #SLIDE,d0
        beq.s   .moved
.move:  move.b  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .move
.moved: subq.w  #1,count
        move.w  cur,d0
        cmp.w   count,d0
        blo.s   .there
        subq.w  #1,cur
.there: bsr     touched
        bra     redraw

; Move Up, Move Down: the slide chosen changes places with the one before, after it
move_up:
        tst.w   cur
        beq     none
        subq.w  #1,cur
        bsr     swap_next
        bra     redraw
move_down:
        move.w  cur,d0
        addq.w  #1,d0
        cmp.w   count,d0
        bhs     none
        bsr     swap_next
        addq.w  #1,cur
        bra     redraw

; The slide chosen and the one after it change places
swap_next:
        movem.l d0-d1/a0-a2,-(sp)
        bsr     cur_slide
        move.l  a2,a0
        lea     SLIDE(a2),a1
        move.w  #SLIDE-1,d0
.swap:  move.b  (a0),d1
        move.b  (a1),(a0)+
        move.b  d1,(a1)+
        dbf     d0,.swap
        clr.w   field
        bsr     touched
        movem.l (sp)+,d0-d1/a0-a2
        rts

; ── Shown ────────────────────────────────────────────────────────────────────

; Play: the slides from the one chosen, the window as large as there is room for
play:   tst.w   playing
        bne     none
        move.w  #1,playing
        clr.w   field
        move.w  win_w,old_w
        move.w  win_h,old_h
        move.l  #(4000<<16)+3000,a1
        move.l  #APP_RESIZE|APP_REDRAW,d0
        rts

; … ended: the window as it was
stop_play:
        clr.w   playing
        moveq   #0,d0
        move.w  old_w,d0
        swap    d0
        move.w  old_h,d0
        move.l  d0,a1
        move.l  #APP_RESIZE|APP_REDRAW,d0
        rts

play_key:
        cmp.w   #KEY_ESC,d2
        beq     stop_play
        cmp.w   #KEY_LEFT,d2
        beq.s   play_back
        cmp.w   #KEY_UP,d2
        beq.s   play_back
        cmp.w   #KEY_BACKSPACE,d2
        beq.s   play_back
        cmp.w   #KEY_PAGEUP,d2
        beq.s   play_back
play_next:
        move.w  cur,d0
        addq.w  #1,d0
        cmp.w   count,d0
        bhs     stop_play
        move.w  d0,cur
        bra     redraw
play_back:
        tst.w   cur
        beq     none
        subq.w  #1,cur
        bra     redraw

; ── The pointer ──────────────────────────────────────────────────────────────

press:  clr.w   closing
        move.l  d1,d5
        move.l  d2,d6
        tst.w   playing
        bne     play_next
        clr.l   msg
        cmp.l   #BAR_H,d6
        bhs     .below
        moveq   #NEW_X,d1                       ; the bar
        moveq   #5,d2
        moveq   #NEW_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     new_slide
        moveq   #2,d7
.seg:   move.l  d7,d1
        mulu    #LAY_W,d1
        add.l   #LAY_X,d1
        moveq   #5,d2
        moveq   #LAY_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne   .layout
        dbf     d7,.seg
        move.l  #PLAY_X,d1
        moveq   #PLAY_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     play
        move.l  #THEME_X,d1
        moveq   #THEME_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .serif
        cmp.l   #THEME_X+22,d5
        blt.s   .before
        cmp.l   #THEME_X+THEME_W-22,d5
        blt     none
        move.w  theme,d0                        ; its >: the next theme
        addq.w  #1,d0
        cmp.w   #THEMES,d0
        blo.s   .theme
        moveq   #0,d0
        bra.s   .theme
.before:
        move.w  theme,d0                        ; its <: the one before
        subq.w  #1,d0
        bpl.s   .theme
        moveq   #THEMES-1,d0
.theme: move.w  d0,theme
        bsr     touched
        bra     redraw
.serif: move.l  #SERIF_X,d1
        moveq   #SERIF_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        eor.w   #1,serif
        bsr     touched
        bra     redraw
.layout:
        bsr     cur_slide
        cmp.w   S_LAYOUT(a2),d7
        beq     none
        move.w  d7,S_LAYOUT(a2)
        bsr     touched
        bra     redraw
.below: cmp.l   #STRIP_W,d5
        bhs.s   .main
        move.l  d6,d0                           ; a miniature: that slide
        sub.l   #TH_Y-4,d0
        bmi     none
        divu    #TH_PITCH,d0
        add.w   strip_top,d0
        cmp.w   count,d0
        bhs     none
        move.w  d0,cur
        clr.w   field
        bra     redraw
.main:  moveq   #0,d1                           ; the slide: typed in where it is pressed
        move.w  m_x,d1
        moveq   #0,d2
        move.w  m_y,d2
        moveq   #0,d3
        move.w  m_w,d3
        moveq   #0,d4
        move.w  m_h,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .slide
        clr.w   field
        bra     redraw
.slide: bsr     hit_rows
        bra     redraw

; The wheel: the slide before, after
wheel:  tst.w   playing
        beq.s   .slides
        tst.l   d1
        bmi     play_back
        bra     play_next
.slides:
        tst.l   d1
        bmi     slide_up
        bra     slide_down

; A frame gone: the cursor blinks
tick:   addq.l  #1,frames
        tst.l   d1
        beq     none
        tst.w   playing
        bne     none
        tst.w   field
        beq     none
        move.l  frames,d0
        and.l   #31,d0
        bne     none
        eor.w   #1,blink
        bra     redraw

menu_chosen:
        clr.w   closing
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     do_save
        cmp.w   #M_SAVEAS,d1
        beq     save_sheet
        cmp.w   #M_NEW,d1
        beq     new_slide
        cmp.w   #M_DUP,d1
        beq     dup_slide
        cmp.w   #M_DEL,d1
        beq     del_slide
        cmp.w   #M_UP,d1
        beq     move_up
        cmp.w   #M_DOWN,d1
        beq     move_down
        cmp.w   #M_PLAY,d1
        beq     play
        cmp.w   #M_PICTURE,d1
        beq     pic_choose
        cmp.w   #M_PASTE,d1
        beq     pic_paste
        cmp.w   #M_NOPICTURE,d1
        beq     pic_remove
        bra     none

; Its window closes: with changes, asked first
closed: tst.w   modified
        beq     none
        tst.w   playing
        beq.s   .ask
        clr.w   playing
.ask:   lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        sub.l   a2,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        cmp.l   #2,d0
        beq     none                            ; Don't Save
        cmp.l   #1,d0
        beq.s   .save
        moveq   #APP_STAY,d0                    ; Cancel
        rts
.save:  tst.b   keep
        bne.s   .named
        move.w  #1,closing
        bsr     save_sheet
        moveq   #APP_STAY|APP_REDRAW,d0
        rts
.named: bsr     save_doc
        beq     none
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; ── Files ────────────────────────────────────────────────────────────────────

do_save:
        tst.b   keep
        beq     save_sheet
        bsr     save_doc
        bne     redraw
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
        bra     redraw

; Open: a sheet, in its file's folder
open_sheet:
        tst.w   modified
        beq.s   .open
        bsr     beep
        move.l  #txt_savefirst,msg
        bra     redraw
.open:  lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     save_kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

; The sheet's file chosen (A0, D1 what for): opened, or the show saved as it
fs_chosen:
        cmp.w   #S_PICTURES,d1
        beq     pic_chosen
        cmp.w   #S_OPEN,d1
        bne.s   .save
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq.s   .read
        clr.b   keep
        bsr     new_doc
        bsr     beep
        move.l  #txt_notread,msg
.read:  bsr     make_title
        moveq   #APP_REDRAW,d0
        rts
.save:  lea     new_path,a1
        bsr     copy
        bsr     pics_whole                      ; (the pictures are where they were)
        lea     keep,a0
        lea     old_path,a1
        bsr     copy
        lea     new_path,a0
        lea     keep,a1
        bsr     copy
        bsr     pics_beside
        bsr     save_doc
        beq.s   .saved
        bsr     pics_whole
        lea     old_path,a0
        lea     keep,a1
        bsr     copy
        bsr     pics_beside
        bsr     make_title
        clr.w   closing
        bra     redraw
.saved: tst.w   closing
        bne.s   .close
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.close: clr.w   closing
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts

; The show saved as keep names it → Z set if it was (a beep and a message if not)
save_doc:
        movem.l d1-d7/a0-a3,-(sp)
        move.l  fbuf,a1
        lea     txt_f_head,a0
        bsr     append
        lea     txt_f_theme,a0
        bsr     append
        moveq   #0,d0
        move.w  theme,d0
        bsr     dec
        move.b  #10,(a1)+
        lea     txt_f_font,a0
        bsr     append
        moveq   #0,d0
        move.w  serif,d0
        bsr     dec
        move.b  #10,(a1)+
        moveq   #0,d7
.slide: cmp.w   count,d7
        bhs     .written
        move.l  d7,d0
        bsr     slide_at
        move.b  #10,(a1)+
        lea     txt_f_slide,a0
        bsr     append
        lea     txt_f_layouts,a0
        move.w  S_LAYOUT(a2),d0
        beq.s   .named
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bne.s   .skip
.named: bsr     append
        move.b  #10,(a1)+
        move.b  #'#',(a1)+
        move.b  #' ',(a1)+
        lea     S_TITLE(a2),a0
        bsr     put_line
        move.b  #10,(a1)+
        tst.b   S_PICTURE(a2)
        beq.s   .nopicture
        move.b  #'!',(a1)+
        move.b  #' ',(a1)+
        lea     S_PICTURE(a2),a0
        bsr     append
        move.b  #10,(a1)+
.nopicture:
        lea     S_BODY(a2),a3
        tst.b   (a3)
        beq.s   .next
.line:  moveq   #0,d6
.tabs:  cmp.b   #9,(a3)
        bne.s   .mark
        addq.l  #1,a3
        moveq   #1,d6
        bra.s   .tabs
.mark:  cmp.w   #L_BULLETS,S_LAYOUT(a2)
        bne.s   .bar
        tst.l   d6
        beq.s   .dash
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
.dash:  move.b  #'-',(a1)+
        bra.s   .text
.bar:   move.b  #'|',(a1)+
.text:  move.b  #' ',(a1)+
        move.l  a3,a0
        bsr     put_line
        move.l  a0,a3
        move.b  #10,(a1)+
        tst.b   (a3)
        beq.s   .next
        addq.l  #1,a3
        bra.s   .line
.next:  addq.l  #1,d7
        bra     .slide
.written:
        move.l  a1,d4
        sub.l   fbuf,d4                         ; its length
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0
        bmi.s   .fail
        cmp.l   d4,d1
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        bsr     make_title
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a3
        tst.l   d0
        rts

; A line of text at A0 (to its 10 or 0) written at A1 as UTF-8 → A0 its end, A1 after it
put_line:
        move.l  d0,-(sp)
.char:  moveq   #0,d0
        move.b  (a0),d0
        beq.s   .done
        cmp.b   #10,d0
        beq.s   .done
        addq.l  #1,a0
        cmp.b   #128,d0
        bhs.s   .two
        move.b  d0,(a1)+
        bra.s   .char
.two:   move.l  d0,-(sp)
        lsr.l   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a1)+
        move.l  (sp)+,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
        bra.s   .char
.done:  move.l  (sp)+,d0
        rts

; The file keep names read → Z set if it was a show
load_doc:
        movem.l d1-d7/a0-a4,-(sp)
        lea     keep,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .fail
        move.l  fbuf,a4
        clr.b   (a4,d0.l)
        lea     txt_f_magic,a0                  ; "NovaOS Show" first
        move.l  a4,a1
.magic: move.b  (a0)+,d0
        beq.s   .show
        cmp.b   (a1)+,d0
        bne     .fail
        bra.s   .magic
.show:  bsr     new_doc
        clr.w   count
        sub.l   a2,a2                           ; no slide yet
.line:  tst.b   (a4)
        beq     .end
        cmp.b   #'!',(a4)                       ; its picture's file: as it is
        beq     .picture
        lea     line,a1                         ; a line, its letters Latin-1
        move.l  #LINE_MAX-1,d2
.read:  moveq   #0,d0
        move.b  (a4),d0
        beq.s   .got
        addq.l  #1,a4
        cmp.b   #10,d0
        beq.s   .got
        cmp.b   #13,d0
        beq.s   .read
        cmp.b   #128,d0
        blo.s   .keepit
        move.l  d0,d1
        and.b   #$FC,d1
        cmp.b   #$C0,d1
        bne.s   .other
        and.l   #3,d0                           ; (two bytes: Latin-1's upper half)
        lsl.l   #6,d0
        move.b  (a4),d1
        beq.s   .got
        addq.l  #1,a4
        and.l   #$3F,d1
        or.l    d1,d0
        bra.s   .keepit
.other: moveq   #'?',d0                         ; (what the fonts lack)
.cont:  move.b  (a4),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .keepit
        addq.l  #1,a4
        bra.s   .cont
.keepit:
        tst.l   d2
        beq.s   .read
        move.b  d0,(a1)+
        subq.l  #1,d2
        bra.s   .read
.got:   clr.b   (a1)
        lea     line,a0
        lea     txt_f_theme,a1
        bsr     starts
        bne.s   .nottheme
        bsr     digit
        cmp.w   #THEMES,d0
        bhs     .line
        move.w  d0,theme
        bra     .line
.nottheme:
        lea     line,a0
        lea     txt_f_font,a1
        bsr     starts
        bne.s   .notfont
        bsr     digit
        and.w   #1,d0
        move.w  d0,serif
        bra     .line
.notfont:
        lea     line,a0
        lea     txt_f_slide,a1
        bsr     starts
        bne.s   .notslide
        cmp.w   #SLIDES_MAX,count
        bhs     .end
        moveq   #0,d0
        move.w  count,d0
        bsr     slide_at
        bsr     clear_slide
        addq.w  #1,count
        moveq   #L_TITLE,d0                     ; "title", "bullets" or "text"
        cmp.b   #'b',(a0)
        bne.s   .lt
        moveq   #L_BULLETS,d0
.lt:    cmp.b   #'e',1(a0)
        bne.s   .laid
        moveq   #L_TEXT,d0
.laid:  move.w  d0,S_LAYOUT(a2)
        bra     .line
.notslide:
        move.l  a2,d0
        beq     .line
        lea     line,a0
        cmp.b   #'#',(a0)
        bne.s   .nottitle
        addq.l  #1,a0
        cmp.b   #' ',(a0)
        bne.s   .t1
        addq.l  #1,a0
.t1:    lea     S_TITLE(a2),a1
        move.w  #TITLE_MAX-2,d0
.tcopy: move.b  (a0)+,(a1)+
        dbeq    d0,.tcopy
        clr.b   (a1)
        bra     .line
.nottitle:
        moveq   #0,d6                           ; a line of its text: "- ", "  - " (under), "| "
        cmp.b   #' ',(a0)
        bne.s   .mark
        cmp.b   #' ',1(a0)
        bne     .line
        cmp.b   #'-',2(a0)
        bne     .line
        addq.l  #2,a0
        moveq   #1,d6
.mark:  cmp.b   #'-',(a0)
        beq.s   .body
        cmp.b   #'|',(a0)
        bne     .line
.body:  addq.l  #1,a0
        cmp.b   #' ',(a0)
        bne.s   .b1
        addq.l  #1,a0
.b1:    lea     S_BODY(a2),a1                   ; after what it has
        move.l  a1,a3
.bend:  tst.b   (a1)+
        bne.s   .bend
        subq.l  #1,a1
        move.l  a1,d0
        sub.l   a3,d0
        move.l  #BODY_MAX-4,d1
        sub.l   d0,d1                           ; the room left
        ble     .line
        tst.w   body_lines
        beq.s   .firstline
        move.b  #10,(a1)+
        subq.l  #1,d1
.firstline:
        move.w  #1,body_lines
        tst.l   d6
        beq.s   .bcopy
        move.b  #9,(a1)+
        subq.l  #1,d1
.bcopy: tst.l   d1
        ble.s   .bdone
        move.b  (a0)+,d0
        beq.s   .bdone
        move.b  d0,(a1)+
        subq.l  #1,d1
        bra.s   .bcopy
.bdone: clr.b   (a1)
        bra     .line
.picture:
        addq.l  #1,a4
        cmp.b   #' ',(a4)
        beq.s   .picture
        lea     line,a1                         ; (before there is a slide: nobody's)
        move.l  a2,d0
        beq.s   .nobody
        lea     S_PICTURE(a2),a1
.nobody:
        move.w  #PICTURE_MAX-1,d1
.pchar: move.b  (a4),d0
        beq.s   .pend
        addq.l  #1,a4
        cmp.b   #10,d0
        beq.s   .pend
        cmp.b   #13,d0
        beq.s   .pchar
        tst.w   d1
        beq.s   .pchar
        move.b  d0,(a1)+
        subq.w  #1,d1
        bra.s   .pchar
.pend:  clr.b   (a1)
        bra     .line
.end:   tst.w   count
        beq.s   .fail
        clr.w   cur
        clr.w   modified
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; Whether the text A0 starts with A1 → Z set if it does, A0 after it
starts: movem.l d0/a1-a2,-(sp)
        move.l  a0,a2
.same:  move.b  (a1)+,d0
        beq.s   .yes
        cmp.b   (a2)+,d0
        beq.s   .same
        movem.l (sp)+,d0/a1-a2
        and.b   #$FB,ccr
        rts
.yes:   move.l  a2,a0
        clr.w   body_lines                      ; (a slide starts: no line of its text yet)
        movem.l (sp)+,d0/a1-a2
        or.b    #4,ccr
        rts

; The digit at A0 → D0 (0 if it is none)
digit:  moveq   #0,d0
        move.b  (a0),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bls.s   .done
        moveq   #0,d0
.done:  rts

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
        lea     txt_show,a1
.named: move.l  a1,a0
        lea     title,a1
        moveq   #70,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   -(a1)
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
        clr.b   (a1)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The text A0 copied to A1, with its 0
copy:   movem.l a0-a1,-(sp)
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        movem.l (sp)+,a0-a1
        rts

; The text A0 put at A1 → A1 after it (no 0)
append: move.l  a0,-(sp)
.copy:  tst.b   (a0)
        beq.s   .done
        move.b  (a0)+,(a1)+
        bra.s   .copy
.done:  move.l  (sp)+,a0
        rts

; The number D0 (0–9999) put at A1 → A1 after it
dec:    movem.l d0-d2,-(sp)
        and.l   #$FFFF,d0
        moveq   #0,d2                           ; (a digit written yet?)
        move.l  #1000,d1
.digit: divu    d1,d0
        tst.w   d0
        bne.s   .put
        tst.l   d2
        bne.s   .put
        cmp.w   #1,d1
        bne.s   .skip
.put:   add.b   #'0',d0
        move.b  d0,(a1)+
        moveq   #1,d2
.skip:  clr.w   d0
        swap    d0
        divu    #10,d1
        ext.l   d1
        bne.s   .digit
        movem.l (sp)+,d0-d2
        rts

; A beep: something that cannot be done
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

; The slides' pictures
        include "show_picture.i"
        include "../png.s"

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
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_DUP
        dc.l    txt_m_dup
        dc.w    M_DEL
        dc.l    txt_m_del
        dc.w    M_UP
        dc.l    txt_m_up
        dc.w    M_DOWN
        dc.l    txt_m_down
        dc.w    0
        dc.l    0
        dc.w    M_PICTURE
        dc.l    txt_m_picture
        dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    M_NOPICTURE
        dc.l    txt_m_nopicture
        dc.w    0
        dc.l    0
        dc.w    M_PLAY
        dc.l    txt_m_play
        dc.w    -1

; The themes: the ground, the title, the text and the lines and points, each the colour cube's red
; and green (0–5) and blue (0–4)
themes: dc.b    5,5,4, 0,1,2, 1,1,1, 0,2,4      ; Paper
        dc.b    0,0,1, 5,4,0, 5,5,4, 0,3,4      ; Night
        dc.b    1,1,1, 5,5,4, 4,4,3, 5,2,0      ; Slate
        dc.b    5,5,3, 3,1,0, 1,1,0, 4,2,0      ; Sand
        dc.b    0,2,1, 5,5,4, 4,5,3, 5,4,0      ; Forest

txt_themes:     dc.b    "Paper",0,"Night",0,"Slate",0,"Sand",0,"Forest",0
txt_layouts:    dc.b    "Title",0,"Bullets",0,"Text",0,0
txt_new:        dc.b    "New Slide",0
txt_play:       dc.b    "Play",0
txt_serif:      dc.b    "Serif",0
txt_show:       dc.b    "Show",0
txt_star:       dc.b    " *",0
txt_slide:      dc.b    "Slide ",0
txt_of:         dc.b    " of ",0
txt_gap:        dc.b    "   -   ",0
txt_hint_title: dc.b    "Title",0
txt_hint_text:  dc.b    "Text",0
txt_menu:       dc.b    "Show",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_new:      dc.b    "New Slide",9,"Cmd+N",0
txt_m_dup:      dc.b    "Duplicate Slide",9,"Cmd+D",0
txt_m_del:      dc.b    "Delete Slide",9,"Cmd+Backspace",0
txt_m_up:       dc.b    "Move Up",9,"Cmd+Up",0
txt_m_down:     dc.b    "Move Down",9,"Cmd+Down",0
txt_m_play:     dc.b    "Play",9,"F5",0
txt_m_picture:  dc.b    "Picture...",9,"Cmd+I",0
txt_m_paste:    dc.b    "Paste Picture",9,"Cmd+V",0
txt_m_nopicture:
                dc.b    "Remove Picture",0
txt_t_open:     dc.b    "Open a Show",0
txt_t_saveas:   dc.b    "Save the Show As",0
txt_untitled_path:
                dc.b    "/untitled.show",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "It could not be saved",0
txt_notread:    dc.b    "That is not a show",0
txt_savefirst:  dc.b    "Save this show first (Cmd+S)",0
txt_full:       dc.b    "A show has 60 slides at most",0
txt_nofonts:    dc.b    "The fonts in /system/fonts are missing",0
txt_ask:        dc.b    "Save the changes to this show?",0
txt_ask_buttons:
                dc.b    "Save|Don't Save|Cancel",0
txt_f_magic:    dc.b    "NovaOS Show",0
txt_f_head:     dc.b    "NovaOS Show 1",10,0
txt_f_theme:    dc.b    "theme ",0
txt_f_font:     dc.b    "serif ",0
txt_f_slide:    dc.b    "--- ",0
txt_f_layouts:  dc.b    "title",0,"bullets",0,"text",0
font_names:     dc.b    "/system/fonts/sans.n68o",0
                dc.b    "/system/fonts/sans_bold.n68o",0
                dc.b    "/system/fonts/serif.n68o",0
                dc.b    "/system/fonts/serif_bold.n68o",0
exts:           dc.b    "show",0,0
save_kinds:     dc.b    ".show",0,0
                even
icon_pic:       incbin  "show_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: its file's path first
title:          ds.b    80
new_path:       ds.b    PATH
old_path:       ds.b    PATH
line:           ds.b    LINE_MAX
num:            ds.b    8
ink_bg:         ds.b    4                       ; the slide's ground, the ink, a colour between
ink_fg:         ds.b    4
mix:            ds.b    4
blend:          ds.b    8                       ; the palette's colour for each level of a letter's pixel
                even
win_w:          ds.w    1
win_h:          ds.w    1
old_w:          ds.w    1                       ; its size before it was shown
old_h:          ds.w    1
count:          ds.w    1                       ; the slides
cur:            ds.w    1                       ; the one chosen
theme:          ds.w    1
serif:          ds.w    1
strip_top:      ds.w    1                       ; the first miniature
strip_n:        ds.w    1
field:          ds.w    1                       ; typed in: 1 the title, 2 the text, 0 nothing
caret:          ds.w    1
blink:          ds.w    1                       ; (1: the cursor not seen just now)
modified:       ds.w    1
playing:        ds.w    1
closing:        ds.w    1
body_lines:     ds.w    1
rec:            ds.w    1                       ; the slide drawn notes its rows
rows_n:         ds.w    1
m_x:            ds.w    1                       ; the slide shown large
m_y:            ds.w    1
m_w:            ds.w    1
m_h:            ds.w    1
sl_x:           ds.w    1                       ; the slide drawn
sl_y:           ds.w    1
sl_w:           ds.w    1
sl_h:           ds.w    1
sl_m:           ds.w    1
c_accent:       ds.w    1
p_x:            ds.w    1                       ; a paragraph drawn
p_y:            ds.w    1
p_w:            ds.w    1
p_lh:           ds.w    1
p_align:        ds.w    1
p_field:        ds.w    1
gl_fidx:        ds.w    1                       ; the font in use, its size
gl_size:        ds.w    1
gl_asc:         ds.w    1
gc_n:           ds.w    1
r_open:         ds.w    1
p_base:         ds.l    1
gl_font:        ds.l    1
gl_k:           ds.l    1
frames:         ds.l    1
msg:            ds.l    1
cv_ptr:         ds.l    1                       ; the canvas
cv_stride:      ds.l    1
cv_w:           ds.l    1
cv_h:           ds.l    1
clip_x0:        ds.l    1
clip_y0:        ds.l    1
clip_x1:        ds.l    1
clip_y1:        ds.l    1
font_mem:       ds.l    1                       ; its memory, shared out
buckets:        ds.l    1
fbuf:           ds.l    1
gtable:         ds.l    1
pool:           ds.l    1
pool_at:        ds.l    1
r_left:         ds.l    1                       ; a letter drawn
r_top:          ds.l    1
r_w:            ds.l    1
r_h:            ds.l    1
r_w16:          ds.l    1
r_x:            ds.l    1
r_y:            ds.l    1
r_sx:           ds.l    1
r_sy:           ds.l    1
r_cx:           ds.l    1
r_cy:           ds.l    1
r_ex:           ds.l    1
r_ey:           ds.l    1
r_px:           ds.l    1
r_py:           ds.l    1
fonts:          ds.b    4*FN_SIZE
rows:           ds.b    ROWS_MAX*ROW
acc:            ds.w    GW_MAX+2
slides:         ds.b    SLIDES_MAX*SLIDE
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here (the fonts, a letter's crossings, a file, the letters kept)
