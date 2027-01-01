; Paint: NovaOS's picture editor, an app (see the manual's Apps).
;
; A picture of NovaOS's colours, a byte a pixel (0 see-through), drawn on with a pencil, lines,
; rectangles and ovals (outlined or filled), filled where it is one colour, and its colours picked
; up again. The tools are in the column at the left (or their keys: P, L, R, Shift+R, O, Shift+O,
; F, I), the colours under the picture: see-through, NovaOS's greys and its colour cube. Alt with
; a click picks up a colour with any tool. + and - (the wheel with Cmd or Ctrl) zoom, the wheel
; and the arrows scroll (Shift: across). Cmd+Z undoes and Shift+Cmd+Z does again, twelve steps.
; The right button (or Ctrl+click) has a menu: Undo, Redo, Take This Colour (the one under the
; pointer), the tools, the brush and the zoom.
;
; As Deluxe Paint has it: B (the last tool) takes a brush, a box drawn round a part of the
; picture; the pencil, the lines, the shapes' outlines and the spray then draw with it (its middle
; at the pointer, see-through where the picture was), and it is shown at the pointer (EV_TICK's).
; X and Y turn it over, Z turns it a quarter round, Shift+H makes it twice as large, H half, and .
; a pixel again. S sprays dots about the pointer while the button is held. J swaps the picture with
; the spare page (white and as large the first time; each its own name, view and changes, nothing
; to undo after), Shift+J copies it there. M shows the picture magnified beside it (four times
; more, round the pixel under the pointer; the arrows move it), each view drawn in.
;
; W draws a polygon: its corners clicked, closed by the first again (or a double-click on the
; last), Shift+W filled (each row between its edges); V a curve: a line dragged, then bent so its
; middle is at the pointer, a click draws it; T text: typed where it was clicked, in NovaOS's
; font (the ROM draws on the picture), Return done, Esc not. G puts the points on a grid, 8 pixels
; apart unless Grid in its menu chooses another, 2 to 64 (shown where it is 8 or more of the
; window's pixels); a brush drawn with has its corner on it, so that tiles line up. / draws
; mirrored too, left to right. Esc
; leaves a polygon or a curve undrawn.
;
; Frames, as Deluxe Paint IV's animations and the sprite editor's: a picture can be frames of the
; same size under each other (an .n68i keeps them so; a PNG named hero_W32_H48_B8.png, as SPRITE
; LOAD reads it, is cut into them, row by row). One frame is shown and drawn on, as if it were the
; whole picture; 1 and 2 go to the one before and the next, 4 plays them (Frames, a submenu: New
; Frame, Copy Frame, Delete Frame, and the picture cut into frames of a height). Each step undone
; goes back to its frame first. Saved, exported and printed, the frames go under each other, but
; those cut from a PNG sheet are saved as a PNG in its layout again, as many across as it had.
;
; Cmd+C copies the brush (none taken: the picture, the frame shown) as the picture on the scrap
; (/system/scrap.n68i), for Folio or another picture; Cmd+V takes the scrap's as the brush, whoever put it
; there (Paint, Folio, a chart of Calc's): the next click draws it.
;
; Its Picture menu: Save (Cmd+S), Save As (Shift+Cmd+S), Open (Cmd+O) and Export PNG ask for a
; name in the status line, from the drive's top; New, a picture or a sprite of a few sizes; Zoom
; In and Out; On the Whole Screen (Cmd+F: the picture alone, a PNG not changed since it was opened
; in all its colours, paint_whole.i); Clear. A picture is a .n68i (IMGF_INDEXED, its palette NovaOS's), one with frames as
; they are under each other; one made elsewhere gets the nearest of NovaOS's colours. A PNG opens
; too (read by NovaOS's png.s: a colour NovaOS has stays itself, the others dithered in its cube,
; half see-through or less see-through), and is saved as a PNG again; so do the Atari ST's and the
; Amiga's (DEGAS, NEOchrome, Spectrum 512, Deluxe Paint's IFF), a PNG the host makes of each
; (HOST_PICREAD), saved as a .n68i or a PNG. A picture dropped on its
; window opens in it. Export PNG writes a PNG any computer opens (its palette NovaOS's, 0
; see-through), not packed.
;
; It draws the picture with the blitter, zoomed, straight on its window (ROM_GFXCANVASGET).
;
; Build:  rmac -p -m68040 -i../../../sdk -o paint.app paint.s

        include "nova68.i"

W               equ     520                     ; its contents' size at first
H               equ     268
TOOLS_W         equ     52                      ; the tools' column: two of them a row
TOOL_X          equ     3
TOOL_W          equ     22
TOOL_H          equ     22
TOOL_STEP       equ     24
NTOOLS          equ     14
WELL_Y          equ     (8+((NTOOLS/2)*TOOL_STEP))  ; the colour chosen, under the tools
WELL_W          equ     (TOOL_STEP+TOOL_W)
PAL_H           equ     48                      ; the colours' strip
STATUS_H        equ     16                      ; the status line
SWATCH          equ     7
NGREYS          equ     12
PIC_MAXW        equ     640
PIC_MAXH        equ     512
PIC_MAX         equ     PIC_MAXW*PIC_MAXH       ; a picture's bytes, at most (a frame's)
SHEET_MAX       equ     8*PIC_MAX               ; all its frames' (an animation of 40 frames of 320 × 200)
UNDO_N          equ     12                      ; steps undone
FILE_MAX        equ     $300000                 ; a file read or written (all the frames, and more: a PNG's rows)
PIC_HEAD        equ     2048                    ; (an .n68i's head, palette and ranges: no more)
PIC_FIT         equ     3|(PIC_MAXW<<4)|(PIC_MAXH<<18)  ; HOST_PICREAD: an .n68i of its own palette, an animation's frames
                                                ; all in it, no larger than a picture may be
STACK_MAX       equ     65536                   ; places a fill has still to look at
CHECK_W         equ     1280                    ; the checks behind what is see-through: a band
CHECK_H         equ     16
PATH            equ     192
FONT_H          equ     10
PNG_MAXW        equ     PIC_MAXW                ; (png.s: the largest PNG read, and its room)
PNG_MAXH        equ     PIC_MAXH
PNG_PIXELS      equ     PIC_MAX
PNG_RAW_MAX     equ     ((PIC_MAXW*8)+1)*PIC_MAXH
PNG_TRUE        equ     2                       ; (as png_true says: painted in NovaOS's colours, looked at in all)
ASK_W           equ     300                     ; the question when it closes with changes
ASK_H           equ     92
BTN_W           equ     82
BTN_H           equ     22

; NovaOS's palette (system/assets.i) and its colour cube
C_WHITE         equ     2
C_TITLEOFF      equ     4
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_STRIPE        equ     26
CUBE            equ     76
BLACK           equ     76                      ; (the cube's first)
C_INK           equ     13                      ; the colours that stay as they are, whatever the look
FIXED           equ     40                      ; (system/themes): ink, and from 40 on the icons'
C_SNOW          equ     255                     ; and the cube's, white its last; a picture is drawn
                                                ; in them, never in a look's (1–39)

; The tools
T_PENCIL        equ     0
T_LINE          equ     1
T_RECT          equ     2
T_FRECT         equ     3
T_OVAL          equ     4
T_FOVAL         equ     5
T_FILL          equ     6
T_PICK          equ     7
T_SPRAY         equ     8                       ; dots about the pointer while it is held
T_BRUSH         equ     9                       ; a part of the picture taken as the brush
T_POLY          equ     10                      ; a polygon: its corners clicked …
T_FPOLY         equ     11                      ; … filled
T_CURVE         equ     12                      ; a line dragged, then bent to the pointer
T_TEXT          equ     13                      ; text typed where it was clicked
POLY_MAX        equ     64                      ; a polygon's corners, at most
TEXT_LEN        equ     80                      ; the text's bytes, at most
SPRAY_R         equ     8                       ; the spray's reach, in pixels
SPRAY_N         equ     6                       ; its dots a frame
VIEW_SIZE       equ     26                      ; a view: zs, sx, sy, src_…, view_…, part_left, part_w
MAG_GAP         equ     4                       ; the line between the picture and it magnified
MAG_MORE        equ     2                       ; the magnified view: so many zoom steps more (4 times)
CYCLES          equ     4                       ; colour cycling: ranges (Deluxe Paint's CRNG) …
CYCLE_RATE      equ     2185                    ; … a new one's speed (16384: 60 steps a second; this 8)
PAGE_SIZE       equ     (4+(CYCLES*8)+1024)     ; a page's colours: own_pal … pal (swapped with the spare)
EDIT_STEP       equ     132                     ; the colour's sliders in the status line: each so far on …
EDIT_X          equ     20                      ; … from its letter …
EDIT_W          equ     110                     ; … so wide
PLAY_TICKS      equ     6                       ; frames played: a new one each 6 ticks (10 a second)
ROWS_MAX        equ     8192                    ; all the frames' rows, at most

; Its menu's items
M_SAVE          equ     1
M_SAVEAS        equ     2
M_OPEN          equ     3
M_EXPORT        equ     4
M_NEW1          equ     5                       ; … to M_NEW1+4
M_ZOOMIN        equ     10
M_ZOOMOUT       equ     11
M_CLEAR         equ     12
M_PRINT         equ     13                      ; … to M_PRINT+3: bit 0 colour, bit 1 the full page
M_UNDO          equ     20                      ; (its menu at the pointer)
M_REDO          equ     21
M_TAKE          equ     22                      ; the colour where it was pressed
M_TOOL          equ     24                      ; … to M_TOOL+9: a tool
M_FLIPX         equ     40                      ; the brush: turned over left to right …
M_FLIPY         equ     41                      ; … top to bottom …
M_ROTATE        equ     42                      ; … a quarter round …
M_DOUBLE        equ     43                      ; … twice as large …
M_HALVE         equ     44                      ; … half …
M_DOT           equ     45                      ; … a pixel again
M_SWAP          equ     46                      ; the spare page swapped with this one …
M_TOSPARE       equ     47                      ; … this one copied to it
M_MAGNIFY       equ     48                      ; the picture magnified beside it, or not
M_GRID          equ     49                      ; points on the grid, or not
M_GRIDSTEP      equ     80                      ; … to M_GRIDSTEP+5: the grid's step, 2 4 8 16 32 64
M_MIRROR        equ     50                      ; drawn mirrored too, left to right, or not
M_OWNPAL        equ     51                      ; its own colours (those it uses) …
M_NOVAPAL       equ     52                      ; … NovaOS's again
M_EDITCOL       equ     53                      ; the colour chosen: its red, green and blue
M_NEWCOL        equ     54                      ; a new colour of its own
M_RANGE         equ     55                      ; the colours from the last chosen to this cycled
M_CYCLE         equ     56                      ; the ranges turning, or not (Tab)
M_NORANGES      equ     57                      ; no ranges
M_COPY          equ     58                      ; the brush, or the picture, on the scrap …
M_PASTE         equ     59                      ; … and the scrap's as the brush
M_PREVFRAME     equ     60                      ; the frame before (1) …
M_NEXTFRAME     equ     61                      ; … the next (2) …
M_PLAY          equ     62                      ; … all played, or not (4)
M_NEWFRAME      equ     63                      ; an empty frame after this one …
M_COPYFRAME     equ     64                      ; … a copy of it …
M_DELFRAME      equ     65                      ; … this one taken away
M_WHOLE         equ     74                      ; the picture alone on the whole screen (Cmd+F)
M_FRAMESOF      equ     66                      ; … to M_FRAMESOF+7: cut into frames of a height
KEY_P           equ     $13
PRN_W           equ     576                     ; the printer's line: 8 inches at 72 dots an inch
FULL_H          equ     680                     ; … and a page's height, under the name (9.4 inches)
LAND_W          equ     720                     ; … sideways (landscape): 10 inches of line …
LAND_H          equ     540                     ; … and 7.5 of page under the name

; The file sheet (files.s): what it is for
B_SAVE          equ     1
B_OPEN          equ     2
B_EXPORT        equ     3

; What is done once the changes are saved, or not (the question)
A_CLOSE         equ     1
A_NEW           equ     2                       ; new_kind: which
A_OPEN          equ     3

; In the keep block (APP_KEEP): the file's path first, then
K_ZOOM          equ     PATH                    ; W  the zoom's shift
K_SX            equ     (PATH+2)                ; W  the scroll, in the picture's pixels
K_SY            equ     (PATH+4)
K_TOOL          equ     (PATH+6)
K_COLOUR        equ     (PATH+8)

KEY_PAGEUP      equ     $4B
KEY_PAGEDOWN    equ     $4E

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (2*SHEET_MAX)+(3*PIC_MAX)+(UNDO_N*PIC_MAX)+FILE_MAX+(STACK_MAX*4)+(CHECK_W*CHECK_H)+PNG_RAW_MAX ; after its BSS
        dc.l    0                               ; (pictures are dropped on it, or opened by name)
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPF_RIGHT|APPK_GRAPHICS  ; sized; a window for each picture; the right button

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  bsr     ticks
        tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAG,d0
        beq     drag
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

; ── Opened, given a picture, closed ─────────────────────────────────────────

; Opened: its memory shared out, a new picture; started again (D1 = 1), its file and view back
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,pic
        move.l  a0,sheet
        clr.w   frame
        clr.w   playing
        add.l   #SHEET_MAX,a0
        move.l  a0,undo_mem
        add.l   #UNDO_N*PIC_MAX,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,stack
        add.l   #STACK_MAX*4,a0
        move.l  a0,checker
        add.l   #CHECK_W*CHECK_H,a0
        move.l  a0,png_raw
        add.l   #PNG_RAW_MAX,a0
        move.l  a0,brush                        ; the brush, its room to be turned in, the spare page
        add.l   #PIC_MAX,a0
        move.l  a0,brush_tmp
        add.l   #PIC_MAX,a0
        move.l  a0,spare
        add.l   #SHEET_MAX,a0
        move.l  a0,disp                         ; (a picture of its own colours, as shown)
        clr.w   cycling
        bsr     novaos_palette
        clr.w   brush_w
        clr.w   spare_w
        clr.w   grabbing
        clr.w   magnify
        clr.w   grid
        move.w  #8,grid_step
        clr.w   mirror
        clr.w   poly_n
        clr.w   curve_stage
        clr.w   text_on
        move.l  #-1,ghost_x
        move.l  #-1,ghost_y
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     make_checker
        bsr     make_crc_table
        move.w  #T_PENCIL,tool
        move.w  #BLACK,colour
        moveq   #0,d0                           ; a new picture: 320 × 180, white
        bsr     new_kind
        tst.l   d7
        beq.s   .fresh
        tst.b   keep
        beq.s   .fresh
        lea     keep,a0
        bsr     load_picture
        bne.s   .gone
        move.w  keep+K_ZOOM,d0                  ; the view as it was
        cmp.w   #4,d0
        bhi.s   .tool
        move.w  d0,zs
        move.w  keep+K_SX,sx
        move.w  keep+K_SY,sy
.tool:  move.w  keep+K_TOOL,d0
        cmp.w   #NTOOLS,d0
        bhs.s   .colour
        move.w  d0,tool
.colour:
        move.w  keep+K_COLOUR,d0
        cmp.w   #255,d0
        bhi.s   .done
        move.w  d0,colour
        bra.s   .done
.gone:  clr.b   keep                            ; (no longer there)
.fresh: clr.b   keep
.done:  bsr     make_title
        bra     none

; A picture given (D1 its path; D2 = 1 dropped on it)
file:   move.l  d1,a2
        tst.w   modified                        ; changes: kept, the picture not replaced
        bne.s   .busy
        move.l  a2,a0
        bsr     open_path
        bra     redraw
.busy:  move.l  #txt_savefirst,msg
        bsr     beep
        bra     redraw

; The picture A0 (a path) opened in this window, its path kept → Z set if it was
open_path:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,-(sp)
        bsr     load_picture
        move.l  (sp)+,a0
        bne.s   .fail
        lea     keep,a1
        bsr     copy
        bsr     as_n68i                         ; (msg: nothing, or that it was made smaller: load_picture's)
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        moveq   #1,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Its window closes: with changes, asked first (and kept open)
close:  tst.w   modified
        beq     none
        move.w  #A_CLOSE,after
        move.w  #1,asking
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved (a picture without a file into a new one at
; the drive's top, untitled.n68i …)
leave:  tst.w   modified
        beq     none
        tst.b   keep
        bne.s   .save
        bsr     free_name
        tst.b   keep
        beq     none
        lea     keep,a0
        bsr     save_picture
        beq     none
        clr.b   keep                            ; (not saved: no file after all)
        bra     none
.save:  lea     keep,a0
        bsr     save_picture
        bra     none

; keep's ending: a picture of the ST's or the Amiga's (the host made a PNG of it) is saved beside
; it as a .n68i, never over it; a PNG and a .n68i stay as they are
as_n68i:
        movem.l d0/a0-a1,-(sp)
        lea     keep,a0
        sub.l   a1,a1
.find:  move.b  (a0)+,d0                        ; after its last .
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .dot
        sub.l   a1,a1
.dot:   cmp.b   #'.',d0
        bne.s   .find
        move.l  a0,a1
        bra.s   .find
.found: cmp.l   #0,a1
        beq.s   .done
        move.b  (a1),d0                         ; png?
        or.b    #$20,d0
        cmp.b   #'p',d0
        bne.s   .n68i
        move.b  1(a1),d0
        or.b    #$20,d0
        cmp.b   #'n',d0
        bne.s   .other
        move.b  2(a1),d0
        or.b    #$20,d0
        cmp.b   #'g',d0
        bne.s   .other
        tst.b   3(a1)
        beq.s   .done
        bra.s   .other
.n68i:  cmp.b   #'n',d0                         ; n68i?
        bne.s   .other
        cmp.b   #'6',1(a1)
        bne.s   .other
        cmp.b   #'8',2(a1)
        bne.s   .other
        move.b  3(a1),d0
        or.b    #$20,d0
        cmp.b   #'i',d0
        bne.s   .other
        tst.b   4(a1)
        beq.s   .done
.other: move.b  #'n',(a1)+
        move.b  #'6',(a1)+
        move.b  #'8',(a1)+
        move.b  #'i',(a1)+
        clr.b   (a1)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; keep: a name at the drive's top that no file has, /untitled.n68i, /untitled 2.n68i …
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
.ext:   lea     txt_dotn68i,a0
        bsr     append
        lea     keep,a0
        bsr     exists
        bne.s   .done
        addq.l  #1,d2
        cmp.l   #100,d2
        blo.s   .try
        clr.b   keep
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; ── The picture ─────────────────────────────────────────────────────────────

; A new picture of kind D0 (0–4: as the menu's New items), untitled
new_kind:
        movem.l d0-d2/a0,-(sp)
        lea     new_sizes,a0
        lsl.w   #2,d0
        moveq   #0,d1
        move.w  2(a0,d0.w),d1                   ; its height
        move.l  #C_SNOW,d2                      ; a picture white, a sprite see-through
        cmp.w   #8,d0
        blo.s   .white
        moveq   #0,d2
.white: move.w  (a0,d0.w),d0
        bsr     new_picture
        movem.l (sp)+,d0-d2/a0
        rts

; A new picture D0 × D1, each pixel D2
new_picture:
        bsr     novaos_palette
        clr.w   frame                           ; (one frame, the sheet's start)
        move.l  sheet,pic
        clr.w   playing
        movem.l d0-d1/a0,-(sp)
        move.w  d0,pw
        move.w  d1,ph
        move.w  #1,frames
        clr.w   sheet_cols
        mulu.w  d1,d0
        move.l  pic,a0
.clear: move.b  d2,(a0)+
        subq.l  #1,d0
        bne.s   .clear
        bsr     picture_new
        movem.l (sp)+,d0-d1/a0
        rts

; A picture is new in the window: nothing to undo, no changes, zoomed to fit
picture_new:
        clr.w   ucount
        clr.w   ubase
        clr.w   uredo
        clr.w   modified
        clr.w   sx
        clr.w   sy
        clr.w   dragging
        bra     fit_zoom

; ── The frames ──────────────────────────────────────────────────────────────

; The picture is its frames under each other on the sheet; pic and ph are the one shown (frame),
; so every tool draws on it as on a whole picture. What works on all of them (saved, exported,
; printed, its colours renumbered, the spare page) does so between whole and parts.

; pic at the frame shown
at_frame:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.w  pw,d0
        mulu.w  ph,d0                           ; a frame's bytes
        moveq   #0,d1
        move.w  frame,d1
        mulu.l  d1,d0
        add.l   sheet,d0
        move.l  d0,pic
        movem.l (sp)+,d0-d1
        rts

; The whole sheet as the picture: pic its start, ph all its frames' rows
whole:  move.l  d0,-(sp)
        move.l  sheet,pic
        move.w  ph,d0
        mulu.w  frames,d0
        move.w  d0,ph
        move.l  (sp)+,d0
        rts

; … and the frame shown again
parts:  move.l  d0,-(sp)
        moveq   #0,d0
        move.w  ph,d0
        divu.w  frames,d0
        move.w  d0,ph
        move.l  (sp)+,d0
        bra     at_frame

; The next frame shown (after the last, the first)
next_frame:
        move.l  d0,-(sp)
        move.w  frame,d0
        addq.w  #1,d0
        cmp.w   frames,d0
        blo.s   .in
        moveq   #0,d0
.in:    move.w  d0,frame
        move.l  (sp)+,d0
        bra     at_frame

; The frames changed (one more, one less): nothing to undo then, not played, changed
frames_changed:
        clr.w   ucount
        clr.w   ubase
        clr.w   uredo
        clr.w   playing
        clr.w   dragging
        move.w  #1,modified
        rts

; A frame after this one (D0 = 0 empty, see-through; 1 a copy of this one), shown; nothing to undo
; then → Z set if there was room for it (else msg says why)
add_frame:
        movem.l d0-d5/a0-a1,-(sp)
        move.l  d0,d5
        moveq   #0,d2
        move.w  pw,d2
        mulu.w  ph,d2                           ; a frame's bytes
        moveq   #0,d3
        move.w  frames,d3
        addq.l  #1,d3                           ; the frames then
        move.l  #txt_noroom,msg
        move.l  d3,d0
        mulu.l  d2,d0
        cmp.l   #SHEET_MAX,d0
        bhi     .no
        move.l  d3,d0
        mulu.w  ph,d0
        cmp.l   #ROWS_MAX,d0
        bhi     .no
        move.l  sheet,a0                        ; those after this one a frame on, from the end back
        moveq   #0,d0
        move.w  frames,d0
        mulu.l  d2,d0
        add.l   d0,a0
        lea     (a0,d2.l),a1
        moveq   #0,d4
        move.w  frame,d4
        addq.l  #1,d4
        mulu.l  d2,d4
        add.l   sheet,d4                        ; (the new one's place)
        bra.s   .test
.move:  move.b  -(a0),-(a1)
.test:  cmp.l   d4,a0
        bhi.s   .move
        move.l  d4,a1                           ; it: empty, or this one again
        move.l  pic,a0
        move.l  d2,d0
.fill:  moveq   #0,d1
        tst.l   d5
        beq.s   .put
        move.b  (a0),d1
.put:   move.b  d1,(a1)+
        addq.l  #1,a0
        subq.l  #1,d0
        bne.s   .fill
        addq.w  #1,frames
        addq.w  #1,frame
        bsr     at_frame
        bsr     frames_changed
        clr.l   msg
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; This frame taken away (not the only one), the next shown (or the last); nothing to undo then
; → Z set if it was
delete_frame:
        movem.l d0-d2/a0-a1,-(sp)
        cmp.w   #2,frames
        blo.s   .no
        moveq   #0,d2
        move.w  pw,d2
        mulu.w  ph,d2
        move.l  pic,a1                          ; those after it a frame back
        lea     (a1,d2.l),a0
        moveq   #0,d0
        move.w  frames,d0
        mulu.l  d2,d0
        add.l   sheet,d0                        ; (the sheet's end)
        bra.s   .test
.move:  move.b  (a0)+,(a1)+
.test:  cmp.l   d0,a0
        blo.s   .move
        subq.w  #1,frames
        move.w  frame,d0
        cmp.w   frames,d0
        blo.s   .in
        move.w  frames,d0
        subq.w  #1,d0
        move.w  d0,frame
.in:    bsr     at_frame
        bsr     frames_changed
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The sheet cut again into frames of a height (D1: 0 as tall as wide, 1–6 8, 16, 24, 32, 48 or 64
; rows, 7 one picture), the first shown and fitted; nothing to undo then → Z set if it could be
; (else msg says why)
cut_frames:
        movem.l d0-d3/a0,-(sp)
        moveq   #0,d2
        move.w  ph,d2
        mulu.w  frames,d2                       ; all its rows
        lea     cut_rows,a0
        add.w   d1,d1
        move.w  (a0,d1.w),d0
        bpl.s   .rows
        move.l  d2,d0                           ; (one picture: all of them)
.rows:  tst.w   d0
        bne.s   .some
        move.w  pw,d0                           ; (as tall as wide)
.some:  and.l   #$FFFF,d0
        move.l  #txt_tootall,msg
        cmp.l   #PIC_MAXH,d0
        bhi.s   .no
        move.l  #txt_notframes,msg
        move.l  d2,d3
        divu.w  d0,d3                           ; (its frames; none left over)
        swap    d3
        tst.w   d3
        bne.s   .no
        swap    d3
        move.w  d0,ph
        move.w  d3,frames
        clr.w   sheet_cols                      ; (cut again: no longer the sheet's layout)
        clr.w   frame
        bsr     at_frame
        bsr     frames_changed
        clr.w   sx
        clr.w   sy
        bsr     fit_zoom
        clr.l   msg
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d3/a0
        rts

; A PNG's frames from its name, as SPRITE LOAD has them (hero_W32_H48_B8.png: frames of 32 × 48,
; 8 of them, row by row; without _B as many as fill it): A0 its path, the picture (pw × ph) one
; frame. Made a column of them (fbuf between), frames set, ph all their rows, sheet_cols how many
; were across (saved as a PNG, they are so again); a name without them, or sizes that do not fit
; it: as it is
name_frames:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,a1                           ; its name: after the last /
.slash: move.b  (a0)+,d0
        beq.s   .named
        cmp.b   #'/',d0
        bne.s   .slash
        move.l  a0,a1
        bra.s   .slash
.named: move.l  a1,a0
.find:  move.b  (a0)+,d0                        ; _W and its number …
        beq     .done
        cmp.b   #'_',d0
        bne.s   .find
        move.b  (a0),d0
        or.b    #$20,d0
        cmp.b   #'w',d0
        bne.s   .find
        lea     1(a0),a2
        bsr     digits
        beq.s   .find
        move.l  d0,d5                           ; (a frame's width)
        cmp.b   #'_',(a2)+                      ; … _H and its …
        bne.s   .find
        move.b  (a2)+,d0
        or.b    #$20,d0
        cmp.b   #'h',d0
        bne.s   .find
        bsr     digits
        beq.s   .find
        move.l  d0,d6                           ; (its height)
        moveq   #0,d7                           ; … and _B, how many, if it says
        cmp.b   #'_',(a2)
        bne.s   .sized
        move.b  1(a2),d0
        or.b    #$20,d0
        cmp.b   #'b',d0
        bne.s   .sized
        addq.l  #2,a2
        bsr     digits
        move.l  d0,d7
.sized: tst.l   d5                              ; sizes it holds
        beq     .done
        tst.l   d6
        beq     .done
        cmp.l   #PIC_MAXH,d6
        bhi     .done
        moveq   #0,d0
        move.w  pw,d0
        cmp.l   d0,d5
        bhi     .done
        moveq   #0,d1
        move.w  ph,d1
        cmp.l   d1,d6
        bhi     .done
        divu.w  d5,d0
        and.l   #$FFFF,d0                       ; across
        divu.w  d6,d1
        and.l   #$FFFF,d1                       ; down
        move.l  d0,d2
        mulu.w  d1,d2                           ; (as many as fill it …
        tst.l   d7
        beq.s   .all
        cmp.l   d2,d7
        bhi.s   .all
        move.l  d7,d2                           ; … or as many as it says)
.all:   move.l  d2,d3
        mulu.l  d6,d3
        cmp.l   #ROWS_MAX,d3
        bhi     .done
        moveq   #0,d7
        move.w  pw,d7
        move.l  fbuf,a3                         ; each, row by row, into fbuf under each other
        moveq   #0,d4
.frame: move.l  d4,d1
        divu.w  d0,d1                           ; (its row and column on the sheet)
        moveq   #0,d3
        move.w  d1,d3
        mulu.w  d6,d3
        mulu.l  d7,d3
        swap    d1
        and.l   #$FFFF,d1
        mulu.w  d5,d1
        add.l   d1,d3
        move.l  pic,a4
        add.l   d3,a4
        move.l  d6,d3
.row:   move.l  a4,a0
        move.l  d5,d1
.px:    move.b  (a0)+,(a3)+
        subq.l  #1,d1
        bne.s   .px
        add.l   d7,a4
        subq.l  #1,d3
        bne.s   .row
        addq.l  #1,d4
        cmp.l   d2,d4
        blo.s   .frame
        move.l  fbuf,a0                         ; back as the picture
        move.l  pic,a1
        move.l  d2,d1
        mulu.l  d5,d1
        mulu.l  d6,d1
.back:  move.b  (a0)+,(a1)+
        subq.l  #1,d1
        bne.s   .back
        move.w  d5,pw
        move.l  d2,d1
        mulu.w  d6,d1
        move.w  d1,ph
        move.w  d2,frames
        move.w  d0,sheet_cols                   ; (saved as a PNG: so many across again)
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The digits at A2 → D0 their number, A2 after them; Z set if there were none
digits: movem.l d1-d2,-(sp)
        moveq   #0,d0
        moveq   #0,d2
.digit: moveq   #0,d1
        move.b  (a2),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .end
        mulu.l  #10,d0
        add.l   d1,d0
        addq.l  #1,a2
        addq.l  #1,d2
        cmp.l   #6,d2
        blo.s   .digit
.end:   tst.l   d2
        movem.l (sp)+,d1-d2
        rts

; The frames' menu (D1 its item) → D0 the answer
frame_menu:
        cmp.w   #M_PLAY,d1
        bne.s   .notplay
        cmp.w   #2,frames
        blo     beep_none
        bsr     settle
        eor.w   #1,playing
        move.w  #PLAY_TICKS,play_wait
        bra     redraw
.notplay:
        clr.w   playing
        bsr     settle                          ; (a polygon, a curve: not drawn on another frame)
        cmp.w   #M_PREVFRAME,d1
        bne.s   .notprev
        move.w  frame,d0
        bne.s   .back
        move.w  frames,d0
.back:  subq.w  #1,d0
        move.w  d0,frame
        bsr     at_frame
        bra     redraw
.notprev:
        cmp.w   #M_NEXTFRAME,d1
        bne.s   .notnext
        bsr     next_frame
        bra     redraw
.notnext:
        cmp.w   #M_DELFRAME,d1
        bne.s   .notdel
        bsr     delete_frame
        bne     beep_none
        bra     redraw
.notdel:
        moveq   #0,d0
        cmp.w   #M_NEWFRAME,d1
        beq.s   .add
        moveq   #1,d0
        cmp.w   #M_COPYFRAME,d1
        bne.s   .cut
.add:   bsr     add_frame
        beq     redraw
        bsr     beep
        bra     redraw
.cut:   sub.w   #M_FRAMESOF,d1
        bsr     cut_frames
        beq     redraw
        bsr     beep
        bra     redraw

; → D2, D3: the picture's area: the window without the tools, the colours and the status line
area_size:
        moveq   #0,d2
        move.w  win_w,d2
        sub.l   #TOOLS_W,d2
        bpl.s   .wide
        moveq   #0,d2
.wide:  moveq   #0,d3
        move.w  win_h,d3
        sub.l   #PAL_H+STATUS_H,d3
        bpl.s   .high
        moveq   #0,d3
.high:  rts

; The zoom the picture fits in its area with (16 times at most)
fit_zoom:
        movem.l d0-d3,-(sp)
        bsr     area_size
        moveq   #4,d0
.try:   tst.w   d0
        beq.s   .set
        moveq   #0,d1
        move.w  pw,d1
        lsl.l   d0,d1
        cmp.l   d2,d1
        bhi.s   .less
        moveq   #0,d1
        move.w  ph,d1
        lsl.l   d0,d1
        cmp.l   d3,d1
        bls.s   .set
.less:  subq.w  #1,d0
        bra.s   .try
.set:   move.w  d0,zs
        movem.l (sp)+,d0-d3
        rts

; The views from the window's size: the picture's, and beside it magnified (M)
layout:
        movem.l d0-d4,-(sp)
        bsr     area_size
        move.w  d2,area_w
        move.w  d3,area_h
        tst.w   magnify
        bne.s   .two
        move.w  #TOOLS_W,part_left              ; one view: all of the area
        move.w  d2,part_w
        bsr     layout_view
        bra.s   .done
.two:   move.w  #TOOLS_W,part_left              ; the picture at the left, half the area …
        sub.l   #MAG_GAP,d2
        lsr.l   #1,d2
        move.w  d2,part_w
        bsr     layout_view
        add.l   #TOOLS_W+MAG_GAP,d2             ; … magnified at the right, the rest
        moveq   #0,d0
        move.w  area_w,d0
        add.l   #TOOLS_W,d0
        sub.l   d2,d0
        bsr     swap_view
        move.w  d2,part_left
        move.w  d0,part_w
        move.w  zs,d4                           ; round mag_cx, mag_cy
        lsr.l   d4,d0
        lsr.l   #1,d0
        move.w  mag_cx,d1
        sub.w   d0,d1
        move.w  d1,sx
        moveq   #0,d0
        move.w  area_h,d0
        lsr.l   d4,d0
        lsr.l   #1,d0
        move.w  mag_cy,d1
        sub.w   d0,d1
        move.w  d1,sy
        bsr     layout_view
        bsr     swap_view
.done:  movem.l (sp)+,d0-d4
        rts

; The view (zs … part_w) and the magnified (mag_view) swapped
swap_view:
        movem.l d0/a0-a1,-(sp)
        lea     zs,a0
        lea     mag_view,a1
        moveq   #VIEW_SIZE/2-1,d0
.word:  move.w  (a0),-(sp)
        move.w  (a1),(a0)+
        move.w  (sp)+,(a1)+
        dbf     d0,.word
        movem.l (sp)+,d0/a0-a1
        rts

; The point D5, D6 in the window → D0, D1 the picture's pixel there, through the view it is in
; (while the button is held, the one it was pressed in)
point_to_picture:
        tst.w   magnify
        beq     to_picture
        movem.l d2-d3,-(sp)
        moveq   #0,d2
        tst.w   dragging
        beq.s   .by
        move.w  drag_view,d2
        bra.s   .view
.by:    move.w  mag_view+VIEW_SIZE-4,d3         ; (the magnified view's left)
        ext.l   d3
        cmp.l   d3,d5
        blt.s   .view
        moveq   #1,d2
.view:  move.w  d2,last_view
        tst.w   d2
        beq.s   .main
        bsr     swap_view
        bsr     to_picture
        bsr     swap_view
        bra.s   .done
.main:  bsr     to_picture
.done:  movem.l (sp)+,d2-d3
        rts

; From the view's part of the area (part_left, part_w), its zoom and its scroll: the part of the
; picture it shows (src_x, src_y, src_w, src_h, its pixels) and where (view_x, view_y, view_w,
; view_h); the scroll kept within it
layout_view:
        movem.l d0-d4,-(sp)
        moveq   #0,d2
        move.w  part_w,d2
        moveq   #0,d3
        move.w  area_h,d3
        move.w  zs,d4
        lsr.l   d4,d2                           ; the pixels there is room for, across
        moveq   #0,d1
        move.w  pw,d1
        cmp.l   d1,d2
        blo.s   .scrollx
        clr.w   sx                              ; all of it, in the middle
        clr.w   src_x
        move.w  d1,src_w
        lsl.l   d4,d1
        move.w  d1,view_w
        moveq   #0,d0
        move.w  part_w,d0
        sub.l   d1,d0
        lsr.l   #1,d0
        add.w   part_left,d0
        move.w  d0,view_x
        bra.s   .down
.scrollx:
        move.w  d2,src_w                        ; a part of it, from sx
        sub.l   d2,d1                           ; the furthest
        move.w  sx,d0
        ext.l   d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.l   d1,d0
        ble.s   .x1
        move.l  d1,d0
.x1:    move.w  d0,sx
        move.w  d0,src_x
        lsl.l   d4,d2
        move.w  d2,view_w
        move.w  part_left,view_x
.down:  moveq   #0,d3
        move.w  area_h,d3
        lsr.l   d4,d3                           ; the pixels there is room for, down
        moveq   #0,d1
        move.w  ph,d1
        cmp.l   d1,d3
        blo.s   .scrolly
        clr.w   sy
        clr.w   src_y
        move.w  d1,src_h
        lsl.l   d4,d1
        move.w  d1,view_h
        moveq   #0,d0
        move.w  area_h,d0
        sub.l   d1,d0
        lsr.l   #1,d0
        move.w  d0,view_y
        bra.s   .done
.scrolly:
        move.w  d3,src_h
        sub.l   d3,d1
        move.w  sy,d0
        ext.l   d0
        bpl.s   .y0
        moveq   #0,d0
.y0:    cmp.l   d1,d0
        ble.s   .y1
        move.l  d1,d0
.y1:    move.w  d0,sy
        move.w  d0,src_y
        lsl.l   d4,d3
        move.w  d3,view_h
        clr.w   view_y
.done:  movem.l (sp)+,d0-d4
        rts

; The point D5, D6 in the window → D0, D1 the picture's pixel there (perhaps outside it)
to_picture:
        move.w  zs,d1
        move.l  d5,d0
        sub.w   view_x,d0
        ext.l   d0
        asr.l   d1,d0
        add.w   src_x,d0
        ext.l   d0
        move.l  d6,d2
        sub.w   view_y,d2
        ext.l   d2
        asr.l   d1,d2
        add.w   src_y,d2
        ext.l   d2
        move.l  d2,d1
        tst.w   grid                            ; on the grid: the nearest of its points …
        beq.s   .done
        tst.w   brush_w
        beq.s   .point
        move.l  d3,-(sp)
        move.w  tool,d2                         ; … a brush drawn with: its corner on one, so that
        move.w  #BRUSH_TOOLS,d3                 ;   tiles stamped with it line up
        btst    d2,d3
        movem.l (sp)+,d3                        ; (the flags kept)
        beq.s   .point
        moveq   #0,d2
        move.w  brush_w,d2
        lsr.l   #1,d2
        sub.l   d2,d0
        bsr     snap
        add.l   d2,d0
        move.w  brush_h,d2
        lsr.l   #1,d2
        sub.l   d2,d1
        exg     d0,d1
        bsr     snap
        exg     d0,d1
        add.l   d2,d1
        rts
.point: bsr     snap
        exg     d0,d1
        bsr     snap
        exg     d0,d1
.done:  rts

; The tools that draw with a brush taken (stamp it): pencil, line, box, oval, spray, polygon, curve
BRUSH_TOOLS     equ     (1<<T_PENCIL)|(1<<T_LINE)|(1<<T_RECT)|(1<<T_OVAL)|(1<<T_SPRAY)|(1<<T_POLY)|(1<<T_CURVE)

; D0 → the nearest point of the grid (none below 0)
snap:   move.l  d2,-(sp)
        tst.l   d0
        bmi.s   .done
        moveq   #0,d2
        move.w  grid,d2
        lsr.l   #1,d2
        add.l   d2,d0
        divu.w  grid,d0
        mulu.w  grid,d0
.done:  move.l  (sp)+,d2
        rts

; Z set if D0, D1 is a pixel of the picture
inside: tst.l   d0
        bmi.s   .no
        tst.l   d1
        bmi.s   .no
        cmp.w   pw,d0
        bhs.s   .no
        cmp.w   ph,d1
        bhs.s   .no
        cmp.w   d0,d0
        rts
.no:    moveq   #1,d0                           ; (D0 changed: only when it is not)
        rts

; → A0: the address of pixel D0, D1 (inside the picture)
pixel_at:
        move.l  d1,-(sp)
        mulu.w  pw,d1
        add.l   d0,d1
        move.l  pic,a0
        add.l   d1,a0
        move.l  (sp)+,d1
        rts

; ── Drawing on the picture ──────────────────────────────────────────────────

; Pixel D0, D1 in the colour chosen, if it is in the picture
plot:   bsr.s   plot_one                        ; (mirrored: at the other side too)
        tst.w   mirror
        beq.s   .done
        move.l  d0,-(sp)
        bsr     mirror_x
        bsr.s   plot_one
        move.l  (sp)+,d0
.done:  rts

; D0 → the column mirroring it: pw − 1 − D0
mirror_x:
        move.l  d1,-(sp)
        neg.l   d0
        moveq   #0,d1
        move.w  pw,d1
        subq.l  #1,d1
        add.l   d1,d0
        move.l  (sp)+,d1
        rts

plot_one:
        tst.w   brush_w                         ; a brush taken: it, its middle there
        bne     stamp
        movem.l d0-d1/a0,-(sp)
        tst.l   d0
        bmi.s   .out
        tst.l   d1
        bmi.s   .out
        cmp.w   pw,d0
        bhs.s   .out
        cmp.w   ph,d1
        bhs.s   .out
        bsr     pixel_at
        move.b  colour+1,(a0)
.out:   movem.l (sp)+,d0-d1/a0
        rts

; The brush at D0, D1 (its middle there): its pixels but the see-through ones, cut to the picture
stamp:  movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d4
        move.w  brush_w,d4
        moveq   #0,d5
        move.w  brush_h,d5
        move.l  d4,d2
        lsr.l   #1,d2
        sub.l   d2,d0                           ; its left
        move.l  d5,d2
        lsr.l   #1,d2
        sub.l   d2,d1                           ; its top
        move.l  brush,a1
        moveq   #0,d7
.row:   move.l  d1,d3
        add.l   d7,d3                           ; its row in the picture
        bmi.s   .skip
        moveq   #0,d2
        move.w  ph,d2
        cmp.l   d2,d3
        bge.s   .skip
        move.w  pw,d2
        mulu.l  d2,d3
        move.l  pic,a0
        add.l   d3,a0
        moveq   #0,d6
.px:    move.l  d0,d3
        add.l   d6,d3                           ; its column
        bmi.s   .next
        cmp.l   d2,d3
        bge.s   .next
        tst.b   (a1,d6.l)
        beq.s   .next
        move.b  (a1,d6.l),(a0,d3.l)
.next:  addq.l  #1,d6
        cmp.l   d4,d6
        blo.s   .px
.skip:  add.l   d4,a1
        addq.l  #1,d7
        cmp.l   d5,d7
        blo.s   .row
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The spray at D0, D1: SPRAY_N dots (or the brush) in the round SPRAY_R about it
spray:  movem.l d0-d4,-(sp)
        move.l  d0,d3
        move.l  d1,d4
        moveq   #SPRAY_N-1,d2
.dot:   bsr     random                          ; a place in the square, kept if in the round
        divu.w  #SPRAY_R*2+1,d0
        swap    d0
        ext.l   d0
        sub.l   #SPRAY_R,d0
        move.l  d0,d1
        bsr     random
        divu.w  #SPRAY_R*2+1,d0
        swap    d0
        ext.l   d0
        sub.l   #SPRAY_R,d0
        exg     d0,d1
        movem.l d0-d1,-(sp)
        muls.w  d0,d0
        muls.w  d1,d1
        add.l   d1,d0
        cmp.l   #SPRAY_R*SPRAY_R,d0
        movem.l (sp)+,d0-d1
        bgt.s   .next
        add.l   d3,d0
        add.l   d4,d1
        bsr     plot
.next:  dbf     d2,.dot
        movem.l (sp)+,d0-d4
        rts

; → D0: a random number of 16 bits (a step of a linear congruential generator)
random: move.l  seed,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        swap    d0
        and.l   #$7FFF,d0
        rts

; ── The brush ───────────────────────────────────────────────────────────────

; The part of the picture from grab_x0, grab_y0 to grab_x1, grab_y1 (cut to it) taken as the brush
take_brush:
        movem.l d0-d5/a0-a1,-(sp)
        move.l  grab_x0,d0
        move.l  grab_y0,d1
        move.l  grab_x1,d2
        move.l  grab_y1,d3
        cmp.l   d0,d2
        bge.s   .xs
        exg     d0,d2
.xs:    cmp.l   d1,d3
        bge.s   .ys
        exg     d1,d3
.ys:    tst.l   d0                              ; cut to the picture
        bpl.s   .cl
        moveq   #0,d0
.cl:   tst.l   d1
        bpl.s   .ct
        moveq   #0,d1
.ct:   moveq   #0,d4
        move.w  pw,d4
        subq.l  #1,d4
        cmp.l   d4,d2
        ble.s   .cr
        move.l  d4,d2
.cr:   moveq   #0,d4
        move.w  ph,d4
        subq.l  #1,d4
        cmp.l   d4,d3
        ble.s   .cb
        move.l  d4,d3
.cb:   sub.l   d0,d2
        bmi.s   .none
        sub.l   d1,d3
        bmi.s   .none
        addq.l  #1,d2                           ; its size
        addq.l  #1,d3
        move.w  d2,brush_w
        move.w  d3,brush_h
        move.l  brush,a1
        subq.l  #1,d3
.row:   bsr     pixel_at                        ; (D0, D1: its row's start)
        move.l  d2,d4
        subq.l  #1,d4
.px:    move.b  (a0)+,(a1)+
        dbf     d4,.px
        addq.l  #1,d1
        dbf     d3,.row
        bra.s   .done
.none:  clr.w   brush_w
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; The brush turned over left to right (D0 = 0) or top to bottom (1)
flip_brush:
        movem.l d0-d5/a0-a1,-(sp)
        moveq   #0,d4
        move.w  brush_w,d4
        beq.s   .done
        moveq   #0,d5
        move.w  brush_h,d5
        tst.l   d0
        bne.s   .vertical
        move.l  brush,a0                        ; each row back to front
        subq.l  #1,d5
.row:   lea     (a0,d4.l),a1
        move.l  a0,d1
        move.l  d4,d2
        lsr.l   #1,d2
        bra.s   .test
.swap:  move.b  (a0),d3
        move.b  -(a1),(a0)+
        move.b  d3,(a1)
.test:  dbf     d2,.swap
        move.l  d1,a0
        add.l   d4,a0
        dbf     d5,.row
        bra.s   .done
.vertical:
        move.l  brush,a0                        ; the rows, the top with the bottom
        move.l  d5,d1
        subq.l  #1,d1
        mulu.l  d4,d1
        move.l  brush,a1
        add.l   d1,a1
        lsr.l   #1,d5
        bra.s   .vtest
.vrow:  move.l  d4,d2
        subq.l  #1,d2
.vpx:   move.b  (a0),d3
        move.b  (a1),(a0)+
        move.b  d3,(a1)+
        dbf     d2,.vpx
        sub.l   d4,a1
        sub.l   d4,a1
.vtest: dbf     d5,.vrow
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; The brush turned a quarter round, clockwise: its rows its columns, from the right
rotate_brush:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d4
        move.w  brush_w,d4
        beq.s   .done
        moveq   #0,d5
        move.w  brush_h,d5
        move.l  brush,a0
        move.l  brush_tmp,a1
        moveq   #0,d1                           ; y
.row:   moveq   #0,d0                           ; x
.px:    move.l  d0,d2                           ; to x × h + (h − 1 − y)
        mulu.l  d5,d2
        add.l   d5,d2
        subq.l  #1,d2
        sub.l   d1,d2
        move.b  (a0)+,(a1,d2.l)
        addq.l  #1,d0
        cmp.l   d4,d0
        blo.s   .px
        addq.l  #1,d1
        cmp.l   d5,d1
        blo.s   .row
        move.w  d5,brush_w
        move.w  d4,brush_h
        bsr     brush_back
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; brush_tmp copied to the brush (as large as brush_w × brush_h)
brush_back:
        movem.l d0/a0-a1,-(sp)
        moveq   #0,d0
        move.w  brush_w,d0
        mulu.w  brush_h,d0
        move.l  brush_tmp,a0
        move.l  brush,a1
        bra.s   .test
.cp:    move.b  (a0)+,(a1)+
.test:  subq.l  #1,d0
        bpl.s   .cp
        movem.l (sp)+,d0/a0-a1
        rts

; The brush twice as large (if it still fits) → Z set if it was
double_brush:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d4
        move.w  brush_w,d4
        beq.s   .no
        moveq   #0,d5
        move.w  brush_h,d5
        move.l  d4,d6
        add.l   d6,d6                           ; its new width
        cmp.l   #PIC_MAXW,d6
        bhi.s   .no
        move.l  d5,d7
        add.l   d7,d7
        cmp.l   #PIC_MAXH,d7
        bhi.s   .no
        move.l  brush,a0
        move.l  brush_tmp,a1
        moveq   #0,d1
.row:   moveq   #0,d0
.px:    move.b  (a0)+,d2
        move.l  d1,d3                           ; to (2y) × 2w + 2x, and beside and under it
        add.l   d3,d3
        mulu.l  d6,d3
        add.l   d0,d3
        add.l   d0,d3
        move.b  d2,(a1,d3.l)
        move.b  d2,1(a1,d3.l)
        add.l   d6,d3
        move.b  d2,(a1,d3.l)
        move.b  d2,1(a1,d3.l)
        addq.l  #1,d0
        cmp.l   d4,d0
        blo.s   .px
        addq.l  #1,d1
        cmp.l   d5,d1
        blo.s   .row
        move.w  d6,brush_w
        move.w  d7,brush_h
        bsr     brush_back
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The brush half as large (every other pixel of every other row)
halve_brush:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d4
        move.w  brush_w,d4
        beq.s   .done
        moveq   #0,d5
        move.w  brush_h,d5
        move.l  d4,d6
        addq.l  #1,d6
        lsr.l   #1,d6                           ; its new size
        move.l  d5,d7
        addq.l  #1,d7
        lsr.l   #1,d7
        move.l  brush,a1
        moveq   #0,d1
.row:   moveq   #0,d0
        move.l  d1,d2                           ; from (2y) × w
        add.l   d2,d2
        mulu.l  d4,d2
        move.l  brush,a0
        add.l   d2,a0
.px:    move.b  (a0),(a1)+
        addq.l  #2,a0
        addq.l  #1,d0
        cmp.l   d6,d0
        blo.s   .px
        addq.l  #1,d1
        cmp.l   d7,d1
        blo.s   .row
        move.w  d6,brush_w
        move.w  d7,brush_h
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The picture magnified beside it (MAG_MORE zoom steps more, 16 times at most), round the pixel
; under the pointer (or the middle of what shows), or not
; Its menus' ticks as things are: the tool chosen; Magnify, Grid, Mirror, Change This Colour and
; Cycling while they are on; its own colours or NovaOS's, the one used
ticks:  movem.l d0/a0-a2,-(sp)
        lea     tool_menu+4,a0                  ; the tools (after the submenu's title)
.tool:  move.w  (a0),d0
        bmi.s   .tools
        and.w   #$FFFF-MENU_CHECKED,d0
        move.w  d0,(a0)
        beq.s   .next                           ; (a line)
        sub.w   #M_TOOL,d0
        cmp.w   tool,d0
        bne.s   .next
        or.w    #MENU_CHECKED,(a0)
.next:  addq.l  #6,a0
        bra.s   .tool
.tools: lea     .on(pc),a0                      ; the others: an item, what ticks it
.each:  move.l  (a0)+,d0
        beq.s   .done
        move.l  d0,a1                           ; (its id)
        move.l  (a0)+,a2                        ; (what is on: not 0)
        and.w   #$FFFF-MENU_CHECKED,(a1)
        tst.w   (a2)
        beq.s   .each
        or.w    #MENU_CHECKED,(a1)
        bra.s   .each
.done:  lea     mi_steps,a0                     ; the grid's step
        moveq   #2,d0
.step:  and.w   #$FFFF-MENU_CHECKED,(a0)
        cmp.w   grid_step,d0
        bne.s   .other
        or.w    #MENU_CHECKED,(a0)
.other: addq.l  #6,a0
        add.w   d0,d0
        cmp.w   #64,d0
        bls.s   .step
        and.w   #$FFFF-MENU_CHECKED,mi_novapal  ; one of the colours
        tst.w   own_pal
        bne.s   .own
        or.w    #MENU_CHECKED,mi_novapal
.own:   movem.l (sp)+,d0/a0-a2
        rts
.on:    dc.l    mi_magnify,magnify, mi_grid,grid, mi_mirror,mirror, mi_ownpal,own_pal
        dc.l    mi_editcol,editing_colour, mi_cycle,cycling, mi_play,playing, 0

toggle_magnify:
        movem.l d0-d1,-(sp)
        eor.w   #1,magnify
        beq.s   .done
        move.w  zs,d0
        addq.w  #MAG_MORE,d0
        cmp.w   #4,d0
        bls.s   .zoom
        moveq   #4,d0
.zoom:  move.w  d0,mag_view                     ; (its zs)
        move.l  ghost_x,d0
        bmi.s   .middle
        move.w  d0,mag_cx
        move.w  ghost_y+2,mag_cy
        bra.s   .done
.middle:
        move.w  src_w,d0
        lsr.w   #1,d0
        add.w   src_x,d0
        move.w  d0,mag_cx
        move.w  src_h,d0
        lsr.w   #1,d0
        add.w   src_y,d0
        move.w  d0,mag_cy
.done:  movem.l (sp)+,d0-d1
        rts

; ── Polygons, curves, text ─────────────────────────────────────────────────

; A polygon's corner pressed at D0, D1 (D4 the keys held): the first starts it; the first again
; (or a double-click on the last) closes it, drawn
poly_press:
        tst.w   poly_n
        bne.s   .more
        bsr     begin_edit
        clr.w   poly_n
        bsr     poly_add
        move.l  #txt_polyhow,msg
        bra     redraw
.more:  btst    #4,d4                           ; a double-click on the last corner: done
        beq.s   .first
        moveq   #0,d3
        move.w  poly_n,d3
        subq.l  #1,d3
        lsl.l   #2,d3
        lea     poly_x,a0
        move.l  (a0,d3.l),d2
        sub.l   d0,d2
        bpl.s   .lx
        neg.l   d2
.lx:    cmp.l   #2,d2
        bgt.s   .first
        lea     poly_y,a0
        move.l  (a0,d3.l),d2
        sub.l   d1,d2
        bpl.s   .ly
        neg.l   d2
.ly:    cmp.l   #2,d2
        ble     .close
.first: move.l  poly_x,d2                       ; the first again (within 2): done
        sub.l   d0,d2
        bpl.s   .dx
        neg.l   d2
.dx:    cmp.l   #2,d2
        bgt.s   .add
        move.l  poly_y,d2
        sub.l   d1,d2
        bpl.s   .dy
        neg.l   d2
.dy:    cmp.l   #2,d2
        ble.s   .close
.add:   bsr     poly_add
        bsr     preview
        bra     redraw
.close: bsr     restore_last
        bsr     poly_draw
        clr.w   poly_n
        clr.l   msg
        bra     redraw

; Corner D0, D1 added (as many as there is room for)
poly_add:
        movem.l d2/a0,-(sp)
        moveq   #0,d2
        move.w  poly_n,d2
        cmp.w   #POLY_MAX,d2
        bhs.s   .done
        lsl.l   #2,d2
        lea     poly_x,a0
        move.l  d0,(a0,d2.l)
        lea     poly_y,a0
        move.l  d1,(a0,d2.l)
        addq.w  #1,poly_n
.done:  movem.l (sp)+,d2/a0
        rts

; The polygon drawn: filled (T_FPOLY), each row's spans between its edges, and its outline
poly_draw:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d7
        move.w  poly_n,d7
        cmp.w   #T_FPOLY,tool
        bne     .outline
        cmp.w   #3,d7
        blo     .outline
        lea     poly_y,a0                       ; its rows: from its top to its bottom
        move.l  (a0),d5
        move.l  d5,d6
        moveq   #1,d0
.ext:   move.l  (a0,d0.l*4),d1
        cmp.l   d5,d1
        bge.s   .notop
        move.l  d1,d5
.notop: cmp.l   d6,d1
        ble.s   .nobot
        move.l  d1,d6
.nobot: addq.l  #1,d0
        cmp.l   d7,d0
        blo.s   .ext
.row:   cmp.l   d6,d5                           ; row D5: where each edge crosses it
        bgt     .outline
        lea     xs,a2
        moveq   #0,d4                           ; (how many)
        moveq   #0,d0                           ; edge D0 → D0 + 1
.edge:  move.l  d0,d1
        addq.l  #1,d1
        cmp.l   d7,d1
        blo.s   .wrap
        moveq   #0,d1
.wrap:  lea     poly_y,a0
        move.l  (a0,d0.l*4),d2                  ; its ends' rows
        move.l  (a0,d1.l*4),d3
        cmp.l   d2,d3
        beq.s   .next                           ; (flat: none)
        movem.l d0-d1,-(sp)
        lea     poly_x,a1
        move.l  (a1,d0.l*4),d0
        move.l  (a1,d1.l*4),d1
        cmp.l   d2,d3                           ; x0, y0 its upper end, x1, y1 its lower
        bgt.s   .down
        exg     d0,d1
        exg     d2,d3
.down:  cmp.l   d2,d5                           ; crossed if y0 <= row < y1
        blt.s   .miss
        cmp.l   d3,d5
        bge.s   .miss
        sub.l   d0,d1                           ; x = x0 + (row − y0) × (x1 − x0) / (y1 − y0)
        sub.l   d2,d3
        neg.l   d2
        add.l   d5,d2
        muls.l  d1,d2
        divs.l  d3,d2
        add.l   d0,d2
        move.l  d2,(a2,d4.l*4)
        addq.l  #1,d4
.miss:  movem.l (sp)+,d0-d1
.next:  addq.l  #1,d0
        cmp.l   d7,d0
        blo.s   .edge
        moveq   #1,d0                           ; the crossings in order (insertion)
.sort:  cmp.l   d4,d0
        bhs.s   .sorted
        move.l  (a2,d0.l*4),d1
        move.l  d0,d2
.ins:   tst.l   d2
        beq.s   .put
        move.l  -4(a2,d2.l*4),d3
        cmp.l   d1,d3
        ble.s   .put
        move.l  d3,(a2,d2.l*4)
        subq.l  #1,d2
        bra.s   .ins
.put:   move.l  d1,(a2,d2.l*4)
        addq.l  #1,d0
        bra.s   .sort
.sorted:
        moveq   #0,d3                           ; between each pair, filled
.pair:  move.l  d3,d0
        addq.l  #1,d0
        cmp.l   d4,d0
        bhs.s   .rowdone
        move.l  (a2,d3.l*4),d0
        move.l  4(a2,d3.l*4),d2
        move.l  d5,d1
        bsr     span
        addq.l  #2,d3
        bra.s   .pair
.rowdone:
        addq.l  #1,d5
        bra     .row
.outline:
        moveq   #0,d6                           ; its edges, the last back to the first
.side:  cmp.l   d7,d6
        bhs.s   .done
        lea     poly_x,a0
        lea     poly_y,a1
        move.l  (a0,d6.l*4),d0
        move.l  (a1,d6.l*4),d1
        move.l  d6,d5
        addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .to
        moveq   #0,d5
.to:    move.l  (a0,d5.l*4),d2
        move.l  (a1,d5.l*4),d3
        bsr     line
        addq.l  #1,d6
        bra.s   .side
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The drawing being made, again to the pointer (mouse_px, mouse_py): a polygon's edges and its
; last corner to it, or the curve bent to it
preview:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     restore_last
        tst.w   poly_n
        beq.s   .curve
        moveq   #0,d7                           ; its edges so far
        move.w  poly_n,d7
        moveq   #0,d6
.side:  move.l  d6,d5
        addq.l  #1,d5
        lea     poly_x,a0
        lea     poly_y,a1
        move.l  (a0,d6.l*4),d0
        move.l  (a1,d6.l*4),d1
        cmp.l   d7,d5
        blo.s   .corner
        move.l  mouse_px,d2                     ; (the last: to the pointer)
        move.l  mouse_py,d3
        tst.l   d2
        bmi.s   .done
        bra.s   .draw
.corner:
        move.l  (a0,d5.l*4),d2
        move.l  (a1,d5.l*4),d3
.draw:  bsr     line
        addq.l  #1,d6
        cmp.l   d7,d6
        blo.s   .side
        bra.s   .done
.curve: cmp.w   #2,curve_stage
        bne.s   .done
        move.l  mouse_px,d4
        bmi.s   .done
        move.l  mouse_py,d5
        bsr     bezier
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The curve from shape_x0, shape_y0 to shape_x1, shape_y1, its middle at D4, D5 (quadratic: its
; control point 2M − (P0 + P1) / 2), in short lines
bezier: movem.l d0-d7/a0-a3,-(sp)
        move.l  d4,d0                           ; C = 2M − (P0 + P1) / 2
        add.l   d0,d0
        move.l  shape_x0,d1
        add.l   shape_x1,d1
        asr.l   #1,d1
        sub.l   d1,d0
        move.l  d0,a2                           ; (cx)
        move.l  d5,d0
        add.l   d0,d0
        move.l  shape_y0,d1
        add.l   shape_y1,d1
        asr.l   #1,d1
        sub.l   d1,d0
        move.l  d0,a3                           ; (cy)
        move.l  shape_x0,d6                     ; the last point: the start
        move.l  shape_y0,d7
        moveq   #1,d4                           ; i = 1 … 32
.step:  moveq   #32,d5
        sub.l   d4,d5                           ; (32 − i)
        move.l  d5,d0                           ; x = ((32−i)² x0 + 2 (32−i) i cx + i² x1) / 1024
        mulu.w  d5,d0
        muls.l  shape_x0,d0
        move.l  d5,d1
        mulu.w  d4,d1
        add.l   d1,d1
        move.l  a2,d2
        muls.l  d2,d1
        add.l   d1,d0
        move.l  d4,d1
        mulu.w  d4,d1
        muls.l  shape_x1,d1
        add.l   d1,d0
        add.l   #512,d0
        asr.l   #8,d0
        asr.l   #2,d0
        move.l  d0,a0                           ; (x)
        move.l  d5,d0                           ; y the same
        mulu.w  d5,d0
        muls.l  shape_y0,d0
        move.l  d5,d1
        mulu.w  d4,d1
        add.l   d1,d1
        move.l  a3,d2
        muls.l  d2,d1
        add.l   d1,d0
        move.l  d4,d1
        mulu.w  d4,d1
        muls.l  shape_y1,d1
        add.l   d1,d0
        add.l   #512,d0
        asr.l   #8,d0
        asr.l   #2,d0
        move.l  d0,d3
        move.l  a0,d2
        move.l  d6,d0
        move.l  d7,d1
        bsr     line
        move.l  d2,d6
        move.l  d3,d7
        addq.l  #1,d4
        cmp.l   #32,d4
        bls     .step
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The curve pressed again: drawn as it is bent (at D0, D1 now)
curve_done:
        move.l  d0,mouse_px
        move.l  d1,mouse_py
        bsr     preview
        clr.w   curve_stage
        clr.l   msg
        bra     redraw

; Text pressed at D0, D1: typed there (the text before it kept as it is)
text_press:
        bsr     begin_edit
        move.l  d0,text_x
        move.l  d1,text_y
        clr.w   text_len
        clr.b   text_buf
        move.w  #1,text_on
        move.l  #txt_typing,msg
        bra     redraw

; A key while text is typed (D1 a character, or 0 and D2 a key): into it; Backspace takes the last
; letter out, Return is done, Esc takes it all away
text_key:
        tst.l   d1
        bne.s   .char
        move.l  d2,d0
        and.l   #$FFFF,d0
        cmp.w   #KEY_RETURN,d0
        beq.s   .done
        cmp.w   #KEY_ESC,d0
        bne.s   .notesc
        bsr     restore_last
.done:  clr.w   text_on
        clr.l   msg
        bra     redraw
.notesc:
        cmp.w   #KEY_BACKSPACE,d0
        bne     none
        moveq   #0,d0
        move.w  text_len,d0
        beq     none
        lea     text_buf,a0
.back:  subq.l  #1,d0                           ; (a whole letter of UTF-8)
        beq.s   .cut
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.cut:   clr.b   (a0,d0.l)
        move.w  d0,text_len
        bra.s   .draw
.char:  btst    #3,d4                           ; (with Cmd: not typed)
        bne     none
        cmp.l   #32,d1
        blo     none
        moveq   #0,d0
        move.w  text_len,d0
        cmp.w   #TEXT_LEN-3,d0
        bhs     none
        lea     text_buf,a0
        add.l   d0,a0
        cmp.l   #$80,d1                         ; UTF-8
        bhs.s   .two
        move.b  d1,(a0)+
        bra.s   .end
.two:   cmp.l   #$800,d1
        bhs     none
        move.l  d1,d0
        lsr.l   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a0)+
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a0)+
.end:   clr.b   (a0)
        sub.l   #text_buf,a0
        move.w  a0,text_len
.draw:  bsr     restore_last                    ; drawn into the picture, the ROM's font
        bsr     text_draw
        bra     redraw

; text_buf drawn at text_x, text_y in the colour chosen: the ROM draws on the picture a moment
text_draw:
        movem.l d0-d4/a0,-(sp)
        moveq   #0,d1                           ; the window's canvas, kept
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas_save
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas_save+4
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas_save+8
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas_save+12
        move.l  pic,a0                          ; the picture's
        moveq   #0,d1
        move.w  pw,d1
        move.l  d1,d2
        moveq   #0,d3
        move.w  ph,d3
        rom     ROM_GFXCANVAS
        lea     text_buf,a0
        move.l  text_x,d1
        move.l  text_y,d2
        moveq   #0,d3
        move.w  colour,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  canvas_save,a0                  ; the window's again
        move.l  canvas_save+4,d1
        move.l  canvas_save+8,d2
        move.l  canvas_save+12,d3
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d0-d4/a0
        rts

; What is being made settled before the tool changes: text kept, a polygon or a curve not drawn
settle: tst.w   text_on
        beq.s   cancel_modes
        clr.w   text_on
        clr.l   msg
        rts

; A polygon, a curve not drawn: the picture as it was before them
cancel_modes:
        tst.w   poly_n
        bne.s   .back
        tst.w   curve_stage
        beq.s   .done
.back:  bsr     restore_last
        clr.w   poly_n
        clr.w   curve_stage
        clr.l   msg
.done:  rts

; ── Its colours: NovaOS's, or its own (cycled) ───────────────────────────────

; NovaOS's colours for the picture (pal a copy of them), no ranges
novaos_palette:
        movem.l d0/a0-a1,-(sp)
        clr.w   own_pal
        move.w  #255,pal_n
        lea     VID+VID_PALETTE,a0
        lea     pal,a1
        move.w  #255,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        bsr     clear_ranges
        movem.l (sp)+,d0/a0-a1
        rts

clear_ranges:
        movem.l d0/a0,-(sp)
        lea     ranges,a0
        moveq   #CYCLES*8/4-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        bsr     reset_phases
        movem.l (sp)+,d0/a0
        rts

reset_phases:
        movem.l d0/a0,-(sp)
        lea     phase,a0
        moveq   #CYCLES-1,d0
.clr:   clr.w   (a0)+
        dbf     d0,.clr
        lea     phase_acc,a0
        moveq   #CYCLES-1,d0
.acc:   clr.l   (a0)+
        dbf     d0,.acc
        bsr     make_map
        movem.l (sp)+,d0/a0
        rts

; disp_map: each colour as shown (NovaOS's: itself; its own: NovaOS's nearest of the colour that
; shows there, its range turned as far as it has)
make_map:
        movem.l d0-d7/a0-a2,-(sp)
        lea     disp_map,a0
        moveq   #0,d0
        tst.w   own_pal
        bne.s   .own
.id:    move.b  d0,(a0)+
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .id
        bra     .done
.own:   clr.b   (a0)+                           ; (see-through)
        moveq   #1,d7
.each:  move.l  d7,d6                           ; the colour shown at D7: its range turned
        lea     ranges,a1
        lea     phase,a2
        moveq   #CYCLES-1,d5
.range: move.w  (a1),d2                         ; low, high
        move.w  2(a1),d3
        cmp.w   d2,d3
        bls.s   .nextr
        cmp.w   d2,d7
        blo.s   .nextr
        cmp.w   d3,d7
        bhi.s   .nextr
        sub.w   d2,d3
        addq.w  #1,d3                           ; its length
        move.w  d7,d4
        sub.w   d2,d4                           ; its place in it …
        move.w  (a2),d1
        btst    #1,7(a1)                        ; … the other way: on; else back
        bne.s   .fwd
        neg.w   d1
.fwd:   add.w   d1,d4
        ext.l   d4
        divs.w  d3,d4
        swap    d4
        tst.w   d4
        bpl.s   .pos
        add.w   d3,d4
.pos:   add.w   d2,d4
        moveq   #0,d6
        move.w  d4,d6
        bra.s   .found
.nextr: addq.l  #8,a1
        addq.l  #2,a2
        dbf     d5,.range
.found: lea     pal,a1
        move.l  (a1,d6.l*4),d1
        bsr     nearest
        move.b  d0,(a0)+
        addq.w  #1,d7
        cmp.w   pal_n,d7
        bls.s   .each
.rest:  cmp.l   #disp_map+256,a0
        bhs.s   .done
        clr.b   (a0)+
        bra.s   .rest
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The colour D1 ($RRGGBB) → D0: NovaOS's that is it (of those that stay as they are), or the
; nearest in its cube
nearest:
        movem.l d1-d3/a0,-(sp)
        and.l   #$FFFFFF,d1
        moveq   #C_INK,d0
        move.l  VID+VID_PALETTE+(C_INK*4),d2
        and.l   #$FFFFFF,d2
        cmp.l   d1,d2
        beq     .done
        lea     VID+VID_PALETTE+(FIXED*4),a0
        moveq   #FIXED,d0
.find:  move.l  (a0)+,d2
        and.l   #$FFFFFF,d2
        cmp.l   d1,d2
        beq.s   .done
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .find
        move.l  d1,d2                           ; 76 + r·30 + g·5 + b
        swap    d2
        and.l   #$FF,d2
        mulu.w  #5,d2
        add.l   #127,d2
        divu.w  #255,d2
        and.l   #$FFFF,d2
        mulu.w  #30,d2
        move.l  d1,d3
        lsr.l   #8,d3
        and.l   #$FF,d3
        mulu.w  #5,d3
        add.l   #127,d3
        divu.w  #255,d3
        and.l   #$FFFF,d3
        mulu.w  #5,d3
        add.l   d3,d2
        move.l  d1,d3
        and.l   #$FF,d3
        lsl.l   #2,d3
        add.l   #127,d3
        divu.w  #255,d3
        and.l   #$FFFF,d3
        add.l   d3,d2
        add.l   #CUBE,d2
        move.l  d2,d0
.done:  movem.l (sp)+,d1-d3/a0
        rts

; disp: the rows the views show of the picture, each pixel as shown (disp_map)
build_disp:
        movem.l d0-d4/a0-a2,-(sp)
        moveq   #0,d0
        move.w  src_y,d0                        ; the rows: the picture's view's …
        moveq   #0,d1
        move.w  src_h,d1
        add.l   d0,d1
        tst.w   magnify                         ; … and the magnified's
        beq.s   .rows
        moveq   #0,d2
        move.w  mag_view+8,d2
        cmp.l   d0,d2
        bhs.s   .top
        move.l  d2,d0
.top:   add.w   mag_view+12,d2
        cmp.l   d1,d2
        bls.s   .rows
        move.l  d2,d1
.rows:  moveq   #0,d2
        move.w  ph,d2
        cmp.l   d2,d1
        bls.s   .in
        move.l  d2,d1
.in:    sub.l   d0,d1
        ble.s   .done
        moveq   #0,d2
        move.w  pw,d2
        mulu.l  d2,d0
        mulu.l  d2,d1                           ; (its bytes)
        move.l  pic,a0
        add.l   d0,a0
        move.l  disp,a1
        add.l   d0,a1
        lea     disp_map,a2
        moveq   #0,d0
        subq.l  #1,d1
.px:    move.b  (a0)+,d0
        move.b  (a2,d0.w),(a1)+
        subq.l  #1,d1
        bpl.s   .px
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; Each range on (cycling) turned on by its rate (16384: a step a frame) → Z clear if one moved
cycle_step:
        movem.l d0-d4/a0-a2,-(sp)
        moveq   #0,d4                           ; (moved)
        lea     ranges,a0
        lea     phase,a1
        lea     phase_acc,a2
        moveq   #CYCLES-1,d3
.range: move.w  (a0),d0
        move.w  2(a0),d1
        cmp.w   d0,d1
        bls.s   .next
        btst    #0,7(a0)
        beq.s   .next
        moveq   #0,d2
        move.w  4(a0),d2
        add.l   (a2),d2
        move.l  d2,d0
        and.l   #$3FFF,d2
        move.l  d2,(a2)
        moveq   #14,d2
        lsr.l   d2,d0                           ; (its steps now)
        beq.s   .next
        add.w   d0,(a1)
        sub.w   (a0),d1
        addq.w  #1,d1
        move.w  (a1),d0
        ext.l   d0
        divu.w  d1,d0
        swap    d0
        move.w  d0,(a1)
        moveq   #1,d4
.next:  addq.l  #8,a0
        addq.l  #2,a1
        addq.l  #4,a2
        dbf     d3,.range
        tst.l   d4
        beq.s   .done
        bsr     make_map
.done:  tst.l   d4
        movem.l (sp)+,d0-d4/a0-a2
        rts

; The picture (and the brush) to its own colours: those it uses, and the one chosen; nothing to
; undo then
to_own: bsr     whole                           ; (all its frames)
        bsr     own_all
        bra     parts
own_all:
        movem.l d0-d3/a0-a2,-(sp)
        tst.w   own_pal
        bne     .done
        lea     used,a0                         ; the colours used
        moveq   #256/4-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        lea     used,a2
        move.l  pic,a0
        moveq   #0,d1
        move.w  pw,d1
        mulu.w  ph,d1
        moveq   #0,d0
        bra.s   .mtest
.mark:  move.b  (a0)+,d0
        st      (a2,d0.w)
.mtest: subq.l  #1,d1
        bpl.s   .mark
        move.l  brush,a0
        moveq   #0,d1
        move.w  brush_w,d1
        mulu.w  brush_h,d1
        bra.s   .btest
.bmark: move.b  (a0)+,d0
        st      (a2,d0.w)
.btest: subq.l  #1,d1
        bpl.s   .bmark
        move.w  colour,d0
        st      (a2,d0.w)
        clr.b   (a2)                            ; (0 and 1 see-through)
        clr.b   1(a2)
        lea     pal,a1                          ; each used one: its own, from 1 (used: its new number)
        moveq   #0,d2
        moveq   #2,d0
.each:  tst.b   (a2,d0.w)
        beq.s   .skip
        addq.w  #1,d2
        move.b  d2,(a2,d0.w)
        move.l  d0,d3
        lsl.l   #2,d3
        lea     VID+VID_PALETTE,a0
        move.l  (a0,d3.l),d3
        and.l   #$FFFFFF,d3
        move.l  d3,(a1,d2.l*4)
.skip:  addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .each
        clr.l   (a1)
        move.w  d2,pal_n
        bsr     remap                           ; (used: the new numbers)
        move.w  #1,own_pal
        bsr     clear_ranges
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; The picture, the brush and the colours chosen renumbered by the table used (frames and all); nothing
; to undo then
remap:  movem.l d0-d1/a0/a2,-(sp)
        lea     used,a2
        move.l  pic,a0
        moveq   #0,d1
        move.w  pw,d1
        mulu.w  ph,d1
        moveq   #0,d0
        bra.s   .ptest
.pic:   move.b  (a0),d0
        move.b  (a2,d0.w),(a0)+
.ptest: subq.l  #1,d1
        bpl.s   .pic
        move.l  brush,a0
        moveq   #0,d1
        move.w  brush_w,d1
        mulu.w  brush_h,d1
        bra.s   .btest
.br:    move.b  (a0),d0
        move.b  (a2,d0.w),(a0)+
.btest: subq.l  #1,d1
        bpl.s   .br
        move.w  colour,d0
        move.b  (a2,d0.w),d0
        move.w  d0,colour
        move.w  prev_colour,d0
        move.b  (a2,d0.w),d0
        move.w  d0,prev_colour
        clr.w   ucount
        clr.w   ubase
        clr.w   uredo
        move.w  #1,modified
        movem.l (sp)+,d0-d1/a0/a2
        rts

; The picture (and the brush) to NovaOS's colours: each of its own NovaOS's nearest
to_novaos:
        bsr     whole                           ; (all its frames)
        bsr     novaos_all
        bra     parts
novaos_all:
        movem.l d0-d1/a0-a1,-(sp)
        tst.w   own_pal
        beq.s   .done
        lea     used,a0
        clr.b   (a0)
        lea     pal,a1
        moveq   #1,d0
.each:  move.l  (a1,d0.l*4),d1
        movem.l d0,-(sp)
        bsr     nearest
        move.b  d0,d1
        movem.l (sp)+,d0
        move.b  d1,(a0,d0.w)
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .each
        bsr     remap
        bsr     novaos_palette
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A range of the colours chosen before and now (its own colours made first), turned at CYCLE_RATE:
; in the first place free (or the last's) → Z set if it was (two the same: none)
add_range:
        movem.l d0-d3/a0,-(sp)
        bsr     to_own
        move.w  prev_colour,d0
        move.w  colour,d1
        cmp.w   d0,d1
        beq.s   .no
        bhi.s   .order
        exg     d0,d1
.order: tst.w   d0
        beq.s   .no
        lea     ranges,a0
        moveq   #CYCLES-2,d2
.free:  move.w  2(a0),d3
        cmp.w   (a0),d3
        bls.s   .here
        addq.l  #8,a0
        dbf     d2,.free
.here:  move.w  d0,(a0)+
        move.w  d1,(a0)+
        move.w  #CYCLE_RATE,(a0)+
        move.w  #1,(a0)+
        bsr     reset_phases
        move.w  #1,modified
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d3/a0
        rts

; A new colour of its own, as the one chosen, chosen (its own colours made first) → Z set if there was room
new_colour:
        movem.l d0-d1/a0,-(sp)
        bsr     to_own
        move.w  pal_n,d0
        cmp.w   #255,d0
        bhs.s   .full
        addq.w  #1,d0
        move.w  d0,pal_n
        lea     pal,a0
        move.w  colour,d1
        move.l  (a0,d1.w*4),(a0,d0.w*4)
        move.w  colour,prev_colour
        move.w  d0,colour
        bsr     make_map
        moveq   #0,d0
        bra.s   .done
.full:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; ── The spare page ──────────────────────────────────────────────────────────

; This page and the spare swapped: their pixels, sizes, names, views and changes (a new spare,
; the first time, white and as large); nothing to undo then
swap_page:
        movem.l d0-d2/a0-a1,-(sp)
        bsr     whole                           ; (all its frames)
        clr.w   playing
        move.w  frame,d0
        move.w  spare_frame,frame
        move.w  d0,spare_frame
        move.l  pic,d0
        move.l  spare,pic
        move.l  d0,spare
        move.w  pw,d0
        move.w  spare_w,pw
        move.w  d0,spare_w
        move.w  ph,d0
        move.w  spare_h,ph
        move.w  d0,spare_h
        move.w  frames,d0
        move.w  spare_frames,frames
        move.w  d0,spare_frames
        move.w  sheet_cols,d0
        move.w  spare_cols,sheet_cols
        move.w  d0,spare_cols
        move.w  modified,d0
        move.w  spare_mod,modified
        move.w  d0,spare_mod
        move.w  zs,d0
        move.w  spare_zs,zs
        move.w  d0,spare_zs
        move.w  sx,d0
        move.w  spare_sx,sx
        move.w  d0,spare_sx
        move.w  sy,d0
        move.w  spare_sy,sy
        move.w  d0,spare_sy
        lea     keep,a0                         ; (its name: its file's path)
        lea     spare_keep,a1
        move.w  #PATH-1,d0
.name:  move.b  (a0),d1
        move.b  (a1),(a0)+
        move.b  d1,(a1)+
        dbf     d0,.name
        lea     page,a0                         ; (its colours)
        lea     spare_page,a1
        move.w  #PAGE_SIZE-1,d0
.colours:
        move.b  (a0),d1
        move.b  (a1),(a0)+
        move.b  d1,(a1)+
        dbf     d0,.colours
        move.l  pic,sheet
        bsr     reset_phases
        tst.w   pw
        bne.s   .there
        moveq   #0,d0                           ; the first time: white, as large (as a frame)
        move.w  spare_w,d0
        moveq   #0,d1
        move.w  spare_h,d1
        divu.w  spare_frames,d1
        and.l   #$FFFF,d1
        move.l  #C_SNOW,d2
        bsr     new_picture
.there: bsr     parts
        clr.w   ucount
        clr.w   ubase
        clr.w   uredo
        clr.w   dragging
        movem.l (sp)+,d0-d2/a0-a1
        rts

; This page copied to the spare (as it is, its name none)
to_spare:
        movem.l d0/a0-a1,-(sp)
        bsr     whole                           ; (all its frames)
        move.l  pic,a0
        move.l  spare,a1
        bsr     copy_picture
        move.w  pw,spare_w
        move.w  ph,spare_h
        move.w  frames,spare_frames
        move.w  frame,spare_frame
        bsr     parts
        move.w  #1,spare_mod
        move.w  zs,spare_zs
        move.w  sx,spare_sx
        move.w  sy,spare_sy
        clr.b   spare_keep
        lea     page,a0                         ; (its colours)
        lea     spare_page,a1
        move.w  #PAGE_SIZE-1,d0
.colours:
        move.b  (a0)+,(a1)+
        dbf     d0,.colours
        movem.l (sp)+,d0/a0-a1
        rts

; The pixels from D0 to D2 on row D1, in the colour chosen (cut to the picture; mirrored too)
span:   bsr.s   span_one
        tst.w   mirror
        beq.s   .done
        movem.l d0/d2,-(sp)
        bsr     mirror_x
        exg     d0,d2
        bsr     mirror_x
        bsr.s   span_one
        movem.l (sp)+,d0/d2
.done:  rts

span_one:
        movem.l d0-d3/a0,-(sp)
        tst.l   d1
        bmi.s   .out
        cmp.w   ph,d1
        bhs.s   .out
        cmp.l   d0,d2
        bge.s   .order
        exg     d0,d2
.order: tst.l   d0
        bpl.s   .left
        moveq   #0,d0
.left:  moveq   #0,d3
        move.w  pw,d3
        subq.l  #1,d3
        cmp.l   d3,d2
        ble.s   .right
        move.l  d3,d2
.right: sub.l   d0,d2                           ; (how many, less one)
        bmi.s   .out
        bsr     pixel_at
        move.b  colour+1,d0
.fill:  move.b  d0,(a0)+
        dbf     d2,.fill
.out:   movem.l (sp)+,d0-d3/a0
        rts

; A line from D0, D1 to D2, D3 (Bresenham's)
line:   movem.l d0-d7,-(sp)
        move.l  d2,line_tx
        move.l  d3,line_ty
        move.l  d2,d4
        sub.l   d0,d4                           ; dx …
        moveq   #1,d6                           ; … and its step
        tst.l   d4
        bpl.s   .dx
        neg.l   d4
        moveq   #-1,d6
.dx:    move.l  d3,d5
        sub.l   d1,d5                           ; −|dy| …
        moveq   #1,d7
        tst.l   d5
        bpl.s   .dy
        neg.l   d5
        moveq   #-1,d7
.dy:    neg.l   d5
        move.l  d4,d2                           ; the error
        add.l   d5,d2
.step:  bsr     plot
        cmp.l   line_tx,d0
        bne.s   .on
        cmp.l   line_ty,d1
        beq.s   .done
.on:    move.l  d2,d3
        add.l   d3,d3
        cmp.l   d5,d3
        blt.s   .across
        add.l   d5,d2
        add.l   d6,d0
.across:
        cmp.l   d4,d3
        bgt.s   .step
        add.l   d4,d2
        add.l   d7,d1
        bra.s   .step
.done:  movem.l (sp)+,d0-d7
        rts

; The shape being drawn (line, rectangle or oval) from shape_x0, shape_y0 to shape_x1, shape_y1
draw_shape:
        movem.l d0-d7,-(sp)
        move.l  shape_x0,d0
        move.l  shape_y0,d1
        move.l  shape_x1,d2
        move.l  shape_y1,d3
        move.w  tool,d7
        cmp.w   #T_CURVE,d7                     ; (the curve: a line first)
        beq.s   .line
        cmp.w   #T_LINE,d7
        bne.s   .box
.line:
        bsr     line
        bra     .done
.box:   cmp.l   d0,d2                           ; the box: left, top, right, bottom
        bge.s   .xs
        exg     d0,d2
.xs:    cmp.l   d1,d3
        bge.s   .ys
        exg     d1,d3
.ys:    move.l  d0,box_x0
        move.l  d1,box_y0
        move.l  d2,box_x1
        move.l  d3,box_y1
        cmp.w   #T_RECT,d7
        bne.s   .notrect
        move.l  d3,d4                           ; four sides
        move.l  d1,d3
        bsr     line                            ; (top: D0, D1 → D2, D1)
        move.l  d4,d1
        move.l  d4,d3
        bsr     line                            ; (bottom)
        move.l  box_y0,d1
        move.l  d0,d2
        bsr     line                            ; (left)
        move.l  box_x1,d0
        move.l  d0,d2
        bsr     line                            ; (right)
        bra.s   .done
.notrect:
        cmp.w   #T_FRECT,d7
        bne.s   .oval
        move.l  box_x0,d0
        move.l  box_x1,d2
        move.l  box_y0,d1
.row:   bsr     span
        addq.l  #1,d1
        cmp.l   box_y1,d1
        ble.s   .row
        bra.s   .done
.oval:  bsr     oval
.done:  movem.l (sp)+,d0-d7
        rts

; The oval in the box (box_x0 … box_y1), filled if the tool is T_FOVAL: row by row, each row's
; ends from the ellipse; outlined, each end drawn on to the narrower neighbour's: no gaps
oval:   movem.l d0-d7,-(sp)
        move.l  box_x0,d0                       ; its middle and its radii, in pixels' units
        add.l   box_x1,d0
        addq.l  #1,d0
        fmove.l d0,fp0
        fmul.d  #0.5,fp0
        fmove.d fp0,oval_ex
        move.l  box_x1,d0
        sub.l   box_x0,d0
        addq.l  #1,d0
        fmove.l d0,fp0
        fmul.d  #0.5,fp0
        fmove.d fp0,oval_rx
        move.l  box_y0,d0
        add.l   box_y1,d0
        addq.l  #1,d0
        fmove.l d0,fp0
        fmul.d  #0.5,fp0
        fmove.d fp0,oval_ey
        move.l  box_y1,d0
        sub.l   box_y0,d0
        addq.l  #1,d0
        fmove.l d0,fp0
        fmul.d  #0.5,fp0
        fmove.d fp0,oval_ry
        move.l  box_y0,d6                       ; the rows in the picture
        bpl.s   .top
        moveq   #0,d6
.top:   move.l  box_y1,d7
        moveq   #0,d0
        move.w  ph,d0
        subq.l  #1,d0
        cmp.l   d0,d7
        ble.s   .row
        move.l  d0,d7
.row:   cmp.l   d7,d6
        bgt     .done
        move.l  d6,d1
        bsr     extent                          ; → D2, D3
        move.l  d2,d0
        move.l  d3,d2
        cmp.w   #T_FOVAL,tool
        beq.s   .whole
        move.l  d0,d4                           ; (this row's ends)
        move.l  d2,d5
        move.l  d6,d1
        subq.l  #1,d1
        bsr     extent                          ; the row above …
        bmi.s   .whole
        move.l  d2,ext_al
        move.l  d3,ext_ar
        addq.l  #2,d1
        bsr     extent                          ; … and the one below
        bmi.s   .whole2
        cmp.l   ext_al,d2                       ; the left end: to the narrower one's, less one
        bge.s   .lmax
        move.l  ext_al,d2
.lmax:  subq.l  #1,d2
        cmp.l   d4,d2
        bge.s   .lend
        move.l  d4,d2
.lend:  move.l  d4,d0
        move.l  d6,d1
        bsr     span
        cmp.l   ext_ar,d3                       ; the right end: from the narrower one's, and one
        ble.s   .rmin
        move.l  ext_ar,d3
.rmin:  addq.l  #1,d3
        cmp.l   d5,d3
        ble.s   .rend
        move.l  d5,d3
.rend:  move.l  d3,d0
        move.l  d5,d2
        bsr     span
        bra.s   .next
.whole2:
        move.l  d4,d0
        move.l  d5,d2
.whole: move.l  d6,d1
        bsr     span
.next:  addq.l  #1,d6
        bra     .row
.done:  movem.l (sp)+,d0-d7
        rts

; Row D1 of the oval → D2, D3 its first and last pixel (N set if the row is not in its box)
extent: movem.l d0-d1,-(sp)
        cmp.l   box_y0,d1
        blt     .out
        cmp.l   box_y1,d1
        bgt     .out
        fmove.l d1,fp0                          ; t = (y + ½ − its middle) / its radius
        fadd.d  #0.5,fp0
        fsub.d  oval_ey,fp0
        fdiv.d  oval_ry,fp0
        fmul.x  fp0,fp0
        fmove.d #1.0,fp1
        fsub.x  fp0,fp1
        fsqrt.x fp1,fp1
        fmul.d  oval_rx,fp1                     ; half its width there
        fmove.d oval_ex,fp0                     ; the first: ⌈middle − half − ½⌉
        fsub.x  fp1,fp0
        fsub.d  #0.5,fp0
        fneg.x  fp0,fp0
        bsr     floor
        neg.l   d0
        move.l  d0,d2
        fmove.d oval_ex,fp0                     ; the last: ⌊middle + half − ½⌋
        fadd.x  fp1,fp0
        fsub.d  #0.5,fp0
        bsr     floor
        move.l  d0,d3
        cmp.l   d2,d3                           ; none: the middle one
        bge.s   .in
        fmove.d oval_ex,fp0
        bsr     floor
        move.l  d0,d2
        move.l  d0,d3
.in:    moveq   #0,d0                           ; (N clear)
        bra.s   .done
.out:   moveq   #-1,d0                          ; (N set)
.done:  movem.l (sp)+,d0-d1                     ; (the flags kept)
        rts

; ⌊FP0⌋ → D0 (for −8192 < FP0)
floor:  fadd.d  #8192.0,fp0
        fintrz.x fp0,fp0
        fmove.l fp0,d0
        sub.l   #8192,d0
        rts

; Filled from pixel D0, D1: the part of one colour it is in, to its edges (a line at a time)
flood:  movem.l d0-d7/a0-a3,-(sp)
        bsr     pixel_at
        move.b  (a0),d7                         ; the colour it replaces
        cmp.b   colour+1,d7
        beq     .done
        move.l  stack,a2
        move.l  a2,a3                           ; (its top)
        bsr     .push
.pop:   cmp.l   stack,a3
        beq     .done
        move.w  -(a3),d1
        move.w  -(a3),d0
        ext.l   d0
        ext.l   d1
        bsr     pixel_at
        cmp.b   (a0),d7
        bne.s   .pop
        move.l  d0,d2                           ; its run: to the left …
        move.l  a0,a1
.left:  tst.l   d2
        beq.s   .lefted
        cmp.b   -1(a1),d7
        bne.s   .lefted
        subq.l  #1,a1
        subq.l  #1,d2
        bra.s   .left
.lefted:
        move.l  d0,d3                           ; … and to the right
        moveq   #0,d4
        move.w  pw,d4
        subq.l  #1,d4
.right: cmp.l   d4,d3
        bhs.s   .righted
        cmp.b   1(a0),d7
        bne.s   .righted
        addq.l  #1,a0
        addq.l  #1,d3
        bra.s   .right
.righted:
        move.l  d2,d0                           ; filled
        exg     d2,d3                           ; (D2 its right end, D3 its left)
        bsr     span
        exg     d2,d3
        move.l  d1,d5                           ; the rows above and below: a seed for each run
        subq.l  #1,d1
        bsr.s   .runs
        move.l  d5,d1
        addq.l  #1,d1
        bsr.s   .runs
        bra     .pop
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
; Row D1 from D2 to D3: the first pixel of each run of the colour replaced pushed
.runs:  tst.l   d1
        bmi.s   .rdone
        cmp.w   ph,d1
        bhs.s   .rdone
        move.l  d2,d0
        bsr     pixel_at
        moveq   #0,d6                           ; (in a run)
.rpix:  cmp.l   d3,d0
        bgt.s   .rdone
        cmp.b   (a0)+,d7
        bne.s   .rnot
        tst.b   d6
        bne.s   .rnext
        moveq   #1,d6
        bsr.s   .push
        bra.s   .rnext
.rnot:  moveq   #0,d6
.rnext: addq.l  #1,d0
        bra.s   .rpix
.rdone: rts
; D0, D1 pushed, if there is room
.push:  move.l  a3,d4
        sub.l   stack,d4
        cmp.l   #(STACK_MAX-1)*4,d4
        bhs.s   .full
        move.w  d0,(a3)+
        move.w  d1,(a3)+
.full:  rts

; ── Undoing ─────────────────────────────────────────────────────────────────

; Before a change: the picture as it is kept, to be undone (the oldest forgotten), nothing to do
; again
begin_edit:
        movem.l d0/a0-a1,-(sp)
        move.w  ubase,d0
        add.w   ucount,d0
        bsr     slot_frame                      ; (its frame)
        move.w  frame,(a1)
        bsr     slot
        move.l  pic,a0
        bsr     copy_picture
        cmp.w   #UNDO_N,ucount
        blo.s   .more
        addq.w  #1,ubase
        cmp.w   #UNDO_N,ubase
        blo.s   .done
        clr.w   ubase
        bra.s   .done
.more:  addq.w  #1,ucount
.done:  clr.w   uredo
        move.w  #1,modified
        movem.l (sp)+,d0/a0-a1
        rts

; Slot D0 (any number: taken round) → A1
slot:   move.l  d0,-(sp)
        and.l   #$FFFF,d0
        divu.w  #UNDO_N,d0
        swap    d0
        and.l   #$FFFF,d0
        mulu.l  #PIC_MAX,d0
        move.l  undo_mem,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; Slot D0's frame → A1 (where it is kept)
slot_frame:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        divu.w  #UNDO_N,d0
        swap    d0
        and.l   #$FFFF,d0
        add.l   d0,d0
        lea     uframe,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; The frame slot D0 was kept on shown (a step undone, or done again, there)
to_slot_frame:
        movem.l d1/a1,-(sp)
        bsr     slot_frame
        move.w  (a1),d1
        cmp.w   frames,d1
        bhs.s   .done
        move.w  d1,frame
        bsr     at_frame
.done:  movem.l (sp)+,d1/a1
        rts

; The picture A0 copied to A1
copy_picture:
        movem.l d0/a0-a1,-(sp)
        moveq   #0,d0
        move.w  pw,d0
        mulu.w  ph,d0
        addq.l  #3,d0
        lsr.l   #2,d0
.cp:    move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .cp
        movem.l (sp)+,d0/a0-a1
        rts

; The picture and slot A1 swapped
swap_picture:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  pic,a0
        moveq   #0,d0
        move.w  pw,d0
        mulu.w  ph,d0
        addq.l  #3,d0
        lsr.l   #2,d0
.sw:    move.l  (a0),d1
        move.l  (a1),(a0)+
        move.l  d1,(a1)+
        subq.l  #1,d0
        bne.s   .sw
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The picture as it was before this change (while a shape is drawn)
restore_last:
        movem.l d0/a0-a1,-(sp)
        move.w  ubase,d0
        add.w   ucount,d0
        subq.w  #1,d0
        bsr     slot
        move.l  a1,a0
        move.l  pic,a1
        bsr     copy_picture
        movem.l (sp)+,d0/a0-a1
        rts

undo:   tst.w   dragging                        ; not while the button draws: its shape goes
        bne     beep_none                       ; back to the last step as it is dragged
        tst.w   ucount
        beq     beep_none
        clr.w   playing
        move.w  ubase,d0
        add.w   ucount,d0
        subq.w  #1,d0
        bsr     to_slot_frame
        bsr     slot
        bsr     swap_picture
        subq.w  #1,ucount
        addq.w  #1,uredo
        move.w  #1,modified
        bra     redraw

redo:   tst.w   dragging
        bne     beep_none
        tst.w   uredo
        beq     beep_none
        clr.w   playing
        move.w  ubase,d0
        add.w   ucount,d0
        bsr     to_slot_frame
        bsr     slot
        bsr     swap_picture
        addq.w  #1,ucount
        subq.w  #1,uredo
        move.w  #1,modified
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     layout
        tst.w   own_pal                         ; its own colours: as NovaOS shows them
        beq.s   .novaos
        bsr     build_disp
.novaos:
        moveq   #0,d1                           ; its canvas: the blitter draws on it
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_addr
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_stride
        lea     BLT,a2
        tst.w   area_w                          ; the area grey
        beq     .parts
        tst.w   area_h
        beq     .parts
        move.l  cv_addr,d0
        add.l   #TOOLS_W,d0
        move.l  d0,BLT_DST(a2)
        move.l  cv_stride,BLT_DST_STRIDE(a2)
        move.w  area_w,BLT_W(a2)
        move.w  area_h,BLT_H(a2)
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  #C_TRACK,BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        bsr     draw_view                       ; the picture …
        bsr     draw_grid
        bsr     draw_ghost
        bsr     draw_grab
        tst.w   magnify                         ; … and magnified beside it
        beq.s   .parts
        bsr     swap_view
        bsr     draw_view
        bsr     draw_grid
        bsr     draw_ghost
        bsr     draw_grab
        bsr     swap_view
        moveq   #0,d1                           ; (the line between them)
        move.w  mag_view+VIEW_SIZE-4,d1
        sub.l   #MAG_GAP,d1
        moveq   #0,d2
        moveq   #MAG_GAP,d3
        moveq   #0,d4
        move.w  area_h,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
.parts: bsr     draw_tools
        bsr     draw_colours
        bsr     draw_status
        tst.w   asking
        beq.s   .kept
        bsr     draw_ask
.kept:  move.w  zs,keep+K_ZOOM                  ; kept, as NovaOS keeps it
        move.w  sx,keep+K_SX
        move.w  sy,keep+K_SY
        move.w  tool,keep+K_TOOL
        move.w  colour,keep+K_COLOUR
        bra     none

; The grid over the view (its lines where they are 8 or more of the window's pixels apart)
draw_grid:
        tst.w   grid
        beq     .none
        movem.l d0-d7,-(sp)
        moveq   #0,d7
        move.w  grid,d7
        move.w  zs,d0
        lsl.l   d0,d7                           ; its step in the window
        cmp.l   #8,d7
        blt     .done
        moveq   #0,d0                           ; the first line at or after the view's left …
        move.w  src_x,d0
        add.w   grid,d0
        subq.w  #1,d0
        divu.w  grid,d0
        mulu.w  grid,d0
        sub.w   src_x,d0
        move.w  zs,d1
        lsl.l   d1,d0
        add.w   view_x,d0
        moveq   #0,d6
        move.w  view_x,d6
        add.w   view_w,d6                       ; (its right)
.across:
        cmp.l   d6,d0
        bge.s   .rows
        move.l  d0,-(sp)
        move.l  d0,d1
        moveq   #0,d2
        move.w  view_y,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  view_h,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d0
        add.l   d7,d0
        bra.s   .across
.rows:  moveq   #0,d0                           ; … and down
        move.w  src_y,d0
        add.w   grid,d0
        subq.w  #1,d0
        divu.w  grid,d0
        mulu.w  grid,d0
        sub.w   src_y,d0
        move.w  zs,d1
        lsl.l   d1,d0
        add.w   view_y,d0
        moveq   #0,d6
        move.w  view_y,d6
        add.w   view_h,d6
.down:  cmp.l   d6,d0
        bge.s   .done
        move.l  d0,-(sp)
        move.l  d0,d2
        moveq   #0,d1
        move.w  view_x,d1
        moveq   #0,d3
        move.w  view_w,d3
        moveq   #1,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d0
        add.l   d7,d0
        bra.s   .down
.done:  movem.l (sp)+,d0-d7
.none:  rts

; The view (zs … part_w): its checks where it is see-through, and its part of the picture, zoomed
; by the blitter, its see-through left out
draw_view:
        movem.l d0-d4/a2,-(sp)
        lea     BLT,a2
        moveq   #0,d3                           ; the checks, a band at a time
.band:  cmp.w   view_h,d3
        bhs.s   .picture
        moveq   #0,d4
        move.w  view_h,d4
        sub.l   d3,d4
        cmp.l   #CHECK_H,d4
        bls.s   .bh
        moveq   #CHECK_H,d4
.bh:    moveq   #0,d0
        move.w  view_y,d0
        add.l   d3,d0
        mulu.l  cv_stride,d0
        add.l   cv_addr,d0
        moveq   #0,d1
        move.w  view_x,d1
        add.l   d1,d0
        move.l  checker,BLT_SRC(a2)
        move.l  #CHECK_W,BLT_SRC_STRIDE(a2)
        move.l  d0,BLT_DST(a2)
        move.w  view_w,BLT_W(a2)
        move.w  d4,BLT_H(a2)
        clr.l   BLT_SRC_W(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        add.l   #CHECK_H,d3
        bra.s   .band
.picture:
        tst.w   view_w
        beq     .wait
        tst.w   view_h
        beq     .wait
        moveq   #0,d0                           ; the picture, zoomed, its see-through left out
        move.w  src_y,d0
        mulu.w  pw,d0
        moveq   #0,d1
        move.w  src_x,d1
        add.l   d1,d0
        move.l  pic,d1                          ; (its own colours: as shown)
        tst.w   own_pal
        beq.s   .src
        move.l  disp,d1
.src:   add.l   d1,d0
        move.l  d0,BLT_SRC(a2)
        moveq   #0,d0
        move.w  pw,d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        moveq   #0,d0
        move.w  view_y,d0
        mulu.l  cv_stride,d0
        add.l   cv_addr,d0
        moveq   #0,d1
        move.w  view_x,d1
        add.l   d1,d0
        move.l  d0,BLT_DST(a2)
        move.w  view_w,BLT_W(a2)
        move.w  view_h,BLT_H(a2)
        move.w  src_w,BLT_SRC_W(a2)
        move.w  src_h,BLT_SRC_H(a2)
        move.w  #BLT_MASK,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
.wait:  btst    #0,BLT+BLT_CMD+3                ; done before the CPU draws beside it
        bne.s   .wait
        movem.l (sp)+,d0-d4/a2
        rts

; The brush at the pointer (ghost_x, ghost_y; −1: none), as it would be drawn there, cut to the
; view's part
draw_ghost:
        tst.l   ghost_x
        bmi     .done
        tst.w   brush_w
        beq     .done
        tst.w   dragging
        bne     .done
        movem.l d0-d7/a0-a1,-(sp)
        lea     disp_map,a1
        moveq   #0,d1                           ; cut to the view's part of the area
        move.w  part_left,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  part_w,d3
        add.l   d1,d3
        moveq   #0,d4
        move.w  area_h,d4
        rom     ROM_GFXCLIP
        moveq   #0,d6
        move.w  brush_w,d6
        moveq   #0,d7
        move.w  brush_h,d7
        move.l  ghost_x,d0                      ; its top left, in the picture
        move.l  d6,d1
        lsr.l   #1,d1
        sub.l   d1,d0
        move.l  ghost_y,d1
        move.l  d7,d2
        lsr.l   #1,d2
        sub.l   d2,d1
        move.w  src_x,d2
        ext.l   d2
        sub.l   d2,d0
        move.w  src_y,d2
        ext.l   d2
        sub.l   d2,d1
        move.w  zs,d2
        asl.l   d2,d0
        asl.l   d2,d1
        move.w  view_x,d2
        ext.l   d2
        add.l   d2,d0
        move.w  view_y,d2
        ext.l   d2
        add.l   d2,d1
        move.l  d0,ghost_left                   ; (its top left in the window)
        move.l  brush,a0
        moveq   #0,d2                           ; its row
.row:   moveq   #0,d4                           ; its column
.px:    moveq   #0,d5
        move.b  (a0)+,d5
        beq.s   .next
        move.b  (a1,d5.w),d5                    ; (as shown)
        movem.l d0-d4,-(sp)
        move.w  zs,d3
        move.l  d4,d0                           ; x = left + column << zs
        asl.l   d3,d0
        add.l   ghost_left,d0
        move.l  d2,d4
        asl.l   d3,d4
        add.l   d4,d1                           ; y = top + row << zs
        moveq   #1,d4
        lsl.l   d3,d4
        move.l  d4,d3                           ; a pixel's size
        exg     d0,d1                           ; (x D1, y D2)
        move.l  d0,d2
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d4
.next:  addq.l  #1,d4
        cmp.l   d6,d4
        blo.s   .px
        addq.l  #1,d2
        cmp.l   d7,d2
        blo.s   .row
        moveq   #0,d1                           ; the clip all of it again
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d7/a0-a1
.done:  rts

; The box round the brush being taken, where the picture shows (white, black inside it), cut to
; the picture's area
draw_grab:
        tst.w   grabbing
        beq     .done
        movem.l d0-d7,-(sp)
        move.l  grab_x0,d0
        move.l  grab_x1,d2
        cmp.l   d0,d2
        bge.s   .xs
        exg     d0,d2
.xs:    move.l  grab_y0,d1
        move.l  grab_y1,d3
        cmp.l   d1,d3
        bge.s   .ys
        exg     d1,d3
.ys:    addq.l  #1,d2                           ; (to the far side of the last pixel)
        addq.l  #1,d3
        move.w  zs,d7
        move.w  src_x,d6
        ext.l   d6
        sub.l   d6,d0
        sub.l   d6,d2
        asl.l   d7,d0
        asl.l   d7,d2
        move.w  view_x,d6
        ext.l   d6
        add.l   d6,d0
        add.l   d6,d2
        move.w  src_y,d6
        ext.l   d6
        sub.l   d6,d1
        sub.l   d6,d3
        asl.l   d7,d1
        asl.l   d7,d3
        move.w  view_y,d6
        ext.l   d6
        add.l   d6,d1
        add.l   d6,d3
        sub.l   d0,d2                           ; its size
        sub.l   d1,d3
        movem.l d0-d3,-(sp)
        moveq   #0,d1                           ; cut to the view's part of the area
        move.w  part_left,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  part_w,d3
        add.l   d1,d3
        moveq   #0,d4
        move.w  area_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d3
        move.l  d3,d4                           ; x, y, w, h: D1–D4
        move.l  d2,d3
        move.l  d1,d2
        move.l  d0,d1
        moveq   #C_WHITE,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #BLACK,d5
        rom     ROM_GFXFRAME
        moveq   #0,d1                           ; the clip all of it again
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d7
.done:  rts

; The tools, the one chosen lit, and the colour chosen under them
draw_tools:
        moveq   #TOOLS_W-1,d1                   ; a line at their right
        moveq   #0,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.l   #STATUS_H,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d7
.tool:  move.l  d7,d1                           ; two a row
        and.l   #1,d1
        mulu.w  #TOOL_STEP,d1
        addq.l  #TOOL_X,d1
        move.l  d7,d2
        lsr.l   #1,d2
        mulu.w  #TOOL_STEP,d2
        addq.l  #4,d2
        moveq   #TOOL_W,d3
        moveq   #TOOL_H,d4
        moveq   #0,d5
        cmp.w   tool,d7
        bne.s   .plain
        moveq   #1,d5
.plain: lea     txt_none,a0
        rom     ROM_GUIBUTTON
        lea     tool_pics,a0
        move.l  d7,d0
        lsl.l   #8,d0
        add.l   d0,a0
        addq.l  #(TOOL_W-16)/2,d1
        addq.l  #(TOOL_H-16)/2,d2
        moveq   #16,d3
        moveq   #16,d4
        rom     ROM_GFXPICTURE
        addq.l  #1,d7
        cmp.l   #NTOOLS,d7
        blo.s   .tool
        moveq   #TOOL_X,d1                      ; the colour chosen
        move.l  #WELL_Y,d2
        moveq   #WELL_W,d3
        moveq   #TOOL_H,d4
        moveq   #0,d5
        move.w  colour,d5
        lea     disp_map,a0                     ; (as shown)
        move.b  (a0,d5.w),d5
        bsr     swatch
        rts

; A swatch D1, D2, D3 × D4 of colour D5 (0: the checks of see-through), framed
swatch: movem.l d0-d6,-(sp)
        tst.w   d5
        bne.s   .colour
        move.l  d3,d6                           ; see-through: four squares
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lsr.l   #1,d3
        lsr.l   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        add.l   d3,d1
        add.l   d4,d2
        rom     ROM_GFXFILL
        movem.l (sp),d0-d6
        bra.s   .frame
.colour:
        rom     ROM_GFXFILL
.frame: moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp)+,d0-d6
        rts

; → D0: the swatches: see-through, the greys and the cube; or see-through and its own colours
swatches:
        move.l  #1+NGREYS+180,d0
        tst.w   own_pal
        beq.s   .done
        moveq   #1,d0
        add.w   pal_n,d0
.done:  rts

; The colours: see-through, the greys and the cube (or its own), the one chosen framed
draw_colours:
        moveq   #0,d6
.each:  move.l  d6,d0
        bsr     swatch_place                    ; → D1 … D4, D5 its colour
        tst.l   d6
        bne.s   .fill
        bsr     swatch                          ; (see-through: checked)
        bra.s   .next
.fill:  rom     ROM_GFXFILL
.next:  addq.l  #1,d6
        bsr     swatches
        cmp.l   d0,d6
        blo.s   .each
        move.w  colour,d0                       ; the one chosen
        bsr     swatch_of
        bmi.s   .done
        bsr     swatch_place
        subq.l  #1,d1
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        moveq   #C_TEXT,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFRAME
.done:  rts

; Swatch D0 (0 see-through, then the greys, then the cube) → D1, D2 its place, D3, D4 its size,
; D5 its colour
swatch_place:
        movem.l d0/d6-d7,-(sp)
        moveq   #TOOLS_W+4,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #STATUS_H+PAL_H-3,d2
        moveq   #SWATCH,d3
        moveq   #SWATCH,d4
        tst.l   d0
        beq.s   .clear
        tst.w   own_pal                         ; its own: six a column after see-through
        beq.s   .grey
        lea     disp_map,a0
        moveq   #0,d5
        move.b  (a0,d0.w),d5
        subq.l  #1,d0
        divu.w  #6,d0
        moveq   #0,d6
        move.w  d0,d6                           ; (its column)
        swap    d0
        and.l   #$FFFF,d0                       ; (its row)
        add.l   #(SWATCH*2)+2,d1
        mulu.w  #SWATCH,d6
        add.l   d6,d1
        mulu.w  #SWATCH,d0
        add.l   d0,d2
        bra     .done
.clear: tst.l   d0
        bne.s   .grey
        moveq   #SWATCH*2,d3                    ; see-through: two wide, six high
        moveq   #SWATCH*6,d4
        moveq   #0,d5
        bra     .done
.grey:  subq.l  #1,d0
        cmp.l   #NGREYS,d0
        bhs.s   .cube
        lea     greys,a0
        moveq   #0,d5
        move.b  (a0,d0.w),d5
        divu.w  #6,d0                           ; two columns of six
        move.l  d0,d6
        swap    d6
        and.l   #$FFFF,d6                       ; (its row)
        and.l   #$FFFF,d0
        add.l   #(SWATCH*2)+2,d1
        mulu.w  #SWATCH,d0
        add.l   d0,d1
        mulu.w  #SWATCH,d6
        add.l   d6,d2
        bra.s   .done
.cube:  sub.l   #NGREYS,d0                      ; the cube: red's blocks across, green down,
        move.l  d0,d5                           ; blue across in each block
        add.l   #CUBE,d5
        divu.w  #30,d0                          ; → red, and green · 5 + blue
        moveq   #0,d6
        move.w  d0,d6                           ; red
        swap    d0
        and.l   #$FFFF,d0
        divu.w  #5,d0                           ; → green, blue
        moveq   #0,d7
        move.w  d0,d7                           ; green
        swap    d0
        and.l   #$FFFF,d0                       ; blue
        mulu.w  #5,d6
        add.l   d6,d0                           ; its column
        mulu.w  #SWATCH,d0
        add.l   d0,d1
        add.l   #(SWATCH*4)+4,d1
        mulu.w  #SWATCH,d7
        add.l   d7,d2
.done:  movem.l (sp)+,d0/d6-d7
        rts

; The colour D0 → D0 its swatch's number, N set if it has none
swatch_of:
        movem.l d1/a0,-(sp)
        tst.w   d0
        beq.s   .done
        tst.w   own_pal                         ; its own: the swatch is the colour
        beq.s   .novaos
        cmp.w   pal_n,d0
        bls.s   .done
        moveq   #-1,d0
        bra.s   .done
.novaos:
        cmp.w   #CUBE,d0
        blo.s   .greys
        sub.w   #CUBE-1-NGREYS,d0
        bra.s   .done
.greys: lea     greys,a0
        moveq   #NGREYS-1,d1
.find:  cmp.b   (a0,d1.w),d0
        beq.s   .found
        dbf     d1,.find
        moveq   #-1,d0
        bra.s   .done
.found: moveq   #1,d0
        add.w   d1,d0
.done:  ext.l   d0
        movem.l (sp)+,d1/a0
        rts

; The colour of the swatch at D5, D6 → D0, N set if there is none there
colour_at:
        movem.l d1-d7,-(sp)
        move.l  d5,hit_x
        move.l  d6,hit_y
        moveq   #0,d7
.each:  move.l  d7,d0
        bsr     swatch_place
        move.l  hit_x,d5
        move.l  hit_y,d6
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        addq.l  #1,d7
        bsr     swatches
        cmp.l   d0,d7
        blo.s   .each
        moveq   #-1,d0
        bra.s   .done
.hit:   move.l  d7,d0                           ; (its own: the swatch is the colour)
        tst.w   own_pal
        bne.s   .done
        bsr     swatch_place
        moveq   #0,d0
        move.b  d5,d0
.done:  movem.l (sp)+,d1-d7
        tst.l   d0
        rts

; The status line: the picture's size, the zoom and the tool, or the field a name is typed in
draw_status:
        moveq   #0,d7
        move.w  win_h,d7
        sub.l   #STATUS_H,d7                    ; its top
        moveq   #0,d1
        move.l  d7,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        addq.l  #1,d2
        moveq   #STATUS_H-1,d4
        moveq   #C_TITLEOFF,d5
        rom     ROM_GFXFILL
        tst.w   editing_colour                  ; the colour being changed: its sliders
        bne     draw_editor
        lea     line_buf,a1                     ; "320 x 180   200 %   Pencil"
        moveq   #0,d0
        move.w  pw,d0
        bsr     number
        lea     txt_by,a0
        bsr     append
        moveq   #0,d0
        move.w  ph,d0
        bsr     number
        cmp.w   #2,frames                       ; (frames: which, of how many)
        blo.s   .oneframe
        lea     txt_framesep,a0
        bsr     append
        moveq   #0,d0
        move.w  frame,d0
        addq.l  #1,d0
        bsr     number
        lea     txt_slash,a0
        bsr     append
        moveq   #0,d0
        move.w  frames,d0
        bsr     number
.oneframe:
        lea     txt_gap,a0
        bsr     append
        moveq   #100,d0
        move.w  zs,d1
        lsl.l   d1,d0
        bsr     number
        lea     txt_percent,a0
        bsr     append
        lea     tool_names,a0
        move.w  tool,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),a0
        bsr     append
        tst.w   grid                            ; (on the grid, mirrored)
        beq.s   .nogrid
        lea     txt_ongrid,a0
        bsr     append
        moveq   #0,d0
        move.w  grid,d0
        bsr     number
.nogrid:
        tst.w   mirror
        beq.s   .nomirror
        lea     txt_mirrored,a0
        bsr     append
.nomirror:
        lea     line_buf,a0
        moveq   #8,d1
        move.l  d7,d2
        add.l   #(STATUS_H-FONT_H)/2,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  msg,d0                          ; a message after it
        beq.s   .done
        move.l  d0,a0
        move.l  #200,d1
        moveq   #C_TEXT,d3
        rom     ROM_GFXTEXT
.done:  rts

; The colour chosen being changed: its red, green and blue sliders, and it as #RRGGBB
draw_editor:
        movem.l d0-d4/a0-a1,-(sp)
        moveq   #0,d0
        bsr     draw_channel
        moveq   #1,d0
        bsr     draw_channel
        moveq   #2,d0
        bsr     draw_channel
        lea     line_buf,a1
        move.b  #'#',(a1)+
        lea     pal,a0
        moveq   #0,d0
        move.w  colour,d0
        move.l  (a0,d0.w*4),d0
        lsl.l   #8,d0
        moveq   #5,d2
.digit: rol.l   #4,d0
        move.l  d0,d1
        and.l   #15,d1
        move.b  hex_digits(pc,d1.w),(a1)+
        dbf     d2,.digit
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #EDIT_STEP*3+8,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #STATUS_H-3,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a1
        rts
hex_digits:
        dc.b    "0123456789ABCDEF"
        even

; Its slider D0 (0 red, 1 green, 2 blue): its letter, and it at the colour's
draw_channel:
        movem.l d0-d7/a0,-(sp)
        move.l  d0,d7
        moveq   #0,d6
        move.w  win_h,d6
        sub.l   #STATUS_H,d6                    ; (the status line's top)
        move.l  d7,d1
        mulu.w  #EDIT_STEP,d1
        addq.l  #8,d1
        move.l  d6,d2
        addq.l  #3,d2
        lea     txt_rgb,a0
        add.l   d7,a0
        add.l   d7,a0
        moveq   #C_TEXT,d3
        moveq   #1,d4
        rom     ROM_GFXTEXT
        bsr     channel_value                   ; → D0, 0–255: the slider's 0–1000
        mulu.w  #1000,d0
        divu.w  #255,d0
        and.l   #$FFFF,d0
        move.l  d0,d5
        move.l  d7,d1
        mulu.w  #EDIT_STEP,d1
        add.l   #EDIT_X+8,d1
        move.l  d6,d2
        addq.l  #1,d2
        move.l  #EDIT_W,d3
        rom     ROM_GUISLIDER
        movem.l (sp)+,d0-d7/a0
        rts

; Channel D7 (0 red, 1 green, 2 blue) of the colour chosen → D0, 0–255
channel_value:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        move.w  colour,d0
        lea     pal,a0
        move.l  (a0,d0.w*4),d0
        moveq   #2,d1
        sub.l   d7,d1
        lsl.l   #3,d1
        lsr.l   d1,d0
        and.l   #$FF,d0
        movem.l (sp)+,d1/a0
        rts

; Pressed in the status line while the colour is changed (D5 its x): a slider, held
edit_press:
        tst.w   colour                          ; (see-through: no colour to change)
        beq     none
        move.l  d5,d0
        subq.l  #8,d0
        bmi     none
        divu.w  #EDIT_STEP,d0
        cmp.w   #3,d0
        bhs     none
        move.w  d0,edit_slider
        move.w  #5,dragging
        bra.s   edit_set

; Held on a slider (D1 its x)
edit_drag:
        move.l  d1,d5
; The slider edit_slider set to the point D5 → its channel of the colour chosen
edit_set:
        moveq   #0,d7
        move.w  edit_slider,d7
        move.l  d7,d0
        mulu.w  #EDIT_STEP,d0
        add.l   #EDIT_X+8+5,d0
        move.l  d5,d1
        sub.l   d0,d1                           ; (from its track's start)
        bpl.s   .min
        moveq   #0,d1
.min:   mulu.w  #255,d1
        divu.w  #EDIT_W-10,d1
        and.l   #$FFFF,d1
        cmp.l   #255,d1
        bls.s   .max
        move.l  #255,d1
.max:   moveq   #2,d2                           ; into its channel
        sub.l   d7,d2
        lsl.l   #3,d2
        lsl.l   d2,d1
        move.l  #$FF,d3
        lsl.l   d2,d3
        not.l   d3
        moveq   #0,d0
        move.w  colour,d0
        lea     pal,a0
        and.l   d3,(a0,d0.w*4)
        or.l    d1,(a0,d0.w*4)
        bsr     make_map
        move.w  #1,modified
        bra     redraw

; The question as it closes with changes: Save, Don't Save, Cancel
draw_ask:
        bsr     ask_box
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
        lea     title,a0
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

; The checks behind what is see-through: a band CHECK_W × CHECK_H, squares of eight
make_checker:
        movem.l d0-d3/a0,-(sp)
        move.l  checker,a0
        moveq   #0,d1
.row:   moveq   #0,d0
.pixel: move.l  d0,d2
        eor.l   d1,d2
        and.l   #8,d2
        moveq   #C_WHITE,d3
        tst.l   d2
        beq.s   .put
        moveq   #C_SEPARATOR,d3
.put:   move.b  d3,(a0)+
        addq.l  #1,d0
        cmp.l   #CHECK_W,d0
        blo.s   .pixel
        addq.l  #1,d1
        cmp.l   #CHECK_H,d1
        blo.s   .row
        movem.l (sp)+,d0-d3/a0
        rts

; ── Pressed, dragged ────────────────────────────────────────────────────────

; Pressed at D1, D2 (D3: Alt, a double-click …)
press:  move.l  d1,d5
        move.l  d2,d6
        move.l  d3,d4
        clr.w   playing                         ; (a press stops the frames playing)
        tst.w   asking
        bne     ask_press
        clr.l   msg
        btst    #5,d4                           ; the right button (MOD_RIGHT): its menu
        bne     right_press
        tst.w   editing_colour                  ; the colour's sliders
        beq.s   .noedit
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #STATUS_H,d0
        cmp.l   d0,d6
        bge     edit_press
.noedit:
        cmp.l   #TOOLS_W,d5
        blt     .tools
        bsr     colour_at                       ; → D0
        bmi     .area
        move.w  colour,prev_colour
        move.w  d0,colour
        bra     redraw
.area:  cmp.w   area_h,d6
        bge     none
        bsr     point_to_picture                ; → D0, D1 (through the view pressed)
        move.w  last_view,drag_view
        btst    #2,d4                           ; Alt: the colour there taken up
        bne     .pick
        move.w  tool,d2
        cmp.w   #T_PICK,d2
        beq     .pick
        cmp.w   #T_FILL,d2
        beq     .fill
        cmp.w   #T_POLY,d2                      ; a polygon's corner
        beq     poly_press
        cmp.w   #T_FPOLY,d2
        beq     poly_press
        cmp.w   #T_TEXT,d2                      ; text: typed from here
        beq     text_press
        cmp.w   #T_CURVE,d2                     ; the curve bent: drawn so
        bne.s   .notcurve
        tst.w   curve_stage
        bne     curve_done
        move.w  #1,curve_stage
.notcurve:
        cmp.w   #T_BRUSH,d2                     ; the brush: a box drawn round it, taken when let go
        bne.s   .notgrab
        move.l  d0,grab_x0
        move.l  d1,grab_y0
        move.l  d0,grab_x1
        move.l  d1,grab_y1
        move.w  #1,grabbing
        move.w  #1,dragging
        bra     redraw
.notgrab:
        bsr     begin_edit
        cmp.w   #T_SPRAY,d2
        bne.s   .notspray
        move.l  d0,shape_x1
        move.l  d1,shape_y1
        move.w  #1,dragging
        bsr     spray
        bra     redraw
.notspray:
        move.l  d0,shape_x0
        move.l  d1,shape_y0
        move.l  d0,shape_x1
        move.l  d1,shape_y1
        move.w  #1,dragging
        cmp.w   #T_PENCIL,d2
        bne.s   .shape
        bsr     plot
        bra     redraw
.shape: bsr     draw_shape
        bra     redraw
.pick:  bsr     inside
        bne     none
        bsr     pixel_at
        moveq   #0,d0
        move.b  (a0),d0
        move.w  colour,prev_colour
        move.w  d0,colour
        bra     redraw
.fill:  bsr     inside
        bne     none
        bsr     begin_edit
        bsr     flood
        bra     redraw
.tools: move.l  d6,d0                           ; a tool: the one at the point
        subq.l  #4,d0
        bmi     none
        divu.w  #TOOL_STEP,d0
        cmp.w   #NTOOLS/2,d0
        bhs     none
        move.l  d0,d1
        swap    d1
        cmp.w   #TOOL_H,d1
        bhs     none
        move.l  d5,d1                           ; its column
        subq.l  #TOOL_X,d1
        bmi     none
        divu.w  #TOOL_STEP,d1
        cmp.w   #2,d1
        bhs     none
        add.w   d0,d0
        add.w   d1,d0
        bsr     settle
        move.w  d0,tool
        bra     redraw

; The right button (or Ctrl+click): its menu (Undo, Redo, Take This Colour, Tool, Zoom In and
; Out), the colour under the pointer kept for Take This Colour (−1: none there)
right_press:
        move.w  #-1,taken
        cmp.l   #TOOLS_W,d5
        blt.s   .menu
        bsr     colour_at                       ; (on the colours: that one)
        bpl.s   .take
        cmp.w   area_h,d6
        bge.s   .menu
        bsr     point_to_picture
        bsr     inside
        bne.s   .menu
        bsr     pixel_at
        moveq   #0,d0
        move.b  (a0),d0
.take:  move.w  d0,taken
.menu:  lea     popup,a0
        move.l  #APP_POPUP,d0
        rts

; Each frame the button is held after a press: the pencil on to the pointer, the shape to it
drag:   tst.w   dragging
        beq     none
        cmp.w   #5,dragging                     ; a slider of the colour's
        beq     edit_drag
        move.l  d1,d5
        move.l  d2,d6
        bsr     point_to_picture
        tst.w   grabbing                        ; the brush's box: to the pointer
        beq.s   .notgrab
        move.l  d0,grab_x1
        move.l  d1,grab_y1
        bra     redraw
.notgrab:
        cmp.w   #T_SPRAY,tool                   ; the spray: each frame, moved or not
        bne.s   .notspray
        move.l  d0,shape_x1
        move.l  d1,shape_y1
        bsr     spray
        bra     redraw
.notspray:
        cmp.l   shape_x1,d0
        bne.s   .moved
        cmp.l   shape_y1,d1
        beq     none
.moved: cmp.w   #T_PENCIL,tool
        bne.s   .shape
        move.l  d0,d2
        move.l  d1,d3
        move.l  shape_x1,d0
        move.l  shape_y1,d1
        bsr     line
        move.l  d2,shape_x1
        move.l  d3,shape_y1
        bra     redraw
.shape: move.l  d0,shape_x1
        move.l  d1,shape_y1
        bsr     restore_last
        bsr     draw_shape
        bra     redraw

; Each frame: let go, the drawing done; the field's cursor blinks in the window in front
tick:   move.w  d1,infront
        tst.w   playing                         ; its frames played (4): the next each PLAY_TICKS
        beq.s   .cycle
        tst.w   dragging
        bne.s   .cycle
        subq.w  #1,play_wait
        bgt.s   .cycle
        move.w  #PLAY_TICKS,play_wait
        bsr     next_frame
        bra     redraw
.cycle: tst.w   cycling                         ; its ranges turning: shown so
        beq.s   .still
        tst.w   dragging
        bne.s   .still
        bsr     cycle_step
        bne     redraw
.still: tst.w   dragging
        beq     ghost_tick
        btst    #0,INP+INP_MOUSE_BTN+1
        bne.s   .held
        clr.w   dragging
        cmp.w   #1,curve_stage                  ; the curve's line let go: bent to the pointer next
        bne.s   .notcurve
        move.w  #2,curve_stage
        move.l  #-1,mouse_px
        bra     redraw
.notcurve:
        tst.w   grabbing                        ; the brush's box let go: taken, drawn with
        beq.s   .held
        clr.w   grabbing
        bsr     take_brush
        move.w  #T_PENCIL,tool
        bra     redraw
.held:  bra     none

; Not drawing: the brush shown at the pointer (D2, D3) while it is over the picture, drawn again
; when it moves
ghost_tick:
        tst.w   poly_n                          ; a polygon, a curve being made: drawn to the pointer
        bne.s   .follow
        cmp.w   #2,curve_stage
        bne.s   .ghost
.follow:
        tst.w   infront
        beq     none
        move.l  d2,d5
        move.l  d3,d6
        bsr     point_to_picture
        cmp.l   mouse_px,d0
        bne.s   .new
        cmp.l   mouse_py,d1
        beq     none
.new:   move.l  d0,mouse_px
        move.l  d1,mouse_py
        bsr     preview
        bra     redraw
.ghost: moveq   #-1,d0                          ; (none)
        moveq   #-1,d1
        tst.w   infront
        beq.s   .where
        tst.w   asking
        bne.s   .where
        tst.w   brush_w
        beq.s   .where
        move.w  tool,d4                         ; (the tools that draw with it)
        cmp.w   #T_FILL,d4
        beq.s   .where
        cmp.w   #T_PICK,d4
        beq.s   .where
        cmp.w   #T_BRUSH,d4
        beq.s   .where
        move.l  d2,d5
        move.l  d3,d6
        cmp.l   #TOOLS_W,d5
        blt.s   .where
        cmp.w   area_h,d6
        bge.s   .where
        bsr     point_to_picture
.where: cmp.l   ghost_x,d0
        bne.s   .moved
        cmp.l   ghost_y,d1
        beq     none
.moved: move.l  d0,ghost_x
        move.l  d1,ghost_y
        moveq   #APP_REDRAW,d0                  ; (not the title: nothing changed)
        rts

; The wheel: down (Shift: across); with Cmd or Ctrl the zoom
wheel:  move.w  INP+INP_MODS,d0
        and.w   #INP_CTRL_KEY|INP_GUI,d0
        beq.s   .scroll
        tst.l   d1
        bmi     zoom_in
        bra     zoom_out
.scroll:
        moveq   #24,d0                          ; 24 of the window's pixels a step
        move.w  zs,d2
        lsr.l   d2,d0
        bne.s   .step
        moveq   #1,d0
.step:  muls.w  d0,d1
        btst    #0,INP+INP_MODS+1
        bne.s   .across
        add.w   d1,sy
        bra     redraw
.across:
        add.w   d1,sx
        bra     redraw

zoom_in:
        cmp.w   #4,zs
        bhs     beep_none
        moveq   #1,d0
        bra.s   zoom

zoom_out:
        tst.w   zs
        beq     beep_none
        moveq   #-1,d0

; The zoom changed by D0 (a shift), the middle of what is shown kept there
zoom:   add.w   d0,zs
        bsr     area_size                       ; what fits now, half of it before the middle
        move.w  zs,d0
        lsr.l   d0,d2
        lsr.l   d0,d3
        lsr.l   #1,d2
        lsr.l   #1,d3
        moveq   #0,d0
        move.w  src_w,d0
        lsr.l   #1,d0
        add.w   src_x,d0
        sub.w   d2,d0
        move.w  d0,sx
        moveq   #0,d0
        move.w  src_h,d0
        lsr.l   #1,d0
        add.w   src_y,d0
        sub.w   d3,d0
        move.w  d0,sy
        bra     redraw

; ── Keys ────────────────────────────────────────────────────────────────────

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    move.l  d3,d4
        tst.w   asking
        bne     ask_keys
        tst.w   text_on                         ; text being typed: it
        bne     text_key
        tst.l   d1
        beq.s   .keys
        btst    #3,d4                           ; a character: a tool, or the zoom
        bne     none
        btst    #1,d4
        bne     none
        lea     brush_keys,a0                   ; the brush's and the spare page's (DPaint's keys)
        moveq   #M_FLIPX,d0
.bkey:  move.b  (a0)+,d2
        beq.s   .tools
        cmp.b   d2,d1
        beq.s   .brush
        addq.w  #1,d0
        bra.s   .bkey
.brush: move.w  d0,d1
        bra     menu_chosen
.tools: lea     tool_keys,a0
        moveq   #0,d0
.find:  move.b  (a0)+,d2
        beq.s   .zoom
        cmp.b   d2,d1
        beq.s   .tool
        addq.w  #1,d0
        bra.s   .find
.tool:  bsr     settle
        move.w  d0,tool
        clr.l   msg
        bra     redraw
.zoom:  cmp.b   #'+',d1
        beq     zoom_in
        cmp.b   #'=',d1
        beq     zoom_in
        cmp.b   #'-',d1
        beq     zoom_out
        bra     none
.keys:  move.l  d2,d0
        and.l   #$FFFF,d0
        cmp.w   #KEY_ESC,d0                     ; Esc: a polygon, a curve not drawn
        bne.s   .notesc
        clr.w   editing_colour
        bsr     cancel_modes
        bra     redraw
.notesc:
        btst    #3,d4
        bne     .cmd
        btst    #1,d4
        bne     .cmd
        moveq   #16,d1                          ; the arrows scroll
        cmp.w   #KEY_LEFT,d0
        beq.s   .left
        cmp.w   #KEY_RIGHT,d0
        beq.s   .right
        cmp.w   #KEY_UP,d0
        beq.s   .up
        cmp.w   #KEY_DOWN,d0
        beq.s   .down
        bra     none
.left:  tst.w   magnify                         ; (magnified: that view moves)
        bne.s   .mleft
        sub.w   d1,sx
        bra     redraw
.mleft: sub.w   #4,mag_cx
        bra     redraw
.right: tst.w   magnify
        bne.s   .mright
        add.w   d1,sx
        bra     redraw
.mright:
        add.w   #4,mag_cx
        bra     redraw
.up:    tst.w   magnify
        bne.s   .mup
        sub.w   d1,sy
        bra     redraw
.mup:   sub.w   #4,mag_cy
        bra     redraw
.down:  tst.w   magnify
        bne.s   .mdown
        add.w   d1,sy
        bra     redraw
.mdown: add.w   #4,mag_cy
        bra     redraw
.cmd:   cmp.w   #KEY_Z,d0                       ; Cmd: Z undoes (Shift: again), Y again, S saves
        bne.s   .notz                           ; (Shift: as), O opens
        btst    #0,d4
        bne     redo
        bra     undo
.notz:  cmp.w   #KEY_Y,d0
        beq     redo
        moveq   #M_SAVE,d1
        cmp.w   #KEY_S,d0
        bne.s   .nots
        btst    #0,d4
        beq     menu_chosen
        moveq   #M_SAVEAS,d1
        bra     menu_chosen
.nots:  moveq   #M_OPEN,d1
        cmp.w   #KEY_O,d0
        beq     menu_chosen
        moveq   #M_COPY,d1                      ; C copies, V pastes
        cmp.w   #KEY_C,d0
        beq     menu_chosen
        moveq   #M_PASTE,d1
        cmp.w   #KEY_V,d0
        beq     menu_chosen
        moveq   #M_WHOLE,d1                     ; F: on the whole screen
        cmp.w   #KEY_F,d0
        beq     menu_chosen
        cmp.w   #KEY_P,d0                       ; P: printed (as it was last)
        beq     print_picture
        bra     none

; The question's keys: Return saves, Esc cancels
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

; ── The question, and what is done after it ─────────────────────────────────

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

; The question answered: D0 = 0 Don't Save, 1 Cancel, 2 Save
ask_answer:
        clr.w   asking
        cmp.w   #1,d0
        beq     redraw
        tst.w   d0
        beq.s   .after
        tst.b   keep                            ; no file: its name asked, then what was to be done
        bne.s   .save
        move.w  #B_SAVE,d0
        bra     open_bar
.save:  lea     keep,a0
        bsr     save_picture
        bne     redraw
.after: clr.w   modified
        bra     do_after

; What was to be done once the changes were saved, or not (after) → D0 the answer
do_after:
        move.w  after,d0
        clr.w   after
        cmp.w   #A_CLOSE,d0
        bne.s   .notclose
        moveq   #APP_CLOSE,d0
        rts
.notclose:
        cmp.w   #A_NEW,d0
        bne.s   .notnew
        move.w  pending,d0
        bsr     new_kind
        clr.b   keep
        bra     redraw
.notnew:
        cmp.w   #A_OPEN,d0
        bne     redraw
        move.w  #B_OPEN,d0
        bra     open_bar

; ── The menu ────────────────────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        cmp.w   #M_GRIDSTEP,d1                  ; the grid's step: on with it
        blo.s   .notstep
        cmp.w   #M_GRIDSTEP+5,d1
        bhi.s   .notstep
        sub.w   #M_GRIDSTEP-1,d1
        moveq   #1,d0
        lsl.w   d1,d0
        move.w  d0,grid_step
        move.w  d0,grid
        bra     redraw
.notstep:
        cmp.w   #M_PREVFRAME,d1                 ; the frames'
        blo.s   .notframes
        cmp.w   #M_FRAMESOF+7,d1
        bls     frame_menu
.notframes:
        cmp.w   #M_COPY,d1
        beq     scrap_copy
        cmp.w   #M_PASTE,d1
        beq     scrap_paste
        cmp.w   #M_UNDO,d1                      ; its menu at the pointer
        beq     undo
        cmp.w   #M_REDO,d1
        beq     redo
        cmp.w   #M_TAKE,d1
        bne.s   .nottake
        move.w  taken,d0
        bmi     beep_none
        move.w  d0,colour
        bra     redraw
.nottake:
        move.w  d1,d0
        sub.w   #M_TOOL,d0
        cmp.w   #NTOOLS,d0
        bhs.s   .brush
        bsr     settle
        move.w  d0,tool
        bra     redraw
.brush: cmp.w   #M_FLIPX,d1                     ; the brush turned over, round, larger, smaller, none
        bne.s   .notfx
        moveq   #0,d0
        bsr     flip_brush
        bra     redraw
.notfx: cmp.w   #M_FLIPY,d1
        bne.s   .notfy
        moveq   #1,d0
        bsr     flip_brush
        bra     redraw
.notfy: cmp.w   #M_ROTATE,d1
        bne.s   .notrot
        bsr     rotate_brush
        bra     redraw
.notrot:
        cmp.w   #M_DOUBLE,d1
        bne.s   .notdbl
        bsr     double_brush
        bne     beep_none
        bra     redraw
.notdbl:
        cmp.w   #M_HALVE,d1
        bne.s   .nothalf
        bsr     halve_brush
        bra     redraw
.nothalf:
        cmp.w   #M_DOT,d1
        bne.s   .notdot
        clr.w   brush_w
        bra     redraw
.notdot:
        cmp.w   #M_SWAP,d1                      ; the spare page
        bne.s   .notswap
        bsr     swap_page
        bra     redraw
.notswap:
        cmp.w   #M_OWNPAL,d1                    ; its colours
        bne.s   .notown
        bsr     to_own
        bra     redraw
.notown:
        cmp.w   #M_NOVAPAL,d1
        bne.s   .notnova
        clr.w   editing_colour
        clr.w   cycling
        bsr     to_novaos
        bra     redraw
.notnova:
        cmp.w   #M_EDITCOL,d1
        bne.s   .notedit
        eor.w   #1,editing_colour
        beq     redraw
        bsr     to_own
        bra     redraw
.notedit:
        cmp.w   #M_NEWCOL,d1
        bne.s   .notnew
        bsr     new_colour
        bne     beep_none
        bra     redraw
.notnew:
        cmp.w   #M_RANGE,d1
        bne.s   .notrange
        bsr     add_range
        bne     beep_none
        move.l  #txt_ranged,msg
        bra     redraw
.notrange:
        cmp.w   #M_CYCLE,d1
        bne.s   .notcycle
        eor.w   #1,cycling
        bsr     reset_phases
        bra     redraw
.notcycle:
        cmp.w   #M_NORANGES,d1
        bne.s   .notnone
        bsr     clear_ranges
        bra     redraw
.notnone:
        cmp.w   #M_GRID,d1
        bne.s   .notgrid
        tst.w   grid
        seq     d0
        and.w   grid_step,d0
        move.w  d0,grid
        bra     redraw
.notgrid:
        cmp.w   #M_MIRROR,d1
        bne.s   .notmirror
        eor.w   #1,mirror
        bra     redraw
.notmirror:
        cmp.w   #M_MAGNIFY,d1
        bne.s   .notmag
        bsr     toggle_magnify
        bra     redraw
.notmag:
        cmp.w   #M_TOSPARE,d1
        bne.s   .bar
        bsr     to_spare
        move.l  #txt_copied,msg
        bra     redraw
.bar:
        cmp.w   #M_SAVE,d1
        bne.s   .notsave
        tst.b   keep                            ; no file: its name asked
        beq.s   .saveas
        lea     keep,a0
        bsr     save_picture
        bne     redraw
        bra     saved
.notsave:
        cmp.w   #M_SAVEAS,d1
        bne.s   .notsaveas
.saveas:
        moveq   #B_SAVE,d0
        bra     open_bar
.notsaveas:
        cmp.w   #M_EXPORT,d1
        bne.s   .notexport
        moveq   #B_EXPORT,d0
        bra     open_bar
.notexport:
        move.w  d1,d0                           ; Print's: how
        sub.w   #M_PRINT,d0
        cmp.w   #3,d0
        bhi.s   .notprint
        move.w  d0,print_mode
        bra     print_picture
.notprint:
        cmp.w   #M_OPEN,d1
        bne.s   .notopen
        move.w  #A_OPEN,d0
        bra.s   .ask
.notopen:
        cmp.w   #M_WHOLE,d1
        beq     whole_view
        cmp.w   #M_ZOOMIN,d1
        beq     zoom_in
        cmp.w   #M_ZOOMOUT,d1
        beq     zoom_out
        cmp.w   #M_CLEAR,d1
        bne.s   .notclear
        bsr     begin_edit                      ; all see-through
        moveq   #0,d0
        move.w  pw,d0
        mulu.w  ph,d0
        move.l  pic,a0
.clear: clr.b   (a0)+
        subq.l  #1,d0
        bne.s   .clear
        bra     redraw
.notclear:
        sub.w   #M_NEW1,d1                      ; New: a picture or a sprite
        cmp.w   #4,d1
        bhi     none
        move.w  d1,pending
        move.w  #A_NEW,d0
.ask:   move.w  d0,after                        ; changes: asked about first
        tst.w   modified
        bne.s   .asking
        bra     do_after
.asking:
        move.w  #1,asking
        bra     redraw

; ── The file sheet (files.s): a file chosen ─────────────────────────────────

; The sheet opened for D0 (B_SAVE, B_OPEN, B_EXPORT), at the picture's file (none: untitled.n68i
; at the drive's top; exported: its name with .png)
open_bar:
        move.w  d0,d1
        clr.l   msg
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        lea     txt_untitled,a0
.file:  lea     new_path,a1
        bsr     copy
        lea     kinds_pic,a1
        lea     txt_t_saveas,a2
        moveq   #FS_SAVE,d0
        cmp.w   #B_OPEN,d1
        bne.s   .save
        moveq   #FS_OPEN,d0
        lea     txt_t_open,a2
        lea     kinds_open,a1                   ; (opened: the Atari ST's and the Amiga's too)
.save:  cmp.w   #B_EXPORT,d1
        bne.s   .start
        movem.l d0/a1,-(sp)
        lea     new_path,a0
        bsr     ext_at                          ; → A0 its . (or its end)
        move.l  a0,a1
        lea     txt_dotpng,a0
        bsr     copy
        movem.l (sp)+,d0/a1
        lea     kinds_png,a1
        lea     txt_t_export,a2
.start: lea     new_path,a0
        bsr     fs_start
        bra     redraw

; The sheet's file chosen (A0, D1 what for): opened, saved (its file now) or exported
fs_chosen:
        lea     new_path,a1
        bsr     copy
        cmp.w   #B_OPEN,d1
        beq.s   .open
        cmp.w   #B_EXPORT,d1
        beq.s   .export
        lea     new_path,a0
        bsr     save_picture
        bne     redraw
        lea     new_path,a0
        lea     keep,a1
        bsr     copy
        move.l  #txt_saved,msg
        tst.w   after                           ; saved as it was to be closed, or replaced
        bne     do_after
        bra     saved
.export:
        lea     new_path,a0
        bsr     export_png
        bne     redraw
        move.l  #txt_exported,msg
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.open:  lea     new_path,a0
        bsr     open_path                       ; (not: load_picture said why)
        bra     redraw

; The sheet cancelled: what was to be done after it neither
fs_cancelled:
        clr.w   after
        bra     redraw

; ── Files ───────────────────────────────────────────────────────────────────

; The .n68i A0 read as the picture: a byte a pixel, its frames under each other, each colour the
; same of NovaOS's or the nearest in its cube → Z set if it was (Z clear: msg says why)
load_picture:
        movem.l d1-d7/a0-a3,-(sp)
        move.l  a0,load_path
        clr.w   frame                           ; (read into the sheet's start)
        move.l  sheet,pic
        clr.w   playing
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        move.l  a0,HOST+HOST_ARG0               ; the Atari ST's or the Amiga's: a PNG of it (HOST_PICREAD)
        move.l  a1,HOST+HOST_ARG1
        move.l  #SHEET_MAX+PIC_HEAD,HOST+HOST_ARG2 ; (no more than the sheet holds: an animation of more, its frames smaller)
        move.l  #PIC_FIT,HOST+HOST_ARG3         ; (an .n68i of its own palette, if it has one, an animation's frames all
                                                ; in it; made smaller to fit)
        move.l  #HOST_PICREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #ERR_NOT_PICTURE,d0
        bne.s   .read
        rom     ROM_LOAD
.read:
        move.l  #txt_cannotopen,msg
        cmp.l   #IMG_PALETTE,d0
        blt     .no
        move.l  d0,d7                           ; its length
        move.l  fbuf,a2
        cmp.l   #$89504E47,(a2)                 ; \x89 P N G
        beq     .png
        cmp.l   #"N68I",IMG_MAGIC(a2)
        bne     .no
        move.l  #txt_notindexed,msg
        cmp.w   #IMGF_INDEXED,IMG_FORMAT(a2)
        bne     .no
        move.l  #txt_toolarge,msg
        moveq   #0,d1
        move.w  IMG_W(a2),d1                    ; its width …
        beq     .no
        cmp.l   #PIC_MAXW,d1
        bhi     .no
        moveq   #0,d2
        move.w  IMG_FRAMES(a2),d2
        bne.s   .frames
        moveq   #1,d2
.frames:
        cmp.w   #PIC_MAXH,IMG_H(a2)             ; … a frame's height …
        bhi     .no
        moveq   #0,d3
        move.w  IMG_H(a2),d3
        mulu.l  d2,d3                           ; … all its frames'
        beq     .no
        cmp.l   #ROWS_MAX,d3
        bhi     .no
        move.l  d1,d4
        mulu.l  d3,d4                           ; its pixels
        cmp.l   #SHEET_MAX,d4
        bhi     .no
        move.l  IMG_DATA(a2),d5
        add.l   d4,d5
        move.l  #txt_cannotopen,msg
        cmp.l   d7,d5
        bhi     .no
        bsr     palette_is_novaos               ; NovaOS's colours: each the same, or the nearest
        bne.s   .ownmap
        moveq   #0,d6                           ; its colours → NovaOS's: colour_map
        lea     colour_map,a3
.map:   move.l  d6,d0
        bsr     map_colour
        move.b  d0,(a3)+
        addq.l  #1,d6
        cmp.l   #256,d6
        blo.s   .map
        bra.s   .mapped
.ownmap:
        moveq   #0,d6                           ; its own: kept as they are
        lea     colour_map,a3
.idmap: move.b  d6,(a3)+
        addq.l  #1,d6
        cmp.l   #256,d6
        blo.s   .idmap
.mapped:
        move.w  d1,pw
        move.w  d3,ph
        move.w  d2,frames
        clr.w   sheet_cols
        bsr     parts                           ; (the first frame shown: the sheet's start)
        move.l  fbuf,a0                         ; its pixels, in NovaOS's colours
        add.l   IMG_DATA(a2),a0
        move.l  pic,a1
        lea     colour_map,a3
        moveq   #0,d0
.pixel: move.b  (a0)+,d0
        move.b  (a3,d0.w),(a1)+
        subq.l  #1,d4
        bne.s   .pixel
        bsr     picture_new
        bsr     palette_is_novaos               ; its colours: NovaOS's, or its own (and its ranges)
        bne.s   .own
        bsr     novaos_palette
        bra.s   .colours
.own:   bsr     take_palette
.colours:
        bsr     fit_told
        moveq   #0,d0
        bra     .done
.png:   move.l  #txt_toolarge,msg               ; a PNG: its size (IHDR's) first
        cmp.l   #PIC_MAXW,16(a2)
        bhi.s   .no
        cmp.l   #PIC_MAXH,20(a2)
        bhi.s   .no
        move.l  #txt_cannotopen,msg
        move.l  a2,a0
        move.l  d7,d0
        move.l  pic,a1
        bsr     png_decode
        tst.l   d0
        bmi.s   .no
        move.w  d0,ph
        swap    d0
        move.w  d0,pw
        move.w  #1,frames
        clr.w   sheet_cols
        move.l  load_path,a0                    ; frames, if its name says (hero_W32_H48_B8.png)
        bsr     name_frames
        bsr     parts
        bsr     picture_new
        bsr     novaos_palette
        bsr     fit_told
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a3
        rts

; The picture load_path has been read: nothing to say of it (msg), or that the file's picture is larger than the
; sheet and the host made it smaller (the file's own size: the start of the PNG the host makes of it as it is)
fit_told:
        movem.l d0/a0,-(sp)
        clr.l   msg
        move.l  fbuf,a0
        clr.l   (a0)
        move.l  load_path,HOST+HOST_ARG0
        move.l  a0,HOST+HOST_ARG1
        move.l  #32,HOST+HOST_ARG2
        clr.l   HOST+HOST_ARG3
        move.l  #HOST_PICREAD,HOST+HOST_CMD
        cmp.l   #24,HOST+HOST_RESULT
        blt.s   .done
        cmp.l   #$89504E47,(a0)
        bne.s   .done
        cmp.l   #PIC_MAXW,16(a0)
        bhi.s   .smaller
        cmp.l   #PIC_MAXH,20(a0)
        bls.s   .done
.smaller:
        move.l  #txt_smaller,msg
.done:  movem.l (sp)+,d0/a0
        rts

; Z set if the .n68i in fbuf has NovaOS's colours: all 256, from 0, those that stay as they are
; whatever the look the same as NovaOS's (from FIXED on: the icons' and the cube)
palette_is_novaos:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  fbuf,a0
        tst.w   IMG_FIRST(a0)
        bne.s   .done
        cmp.w   #256,IMG_COLOURS(a0)
        bne.s   .done
        lea     IMG_PALETTE+(FIXED*4)(a0),a0
        lea     VID+VID_PALETTE+(FIXED*4),a1
        move.w  #255-FIXED,d0
.cmp:   move.l  (a0)+,d1
        move.l  (a1)+,d2
        eor.l   d1,d2
        and.l   #$FFFFFF,d2
        dbne    d0,.cmp
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The .n68i in fbuf's own colours (255 at most) and its ranges (a CRNG block after its palette)
take_palette:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  fbuf,a0
        lea     pal,a1
        move.w  #255,d0
.clr:   clr.l   (a1)+
        dbf     d0,.clr
        moveq   #0,d0
        move.w  IMG_FIRST(a0),d0
        moveq   #0,d1
        move.w  IMG_COLOURS(a0),d1
        lea     pal,a1
        lea     IMG_PALETTE(a0),a0
        move.l  d0,d2
        add.l   d1,d2
        subq.l  #1,d2
        cmp.l   #255,d2
        bls.s   .n
        move.l  #255,d2
.n:     move.w  d2,pal_n
        bra.s   .test
.col:   cmp.w   #256,d0
        bhs.s   .test
        move.l  (a0)+,d3
        and.l   #$FFFFFF,d3
        move.l  d3,(a1,d0.w*4)
        addq.w  #1,d0
.test:  subq.l  #1,d1
        bpl.s   .col
        clr.l   pal
        move.w  #1,own_pal
        bsr     clear_ranges
        move.l  fbuf,a1                         ; its ranges: "CRNG", how many, low.b, high.b, rate.w,
        move.l  a1,d0                           ;   flags.w each (before its pixels)
        add.l   IMG_DATA(a1),d0
        subq.l  #6,d0
        cmp.l   a0,d0
        blo.s   .done
        cmp.l   #"CRNG",(a0)+
        bne.s   .done
        move.w  (a0)+,d1
        cmp.w   #CYCLES,d1
        bls.s   .count
        moveq   #CYCLES,d1
.count: lea     ranges,a1
        bra.s   .rtest
.range: moveq   #0,d0
        move.b  (a0)+,d0
        move.w  d0,(a1)+
        move.b  (a0)+,d0
        move.w  d0,(a1)+
        move.w  (a0)+,(a1)+
        move.w  (a0)+,(a1)+
.rtest: dbf     d1,.range
        bsr     reset_phases
.done:  move.w  pal_n,d0                        ; (the colours chosen: among its own)
        cmp.w   colour,d0
        bhs.s   .chosen
        move.w  #1,colour
.chosen:
        cmp.w   prev_colour,d0
        bhs.s   .prev
        move.w  #1,prev_colour
.prev:  bsr     make_map
        movem.l (sp)+,d0-d3/a0-a1
        rts

; Colour D0 of the picture in fbuf → D0, NovaOS's: the same one if it has that colour there, or
; the nearest in its cube; 0 and see-through ones 0
map_colour:
        movem.l d1-d5/a0,-(sp)
        tst.l   d0
        beq     .done
        move.l  fbuf,a0
        move.l  d0,d1
        moveq   #0,d2
        move.w  IMG_FIRST(a0),d2
        sub.l   d2,d1                           ; its place in the palette
        bmi     .own
        moveq   #0,d2
        move.w  IMG_COLOURS(a0),d2
        cmp.l   d2,d1
        bhs     .own
        lsl.l   #2,d1
        move.l  IMG_PALETTE(a0,d1.l),d1         ; $AARRGGBB
        move.l  d1,d2
        rol.l   #8,d2
        tst.b   d2                              ; see-through
        beq     .clear
        cmp.l   #C_INK,d0                       ; NovaOS has it there, as it stays whatever the
        beq.s   .there                          ; look: itself
        cmp.l   #FIXED,d0
        blo.s   .near
.there: lea     VID+VID_PALETTE,a0
        move.l  d0,d2
        lsl.l   #2,d2
        move.l  (a0,d2.l),d2
        eor.l   d1,d2
        and.l   #$FFFFFF,d2
        beq.s   .done
.near:  bsr     nearest                         ; else the same elsewhere, or the nearest in the cube
        bra.s   .done
.own:   cmp.l   #2,d0                           ; not in its palette: NovaOS's own
        bhs.s   .done
.clear: moveq   #0,d0
.done:  movem.l (sp)+,d1-d5/a0
        rts

; ── The scrap: a picture copied, for another app or another picture ─────────

; The brush, or if none is taken the picture (the frame shown), as the picture on the scrap: an .n68i
; with its palette, its own or NovaOS's
scrap_copy:
        bsr     settle
        movem.l d1-d7/a0-a3,-(sp)
        move.l  brush,a2
        move.w  brush_w,d2
        move.w  brush_h,d3
        move.l  #txt_brushcopied,a3
        tst.w   d2
        bne.s   .taken
        move.l  pic,a2
        move.w  pw,d2
        move.w  ph,d3
        move.l  #txt_piccopied,a3
.taken: move.l  fbuf,a1                         ; its head
        move.l  #"N68I",(a1)+
        move.w  #1,(a1)+
        move.w  #IMGF_INDEXED,(a1)+
        move.w  d2,(a1)+
        move.w  d3,(a1)+
        move.w  #1,(a1)+
        clr.l   (a1)+                           ; (no planes; its palette from 0)
        bsr     saved_colours                   ; → D5 its colours, D6 where its pixels start
        move.w  d5,(a1)+
        move.l  d6,(a1)+
        mulu.w  d3,d2                           ; D2 its pixels
        move.l  d2,(a1)+
        move.l  d2,(a1)+
        bsr     put_colours
        move.l  d2,d0
.px:    move.b  (a2)+,(a1)+
        subq.l  #1,d0
        bne.s   .px
        move.l  a1,d4
        sub.l   fbuf,d4
        lea     txt_scrap,a0
        bsr     write_file
        beq.s   .copied
        bsr     beep
        move.l  #txt_notcopied,a3
        bra.s   .said
.copied:
        clr.l   HOST+HOST_ARG0                  ; (the text copied before it is not what Cmd+V means now)
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
.said:  move.l  a3,msg
        movem.l (sp)+,d1-d7/a0-a3
        bra     redraw

; The scrap's picture as the brush, the pencil to draw with it: in NovaOS's colours, or in the
; picture's own (each the nearest of them)
scrap_paste:
        bsr     settle
        movem.l d1-d7/a0-a3,-(sp)
        lea     txt_scrap,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        move.l  #txt_nothing,msg
        move.l  d0,d7                           ; D7 its bytes
        cmp.l   #IMG_PALETTE,d7
        blt     .no
        move.l  fbuf,a2
        cmp.l   #"N68I",IMG_MAGIC(a2)
        bne     .no
        cmp.w   #IMGF_INDEXED,IMG_FORMAT(a2)
        bne     .no
        moveq   #0,d0                           ; (its palette and its pixels: all there)
        move.w  IMG_COLOURS(a2),d0
        lsl.l   #2,d0
        add.l   #IMG_PALETTE,d0
        cmp.l   d7,d0
        bhi     .no
        moveq   #0,d2                           ; D2 × D3
        move.w  IMG_W(a2),d2
        beq     .no
        moveq   #0,d3
        move.w  IMG_H(a2),d3
        beq     .no
        move.l  d2,d4                           ; D4 its pixels
        mulu.w  d3,d4
        move.l  IMG_DATA(a2),d0
        add.l   d4,d0
        bcs     .no
        cmp.l   d7,d0
        bhi     .no
        move.l  #txt_toolarge,msg
        cmp.w   #PIC_MAXW,d2
        bhi     .no
        cmp.w   #PIC_MAXH,d3
        bhi     .no
        move.w  d2,brush_w
        move.w  d3,brush_h
        lea     colour_map,a3                   ; each of its colours → the picture's
        moveq   #0,d6
.map:   move.l  d6,d0
        tst.w   own_pal
        bne.s   .own
        bsr     map_colour
        bra.s   .mapped
.own:   bsr     own_colour
.mapped:
        move.b  d0,(a3)+
        addq.l  #1,d6
        cmp.l   #256,d6
        blo.s   .map
        move.l  a2,a0
        add.l   IMG_DATA(a2),a0
        move.l  brush,a1
        lea     colour_map,a3
        moveq   #0,d0
.px:    move.b  (a0)+,d0
        move.b  (a3,d0.w),(a1)+
        subq.l  #1,d4
        bne.s   .px
        move.w  #T_PENCIL,tool
        move.l  #txt_pasted,msg
        movem.l (sp)+,d1-d7/a0-a3
        bra     redraw
.no:    movem.l (sp)+,d1-d7/a0-a3
        bra     beep_none

; Colour D0 of the picture in fbuf → D0 the nearest of the picture's own colours (0, and a
; see-through one: 0)
own_colour:
        movem.l d1-d7/a0-a1,-(sp)
        tst.l   d0
        beq     .done
        move.l  fbuf,a0
        moveq   #0,d2                           ; its place in the scrap's palette
        move.w  IMG_FIRST(a0),d2
        move.l  d0,d1
        sub.l   d2,d1
        bmi.s   .novaos
        moveq   #0,d2
        move.w  IMG_COLOURS(a0),d2
        cmp.l   d2,d1
        bhs.s   .novaos
        move.l  IMG_PALETTE(a0,d1.l*4),d1
        move.l  d1,d2
        rol.l   #8,d2
        tst.b   d2
        beq.s   .clear
        bra.s   .rgb
.novaos:                                        ; (not in it: NovaOS's)
        cmp.l   #2,d0
        blo.s   .clear
        lea     VID+VID_PALETTE,a1
        move.l  (a1,d0.l*4),d1
.rgb:   and.l   #$FFFFFF,d1
        lea     pal,a1
        cmp.w   pal_n,d0                        ; the same there: it
        bhi.s   .look
        cmp.l   (a1,d0.l*4),d1
        beq.s   .done
.look:  moveq   #0,d3
        move.b  d1,d3                           ; D3 blue, D2 green, D1 red
        lsr.l   #8,d1
        moveq   #0,d2
        move.b  d1,d2
        lsr.l   #8,d1
        moveq   #1,d0                           ; D0 the nearest, D7 how far; D6 each
        moveq   #-1,d7
        moveq   #1,d6
.each:  cmp.w   pal_n,d6
        bhi.s   .done
        move.l  (a1,d6.l*4),d4
        moveq   #0,d5
        move.b  d4,d5
        sub.w   d3,d5
        muls.w  d5,d5
        move.l  d5,a0                           ; A0 the sum
        lsr.l   #8,d4
        moveq   #0,d5
        move.b  d4,d5
        sub.w   d2,d5
        muls.w  d5,d5
        add.l   d5,a0
        lsr.l   #8,d4
        and.w   #$FF,d4
        sub.w   d1,d4
        muls.w  d4,d4
        add.l   d4,a0
        cmp.l   a0,d7
        bls.s   .next
        move.l  a0,d7
        move.l  d6,d0
.next:  addq.l  #1,d6
        bra.s   .each
.clear: moveq   #0,d0
.done:  movem.l (sp)+,d1-d7/a0-a1
        rts

; The picture saved as the file A0: a PNG if its name ends in .png, else a .n68i → Z set if it
; was (a beep, a message if not)
save_picture:
        movem.l d0/a0-a1,-(sp)
        bsr     ext_at                          ; → A0 at its .
        lea     txt_dotpng,a1
        bsr     same_name
        movem.l (sp)+,d0/a0-a1
        bne.s   save_n68i
        bsr     export_png
        bne.s   .done
        clr.w   modified
        move.l  #txt_saved,msg
.done:  rts

; The picture saved as the .n68i A0 (its palette NovaOS's) → Z set if it was (a beep, a message
; if not)
save_n68i:
        bsr     whole                           ; (all its frames, under each other)
        bsr     n68i_all
        sne     -(sp)
        bsr     parts
        tst.b   (sp)+
        rts
n68i_all:
        movem.l d1-d6/a0-a2,-(sp)
        move.l  a0,a2
        move.l  fbuf,a1                         ; its header
        move.l  #"N68I",(a1)+
        move.w  #1,(a1)+
        move.w  #IMGF_INDEXED,(a1)+
        move.w  pw,(a1)+
        moveq   #0,d0
        move.w  ph,d0
        move.w  frames,d1                       ; its frames, if they still share its height
        beq.s   .one
        divu.w  d1,d0
        swap    d0
        tst.w   d0
        beq.s   .shared
.one:   moveq   #1,d1
        move.w  ph,d0
        swap    d0
.shared:
        swap    d0
        move.w  d0,(a1)+                        ; a frame's height
        move.w  d1,(a1)+                        ; its frames
        clr.w   (a1)+                           ; (no planes)
        clr.w   (a1)+                           ; its palette from 0 …
        bsr     saved_colours                   ; … so many (D5), its pixels after them (D6)
        move.w  d5,(a1)+
        move.l  d6,(a1)+
        moveq   #0,d2
        move.w  pw,d2
        mulu.w  ph,d2
        move.l  d2,(a1)+                        ; its pixels' bytes
        moveq   #0,d3
        move.w  pw,d3
        mulu.w  d0,d3
        move.l  d3,(a1)+                        ; a frame's
        bsr     put_colours                     ; NovaOS's colours, or its own and its ranges
        move.l  pic,a0
        move.l  d2,d0
.cp:    move.b  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .cp
        move.l  a1,d4
        sub.l   fbuf,d4                         ; all of it
        move.l  a2,a0
        bsr     write_file
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d6/a0-a2
        rts

; → D5: the colours its palette has (NovaOS's 256, or its own and see-through), D6: where its
; pixels start (after them, and its ranges' CRNG)
saved_colours:
        movem.l d0/a0,-(sp)
        move.l  #256,d5
        move.l  #IMG_PALETTE+1024,d6
        tst.w   own_pal
        beq.s   .done
        moveq   #1,d5
        add.w   pal_n,d5
        bsr     range_count
        move.l  d0,d6
        mulu.w  #6,d6
        add.l   #IMG_PALETTE+6,d6
        move.l  d5,d0
        lsl.l   #2,d0
        add.l   d0,d6
        addq.l  #1,d6
        and.l   #-2,d6
.done:  movem.l (sp)+,d0/a0
        rts

; → D0: the ranges it has
range_count:
        movem.l d1-d2/a0,-(sp)
        moveq   #0,d0
        lea     ranges,a0
        moveq   #CYCLES-1,d1
.each:  move.w  (a0),d2                         ; (low below high: one)
        cmp.w   2(a0),d2
        bhs.s   .next
        addq.l  #1,d0
.next:  addq.l  #8,a0
        dbf     d1,.each
        movem.l (sp)+,d1-d2/a0
        rts

; Its colours at A1 (A1 after them): NovaOS's (put_palette), or its own (0 see-through) and a CRNG
; block of its ranges, to D6 from fbuf
put_colours:
        tst.w   own_pal
        beq     put_palette
        movem.l d0-d2/a0,-(sp)
        clr.l   (a1)+                           ; (see-through)
        lea     pal+4,a0
        moveq   #0,d1
        move.w  pal_n,d1
        bra.s   .test
.col:   move.l  (a0)+,d0
        or.l    #$FF000000,d0
        move.l  d0,(a1)+
.test:  subq.l  #1,d1
        bpl.s   .col
        move.l  #"CRNG",(a1)+
        bsr     range_count
        move.w  d0,(a1)+
        lea     ranges,a0
        moveq   #CYCLES-1,d1
.range: move.w  (a0),d0
        cmp.w   2(a0),d0
        bhs.s   .next
        move.b  1(a0),(a1)+
        move.b  3(a0),(a1)+
        move.w  4(a0),(a1)+
        move.w  6(a0),(a1)+
.next:  addq.l  #8,a0
        dbf     d1,.range
        move.l  fbuf,d0
        add.l   d6,d0
.pad:   cmp.l   d0,a1
        bhs.s   .done
        clr.b   (a1)+
        bra.s   .pad
.done:  movem.l (sp)+,d0-d2/a0
        rts

; NovaOS's 256 colours at A1 ($AARRGGBB, 0 and 1 see-through), A1 after them
put_palette:
        movem.l d0-d1/a0,-(sp)
        lea     VID+VID_PALETTE,a0
        moveq   #0,d1
.colour:
        move.l  (a0)+,d0
        or.l    #$FF000000,d0
        cmp.l   #2,d1
        bhs.s   .put
        moveq   #0,d0
.put:   move.l  d0,(a1)+
        addq.l  #1,d1
        cmp.l   #256,d1
        blo.s   .colour
        movem.l (sp)+,d0-d1/a0
        rts

; D4 bytes of fbuf written as the file A0 → Z set if they were
write_file:
        movem.l d1-d3/a0,-(sp)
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
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d1-d3/a0
        rts

; The picture exported as the PNG A0: 8 bits a pixel from NovaOS's palette, 0 see-through, its
; data stored in deflate's blocks without packing → Z set if it was
export_png:
        bsr     whole                           ; (all its frames, under each other)
        bsr     png_all
        sne     -(sp)
        bsr     parts
        tst.b   (sp)+
        rts
png_all:
        movem.l d1-d7/a0-a4,-(sp)
        move.l  a0,a4
        bsr     png_layout
        move.l  fbuf,a1
        lea     png_sig,a0
        moveq   #7,d0
.sig:   move.b  (a0)+,(a1)+
        dbf     d0,.sig
        move.l  #"IHDR",d0                      ; its size, 8 bits, a palette
        bsr     chunk_start
        moveq   #0,d0
        move.w  pngw_w,d0
        move.l  d0,(a1)+
        move.w  pngw_h,d0
        move.l  d0,(a1)+
        move.b  #8,(a1)+
        move.b  #3,(a1)+
        clr.b   (a1)+
        clr.b   (a1)+
        clr.b   (a1)+
        bsr     chunk_end
        move.l  #"PLTE",d0                      ; its colours (NovaOS's, or its own)
        bsr     chunk_start
        lea     pal,a0
        move.w  #255,d1
.pal:   move.l  (a0)+,d0
        swap    d0
        move.b  d0,(a1)+
        rol.l   #8,d0
        move.b  d0,(a1)+
        rol.l   #8,d0
        move.b  d0,(a1)+
        dbf     d1,.pal
        bsr     chunk_end
        move.l  #"tRNS",d0                      ; 0 see-through
        bsr     chunk_start
        clr.b   (a1)+
        bsr     chunk_end
        move.l  #"IDAT",d0                      ; the rows, each after a 0 (no filter)
        bsr     chunk_start
        move.b  #$78,(a1)+
        move.b  #$01,(a1)+
        moveq   #0,d6                           ; all the bytes: (1 + width) · height
        move.w  pngw_w,d6
        addq.l  #1,d6
        mulu.w  pngw_h,d6
        moveq   #1,d4                           ; Adler-32: its two sums
        moveq   #0,d5
        moveq   #0,d7                           ; (left in this block)
        moveq   #0,d3                           ; the row
.row:   moveq   #0,d0                           ; its filter
        bsr     .byte
        moveq   #0,d1                           ; its band of frames, its row in them
        move.w  d3,d1
        divu.w  pngw_fh,d1
        moveq   #0,d0
        move.w  d1,d0
        mulu.w  pngw_cols,d0
        move.l  d0,a3                           ; (the band's first frame)
        swap    d1
        and.l   #$FFFF,d1
        mulu.w  pw,d1
        move.l  d1,a0                           ; (that row in a frame)
        move.w  pngw_cols,-(sp)                  ; (the frames across left)
.cell:  moveq   #0,d2
        move.w  pw,d2
        subq.l  #1,d2
        cmpa.w  pngw_frames,a3                   ; (past the last: see-through)
        bhs.s   .empty
        move.l  a3,d1
        mulu.w  pngw_fh,d1
        mulu.w  pw,d1
        add.l   a0,d1
        move.l  pic,a2
        add.l   d1,a2
.pixel: move.b  (a2)+,d0
        bsr     .byte
        dbf     d2,.pixel
        bra.s   .next
.empty: moveq   #0,d0
        bsr     .byte
        dbf     d2,.empty
.next:  addq.l  #1,a3
        subq.w  #1,(sp)
        bne.s   .cell
        addq.l  #2,sp
        addq.w  #1,d3
        cmp.w   pngw_h,d3
        blo     .row
        move.l  d5,d0                           ; the sums, high one first
        swap    d0
        move.w  d4,d0
        move.l  d0,d1
        rol.l   #8,d1
        move.b  d1,(a1)+
        rol.l   #8,d1
        move.b  d1,(a1)+
        rol.l   #8,d1
        move.b  d1,(a1)+
        rol.l   #8,d1
        move.b  d1,(a1)+
        bsr     chunk_end
        move.l  #"IEND",d0
        bsr     chunk_start
        bsr     chunk_end
        move.l  a1,d4
        sub.l   fbuf,d4
        move.l  a4,a0
        bsr     write_file
        beq.s   .done
        bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        rts
; The byte D0 into the stored blocks (a block's header first when one is full), and the sums
.byte:  tst.l   d7
        bne.s   .room
        move.l  d6,d7                           ; a new block: at most 65535 bytes
        cmp.l   #65535,d7
        bls.s   .last
        move.l  #65535,d7
        clr.b   (a1)+
        bra.s   .len
.last:  move.b  #1,(a1)+                        ; (the last)
.len:   move.b  d7,(a1)+                        ; its length, low byte first, and its complement
        move.w  d7,d1
        lsr.w   #8,d1
        move.b  d1,(a1)+
        move.w  d7,d1
        not.w   d1
        move.b  d1,(a1)+
        lsr.w   #8,d1
        move.b  d1,(a1)+
.room:  move.b  d0,(a1)+
        subq.l  #1,d7
        subq.l  #1,d6
        and.l   #$FF,d0
        add.l   d0,d4
        cmp.l   #65521,d4
        blo.s   .s1
        sub.l   #65521,d4
.s1:    add.l   d4,d5
        cmp.l   #65521,d5
        blo.s   .s2
        sub.l   #65521,d5
.s2:    rts

; The PNG's layout, the picture all its frames (whole): its frames side by side, as many across as
; the sheet they were cut from had (sheet_cols), else under each other → pngw_w, pngw_h, pngw_fh (a
; frame's height), pngw_cols, pngw_frames (frames that do not share its height: one picture)
png_layout:
        movem.l d0-d2,-(sp)
        moveq   #0,d1
        move.w  frames,d1
        bne.s   .some
        moveq   #1,d1
.some:  moveq   #0,d0
        move.w  ph,d0
        divu.w  d1,d0                           ; a frame's height, if they share it
        swap    d0
        tst.w   d0
        beq.s   .shared
        moveq   #1,d1
        move.w  ph,d0
        swap    d0
.shared:
        swap    d0
        move.w  d0,pngw_fh
        move.w  d1,pngw_frames
        moveq   #1,d2                           ; across: as the sheet had them, no more than there are
        cmp.w   #1,d1
        bls.s   .across
        move.w  sheet_cols,d2
        bne.s   .cols
        moveq   #1,d2
.cols:  cmp.w   d1,d2
        bls.s   .across
        move.w  d1,d2
.across:
        move.w  d2,pngw_cols
        move.w  d2,d0
        mulu.w  pw,d0
        move.w  d0,pngw_w
        move.w  d1,d0                           ; its bands: as many as they fill
        add.w   d2,d0
        subq.w  #1,d0
        and.l   #$FFFF,d0
        divu.w  d2,d0
        mulu.w  pngw_fh,d0
        move.w  d0,pngw_h
        movem.l (sp)+,d0-d2
        rts

; A PNG chunk of the kind D0 started at A1: its length to come, its kind
chunk_start:
        move.l  a1,chunk_at
        clr.l   (a1)+
        move.l  d0,(a1)+
        rts

; The chunk at chunk_at ended at A1: its length, and its CRC after it
chunk_end:
        movem.l d0-d3/a0/a2,-(sp)
        move.l  chunk_at,a0
        move.l  a1,d0
        sub.l   a0,d0
        subq.l  #8,d0
        move.l  d0,(a0)+                        ; its length
        addq.l  #4,d0                           ; the CRC: of its kind and its data
        moveq   #-1,d1
        lea     crc_table,a2
.byte:  move.b  (a0)+,d2
        eor.b   d1,d2
        and.w   #$FF,d2
        lsl.w   #2,d2
        lsr.l   #8,d1
        move.l  (a2,d2.w),d3
        eor.l   d3,d1
        subq.l  #1,d0
        bne.s   .byte
        not.l   d1
        move.l  d1,(a1)+
        movem.l (sp)+,d0-d3/a0/a2
        rts

; Z set if the file A0 is there
exists: movem.l d0-d1,-(sp)
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d1
        rom     ROM_CLOSE
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1
        rts

; The CRC-32 table (the polynomial $EDB88320)
make_crc_table:
        movem.l d0-d2/a0,-(sp)
        lea     crc_table,a0
        moveq   #0,d0
.entry: move.l  d0,d1
        moveq   #7,d2
.bit:   lsr.l   #1,d1
        bcc.s   .even
        eor.l   #$EDB88320,d1
.even:  dbf     d2,.bit
        move.l  d1,(a0)+
        addq.l  #1,d0
        cmp.l   #256,d0
        blo.s   .entry
        movem.l (sp)+,d0-d2/a0
        rts

; ── Small things ───────────────────────────────────────────────────────────

; Print: the picture on the machine's printer as its dots, 72 an inch either way (ESC * 5), a band
; of 8 rows a line. Black and white: each colour's lightness dithered (4 × 4, ordered); colour (as
; a colour ribbon prints it, ESC r): each band printed four times, yellow, magenta, cyan and black,
; each ink's amount (its CMY, the black under them taken out as K) dithered, the pattern shifted for
; each. Its size its own (every second pixel … if wider than the line), or the full page: as large
; as the line and the page let it, either way. Its name bold above it; the printout opened in the
; Printer. Sideways (the Printer's Landscape) the line is 10 inches, the page 7.5 under the name.
; On a laser printer it is printed in the printer's own dots, 300 an inch, as large as it is on pins
; (laser_picture); in colour on a colour laser printer's four toners, and on one with black alone in
; black and white, whichever was asked for: its greys the picture's own.
; print_mode: bit 0 colour, bit 1 the full page
print_picture:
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
        bsr     whole                           ; (all its frames, under each other)
        bsr     print_all
        bra     parts
print_all:
        movem.l d1-d7/a0-a5,-(sp)
        move.w  print_mode,d0                   ; how it is printed here: in colour? On a laser printer?
        and.w   #1,d0
        move.w  d0,in_colour
        clr.w   laser
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .head
        btst    #6,d0
        beq.s   .head
        move.w  #1,laser
        btst    #5,d0                           ; (one with black alone: black and white)
        bne.s   .head
        clr.w   in_colour
.head:  lea     pal,a0                          ; each colour's inks: yellow, magenta, cyan, black
        lea     inks,a1
        moveq   #0,d7
.ink:   move.l  (a0)+,d0
        clr.l   (a1)
        tst.w   d7
        beq     .nexti                          ; (0: see-through, none)
        moveq   #0,d4                           ; B, G, R
        move.b  d0,d4
        lsr.l   #8,d0
        moveq   #0,d5
        move.b  d0,d5
        lsr.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        tst.w   in_colour
        bne.s   .cmyk
        mulu.w  #77,d1                          ; black and white: 255 − its lightness
        mulu.w  #150,d5
        mulu.w  #29,d4
        add.l   d5,d1
        add.l   d4,d1
        lsr.l   #8,d1
        not.b   d1
        move.b  d1,3(a1)
        bra.s   .nexti
.cmyk:  not.b   d1                              ; C, M, Y; the least of them black
        not.b   d5
        not.b   d4
        move.b  d1,d0
        cmp.b   d5,d0
        bls.s   .k1
        move.b  d5,d0
.k1:    cmp.b   d4,d0
        bls.s   .k2
        move.b  d4,d0
.k2:    sub.b   d0,d1
        sub.b   d0,d5
        sub.b   d0,d4
        move.b  d4,(a1)
        move.b  d5,1(a1)
        move.b  d1,2(a1)
        move.b  d0,3(a1)
.nexti: addq.l  #4,a1
        addq.w  #1,d7
        cmp.w   #256,d7
        blo     .ink
        move.l  #PRN_W,prn_w                    ; the line and the page: upright, or sideways
        move.l  #FULL_H,full_h
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .upright
        btst    #4,d0
        beq.s   .upright
        move.l  #LAND_W,prn_w
        move.l  #LAND_H,full_h
.upright:
        moveq   #0,d4                           ; its size printed, and the step through it (16.16)
        move.w  pw,d4
        moveq   #0,d5
        move.w  ph,d5
        btst    #1,print_mode+1
        bne.s   .full
        move.l  d4,d0                           ; its own: every pixel, or every second …
        subq.l  #1,d0
        divu.w  prn_w+2,d0
        addq.w  #1,d0
        and.l   #$FFFF,d0
        move.l  d4,d1
        divu.w  d0,d1
        and.l   #$FFFF,d1
        move.l  d1,out_w
        move.l  d5,d1
        divu.w  d0,d1
        and.l   #$FFFF,d1
        move.l  d1,out_h
        swap    d0
        clr.w   d0
        move.l  d0,pstep
        bra.s   .sized
.full:  move.l  d4,d0                           ; the full page: the line's width, or the page's height
        mulu.w  full_h+2,d0
        move.l  d5,d1
        mulu.w  prn_w+2,d1
        cmp.l   d1,d0
        blo.s   .tall
        move.l  prn_w,out_w
        move.l  d4,d0
        swap    d0
        divu.l  prn_w,d0
        move.l  d0,pstep
        move.l  d5,d1
        swap    d1
        divu.l  d0,d1
        move.l  d1,out_h
        bra.s   .sized
.tall:  move.l  full_h,out_h
        move.l  d5,d0
        swap    d0
        divu.l  full_h,d0
        move.l  d0,pstep
        move.l  d4,d1
        swap    d1
        divu.l  d0,d1
        cmp.l   prn_w,d1
        bls.s   .wok
        move.l  prn_w,d1
.wok:   move.l  d1,out_w
.sized: move.l  fbuf,a1                         ; its name, bold, above it
        lea     prn_head,a0
        bsr     copy
        bsr     print_name                      ; → A0
        bsr     copy
        lea     prn_title,a0
        bsr     copy
        tst.w   laser                           ; a laser printer: in its own dots
        beq.s   .pins
        bsr     laser_picture                   ; (→ A1: all of it sent)
        bra     .bands
.pins:  moveq   #0,d3                           ; the band's first row
.band:  cmp.l   out_h,d3
        bhs     .bands
        lea     rowptr,a2                       ; its 8 rows' pixels (0: below the picture)
        moveq   #0,d1
.rp:    move.l  d3,d0
        add.l   d1,d0
        cmp.l   out_h,d0
        bhs.s   .rpnone
        mulu.l  pstep,d0
        clr.w   d0
        swap    d0
        mulu.w  pw,d0
        add.l   pic,d0
        move.l  d0,(a2)+
        bra.s   .rpn
.rpnone:
        clr.l   (a2)+
.rpn:   addq.w  #1,d1
        cmp.w   #8,d1
        blo.s   .rp
        moveq   #0,d6                           ; its passes: an ink each (black and white: black)
        tst.w   in_colour
        bne.s   .pass
        moveq   #3,d6
.pass:  move.l  a1,a5                           ; (where it starts: an empty one not sent)
        tst.w   in_colour
        beq.s   .nor
        move.b  #27,(a1)+                       ; ESC r: the ink
        move.b  #'r',(a1)+
        lea     ribbon,a0
        move.b  (a0,d6.w),(a1)+
.nor:   lea     prn_band,a0                     ; ESC * 5 and its columns
        bsr     copy
        move.l  out_w,d0
        move.b  d0,(a1)+
        lsr.w   #8,d0
        move.b  d0,(a1)+
        clr.w   any
        moveq   #0,d2                           ; the column
        sub.l   a4,a4                           ; (its x in the picture, 16.16)
.col:   cmp.l   out_w,d2
        bhs     .colsdone
        move.l  a4,d7
        clr.w   d7
        swap    d7
        move.l  d7,a3
        moveq   #0,d0                           ; its 8 pins, the top bit 7
        moveq   #0,d1
        lea     rowptr,a2
.row:   move.l  (a2)+,d4
        beq.s   .blank
        move.l  d4,a0
        moveq   #0,d4
        move.b  (a0,a3.l),d4                    ; its colour …
        lsl.w   #2,d4
        add.w   d6,d4
        lea     inks,a0
        moveq   #0,d5
        move.b  (a0,d4.w),d5                    ; … its ink's amount …
        beq.s   .blank
        move.l  d1,d4                           ; … over its threshold: a dot
        add.w   d6,d4
        add.w   d6,d4
        and.w   #3,d4
        lsl.w   #2,d4
        move.l  d2,d7
        add.w   d6,d7
        and.w   #3,d7
        add.w   d7,d4
        lea     bayer,a0
        moveq   #0,d7
        move.b  (a0,d4.w),d7
        cmp.w   d7,d5
        bls.s   .blank
        moveq   #7,d7
        sub.w   d1,d7
        bset    d7,d0
.blank: addq.w  #1,d1
        cmp.w   #8,d1
        blo.s   .row
        move.b  d0,(a1)+
        beq.s   .nodot
        move.w  #1,any
.nodot: addq.l  #1,d2
        add.l   pstep,a4
        bra     .col
.colsdone:
        tst.w   any
        bne.s   .sent
        move.l  a5,a1                           ; (nothing: not sent)
        bra.s   .passed
.sent:  move.b  #13,(a1)+
.passed:
        addq.w  #1,d6
        cmp.w   #4,d6
        blo     .pass
        move.b  #10,(a1)+
        addq.l  #8,d3
        bra     .band
.bands: lea     prn_tail,a0
        bsr     copy
        move.l  fbuf,HOST+HOST_ARG0
        move.l  a1,d0
        sub.l   fbuf,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        bsr     print_name
        move.l  a0,HOST+HOST_ARG0               ; printed under its name
        move.l  #prn_path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi.s   .none
        lea     prn_path,a0                     ; its .prn beside the PDF: opened, in the Printer
.end:   tst.b   (a0)+
        bne.s   .end
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        movem.l (sp)+,d1-d7/a0-a5
        lea     prn_path,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts
.none:  movem.l (sp)+,d1-d7/a0-a5
        bra     redraw

; The picture on a laser printer: in the printer's own dots, 300 an inch (ESC * 30, a band of 8 rows of
; them, the paper on with ESC + 8), as large as on pins: 25 dots for 6 of theirs, so a pixel of the
; picture is about four dots wide and its colour an even pattern of them (8 × 8, ordered) where pins
; strike a square for each. In colour (a colour laser printer's toners, ESC r): each band four times,
; yellow, magenta, cyan and black, a dot of each where the colour's amount of it is over the place's
; threshold — black's thresholds the other way round, so its dots fall where the colours' do not (on
; them they would hide them, and the colour be pale). A toner none of the picture's colours takes is
; left out, and a row of the picture without it. A1 = the name's end in fbuf → A1 = fbuf (all sent).
; In fbuf: what is sent (16 KB), each column's pixel, the toners' amounts for each colour (of 64),
; each colour's toners and each of the picture's rows' toners
LP_COLMAP       equ     $4000
LP_AMT          equ     $6000
LP_CMASK        equ     $6400
LP_ROWS         equ     $6800
LP_SEND         equ     4000                    ; (sent when there is this much: a band is 12 KB at most)
laser_picture:
        movem.l d0-d7/a0/a2-a5,-(sp)
        bsr     lp_send                         ; (the name)
        move.l  out_w,d0                        ; its columns and rows of dots …
        mulu.w  #25,d0
        divu.l  #6,d0
        move.l  d0,lp_w
        move.l  out_h,d0
        mulu.w  #25,d0
        divu.l  #6,d0
        move.l  d0,lp_h
        move.l  pstep,d0                        ; … and the step through the picture for one (16.16)
        mulu.l  #6,d0
        divu.l  #25,d0
        move.l  d0,lp_step
        move.l  fbuf,a0                         ; each column's pixel
        add.l   #LP_COLMAP,a0
        moveq   #0,d1
        move.l  lp_w,d2
        bra.s   .mapn
.map:   move.l  d1,d0
        swap    d0
        cmp.w   pw,d0                           ; (never past its last)
        blo.s   .mapin
        move.w  pw,d0
        subq.w  #1,d0
.mapin: move.w  d0,(a0)+
        add.l   lp_step,d1
.mapn:  dbf     d2,.map
        move.l  fbuf,a2                         ; A2 each toner's amounts, a colour's of 64 …
        add.l   #LP_AMT,a2
        move.l  fbuf,a3                         ; A3 … and each colour's toners
        add.l   #LP_CMASK,a3
        lea     inks,a0
        moveq   #0,d7                           ; the colour
.amt:   moveq   #0,d3
        moveq   #0,d6                           ; the toner
.amtp:  moveq   #0,d0
        move.b  (a0,d6.w),d0
        lsl.w   #6,d0
        add.w   #127,d0
        divu.w  #255,d0
        tst.b   d0
        beq.s   .amtz
        bset    d6,d3
.amtz:  move.w  d6,d1
        lsl.w   #8,d1
        add.w   d7,d1
        move.b  d0,(a2,d1.w)
        addq.w  #1,d6
        cmp.w   #4,d6
        blo.s   .amtp
        move.b  d3,(a3,d7.w)
        addq.l  #4,a0
        addq.w  #1,d7
        cmp.w   #256,d7
        blo.s   .amt
        move.l  fbuf,a4                         ; each of the picture's rows: the toners its colours take …
        add.l   #LP_ROWS,a4
        move.l  pic,a0
        moveq   #0,d5                           ; (… and all of it)
        move.w  ph,d7
        bra.s   .rowsn
.rows:  moveq   #0,d3
        move.w  pw,d2
        subq.w  #1,d2
        moveq   #0,d0
.rowsp: move.b  (a0)+,d0
        or.b    (a3,d0.w),d3
        dbf     d2,.rowsp
        move.b  d3,(a4)+
        or.b    d3,d5
.rowsn: dbf     d7,.rows
        move.b  d5,lp_live
        move.l  fbuf,a1                         ; A1 what is to be sent
        moveq   #0,d7                           ; D7 the band's first row of dots
        moveq   #0,d5                           ; D5 where that is in the picture (16.16)
.band:  cmp.l   lp_h,d7
        bhs     .bands
        moveq   #0,d6                           ; its passes: a toner each (black and white: black)
        tst.w   in_colour
        bne.s   .pass
        moveq   #3,d6
.pass:  btst    d6,lp_live                      ; (one the picture takes none of)
        beq     .passed
        move.l  a1,a5                           ; A5 where the pass starts (without dots: not sent)
        tst.w   in_colour
        beq.s   .black
        move.b  #27,(a1)+                       ; ESC r: the toner
        move.b  #'r',(a1)+
        lea     ribbon,a0
        move.b  (a0,d6.w),(a1)+
.black: move.b  #27,(a1)+                       ; ESC * 30, its columns counted after
        move.b  #'*',(a1)+
        move.b  #30,(a1)+
        move.l  a1,lp_count
        addq.l  #2,a1
        move.l  a1,lp_cols                      ; its columns, without dots yet
        move.l  lp_w,d0
        bra.s   .zeron
.zero:  clr.b   (a1)+
.zeron: dbf     d0,.zero
        moveq   #0,d4                           ; D4 the row in the band (the top one bit 7)
        move.l  d5,d3                           ; D3 where it is in the picture
.row:   move.l  d7,d0
        add.l   d4,d0
        cmp.l   lp_h,d0                         ; (below the picture)
        bhs     .rowed
        move.l  d3,d1                           ; the picture's row
        clr.w   d1
        swap    d1
        cmp.w   ph,d1
        blo.s   .rowin
        move.w  ph,d1
        subq.w  #1,d1
.rowin: move.l  fbuf,a0                         ; (has it any of the toner?)
        add.l   #LP_ROWS,a0
        move.b  (a0,d1.l),d2
        btst    d6,d2
        beq     .rowed
        mulu.w  pw,d1
        move.l  pic,a0
        add.l   d1,a0                           ; A0 its pixels
        move.l  fbuf,a2
        add.l   #LP_AMT,a2
        move.w  d6,d1
        lsl.w   #8,d1
        add.w   d1,a2                           ; A2 the toner's amounts
        and.w   #7,d0
        lsl.w   #3,d0
        lea     bayer8,a3
        cmp.w   #3,d6
        bne.s   .thr
        tst.w   in_colour
        beq.s   .thr
        lea     bayer8k,a3                      ; (black among colours: the other way round)
.thr:   add.w   d0,a3                           ; A3 the row's thresholds
        move.l  fbuf,a4
        add.l   #LP_COLMAP,a4                   ; A4 each column's pixel
        moveq   #7,d0
        sub.w   d4,d0
        moveq   #0,d2
        bset    d0,d2                           ; D2 the row's bit
        movem.l d3/d7/a1,-(sp)
        move.l  lp_cols,a1
        move.l  lp_w,d7
        moveq   #0,d3                           ; the column
        bra.s   .coln
.col:   move.w  (a4)+,d0
        moveq   #0,d1
        move.b  (a0,d0.w),d1                    ; its colour's amount of the toner …
        move.b  (a2,d1.w),d1
        beq.s   .nodot
        move.w  d3,d0                           ; … over the place's threshold: a dot
        and.w   #7,d0
        cmp.b   (a3,d0.w),d1
        bls.s   .nodot
        or.b    d2,(a1)
.nodot: addq.l  #1,a1
        addq.w  #1,d3
.coln:  cmp.w   d7,d3
        blo.s   .col
        movem.l (sp)+,d3/d7/a1
.rowed: add.l   lp_step,d3
        addq.w  #1,d4
        cmp.w   #8,d4
        blo     .row
        move.l  lp_cols,a0                      ; the columns without dots at its end left off
        move.l  a0,a1
        add.l   lp_w,a1
.trim:  cmp.l   a0,a1
        bls.s   .nodots
        tst.b   -1(a1)
        bne.s   .dots
        subq.l  #1,a1
        bra.s   .trim
.nodots:
        move.l  a5,a1                           ; (none at all: the pass not sent)
        bra.s   .passed
.dots:  move.l  a1,d0
        sub.l   a0,d0
        move.l  lp_count,a0
        move.b  d0,(a0)+
        lsr.w   #8,d0
        move.b  d0,(a0)
        move.b  #13,(a1)+                       ; back to the line's start
.passed:
        addq.w  #1,d6
        cmp.w   #4,d6
        blo     .pass
        move.b  #27,(a1)+                       ; the paper on, the band's 8 dots
        move.b  #'+',(a1)+
        move.b  #8,(a1)+
        move.l  a1,d0
        sub.l   fbuf,d0
        cmp.l   #LP_SEND,d0
        blo.s   .kept
        bsr     lp_send
.kept:  move.l  lp_step,d0                      ; the next band
        lsl.l   #3,d0
        add.l   d0,d5
        addq.l  #8,d7
        bra     .band
.bands: bsr     lp_send
        movem.l (sp)+,d0-d7/a0/a2-a5
        rts

; What is in fbuf, as far as A1, to the printer → A1 = fbuf
lp_send:
        move.l  d0,-(sp)
        move.l  a1,d0
        sub.l   fbuf,d0
        beq.s   .sent
        move.l  fbuf,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
.sent:  move.l  fbuf,a1
        move.l  (sp)+,d0
        rts

; → A0: the picture's name (its file's, or "Picture")
print_name:
        lea     keep,a0
        move.l  a1,-(sp)
        move.l  a0,a1
.find:  tst.b   (a0)
        beq.s   .found
        cmp.b   #'/',(a0)+
        bne.s   .find
        move.l  a0,a1
        bra.s   .find
.found: move.l  a1,a0
        move.l  (sp)+,a1
        tst.b   (a0)
        bne.s   .done
        lea     txt_picture_name,a0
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
        lea     txt_paint,a1
.named: move.l  a1,a0
        lea     title,a1
        bsr     copy
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
.done:  movem.l (sp)+,d0/a0-a1
        rts

; → A0 at the . of the last part of the path A0 (its kind), or at its end if it has none
ext_at: movem.l d0/a1,-(sp)
        sub.l   a1,a1
.find:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'/',d0
        bne.s   .dot
        sub.l   a1,a1
.dot:   cmp.b   #'.',d0
        bne.s   .find
        lea     -1(a0),a1
        bra.s   .find
.end:   subq.l  #1,a0
        move.l  a1,d0
        beq.s   .done
        move.l  a1,a0
.done:  movem.l (sp)+,d0/a1
        rts

; Z set if the names A0 and A1 are the same, small and capital letters alike
same_name:
        movem.l d0-d1/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d0
        bsr     lower
        move.b  d0,d1
        move.b  (a1)+,d0
        bsr     lower
        cmp.b   d0,d1
        bne.s   .done
        tst.b   d0
        bne.s   .cmp
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

lower:  cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #32,d0
.done:  rts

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
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        bsr.s   append
        movem.l (sp)+,d0-d1/a0
        rts

beep_none:
        bsr     beep
        bra     redraw

; Saved: its title without the star, NovaOS's folders read again
saved:  bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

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

; PNG: png_decode, as NovaOS reads them
        include "../png.s"

; The picture on the whole screen
        include "../whole.s"
        include "paint_whole.i"

; Open, Save As and Export PNG: the file sheet
        include "../files.s"

        data

; Its menu, in the menu bar while its window is in front
menu:   dc.l    txt_menu
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_EXPORT
        dc.l    txt_m_export
        dc.w    MENU_SUB
        dc.l    print_menu
        dc.w    MENU_SUB
        dc.l    new_menu
        dc.w    0
        dc.l    0
        dc.w    M_ZOOMIN
        dc.l    txt_m_zoomin
        dc.w    M_ZOOMOUT
        dc.l    txt_m_zoomout
        dc.w    M_WHOLE
        dc.l    txt_m_whole
mi_magnify:                                     ; (MENU_CHECKED while on: ticks)
        dc.w    M_MAGNIFY
        dc.l    txt_m_magnify
        dc.w    MENU_SUB
        dc.l    grid_menu
mi_mirror:
        dc.w    M_MIRROR
        dc.l    txt_m_mirror
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    brush_menu
        dc.w    MENU_SUB
        dc.l    colour_menu
        dc.w    MENU_SUB
        dc.l    frames_menu
        dc.w    M_SWAP
        dc.l    txt_m_swap
        dc.w    M_TOSPARE
        dc.l    txt_m_tospare
        dc.w    -1

; The colours' submenu
colour_menu:
        dc.l    txt_m_colours
mi_ownpal:                                      ; (the colours used ticked: ticks)
        dc.w    M_OWNPAL
        dc.l    txt_m_ownpal
mi_novapal:
        dc.w    M_NOVAPAL
        dc.l    txt_m_novapal
        dc.w    0
        dc.l    0
mi_editcol:
        dc.w    M_EDITCOL
        dc.l    txt_m_editcol
        dc.w    M_NEWCOL
        dc.l    txt_m_newcol
        dc.w    0
        dc.l    0
        dc.w    M_RANGE
        dc.l    txt_m_range
mi_cycle:
        dc.w    M_CYCLE
        dc.l    txt_m_cycle
        dc.w    M_NORANGES
        dc.l    txt_m_noranges
        dc.w    -1

; The grid's submenu: on or not, and its step (ticked)
grid_menu:
        dc.l    txt_m_gridsub
mi_grid:
        dc.w    M_GRID
        dc.l    txt_m_grid
        dc.w    0
        dc.l    0
mi_steps:
        dc.w    M_GRIDSTEP
        dc.l    txt_m_step2
        dc.w    M_GRIDSTEP+1
        dc.l    txt_m_step4
        dc.w    M_GRIDSTEP+2
        dc.l    txt_m_step8
        dc.w    M_GRIDSTEP+3
        dc.l    txt_m_step16
        dc.w    M_GRIDSTEP+4
        dc.l    txt_m_step32
        dc.w    M_GRIDSTEP+5
        dc.l    txt_m_step64
        dc.w    -1

; The frames' submenu
frames_menu:
        dc.l    txt_m_frames
        dc.w    M_PREVFRAME
        dc.l    txt_m_prevframe
        dc.w    M_NEXTFRAME
        dc.l    txt_m_nextframe
mi_play:                                        ; (MENU_CHECKED while they play)
        dc.w    M_PLAY
        dc.l    txt_m_play
        dc.w    0
        dc.l    0
        dc.w    M_NEWFRAME
        dc.l    txt_m_newframe
        dc.w    M_COPYFRAME
        dc.l    txt_m_copyframe
        dc.w    M_DELFRAME
        dc.l    txt_m_delframe
        dc.w    0
        dc.l    0
        dc.w    M_FRAMESOF
        dc.l    txt_m_square
        dc.w    M_FRAMESOF+1
        dc.l    txt_m_rows8
        dc.w    M_FRAMESOF+2
        dc.l    txt_m_rows16
        dc.w    M_FRAMESOF+3
        dc.l    txt_m_rows24
        dc.w    M_FRAMESOF+4
        dc.l    txt_m_rows32
        dc.w    M_FRAMESOF+5
        dc.l    txt_m_rows48
        dc.w    M_FRAMESOF+6
        dc.l    txt_m_rows64
        dc.w    M_FRAMESOF+7
        dc.l    txt_m_onepic
        dc.w    -1

; The heights the frames' submenu cuts the sheet into (0: as tall as wide, −1: one picture)
cut_rows:
        dc.w    0,8,16,24,32,48,64,-1

; The brush's submenu
brush_menu:
        dc.l    txt_m_brush
        dc.w    M_TOOL+T_BRUSH
        dc.l    txt_m_grab
        dc.w    0
        dc.l    0
        dc.w    M_FLIPX
        dc.l    txt_m_flipx
        dc.w    M_FLIPY
        dc.l    txt_m_flipy
        dc.w    M_ROTATE
        dc.l    txt_m_rotate
        dc.w    M_DOUBLE
        dc.l    txt_m_double
        dc.w    M_HALVE
        dc.l    txt_m_halve
        dc.w    0
        dc.l    0
        dc.w    M_DOT
        dc.l    txt_m_dot
        dc.w    0
        dc.l    0
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    -1

; Its menu at the pointer (APP_POPUP)
popup:  dc.w    M_UNDO
        dc.l    txt_m_undo
        dc.w    M_REDO
        dc.l    txt_m_redo
        dc.w    0
        dc.l    0
        dc.w    M_TAKE
        dc.l    txt_m_take
        dc.w    MENU_SUB
        dc.l    tool_menu
        dc.w    MENU_SUB
        dc.l    brush_menu
        dc.w    0
        dc.l    0
        dc.w    M_ZOOMIN
        dc.l    txt_m_zoomin
        dc.w    M_ZOOMOUT
        dc.l    txt_m_zoomout
        dc.w    -1

; … its Tool submenu
tool_menu:
        dc.l    txt_m_tool
        dc.w    M_TOOL
        dc.l    txt_m_pencil
        dc.w    M_TOOL+1
        dc.l    txt_m_line
        dc.w    M_TOOL+2
        dc.l    txt_m_rect
        dc.w    M_TOOL+3
        dc.l    txt_m_frect
        dc.w    M_TOOL+4
        dc.l    txt_m_oval
        dc.w    M_TOOL+5
        dc.l    txt_m_foval
        dc.w    M_TOOL+6
        dc.l    txt_m_fill
        dc.w    M_TOOL+7
        dc.l    txt_m_pick
        dc.w    M_TOOL+8
        dc.l    txt_m_spray
        dc.w    M_TOOL+9
        dc.l    txt_m_grab
        dc.w    M_TOOL+10
        dc.l    txt_m_poly
        dc.w    M_TOOL+11
        dc.l    txt_m_fpoly
        dc.w    M_TOOL+12
        dc.l    txt_m_curve
        dc.w    M_TOOL+13
        dc.l    txt_m_text
        dc.w    -1

; Print's submenu
new_menu:                                       ; (its own: with these in it the menu was longer than the screen)
        dc.l    txt_m_new
        dc.w    M_NEW1
        dc.l    txt_m_new1
        dc.w    M_NEW1+1
        dc.l    txt_m_new2
        dc.w    0
        dc.l    0
        dc.w    M_NEW1+2
        dc.l    txt_m_new3
        dc.w    M_NEW1+3
        dc.l    txt_m_new4
        dc.w    M_NEW1+4
        dc.l    txt_m_new5
        dc.w    -1

print_menu:
        dc.l    txt_m_print
        dc.w    M_PRINT
        dc.l    txt_p_bw
        dc.w    M_PRINT+1
        dc.l    txt_p_colour
        dc.w    0
        dc.l    0
        dc.w    M_PRINT+2
        dc.l    txt_p_bwfull
        dc.w    M_PRINT+3
        dc.l    txt_p_colourfull
        dc.w    -1

; New's sizes: width, height (the first two pictures, white; the rest sprites, see-through)
new_sizes:
        dc.w    320,180,640,360,64,64,32,32,16,16

tool_names:
        dc.l    txt_t_pencil,txt_t_line,txt_t_rect,txt_t_frect,txt_t_oval,txt_t_foval,txt_t_fill,txt_t_pick
        dc.l    txt_t_spray,txt_t_brush,txt_t_poly,txt_t_fpoly,txt_t_curve,txt_t_text

; NovaOS's greys (and the cube's black and white), dark to light, those that stay as they are
; whatever the look: two columns of six
greys:  dc.b    76,13,40,112,45,52,54,43,67,42,41,255
tool_keys:
        dc.b    "plrRoOfisbwWvt",0
brush_keys:                                     ; (M_FLIPX on: x y z H h . j J m g /, then
        dc.b    "xyzHh.jJmg/",1,1,"e",1,"c",9,1,1,1,"124",0  ;   M_EDITCOL e, M_RANGE c, M_CYCLE Tab; 1: none;
                                                ;   M_PREVFRAME 1, M_NEXTFRAME 2, M_PLAY 4, as DPaint IV)
png_sig:
        dc.b    $89,"PNG",13,10,26,10

txt_menu:       dc.b    "Picture",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_export:   dc.b    "Export PNG",0
txt_m_print:    dc.b    "Print",0
txt_p_bw:       dc.b    "Black and White",0
txt_p_colour:   dc.b    "Colour",0
txt_p_bwfull:   dc.b    "Black and White, Full Page",0
txt_p_colourfull: dc.b  "Colour, Full Page",0
ribbon:         dc.b    4,1,2,0                 ; the passes' inks (ESC r): yellow, magenta, cyan, black
txt_picture_name: dc.b  "Picture",0
prn_head:       dc.b    27,"@",27,"E",0
prn_title:      dc.b    27,"F",13,10,13,10,27,"3",24,0          ; (bands 8/72 inch apart)
prn_band:       dc.b    27,"*",5,0                              ; (72 dots an inch, 8 pins)
prn_tail:       dc.b    27,"2",13,10,12,0
; The thresholds of a 4 × 4 ordered dither (Bayer's), as lightness 0–255
bayer:          dc.b    8,136,40,168,200,72,232,104,56,184,24,152,248,120,216,88
; … and of an 8 × 8 one, of 64, for a laser printer's dots; and the other way round, for black among colours
bayer8:         dc.b    0,32,8,40,2,34,10,42,48,16,56,24,50,18,58,26,12,44,4,36,14,46,6,38,60,28,52,20,62,30,54,22
                dc.b    3,35,11,43,1,33,9,41,51,19,59,27,49,17,57,25,15,47,7,39,13,45,5,37,63,31,55,23,61,29,53,21
bayer8k:        dc.b    63,31,55,23,61,29,53,21,15,47,7,39,13,45,5,37,51,19,59,27,49,17,57,25,3,35,11,43,1,33,9,41
                dc.b    60,28,52,20,62,30,54,22,12,44,4,36,14,46,6,38,48,16,56,24,50,18,58,26,0,32,8,40,2,34,10,42
txt_m_new:      dc.b    "New",0
txt_m_new1:     dc.b    "Picture 320 x 180",0
txt_m_new2:     dc.b    "Picture 640 x 360",0
txt_m_new3:     dc.b    "Sprite 64 x 64",0
txt_m_new4:     dc.b    "Sprite 32 x 32",0
txt_m_new5:     dc.b    "Sprite 16 x 16",0
txt_m_zoomin:   dc.b    "Zoom In",9,"+",0
txt_m_zoomout:  dc.b    "Zoom Out",9,"-",0
txt_m_clear:    dc.b    "Clear",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_m_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_m_take:     dc.b    "Take This Colour",9,"Alt+click",0
txt_m_tool:     dc.b    "Tool",0
txt_m_pencil:   dc.b    "Pencil",9,"P",0
txt_m_line:     dc.b    "Line",9,"L",0
txt_m_rect:     dc.b    "Rectangle",9,"R",0
txt_m_frect:    dc.b    "Filled Rectangle",9,"Shift+R",0
txt_m_oval:     dc.b    "Oval",9,"O",0
txt_m_foval:    dc.b    "Filled Oval",9,"Shift+O",0
txt_m_fill:     dc.b    "Fill",9,"F",0
txt_m_pick:     dc.b    "Picker",9,"I",0
txt_t_pencil:   dc.b    "Pencil",0
txt_t_line:     dc.b    "Line",0
txt_t_rect:     dc.b    "Rectangle",0
txt_t_frect:    dc.b    "Filled rectangle",0
txt_t_oval:     dc.b    "Oval",0
txt_t_foval:    dc.b    "Filled oval",0
txt_t_fill:     dc.b    "Fill",0
txt_t_pick:     dc.b    "Picker",0
txt_t_spray:    dc.b    "Spray",0
txt_t_brush:    dc.b    "Take a brush",0
txt_m_spray:    dc.b    "Spray",9,"S",0
txt_m_grab:     dc.b    "Take a Brush",9,"B",0
txt_m_brush:    dc.b    "Brush",0
txt_m_flipx:    dc.b    "Flip Horizontally",9,"X",0
txt_m_flipy:    dc.b    "Flip Vertically",9,"Y",0
txt_m_rotate:   dc.b    "Rotate 90",$C2,$B0,9,"Z",0
txt_m_double:   dc.b    "Double",9,"Shift+H",0
txt_m_halve:    dc.b    "Halve",9,"H",0
txt_m_dot:      dc.b    "A Pixel Again",9,".",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_paste:    dc.b    "Paste as the Brush",9,"Cmd+V",0
txt_brushcopied: dc.b   "The brush is copied (Paste: here or in Folio)",0
txt_piccopied:  dc.b    "The picture is copied (Paste: here or in Folio)",0
txt_notcopied:  dc.b    "It could not be copied",0
txt_nothing:    dc.b    "No picture is copied",0
txt_pasted:     dc.b    "Click where it goes (. for a pixel again)",0
txt_scrap:      dc.b    "/system/scrap.n68i",0
txt_m_magnify:  dc.b    "Magnify",9,"M",0
txt_m_gridsub:  dc.b    "Grid",0
txt_m_grid:     dc.b    "On",9,"G",0
txt_m_step2:    dc.b    "Every 2 Pixels",0
txt_m_step4:    dc.b    "Every 4 Pixels",0
txt_m_step8:    dc.b    "Every 8 Pixels",0
txt_m_step16:   dc.b    "Every 16 Pixels",0
txt_m_step32:   dc.b    "Every 32 Pixels",0
txt_m_step64:   dc.b    "Every 64 Pixels",0
txt_m_colours:  dc.b    "Colours",0
txt_m_ownpal:   dc.b    "Its Own Colours",0
txt_m_novapal:  dc.b    "NovaOS's Colours",0
txt_m_editcol:  dc.b    "Change This Colour",9,"E",0
txt_m_newcol:   dc.b    "A New Colour",0
txt_m_range:    dc.b    "Cycle From the Last Colour",9,"C",0
txt_m_cycle:    dc.b    "Cycling",9,"Tab",0
txt_m_noranges: dc.b    "No Cycling Ranges",0
txt_ranged:     dc.b    "A range: Tab turns it",0
txt_rgb:        dc.b    "R",0,"G",0,"B",0
txt_ongrid:     dc.b    ", grid of ",0
txt_mirrored:   dc.b    ", mirrored",0
txt_m_mirror:   dc.b    "Mirror",9,"/",0
txt_m_poly:     dc.b    "Polygon",9,"W",0
txt_m_fpoly:    dc.b    "Filled Polygon",9,"Shift+W",0
txt_m_curve:    dc.b    "Curve",9,"V",0
txt_m_text:     dc.b    "Text",9,"T",0
txt_t_poly:     dc.b    "Polygon",0
txt_t_fpoly:    dc.b    "Filled polygon",0
txt_t_curve:    dc.b    "Curve",0
txt_t_text:     dc.b    "Text",0
txt_typing:     dc.b    "Type; Return when done, Esc not",0
txt_polyhow:    dc.b    "Its corners; the first again, or a double-click, closes it",0
txt_bend:       dc.b    "Bend it to the pointer; a click draws it",0
txt_m_frames:   dc.b    "Frames",0
txt_m_prevframe: dc.b   "Previous Frame",9,"1",0
txt_m_nextframe: dc.b   "Next Frame",9,"2",0
txt_m_play:     dc.b    "Play",9,"4",0
txt_m_newframe: dc.b    "New Frame",0
txt_m_copyframe: dc.b   "Copy Frame",0
txt_m_delframe: dc.b    "Delete Frame",0
txt_m_square:   dc.b    "Frames as Tall as Wide",0
txt_m_rows8:    dc.b    "Frames of 8 Rows",0
txt_m_rows16:   dc.b    "Frames of 16 Rows",0
txt_m_rows24:   dc.b    "Frames of 24 Rows",0
txt_m_rows32:   dc.b    "Frames of 32 Rows",0
txt_m_rows48:   dc.b    "Frames of 48 Rows",0
txt_m_rows64:   dc.b    "Frames of 64 Rows",0
txt_m_onepic:   dc.b    "One Picture",0
txt_noroom:     dc.b    "No room for another frame",0
txt_tootall:    dc.b    "Too tall to be one picture",0
txt_notframes:  dc.b    "Its rows are not frames of that height",0
txt_framesep:   dc.b    "  frame ",0
txt_slash:      dc.b    "/",0
txt_m_swap:     dc.b    "Swap with the Spare Page",9,"J",0
txt_m_tospare:  dc.b    "Copy to the Spare Page",9,"Shift+J",0
txt_copied:     dc.b    "Copied to the spare page",0
txt_saved:      dc.b    "Saved",0
txt_exported:   dc.b    "Exported",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_cannotopen: dc.b    "Not a picture it can open",0
txt_notindexed: dc.b    "Not a byte a pixel: it cannot be changed",0
txt_toolarge:   dc.b    "Larger than 640 x 512",0
txt_smaller:    dc.b    "Larger than 640 x 512: made smaller to fit",0
txt_savefirst:  dc.b    "Save the changes first",0
txt_ask:        dc.b    "Save the changes to the picture?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
txt_paint:      dc.b    "Paint",0
txt_star:       dc.b    " *",0
txt_by:         dc.b    " x ",0
txt_gap:        dc.b    "   ",0
txt_percent:    dc.b    " %   ",0
txt_none:       dc.b    0
txt_untitled:   dc.b    "/untitled.n68i",0
txt_t_open:     dc.b    "Open a Picture",0
txt_t_saveas:   dc.b    "Save the Picture As",0
txt_t_export:   dc.b    "Export as PNG",0
kinds_pic:      dc.b    ".n68i",0,".png",0,0
kinds_open:     dc.b    ".n68i",0,".png",0,".pi1",0,".pi2",0,".pi3",0,".pc1",0,".pc2",0,".pc3",0
                dc.b    ".neo",0,".spu",0,".spc",0,".iff",0,".ilbm",0,".lbm",0,".cvg",0,".img",0,".crg",0,".ol",0
                dc.b    ".gif",0,".jpg",0,".jpeg",0,".tif",0,".tiff",0,".tpa",0,0
kinds_png:      dc.b    ".png",0,0
txt_newname:    dc.b    "/untitled",0
txt_dotn68i:    dc.b    ".n68i",0
txt_dotpng:     dc.b    ".png",0
        even
icon_pic:       incbin  "paint_icon.bin"
dither:         incbin  "../dither.bin"         ; (png.s: the cube's parts for each place in a 4 × 4 matrix)
tool_pics:      incbin  "paint_tools.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: its file's path first, its view
prn_path:       ds.b    264                     ; its printout's path
inks:           ds.l    256                     ; (printing: each colour's inks, Y M C K)
out_w:          ds.l    1                       ; (… what is printed: its width, height, …
out_h:          ds.l    1
pstep:          ds.l    1                       ; … the step through the picture, 16.16 …
rowptr:         ds.l    8                       ; … a band's rows …
any:            ds.w    1                       ; … and whether a pass has dots)
prn_w:          ds.l    1                       ; (the line printed on, dots …
full_h:         ds.l    1                       ; … and the page's height under the name)
print_mode:     ds.w    1                       ; how it is printed: bit 0 colour, bit 1 the full page
in_colour:      ds.w    1                       ; (… in colour here: not on a laser printer with black alone …
laser:          ds.w    1                       ; … and on a laser printer: laser_picture's …
lp_w:           ds.l    1                       ; … columns and rows of its dots, …
lp_h:           ds.l    1
lp_step:        ds.l    1                       ; … the step through the picture for one (16.16), …
lp_count:       ds.l    1                       ; … where a pass's count of columns is and where they are, …
lp_cols:        ds.l    1
lp_live:        ds.w    1                       ; … and the toners the picture takes)
pic:            ds.l    1                       ; the picture (in room): the frame shown …
sheet:          ds.l    1                       ; … all its frames, under each other …
load_path:      ds.l    1                       ; (the path being read)
taken:          ds.w    1                       ; the colour where its menu was opened (−1 none)
undo_mem:       ds.l    1                       ; … the steps to undo …
fbuf:           ds.l    1                       ; … a file read or written …
stack:          ds.l    1                       ; … a fill's places …
checker:        ds.l    1                       ; … and the checks
cv_addr:        ds.l    1                       ; its canvas: its pixels …
cv_stride:      ds.l    1                       ; … and its bytes a line
msg:            ds.l    1                       ; a message in the status line, or 0
shape_x0:       ds.l    1                       ; the shape drawn: where it started …
shape_y0:       ds.l    1
shape_x1:       ds.l    1                       ; … and the pointer now
shape_y1:       ds.l    1
box_x0:         ds.l    1                       ; its box
box_y0:         ds.l    1
box_x1:         ds.l    1
box_y1:         ds.l    1
line_tx:        ds.l    1
hit_x:          ds.l    1                       ; a press, to find the colour there
hit_y:          ds.l    1
line_ty:        ds.l    1
ext_al:         ds.l    1
ext_ar:         ds.l    1
chunk_at:       ds.l    1
oval_ex:        ds.l    2                       ; (doubles: ds.d is 16 bytes in rmac)
oval_rx:        ds.l    2
oval_ey:        ds.l    2
oval_ry:        ds.l    2
crc_table:      ds.l    256
pw:             ds.w    1                       ; the picture's size
ph:             ds.w    1
frames:         ds.w    1                       ; its frames (under each other on the sheet) …
frame:          ds.w    1                       ; … the one shown (pic, ph: it) …
playing:        ds.w    1                       ; … all of them played (4) …
play_wait:      ds.w    1                       ; … the ticks till the next
spare_frame:    ds.w    1                       ; (the spare page's frame shown)
zs:             ds.w    1                       ; the zoom: 1 << zs
sx:             ds.w    1                       ; the scroll, in its pixels
sy:             ds.w    1
src_x:          ds.w    1                       ; shown: its part …
src_y:          ds.w    1
src_w:          ds.w    1
src_h:          ds.w    1
view_x:         ds.w    1                       ; … and where
view_y:         ds.w    1
view_w:         ds.w    1
view_h:         ds.w    1
part_left:      ds.w    1                       ; … in the part of the area it has (zs … part_w: a view,
part_w:         ds.w    1                       ;   VIEW_SIZE bytes, swapped with mag_view)
area_w:         ds.w    1
area_h:         ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
tool:           ds.w    1
mag_view:       ds.b    VIEW_SIZE               ; the magnified view, as zs … part_w …
magnify:        ds.w    1                       ; … shown beside the picture …
mag_cx:         ds.w    1                       ; … round this pixel
mag_cy:         ds.w    1
        even
page:                                           ; each page's colours (swapped with spare_page):
own_pal:        ds.w    1                       ; 1: its own (pal_n of them), 0: NovaOS's …
pal_n:          ds.w    1                       ; … its colours, pal[1 … pal_n] (0 see-through) …
ranges:         ds.b    CYCLES*8                ; … the ranges cycled: low.w, high.w, rate.w, flags.w (1 on,
                                                ;   2 the other way) …
pal:            ds.l    256                     ; … and them, $RRGGBB (NovaOS's own, copied, when not its own)
spare_page:     ds.b    PAGE_SIZE
disp:           ds.l    1                       ; the picture as shown: each of its own colours NovaOS's nearest
disp_map:       ds.b    256                     ; (each colour's, as shown: cycled)
used:           ds.b    256                     ; (the colours a picture uses)
phase:          ds.w    CYCLES                  ; each range: how far it has turned …
phase_acc:      ds.l    CYCLES                  ; … and its next step's part
cycling:        ds.w    1                       ; the ranges turning (Tab)
prev_colour:    ds.w    1                       ; the colour chosen before this one (a range's other end)
editing_colour: ds.w    1                       ; its red, green and blue being changed …
edit_slider:    ds.w    1                       ; … the one held (0–2)
grid:           ds.w    1                       ; points on a grid this far apart (0: none)
grid_step:      ds.w    1                       ; … its step, when it is on (2–64)
sheet_cols:     ds.w    1                       ; frames across in the PNG they were cut from (0: none)
spare_cols:     ds.w    1                       ; (the spare page's)
pngw_w:         ds.w    1                       ; a PNG saved: its width, height, a frame's height,
pngw_h:         ds.w    1                       ;   the frames across, how many
pngw_fh:        ds.w    1
pngw_cols:      ds.w    1
pngw_frames:    ds.w    1
mirror:         ds.w    1                       ; drawn mirrored too, left to right
poly_n:         ds.w    1                       ; a polygon being made: its corners so far …
poly_x:         ds.l    POLY_MAX                ; … where they are
poly_y:         ds.l    POLY_MAX
xs:             ds.l    POLY_MAX                ; (a row's crossings of its edges)
curve_stage:    ds.w    1                       ; a curve: 1 its line dragged, 2 being bent
mouse_px:       ds.l    1                       ; the pointer's pixel, last seen (a polygon, a curve)
mouse_py:       ds.l    1
text_on:        ds.w    1                       ; text being typed …
text_x:         ds.l    1                       ; … from here …
text_y:         ds.l    1
text_len:       ds.w    1                       ; … its bytes …
text_buf:       ds.b    TEXT_LEN+8              ; … and them (UTF-8)
canvas_save:    ds.l    4                       ; (the window's canvas while the picture is drawn on)
drag_view:      ds.w    1                       ; the view pressed in (1: the magnified) …
last_view:      ds.w    1                       ; … the one a point was last in
brush:          ds.l    1                       ; the brush (in room): brush_w × brush_h, 0 see-through …
brush_tmp:      ds.l    1                       ; … room to turn it in …
brush_w:        ds.w    1                       ; … its size (0: a pixel, no brush)
brush_h:        ds.w    1
grabbing:       ds.w    1                       ; a box drawn round the brush to be taken …
grab_x0:        ds.l    1                       ; … from …
grab_y0:        ds.l    1
grab_x1:        ds.l    1                       ; … to
grab_y1:        ds.l    1
seed:           ds.l    1                       ; the spray's
ghost_x:        ds.l    1                       ; the pixel the brush is shown at (−1: none) …
ghost_y:        ds.l    1
ghost_left:     ds.l    1                       ; … its left in the window
spare:          ds.l    1                       ; the spare page (in room): its pixels …
spare_w:        ds.w    1                       ; … its size (0: none yet) …
spare_h:        ds.w    1
spare_frames:   ds.w    1
spare_mod:      ds.w    1                       ; … its changes …
spare_zs:       ds.w    1                       ; … its view …
spare_sx:       ds.w    1
spare_sy:       ds.w    1
spare_keep:     ds.b    PATH                    ; … and its file's path
colour:         ds.w    1
ubase:          ds.w    1                       ; the oldest step kept …
ucount:         ds.w    1                       ; … the steps to undo …
uredo:          ds.w    1                       ; … and to do again
uframe:         ds.w    UNDO_N                  ; (each step's frame)
modified:       ds.w    1
dragging:       ds.w    1
infront:        ds.w    1
asking:         ds.w    1                       ; the question shown
after:          ds.w    1                       ; what then (A_…)
pending:        ds.w    1                       ; New's kind
title:          ds.b    PATH
new_path:       ds.b    PATH+16
line_buf:       ds.b    PATH
num_buf:        ds.b    16
colour_map:     ds.b    256
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
