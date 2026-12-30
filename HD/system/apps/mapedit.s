; Map Editor: levels drawn with a tileset's tiles, for the tile layers; an app (see the manual's
; Apps). The maps are the .amosmap the map editors share (the desktop editor's Graphics → Map
; Editor, AMOS Like Basic's), which Basic's MAP LOAD reads.
;
; Its window: the tools at the top (Pencil, Line, Box, Fill, Pick; the map's width and height, the
; tiles' size, the zoom), the map under them, the tileset's tiles at the right, a status line at
; the foot. The left button draws with the tile chosen (at the right, or picked from the map: the
; Pick tool, or Alt with any), the right button empties. Line and Box go from where the button
; went down to where it is let go (Box filled; with Shift only its edge); Fill fills the cells
; alike that touch the one pressed. The wheel scrolls the map (with Shift across, over the tiles
; the tiles), the arrows too; + and − zoom, G shows the grid, [ and ] choose the tile before and
; after, P L B F I the tools. Cmd+Z undoes and Shift+Cmd+Z does again, Cmd+N a new map, Cmd+O
; opens one, Cmd+S saves, Cmd+T chooses the tileset.
;
; The host reads and writes a map (HOST_MAPREAD, HOST_MAPWRITE) as an image of words, a tile a
; cell (−1 empty). The tileset is a PNG read by NovaOS's png.s, its tiles the squares of their size
; row by row, numbered from 0 as Basic's TILE LOAD has them, drawn by the blitter at the zoom's
; size; the map keeps where its tileset is and its tiles' size, so that it opens with them.
;
; Build:  rmac -p -m68040 -i../../../sdk -o mapedit.app mapedit.s

        include "nova68.i"

W0              equ     600                     ; its contents at first (it can be sized)
H0              equ     286
MIN_W           equ     588
MIN_H           equ     200
TOOL_H          equ     30                      ; the tools' row …
STATUS_H        equ     18                      ; … the status line …
PAL_COLS        equ     6                       ; … the tiles at the right: so many a row …
PAL_CELL        equ     18
PAL_TILE        equ     16                      ; … each shown so large
PAL_W           equ     (PAL_COLS*PAL_CELL)+14
VIEW_X          equ     6                       ; the map's view
VIEW_Y          equ     (TOOL_H+4)
SEG_X           equ     6                       ; the tools …
SEG_W           equ     42
MW_X            equ     222                     ; … the width, the height …
MH_X            equ     304
TS_X            equ     386                     ; … the tiles' size …
ZM_X            equ     482                     ; … the zoom
MW_W            equ     76                      ; (their widths)
TS_W            equ     90
ZM_W            equ     110                     ; ("Zoom 200%" between its arrows)
TB_Y           equ     4
TB_H           equ     22
MAX_SIDE        equ     256                     ; a map's cells at most each way
MAX_CELLS       equ     (MAX_SIDE*MAX_SIDE)
MAPIMG_SIZE        equ     MAP_HEADER+(MAX_CELLS*2)
SNAP            equ     4+(MAX_CELLS*2)         ; a map kept to undo: its width, height, cells
UNDO_N          equ     12
SHEET_MAX       equ     1024                    ; a tileset's side at most
FILE_MAX        equ     $200000
PNG_MAXW        equ     SHEET_MAX               ; (png.s: the largest PNG read, and its room)
PNG_MAXH        equ     SHEET_MAX
PNG_PIXELS      equ     (SHEET_MAX*SHEET_MAX)
PNG_RAW_MAX     equ     ((SHEET_MAX*8)+1)*SHEET_MAX
PNG_TRUE        equ     0
STACK_MAX       equ     (MAX_CELLS*16)          ; cells a fill has still to look at (a long each, each
                                                ; pushed by its four neighbours at most)
PATH            equ     192

T_PENCIL        equ     0
T_LINE          equ     1
T_BOX           equ     2
T_FILL          equ     3
T_PICK          equ     4

M_NEW           equ     1                       ; its menu
M_OPEN          equ     2
M_SAVE          equ     3
M_SAVEAS        equ     4
M_TILESET       equ     5
M_UNDO          equ     6
M_REDO          equ     7
M_GRID          equ     8

B_OPEN          equ     1                       ; what the file sheet is for
B_SAVE          equ     2
B_TILESET       equ     3

; NovaOS's palette (system/assets.i): the window's roles, and colours that stay as they are
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_INK           equ     13                      ; (the map's ground: dark, whatever the look)
C_SNOW          equ     255
C_SILVER        equ     67
C_GRIDLINE      equ     112                     ; (the cube's: dark grey)
C_SHADE         equ     148

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W0,H0
        dc.l    title
        dc.l    MAPIMG_SIZE+(2*UNDO_N*SNAP)+SNAP+FILE_MAX+PNG_RAW_MAX+PNG_PIXELS+STACK_MAX ; after its BSS
        dc.l    map_types                       ; the maps it opens
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_FILLS|APPF_RIGHT|APPK_GRAPHICS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  bsr     ticks
        tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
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

; Its menu's ticks as things are: Grid ticked while the grid is shown
ticks:  and.w   #$FFFF-MENU_CHECKED,mi_grid
        tst.w   grid
        beq.s   .done
        or.w    #MENU_CHECKED,mi_grid
.done:  rts

; ── Opened, given a map, closed ─────────────────────────────────────────────

; Opened: its memory shared out, a new map; started again (D1 = 1), the map it had back
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,map_img
        add.l   #MAPIMG_SIZE,a0
        move.l  a0,undo_mem
        add.l   #UNDO_N*SNAP,a0
        move.l  a0,redo_mem
        add.l   #UNDO_N*SNAP,a0
        move.l  a0,before
        add.l   #SNAP,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,png_raw
        add.l   #PNG_RAW_MAX,a0
        move.l  a0,sheet
        add.l   #PNG_PIXELS,a0
        move.l  a0,stack
        move.w  #W0,win_w
        move.w  #H0,win_h
        move.w  #16,tile_sz
        moveq   #4,d0                           ; (32: the tiles twice their size)
        bsr     set_zoom
        clr.w   grid
        move.w  #T_PENCIL,tool
        clr.w   chosen
        move.w  #-1,hover_x
        clr.w   has_sheet
        clr.b   tileset_abs
        bsr     new_map
        tst.l   d7
        beq.s   .new
        tst.b   keep                            ; (started again: the map it had)
        beq.s   .new
        lea     keep,a0
        bsr     open_map
.new:   move.l  #txt_hello,msg
        bra     none

; A file given (a map opened with it, or dropped on it: a map, or a tileset)
file:   move.l  d1,a0
        bsr     is_png
        beq.s   .tiles
        bsr     open_map
        bra     redraw
.tiles: bsr     load_tileset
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
        tst.b   map_path                        ; saved, then closed
        beq.s   .sheet
        lea     map_path,a0
        bsr     save_map
        bne.s   .stay
        bra     none
.sheet: move.w  #1,after_save
        bsr     ask_save_as
.stay:  moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: a map with a file saved, the file kept to open again
leave:  tst.w   modified
        beq.s   .kept
        tst.b   map_path
        beq.s   .kept
        lea     map_path,a0
        bsr     save_map
.kept:  lea     map_path,a0
        lea     keep,a1
        bsr     copy
        bra     none

; ── The map ─────────────────────────────────────────────────────────────────

; A new map, 40 × 12, all empty, no file
new_map:
        movem.l d0/a0,-(sp)
        move.l  map_img,a0
        move.l  #"N68M",(a0)
        move.w  #40,4(a0)
        move.w  #12,6(a0)
        move.w  #40,mw
        move.w  #12,mh
        bsr     clear_cells
        clr.b   map_path
        clr.w   scroll_x
        clr.w   scroll_y
        clr.w   undo_n
        clr.w   redo_n
        clr.w   modified
        clr.l   msg
        movem.l (sp)+,d0/a0
        rts

; All the map's cells empty
clear_cells:
        movem.l d0/a0,-(sp)
        move.l  map_img,a0
        lea     MAP_HEADER(a0),a0
        move.w  mw,d0
        mulu.w  mh,d0
        subq.l  #1,d0
.cell:  move.w  #-1,(a0)+
        subq.l  #1,d0
        bpl.s   .cell
        movem.l (sp)+,d0/a0
        rts

; The map A0 (a path from the drive's top) read: its size, its cells, its tileset (and its tiles'
; size) → Z set if it was
open_map:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        move.l  a0,HOST+HOST_ARG0
        move.l  map_img,HOST+HOST_ARG1
        move.l  #MAPIMG_SIZE,HOST+HOST_ARG2
        move.l  #HOST_MAPREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        move.l  #txt_notmap,msg
        cmp.l   #MAP_HEADER,d0
        blt     .no
        move.l  map_img,a0
        move.l  #txt_toolarge,msg
        cmp.l   #MAPIMG_SIZE,d0                    ; (more than 256 × 256: not all of it read)
        bhi     .no
        move.w  4(a0),mw
        move.w  6(a0),mh
        cmp.w   #MAX_SIDE,mw
        bhi     .no
        cmp.w   #MAX_SIDE,mh
        bhi     .no
        move.w  8(a0),d0                        ; its tiles' size, if it says
        beq.s   .size
        move.w  d0,tile_sz
.size:  move.l  a2,a0
        lea     map_path,a1
        bsr     copy
        bsr     tiled_beside
        clr.w   scroll_x
        clr.w   scroll_y
        clr.w   undo_n
        clr.w   redo_n
        clr.w   modified
        clr.l   msg
        move.l  map_img,a0                      ; its tileset: from its folder, or from the top
        lea     12(a0),a0
        tst.b   (a0)
        beq.s   .yes
        lea     new_path,a1
        cmp.b   #'/',(a0)
        beq.s   .whole
        move.l  a0,-(sp)
        lea     map_path,a0
        bsr     copy
        bsr     cut_name                        ; (the map's folder, ending with /)
        move.l  (sp)+,a0
.whole: bsr     copy
        lea     new_path,a0
        bsr     load_tileset
.yes:   bsr     fit_zoom
        movem.l (sp)+,d0-d2/a0-a2
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    move.w  #40,mw                          ; (what was read in part: a new map instead)
        move.w  #12,mh
        move.l  map_img,a0
        move.l  #"N68M",(a0)
        move.w  #40,4(a0)
        move.w  #12,6(a0)
        bsr     clear_cells
        movem.l (sp)+,d0-d2/a0-a2
        moveq   #1,d0                           ; (Z clear)
        rts

; A Tiled map's name (map_path ending .tmx or .tmj) made the .amosmap beside it, as it is saved: the
; Tiled map itself never written over
tiled_beside:
        movem.l d0/a0-a1,-(sp)
        lea     map_path,a0
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #5,a0                           ; (A0 at its last four letters, if it has them)
        cmp.l   #map_path,a0
        blo.s   .done
        cmp.b   #'.',(a0)
        bne.s   .done
        move.b  1(a0),d0
        or.b    #$20,d0
        cmp.b   #'t',d0
        bne.s   .done
        move.b  2(a0),d0
        or.b    #$20,d0
        cmp.b   #'m',d0
        bne.s   .done
        move.b  3(a0),d0
        or.b    #$20,d0
        cmp.b   #'x',d0
        beq.s   .tiled
        cmp.b   #'j',d0
        bne.s   .done
.tiled: lea     txt_dotmap,a1
.cp:    move.b  (a1)+,(a0)+
        bne.s   .cp
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The map saved as A0 (its size, its tiles' size and its tileset, from its folder if it is in
; it) → Z set if it was
save_map:
        movem.l d0-d2/a0-a3,-(sp)
        move.l  a0,a2
        move.l  map_img,a3
        move.l  #"N68M",(a3)
        move.w  mw,4(a3)
        move.w  mh,6(a3)
        clr.w   8(a3)
        clr.w   10(a3)
        clr.b   12(a3)
        tst.w   has_sheet
        beq.s   .write
        move.w  tile_sz,8(a3)
        move.l  a2,a0                           ; the map's folder: is the tileset in it?
        lea     new_path,a1
        bsr     copy
        bsr     cut_name                        ; (→ A1 at its end)
        lea     new_path,a0
        lea     tileset_abs,a1
.same:  move.b  (a0)+,d0
        beq.s   .inside
        cmp.b   (a1)+,d0
        beq.s   .same
        lea     tileset_abs,a1                  ; elsewhere: from the drive's top
.inside:
        lea     12(a3),a0                       ; (A1: the rest of its path)
        moveq   #MAP_TILESET-2,d1
.name:  move.b  (a1)+,(a0)+
        dbeq    d1,.name
        clr.b   (a0)
.write: move.l  a2,HOST+HOST_ARG0
        move.l  a3,HOST+HOST_ARG1
        move.l  #HOST_MAPWRITE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bne.s   .no
        move.l  a2,a0
        lea     map_path,a1
        cmp.l   a0,a1
        beq.s   .kept
        bsr     copy
.kept:  clr.w   modified
        move.l  #txt_saved,msg
        movem.l (sp)+,d0-d2/a0-a3
        cmp.w   d0,d0
        rts
.no:    move.l  #txt_notsaved,msg
        cmp.l   #ERR_ACCESS,d0
        bne.s   .said
        move.l  #txt_readonly,msg
.said:  movem.l (sp)+,d0-d2/a0-a3
        moveq   #1,d0
        rts

; The tileset A0 (a PNG, its path from the drive's top) read: its tiles cut at their size
; → Z set if it was
load_tileset:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        move.l  #txt_nosheet,msg
        tst.l   d0
        ble     .no
        move.l  d0,d2
        move.l  fbuf,a0
        cmp.l   #$89504E47,(a0)                 ; (a PNG, not larger than it takes)
        bne     .no
        move.l  #txt_sheetlarge,msg
        cmp.l   #SHEET_MAX,16(a0)
        bhi     .no
        cmp.l   #SHEET_MAX,20(a0)
        bhi     .no
        move.l  #txt_nosheet,msg
        move.l  d2,d0
        move.l  sheet,a1
        bsr     png_decode
        tst.l   d0
        bmi.s   .no
        move.w  d0,sheet_h
        swap    d0
        move.w  d0,sheet_w
        move.l  a2,a0
        lea     tileset_abs,a1
        bsr     copy
        move.w  #1,has_sheet
        bsr     cut_tiles
        clr.l   msg
        movem.l (sp)+,d0-d2/a0-a2
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d2/a0-a2
        moveq   #1,d0
        rts

; The tileset's tiles at their size: how many a row, how many in all (none: not one fits)
cut_tiles:
        movem.l d0-d1,-(sp)
        clr.w   tile_count
        tst.w   has_sheet
        beq.s   .done
        moveq   #0,d0
        move.w  sheet_w,d0
        divu.w  tile_sz,d0
        move.w  d0,sheet_cols
        moveq   #0,d1
        move.w  sheet_h,d1
        divu.w  tile_sz,d1
        mulu.w  d1,d0
        move.w  d0,tile_count
        bne.s   .done
        move.l  #txt_sheetsmall,msg
.done:  movem.l (sp)+,d0-d1
        rts

; The zoom for a map opened: the largest at most its tiles' own size that shows all its rows (16
; pixels at least)
fit_zoom:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d1                           ; the view's height
        move.w  win_h,d1
        sub.w   #VIEW_Y+STATUS_H+4,d1
        lea     cell_sizes,a0
        moveq   #ZOOMS-1,d0
.try:   cmp.w   #2,d0
        ble.s   .set
        move.w  (a0,d0.w*2),d2
        cmp.w   tile_sz,d2
        bhi.s   .less
        mulu.w  mh,d2
        cmp.l   d1,d2
        bls.s   .set
.less:  subq.w  #1,d0
        bra.s   .try
.set:   bsr     set_zoom
        movem.l (sp)+,d0-d2/a0
        rts

; Z set if the path A0 ends with .png (big or small letters)
is_png: movem.l d0/a0,-(sp)
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #5,a0
        move.l  (a0),d0
        or.l    #$00202020,d0
        cmp.l   #".png",d0
        movem.l (sp)+,d0/a0
        rts

; ── Undone and done again ───────────────────────────────────────────────────

; The map as it is kept to be undone (a change about to be made); what was undone forgotten
remember:
        movem.l d0/a0-a1,-(sp)
        move.l  undo_mem,a0
        lea     undo_head,a1
        bsr     push_snap
        clr.w   redo_n
        move.w  #1,modified
        movem.l (sp)+,d0/a0-a1
        rts

; The map into the ring at A0 (its head at A1, its count after it)
push_snap:
        movem.l d0-d1/a0-a2,-(sp)
        moveq   #0,d0
        move.w  (a1),d0                         ; the slot
        mulu.l  #SNAP,d0
        add.l   d0,a0
        bsr     snap_out
        move.w  (a1),d0                         ; the head on, round
        addq.w  #1,d0
        cmp.w   #UNDO_N,d0
        blo.s   .head
        moveq   #0,d0
.head:  move.w  d0,(a1)
        cmp.w   #UNDO_N,2(a1)
        bhs.s   .done
        addq.w  #1,2(a1)
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; The last kept of the ring at A0 (its head at A1) taken back into the map → Z clear if there was
; none
pop_snap:
        movem.l d0/a0,-(sp)
        tst.w   2(a1)
        beq.s   .none
        subq.w  #1,2(a1)
        move.w  (a1),d0
        subq.w  #1,d0
        bpl.s   .head
        moveq   #UNDO_N-1,d0
.head:  move.w  d0,(a1)
        and.l   #$FFFF,d0
        mulu.l  #SNAP,d0
        add.l   d0,a0
        bsr     snap_in
        movem.l (sp)+,d0/a0
        cmp.w   d0,d0
        rts
.none:  movem.l (sp)+,d0/a0
        moveq   #1,d0
        rts

; The map (its size and cells) copied to A0 / from A0
snap_out:
        movem.l d0/a0-a1,-(sp)
        move.w  mw,(a0)+
        move.w  mh,(a0)+
        move.l  map_img,a1
        lea     MAP_HEADER(a1),a1
        move.w  mw,d0
        mulu.w  mh,d0
        bra.s   .go
.cell:  move.w  (a1)+,(a0)+
.go:    subq.l  #1,d0
        bpl.s   .cell
        movem.l (sp)+,d0/a0-a1
        rts

snap_in:
        movem.l d0/a0-a1,-(sp)
        move.w  (a0)+,mw
        move.w  (a0)+,mh
        move.l  map_img,a1
        lea     MAP_HEADER(a1),a1
        move.w  mw,d0
        mulu.w  mh,d0
        bra.s   .go
.cell:  move.w  (a0)+,(a1)+
.go:    subq.l  #1,d0
        bpl.s   .cell
        movem.l (sp)+,d0/a0-a1
        rts

undo:   move.l  redo_mem,a0                     ; as it is, to be done again
        lea     redo_head,a1
        bsr     push_snap
        move.l  undo_mem,a0
        lea     undo_head,a1
        bsr     pop_snap
        beq.s   .done
        move.l  redo_mem,a0                     ; (nothing to undo: as it was)
        lea     redo_head,a1
        bsr     pop_snap
        bsr     beep
        rts
.done:  move.w  #1,modified
        bra     clamp_scroll

redo:   move.l  undo_mem,a0
        lea     undo_head,a1
        bsr     push_snap
        move.l  redo_mem,a0
        lea     redo_head,a1
        bsr     pop_snap
        beq.s   .done
        move.l  undo_mem,a0
        lea     undo_head,a1
        bsr     pop_snap
        bsr     beep
        rts
.done:  move.w  #1,modified
        bra     clamp_scroll

; ── Drawing on the map ──────────────────────────────────────────────────────

; → A0: cell D0, D1 (x, y)'s word
cell_at:
        move.l  d2,-(sp)
        move.w  d1,d2
        mulu.w  mw,d2
        add.w   d0,d2
        and.l   #$FFFF,d2
        move.l  map_img,a0
        lea     MAP_HEADER(a0),a0
        lea     (a0,d2.l*2),a0
        move.l  (sp)+,d2
        rts

; Cell D0, D1 set to D2 (outside the map: nothing)
set_cell:
        move.l  a0,-(sp)
        cmp.w   mw,d0
        bhs.s   .out
        cmp.w   mh,d1
        bhs.s   .out
        bsr     cell_at
        move.w  d2,(a0)
.out:   move.l  (sp)+,a0
        rts

; The cells from D0, D1 to D3, D4 set to D2 (Bresenham's)
cell_line:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #1,d5
        move.w  d3,d6
        sub.w   d0,d6                           ; across …
        bpl.s   .right
        neg.w   d6
        moveq   #-1,d5
.right: move.w  d5,a0
        moveq   #1,d5
        move.w  d4,d7
        sub.w   d1,d7                           ; … and down (as less than 0)
        bpl.s   .down
        neg.w   d7
        moveq   #-1,d5
.down:  move.w  d5,a1
        neg.w   d7
        move.w  d6,d5                           ; the error
        add.w   d7,d5
.dot:   bsr     set_cell
        cmp.w   d0,d3
        bne.s   .on
        cmp.w   d1,d4
        beq.s   .done
.on:    move.w  d5,-(sp)
        add.w   d5,d5
        cmp.w   d7,d5
        blt.s   .across
        add.w   d7,(sp)
        add.w   a0,d0
.across:
        cmp.w   d6,d5
        bgt.s   .next
        add.w   d6,(sp)
        add.w   a1,d1
.next:  move.w  (sp)+,d5
        bra.s   .dot
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The box from D0, D1 to D3, D4 (corners either way) set to D2: filled, or (D5 ≠ 0) its edge
cell_box:
        movem.l d0-d7,-(sp)
        cmp.w   d0,d3                           ; (D6, D7 the top left; D3, D4 the bottom right)
        bge.s   .x_at
        exg     d0,d3
.x_at:     cmp.w   d1,d4
        bge.s   .y_at
        exg     d1,d4
.y_at:     move.w  d0,d6
        move.w  d1,d7
.row:   move.w  d6,d0
.col:   tst.w   d5                              ; (the edge only: on it?)
        beq.s   .set
        cmp.w   d6,d0
        beq.s   .set
        cmp.w   d3,d0
        beq.s   .set
        cmp.w   d7,d1
        beq.s   .set
        cmp.w   d4,d1
        bne.s   .skip
.set:   bsr     set_cell
.skip:  addq.w  #1,d0
        cmp.w   d3,d0
        ble.s   .col
        addq.w  #1,d1
        cmp.w   d4,d1
        ble.s   .row
        movem.l (sp)+,d0-d7
        rts

; Cells D0, D1 and those alike that touch them (left, right, up, down) set to D2 (a fill)
cell_fill:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     cell_at
        move.w  (a0),d3                         ; what is there
        cmp.w   d2,d3
        beq     .done
        move.l  stack,a1
        move.l  a1,a2
        move.w  d1,d4                           ; (cells pushed as y × width + x, a long each)
        mulu.w  mw,d4
        add.w   d0,d4
        and.l   #$FFFF,d4
        move.l  d4,(a2)+
        move.l  map_img,a0
        lea     MAP_HEADER(a0),a0
.pop:   cmp.l   a1,a2
        beq.s   .done
        move.l  -(a2),d4
        cmp.w   (a0,d4.l*2),d3
        bne.s   .pop
        move.w  d2,(a0,d4.l*2)
        move.l  d4,d5                           ; its x and y
        divu.w  mw,d5
        move.l  d5,d6
        swap    d6                              ; (D6 x, D5 y)
        tst.w   d6                              ; left …
        beq.s   .noleft
        move.l  d4,d7
        subq.l  #1,d7
        bsr.s   .push
.noleft:
        move.w  d6,d7                           ; … right …
        addq.w  #1,d7
        cmp.w   mw,d7
        bhs.s   .noright
        move.l  d4,d7
        addq.l  #1,d7
        bsr.s   .push
.noright:
        tst.w   d5                              ; … up …
        beq.s   .noup
        move.l  d4,d7
        moveq   #0,d0
        move.w  mw,d0
        sub.l   d0,d7
        bsr.s   .push
.noup:  move.w  d5,d7                           ; … down
        addq.w  #1,d7
        cmp.w   mh,d7
        bhs.s   .pop
        move.l  d4,d7
        moveq   #0,d0
        move.w  mw,d0
        add.l   d0,d7
        bsr.s   .push
        bra.s   .pop
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
.push:  cmp.w   (a0,d7.l*2),d3                  ; (only those alike)
        bne.s   .pushed
        move.l  d7,(a2)+
.pushed:
        rts

; → D0, D1: the cell at the point D1, D2 of the window (in the map's view, clamped to the map),
; Z clear if the point is not over the map
point_cell:
        movem.l d2-d3,-(sp)
        sub.w   #VIEW_X,d1
        bmi.s   .no
        sub.w   #VIEW_Y,d2
        bmi.s   .no
        and.l   #$FFFF,d1
        divu.w  dsz,d1
        and.l   #$FFFF,d2
        divu.w  dsz,d2
        cmp.w   vw,d1                           ; (in the view's whole cells)
        bhs.s   .no
        cmp.w   vh,d2
        bhs.s   .no
        move.w  d1,d0
        add.w   scroll_x,d0
        move.w  d2,d1
        add.w   scroll_y,d1
        cmp.w   mw,d0
        bhs.s   .no
        cmp.w   mh,d1
        bhs.s   .no
        and.l   #$FFFF,d0
        and.l   #$FFFF,d1
        movem.l (sp)+,d2-d3
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d2-d3
        andi.b  #$FB,ccr                        ; (Z clear)
        rts

; ── Pressed, dragged, let go ────────────────────────────────────────────────

; D1, D2 = where, D3 = the keys held (MOD_RIGHT: the right button)
press:  cmp.l   #TOOL_H,d2
        blt     press_tools
        move.w  win_w,d4
        sub.w   #PAL_W,d4
        cmp.w   d4,d1
        bge     press_palette
        move.l  d3,d7
        bsr     point_cell                      ; → D0, D1
        bne     none
        move.w  chosen,d2                       ; what is drawn: the tile chosen, or none
        btst    #5,d7                           ; (MOD_RIGHT)
        beq.s   .left
        moveq   #-1,d2
.left:  btst    #2,d7                           ; Alt, or the Pick tool: the tile there chosen
        bne.s   .pick
        cmp.w   #T_PICK,tool
        beq.s   .pick
        move.w  d2,d_value
        bsr     remember
        move.w  d0,start_x
        move.w  d1,start_y
        move.w  d0,last_x
        move.w  d1,last_y
        moveq   #0,d5
        btst    #0,d7                           ; (MOD_SHIFT: a box's edge only)
        beq.s   .edge
        moveq   #1,d5
.edge:  move.w  d5,edge_only
        moveq   #1,d5                           ; (the button held: 1 left, 2 right)
        btst    #5,d7
        beq.s   .held
        moveq   #2,d5
.held:  move.w  d5,drawing
        cmp.w   #T_FILL,tool
        bne.s   .shape
        bsr     cell_fill
        clr.w   drawing
        bra     redraw
.shape: move.w  d0,d3
        move.w  d1,d4
        bsr     draw_tool
        bra     redraw
.pick:  bsr     cell_at
        move.w  (a0),chosen
        bsr     show_chosen
        bra     redraw

; The tool from the start to D3, D4 (Line and Box: from the map as it was at the start)
draw_tool:
        movem.l d0-d5/a0,-(sp)
        move.w  d_value,d2
        move.w  tool,d5
        cmp.w   #T_PENCIL,d5
        bne.s   .shape
        move.w  last_x,d0                       ; the pencil: on from where it was
        move.w  last_y,d1
        bsr     cell_line
        move.w  d3,last_x
        move.w  d4,last_y
        bra.s   .done
.shape: move.l  undo_mem,a0                     ; as it was: the last kept
        move.w  undo_head,d0
        subq.w  #1,d0
        bpl.s   .slot
        moveq   #UNDO_N-1,d0
.slot:  and.l   #$FFFF,d0
        mulu.l  #SNAP,d0
        add.l   d0,a0
        bsr     snap_in
        move.w  start_x,d0
        move.w  start_y,d1
        cmp.w   #T_LINE,d5
        bne.s   .box
        bsr     cell_line
        bra.s   .done
.box:   move.w  edge_only,d5
        bsr     cell_box
.done:  movem.l (sp)+,d0-d5/a0
        rts

; Held and moved: the tool on to where it is now
drag:   tst.w   drawing
        beq     none
        bsr     point_clamped                   ; → D0, D1 (the map's cell nearest)
        cmp.w   last_x,d0
        bne.s   .moved
        cmp.w   last_y,d1
        beq     none
.moved: move.w  d0,d3
        move.w  d1,d4
        bsr     draw_tool
        move.w  d3,last_x
        move.w  d4,last_y
        bra     redraw

; → D0, D1: the cell under the point D1, D2, clamped to the map and the view
point_clamped:
        movem.l d2-d3,-(sp)
        sub.w   #VIEW_X,d1
        bpl.s   .x_at
        moveq   #0,d1
.x_at:     sub.w   #VIEW_Y,d2
        bpl.s   .y_at
        moveq   #0,d2
.y_at:     and.l   #$FFFF,d1
        divu.w  dsz,d1
        and.l   #$FFFF,d2
        divu.w  dsz,d2
        move.w  d1,d0
        add.w   scroll_x,d0
        move.w  d2,d1
        add.w   scroll_y,d1
        move.w  mw,d3
        subq.w  #1,d3
        cmp.w   d3,d0
        bls.s   .inx
        move.w  d3,d0
.inx:   move.w  mh,d3
        subq.w  #1,d3
        cmp.w   d3,d1
        bls.s   .iny
        move.w  d3,d1
.iny:   and.l   #$FFFF,d0
        and.l   #$FFFF,d1
        movem.l (sp)+,d2-d3
        rts

; Each frame: the button let go (the drawing done); the pointer's cell (D2, D3) shown
tick:   tst.w   drawing
        beq.s   .hover
        move.w  INP+INP_MOUSE_BTN,d0
        cmp.w   #2,drawing
        beq.s   .right
        btst    #0,d0
        bne.s   .hover
        bra.s   .let
.right: btst    #1,d0
        bne.s   .hover
.let:   clr.w   drawing
.hover: move.l  d2,d1
        move.l  d3,d2
        bsr     point_cell
        beq.s   .over
        moveq   #-1,d0
        moveq   #-1,d1
.over:  cmp.w   hover_x,d0
        bne.s   .new
        cmp.w   hover_y,d1
        beq     none
.new:   move.w  d0,hover_x
        move.w  d1,hover_y
        bra     redraw

; A press on the tools' row: a tool, the map's width or height, the tiles' size, the zoom
press_tools:
        move.l  d3,d7
        move.w  d1,d6
        sub.w   #SEG_X,d6                       ; a tool?
        bmi     none
        cmp.w   #5*SEG_W,d6
        bhs.s   .steppers
        ext.l   d6
        divu.w  #SEG_W,d6
        move.w  d6,tool
        bra     redraw
.steppers:
        moveq   #1,d5                           ; (which end: −1 the left, 1 the right; Shift ten)
        lea     steppers,a0
.step:  move.w  (a0)+,d4                        ; its x (−1 after the last) …
        bmi     none
        move.w  (a0)+,d3                        ; … its width …
        move.w  (a0)+,d6                        ; … what it changes
        cmp.w   d4,d1
        blt.s   .step
        move.w  d4,d0
        add.w   d3,d0
        cmp.w   d0,d1
        bge.s   .step
        sub.w   d4,d1                           ; its left end, or its right
        cmp.w   #TB_H,d1
        blo.s   .less
        sub.w   #TB_H,d3
        cmp.w   d3,d1
        blo     none
        moveq   #1,d5
        bra.s   .which
.less:  moveq   #-1,d5
.which: btst    #0,d7                           ; (MOD_SHIFT: ten)
        beq.s   .one
        muls.w  #10,d5
.one:   cmp.w   #1,d6
        beq.s   .width
        cmp.w   #2,d6
        beq.s   .height
        cmp.w   #3,d6
        beq.s   .tiles
        move.w  zoom,d0                         ; the zoom: a size on
        add.w   d5,d0
        bsr     set_zoom
        bra     redraw
.tiles: move.w  tile_sz,d0                      ; the tiles' size: 8, 16, 32, 64
        tst.w   d5
        bmi.s   .smaller
        add.w   d0,d0
        cmp.w   #64,d0
        bls.s   .ts
        moveq   #64,d0
        bra.s   .ts
.smaller:
        lsr.w   #1,d0
        cmp.w   #8,d0
        bhs.s   .ts
        moveq   #8,d0
.ts:    move.w  d0,tile_sz
        bsr     cut_tiles
        move.w  #1,modified
        bra     redraw
.width: move.w  mw,d0
        add.w   d5,d0
        move.w  mh,d1
        bsr     resize
        bra     redraw
.height:
        move.w  mw,d0
        move.w  mh,d1
        add.w   d5,d1
        bsr     resize
        bra     redraw

; The steppers in the tools' row: x, width, what it changes (1 the width, 2 the height, 3 the tiles'
; size, 4 the zoom), −1 after
steppers:
        dc.w    MW_X,MW_W,1, MH_X,MW_W,2, TS_X,TS_W,3, ZM_X,ZM_W,4, -1

; The map D0 × D1 (cells, 1–256), what fits of it kept from its top left, the rest empty
resize: movem.l d0-d7/a0-a1,-(sp)
        cmp.w   #1,d0
        bge.s   .w1
        moveq   #1,d0
.w1:    cmp.w   #MAX_SIDE,d0
        ble.s   .w2
        move.w  #MAX_SIDE,d0
.w2:    cmp.w   #1,d1
        bge.s   .h1
        moveq   #1,d1
.h1:    cmp.w   #MAX_SIDE,d1
        ble.s   .h2
        move.w  #MAX_SIDE,d1
.h2:    cmp.w   mw,d0
        bne.s   .new
        cmp.w   mh,d1
        beq     .done
.new:   move.w  d0,d6                           ; (the new width and height)
        move.w  d1,d7
        bsr     remember
        move.l  before,a1                       ; the new cells, made in before …
        moveq   #0,d3                           ; (y)
.row:   moveq   #0,d2                           ; (x)
.col:   moveq   #-1,d4
        cmp.w   mw,d2
        bhs.s   .put
        cmp.w   mh,d3
        bhs.s   .put
        move.w  d2,d0
        move.w  d3,d1
        bsr     cell_at
        move.w  (a0),d4
.put:   move.w  d4,(a1)+
        addq.w  #1,d2
        cmp.w   d6,d2
        blo.s   .col
        addq.w  #1,d3
        cmp.w   d7,d3
        blo.s   .row
        move.w  d6,mw                           ; … then the map's
        move.w  d7,mh
        move.l  before,a1
        move.l  map_img,a0
        lea     MAP_HEADER(a0),a0
        move.w  d6,d0
        mulu.w  d7,d0
        bra.s   .go
.copy:  move.w  (a1)+,(a0)+
.go:    subq.l  #1,d0
        bpl.s   .copy
        bsr     clamp_scroll
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; A press on the tiles at the right: that one chosen (the first: none, to empty with)
press_palette:
        sub.w   d4,d1
        subq.w  #6,d1
        bmi     none
        sub.w   #VIEW_Y+18,d2
        bmi     none
        ext.l   d1
        divu.w  #PAL_CELL,d1
        cmp.w   #PAL_COLS,d1
        bhs     none
        ext.l   d2
        divu.w  #PAL_CELL,d2
        add.w   pal_top,d2
        mulu.w  #PAL_COLS,d2
        add.w   d1,d2
        subq.w  #1,d2                           ; (−1: none)
        cmp.w   shown_tiles,d2
        bge     none
        move.w  d2,chosen
        cmp.w   #T_PICK,tool                    ; (picked: drawn with next)
        bne     redraw
        move.w  #T_PENCIL,tool
        bra     redraw

; The tile chosen seen among those at the right (scrolled to it)
show_chosen:
        movem.l d0-d1,-(sp)
        move.w  chosen,d0
        addq.w  #1,d0
        ext.l   d0
        divu.w  #PAL_COLS,d0                    ; (its row)
        cmp.w   pal_top,d0
        bhs.s   .below
        move.w  d0,pal_top
        bra.s   .done
.below: move.w  pal_rows,d1
        add.w   pal_top,d1
        cmp.w   d1,d0
        blo.s   .done
        sub.w   pal_rows,d0
        addq.w  #1,d0
        move.w  d0,pal_top
.done:  movem.l (sp)+,d0-d1
        rts

; The wheel (D1 steps): over the tiles they scroll; else the map, down (with Shift across)
wheel:  move.w  win_w,d4
        sub.w   #PAL_W,d4
        cmp.w   d4,d2
        bge.s   .tiles
        move.w  INP+INP_MODS,d0
        btst    #0,d0
        bne.s   .across
        add.w   d1,scroll_y
        bsr     clamp_scroll
        bra     redraw
.across:
        add.w   d1,scroll_x
        bsr     clamp_scroll
        bra     redraw
.tiles: move.w  pal_top,d0
        add.w   d1,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,pal_top
        bsr     clamp_palette
        bra     redraw

; The map's scroll kept within it (the view's whole cells)
clamp_scroll:
        movem.l d0,-(sp)
        move.w  mw,d0
        sub.w   vw,d0
        bpl.s   .x_at
        moveq   #0,d0
.x_at:     cmp.w   scroll_x,d0
        bge.s   .xmax
        move.w  d0,scroll_x
.xmax:  tst.w   scroll_x
        bpl.s   .y_at
        clr.w   scroll_x
.y_at:     move.w  mh,d0
        sub.w   vh,d0
        bpl.s   .y2
        moveq   #0,d0
.y2:    cmp.w   scroll_y,d0
        bge.s   .ymax
        move.w  d0,scroll_y
.ymax:  tst.w   scroll_y
        bpl.s   .done
        clr.w   scroll_y
.done:  movem.l (sp)+,d0
        rts

clamp_palette:
        movem.l d0-d1,-(sp)
        move.w  shown_tiles,d0                  ; (its rows, the empty one first)
        addq.w  #PAL_COLS,d0
        ext.l   d0
        divu.w  #PAL_COLS,d0
        sub.w   pal_rows,d0
        bpl.s   .max
        moveq   #0,d0
.max:   cmp.w   pal_top,d0
        bge.s   .done
        move.w  d0,pal_top
.done:  movem.l (sp)+,d0-d1
        rts

; The zoom D0 (a place in cell_sizes, kept within it): the cells shown so large
set_zoom:
        movem.l d0/a0,-(sp)
        tst.w   d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.w   #ZOOMS-1,d0
        ble.s   .high
        moveq   #ZOOMS-1,d0
.high:  move.w  d0,zoom
        lea     cell_sizes,a0
        add.w   d0,d0
        move.w  (a0,d0.w),dsz
        movem.l (sp)+,d0/a0
        rts

; ── Keys and the menu ──────────────────────────────────────────────────────

key:    tst.l   d1
        beq     .key
        cmp.b   #'A',d1                         ; (letters as small ones)
        blo.s   .small
        cmp.b   #'Z',d1
        bhi.s   .small
        or.b    #$20,d1
.small:
        lea     tool_keys,a0                    ; the tools' letters
        moveq   #0,d0
.tk:    move.b  (a0)+,d4
        beq.s   .chars
        cmp.b   d4,d1
        beq.s   .tool
        addq.w  #1,d0
        bra.s   .tk
.tool:  move.w  d0,tool
        bra     redraw
.chars: cmp.b   #'g',d1
        beq     .grid
        cmp.b   #'+',d1
        beq.s   .in
        cmp.b   #'=',d1
        beq.s   .in
        cmp.b   #'-',d1
        beq.s   .out
        cmp.b   #'[',d1
        beq.s   .before
        cmp.b   #']',d1
        beq.s   .after
        bra     none
.in:    move.w  zoom,d0
        addq.w  #1,d0
        bsr     set_zoom
        bra     redraw
.out:   move.w  zoom,d0
        subq.w  #1,d0
        bsr     set_zoom
        bra     redraw
.before:
        move.w  chosen,d0
        subq.w  #1,d0
        cmp.w   #-1,d0
        bge.s   .chosen
        moveq   #-1,d0
        bra.s   .chosen
.after: move.w  chosen,d0
        addq.w  #1,d0
        cmp.w   shown_tiles,d0
        blt.s   .chosen
        move.w  shown_tiles,d0
        subq.w  #1,d0
.chosen:
        move.w  d0,chosen
        bsr     show_chosen
        bra     redraw
.grid:  eor.w   #1,grid
        bra     redraw
.key:   btst    #3,d3                           ; Cmd: the menu's keys
        beq.s   .plain
        cmp.w   #KEY_Z,d2
        bne.s   .notz
        btst    #0,d3
        bne     menu_redo
        bra     menu_undo
.notz:  cmp.w   #KEY_S,d2
        bne.s   .nots
        btst    #0,d3                           ; (Shift+Cmd+S: Save As)
        bne     menu_saveas
        bra     menu_save
.nots:
        cmp.w   #KEY_O,d2
        beq     menu_open
        cmp.w   #KEY_N,d2
        beq     menu_new
        cmp.w   #KEY_T,d2
        beq     menu_tileset
        bra     none
.plain: cmp.w   #KEY_LEFT,d2                    ; the arrows: the map scrolled
        bne.s   .notl
        subq.w  #1,scroll_x
        bra.s   .scrolled
.notl:  cmp.w   #KEY_RIGHT,d2
        bne.s   .notr
        addq.w  #1,scroll_x
        bra.s   .scrolled
.notr:  cmp.w   #KEY_UP,d2
        bne.s   .notu
        subq.w  #1,scroll_y
        bra.s   .scrolled
.notu:  cmp.w   #KEY_DOWN,d2
        bne     none
        addq.w  #1,scroll_y
.scrolled:
        bsr     clamp_scroll
        bra     redraw

menu_chosen:
        cmp.w   #M_NEW,d1
        beq.s   menu_new
        cmp.w   #M_OPEN,d1
        beq.s   menu_open
        cmp.w   #M_SAVE,d1
        beq     menu_save
        cmp.w   #M_SAVEAS,d1
        beq     menu_saveas
        cmp.w   #M_TILESET,d1
        beq     menu_tileset
        cmp.w   #M_UNDO,d1
        beq     menu_undo
        cmp.w   #M_REDO,d1
        beq     menu_redo
        cmp.w   #M_GRID,d1
        bne     none
        eor.w   #1,grid
        bra     redraw

menu_new:
        tst.w   modified                        ; (changed: asked first)
        beq.s   .new
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Throw Away, 2 Cancel
        cmp.l   #1,d0
        bne     redraw
.new:   bsr     new_map
        bra     redraw

menu_open:
        moveq   #FS_OPEN,d0
        moveq   #B_OPEN,d1
        lea     map_path,a0
        tst.b   (a0)
        bne.s   .from
        sub.l   a0,a0
.from:  lea     kinds_map,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

menu_save:
        tst.b   map_path
        beq.s   menu_saveas
        lea     map_path,a0
        bsr     save_map
        bra     redraw

menu_saveas:
        bsr     ask_save_as
        bra     redraw

; The file sheet to save as (where it is, or a new name at the drive's top)
ask_save_as:
        movem.l d0-d1/a0-a2,-(sp)
        lea     map_path,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: moveq   #FS_SAVE,d0
        moveq   #B_SAVE,d1
        lea     kinds_map,a1
        lea     txt_t_save,a2
        bsr     fs_start
        movem.l (sp)+,d0-d1/a0-a2
        rts

menu_tileset:
        moveq   #FS_OPEN,d0
        moveq   #B_TILESET,d1
        lea     tileset_abs,a0
        tst.b   (a0)
        bne.s   .from
        lea     map_path,a0
        tst.b   (a0)
        bne.s   .from
        sub.l   a0,a0
.from:  lea     kinds_png,a1
        lea     txt_t_tileset,a2
        bsr     fs_start
        bra     redraw

menu_undo:
        bsr     undo
        bra     redraw

menu_redo:
        bsr     redo
        bra     redraw

; The file sheet's file chosen (A0, D1 what for): a map opened or saved, a tileset read
fs_chosen:
        cmp.w   #B_OPEN,d1
        bne.s   .notopen
        bsr     open_map
        bra     redraw
.notopen:
        cmp.w   #B_TILESET,d1
        bne.s   .save
        bsr     load_tileset
        bne     redraw
        move.w  #1,modified
        bra     redraw
.save:  bsr     save_map
        bne     redraw
        tst.w   after_save                      ; (saved as it was to close: closed)
        beq.s   .saved
        clr.w   after_save
        moveq   #APP_CLOSE,d0
        rts
.saved: bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

; D1, D2 = its contents' size: the tools, the map, the tiles at the right, the status line (not yet
; opened, as a NovaOS before 0.9 could draw it: nothing)
draw:   tst.l   map_img
        beq     none
        cmp.w   #MIN_W,d1
        bge.s   .w_at
        move.w  #MIN_W,d1
.w_at:     cmp.w   #MIN_H,d2
        bge.s   .h_at
        move.w  #MIN_H,d2
.h_at:     move.w  d1,win_w
        move.w  d2,win_h
        moveq   #0,d1                           ; the window's pixels, for the blitter
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,stride
        bsr     layout
        bsr     clamp_scroll
        bsr     clamp_palette
        moveq   #0,d1                           ; the window's ground
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        bsr     draw_tools
        bsr     draw_view
        bsr     draw_palette
        bsr     blit_wait                       ; (the tiles in place before what goes over them)
        bsr     draw_overlay
        bsr     draw_status
        bra     none

; The view's and the tiles' sizes from the window's
layout: movem.l d0-d1,-(sp)
        move.w  win_w,d0                        ; the view: its whole cells
        sub.w   #PAL_W+VIEW_X+6,d0
        move.w  d0,view_w
        ext.l   d0
        divu.w  dsz,d0
        move.w  d0,vw
        move.w  win_h,d0
        sub.w   #VIEW_Y+STATUS_H+4,d0
        move.w  d0,view_h
        ext.l   d0
        divu.w  dsz,d0
        move.w  d0,vh
        move.w  view_h,d0                       ; the tiles' rows seen
        sub.w   #18,d0
        ext.l   d0
        divu.w  #PAL_CELL,d0
        move.w  d0,pal_rows
        move.w  tile_count,d0                   ; the tiles shown: the tileset's, or (none) 64
        tst.w   has_sheet
        bne.s   .shown
        moveq   #64,d0
.shown: move.w  d0,shown_tiles
        movem.l (sp)+,d0-d1
        rts

; The tools' row: the tools, the width, the height, the tiles' size, the zoom
draw_tools:
        lea     tool_labels,a0
        moveq   #SEG_X,d1
        moveq   #TB_Y,d2
        moveq   #SEG_W,d3
        moveq   #TB_H,d4
        moveq   #0,d5
        move.w  tool,d5
        rom     ROM_GUISEGMENTS
        lea     line_buf,a1                     ; "W 40"
        lea     txt_w,a0
        bsr     append
        moveq   #0,d0
        move.w  mw,d0
        bsr     put_num
        move.l  #MW_X,d1
        moveq   #MW_W,d3
        bsr     .stepper
        lea     line_buf,a1                     ; "H 12"
        lea     txt_h,a0
        bsr     append
        moveq   #0,d0
        move.w  mh,d0
        bsr     put_num
        move.l  #MH_X,d1
        moveq   #MW_W,d3
        bsr     .stepper
        lea     line_buf,a1                     ; "Tiles 16"
        lea     txt_tiles,a0
        bsr     append
        moveq   #0,d0
        move.w  tile_sz,d0
        bsr     put_num
        move.l  #TS_X,d1
        move.l  #TS_W,d3
        bsr     .stepper
        lea     line_buf,a1                     ; "Zoom 200%"
        lea     txt_zoom,a0
        bsr     append
        moveq   #0,d0
        move.w  dsz,d0
        mulu.w  #100,d0
        divu.w  tile_sz,d0
        and.l   #$FFFF,d0
        bsr     put_num
        move.b  #'%',(a1)+
        clr.b   (a1)
        move.l  #ZM_X,d1
        move.l  #ZM_W,d3
        bsr     .stepper
        moveq   #0,d1                           ; a line under the row
        move.l  #TOOL_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts
.stepper:
        lea     line_buf,a0
        moveq   #TB_Y,d2                        ; (D3: its width)
        moveq   #TB_H,d4
        rom     ROM_GUISTEPPER
        rts

; The map: its ground (outside it the window's), then each whole cell seen: a tile of the
; tileset (by the blitter), or without one a colour of its number
draw_view:
        movem.l d0-d7/a0,-(sp)
        moveq   #VIEW_X,d1                      ; the view's ground, round the map
        moveq   #VIEW_Y,d2
        moveq   #0,d3
        move.w  view_w,d3
        moveq   #0,d4
        move.w  view_h,d4
        move.l  #C_SHADE,d5
        rom     ROM_GFXFILL
        move.w  mw,d3                           ; the map's part of it: dark
        sub.w   scroll_x,d3
        cmp.w   vw,d3
        bls.s   .w_at
        move.w  vw,d3
.w_at:     mulu.w  dsz,d3
        move.w  mh,d4
        sub.w   scroll_y,d4
        cmp.w   vh,d4
        bls.s   .h_at
        move.w  vh,d4
.h_at:     mulu.w  dsz,d4
        moveq   #VIEW_X,d1
        moveq   #VIEW_Y,d2
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        moveq   #0,d7                           ; each cell seen: D6 x, D7 y in the view
.row:   moveq   #0,d6
.col:   move.w  d6,d0
        add.w   scroll_x,d0
        cmp.w   mw,d0
        bhs.s   .next
        move.w  d7,d1
        add.w   scroll_y,d1
        cmp.w   mh,d1
        bhs.s   .next
        bsr     cell_at
        move.w  (a0),d0
        bmi.s   .next
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  dsz,d1
        add.l   #VIEW_X,d1
        moveq   #0,d2
        move.w  d7,d2
        mulu.w  dsz,d2
        add.l   #VIEW_Y,d2
        moveq   #0,d3
        move.w  dsz,d3
        bsr     draw_tile
.next:  addq.w  #1,d6
        cmp.w   vw,d6
        blo.s   .col
        addq.w  #1,d7
        cmp.w   vh,d7
        blo.s   .row
        movem.l (sp)+,d0-d7/a0
        rts

; Tile D0 at D1, D2, D3 pixels across: the tileset's, scaled by the blitter; without one (or one
; past its last) a colour of its number, its number on it if there is room
draw_tile:
        movem.l d0-d7/a0-a1,-(sp)
        tst.w   has_sheet
        beq     .colour
        cmp.w   tile_count,d0
        bhs     .colour
        moveq   #0,d4                           ; where it is in the tileset
        move.w  d0,d4
        divu.w  sheet_cols,d4                   ; (its row; its column after it)
        move.l  d4,d5
        swap    d5
        mulu.w  tile_sz,d4
        mulu.w  sheet_w,d4
        mulu.w  tile_sz,d5
        and.l   #$FFFF,d5
        add.l   d5,d4
        add.l   sheet,d4
        move.l  d2,d5                           ; where it goes in the window
        mulu.l  stride,d5
        add.l   d1,d5
        add.l   canvas,d5
        lea     BLT,a0
        move.l  d4,BLT_SRC(a0)
        moveq   #0,d0
        move.w  sheet_w,d0
        move.l  d0,BLT_SRC_STRIDE(a0)
        move.l  d5,BLT_DST(a0)
        move.l  stride,BLT_DST_STRIDE(a0)
        move.w  d3,BLT_W(a0)
        move.w  d3,BLT_H(a0)
        move.w  tile_sz,BLT_SRC_W(a0)
        move.w  tile_sz,BLT_SRC_H(a0)
        clr.w   BLT_FORMAT(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        bra.s   .done
.colour:
        move.l  d3,d4                           ; a colour of its number
        moveq   #0,d5
        move.w  d0,d5
        divu.w  #COLOURS,d5
        swap    d5
        lea     tile_colours,a0
        move.b  (a0,d5.w),d5
        and.l   #$FF,d5
        move.l  d0,d7
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFILL
        cmp.w   #14,d3                          ; (room: its number on it)
        blo.s   .done
        and.l   #$FFFF,d7
        move.l  d7,d0
        lea     num_buf2,a1
        bsr     put_num
        lea     num_buf2,a0
        addq.l  #1,d1
        addq.l  #1,d2
        move.l  #C_SNOW,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Until the blitter is done (what the CPU draws over its tiles then stays)
blit_wait:
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
        rts

; Over the map: the grid, the cell under the pointer; over the tiles: the one chosen
draw_overlay:
        movem.l d0-d7,-(sp)
        tst.w   grid
        beq     .hover
        move.w  mw,d6                           ; the map's seen width and height in pixels
        sub.w   scroll_x,d6
        cmp.w   vw,d6
        bls.s   .gw
        move.w  vw,d6
.gw:    move.w  mh,d7
        sub.w   scroll_y,d7
        cmp.w   vh,d7
        bls.s   .gh
        move.w  vh,d7
.gh:    moveq   #1,d0                           ; the columns' lines
.vline: cmp.w   d6,d0
        bhs.s   .hlines
        moveq   #0,d1
        move.w  d0,d1
        mulu.w  dsz,d1
        add.l   #VIEW_X,d1
        moveq   #VIEW_Y,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  d7,d4
        mulu.w  dsz,d4
        moveq   #C_GRIDLINE,d5
        movem.l d0,-(sp)
        rom     ROM_GFXFILL
        movem.l (sp)+,d0
        addq.w  #1,d0
        bra.s   .vline
.hlines:
        moveq   #1,d0
.hline: cmp.w   d7,d0
        bhs.s   .hover
        moveq   #VIEW_X,d1
        moveq   #0,d2
        move.w  d0,d2
        mulu.w  dsz,d2
        add.l   #VIEW_Y,d2
        moveq   #0,d3
        move.w  d6,d3
        mulu.w  dsz,d3
        moveq   #1,d4
        moveq   #C_GRIDLINE,d5
        movem.l d0,-(sp)
        rom     ROM_GFXFILL
        movem.l (sp)+,d0
        addq.w  #1,d0
        bra.s   .hline
.hover: move.w  hover_x,d1                      ; the cell under the pointer
        bmi.s   .chosen
        sub.w   scroll_x,d1
        bmi.s   .chosen
        cmp.w   vw,d1
        bhs.s   .chosen
        move.w  hover_y,d2
        sub.w   scroll_y,d2
        bmi.s   .chosen
        cmp.w   vh,d2
        bhs.s   .chosen
        mulu.w  dsz,d1
        add.l   #VIEW_X,d1
        mulu.w  dsz,d2
        add.l   #VIEW_Y,d2
        moveq   #0,d3
        move.w  dsz,d3
        move.l  d3,d4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFRAME
.chosen:
        move.w  chosen,d0                       ; the tile chosen, framed among those at the right
        addq.w  #1,d0
        ext.l   d0
        divu.w  #PAL_COLS,d0
        sub.w   pal_top,d0
        bmi.s   .done
        cmp.w   pal_rows,d0
        bhs.s   .done
        moveq   #0,d2
        move.w  d0,d2
        mulu.w  #PAL_CELL,d2
        add.l   #VIEW_Y+18,d2
        swap    d0
        moveq   #0,d1
        move.w  d0,d1
        mulu.w  #PAL_CELL,d1
        add.w   pal_x,d1
        moveq   #PAL_CELL,d3
        moveq   #PAL_CELL,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFRAME
.done:  movem.l (sp)+,d0-d7
        rts

; At the right: the tiles, the first none (to empty with), each at 16 × 16, from the row pal_top
draw_palette:
        movem.l d0-d7/a0,-(sp)
        move.w  win_w,d0
        sub.w   #PAL_W-6,d0
        move.w  d0,pal_x
        lea     txt_tilesof,a0                  ; its heading: "Tiles", or none chosen yet
        tst.w   has_sheet
        bne.s   .head
        lea     txt_notiles,a0
.head:  moveq   #0,d1
        move.w  pal_x,d1
        moveq   #VIEW_Y+2,d2
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1                           ; their ground
        move.w  pal_x,d1
        move.l  #VIEW_Y+18,d2
        move.l  #PAL_COLS*PAL_CELL,d3
        moveq   #0,d4
        move.w  pal_rows,d4
        mulu.w  #PAL_CELL,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        moveq   #0,d7                           ; each one seen
.row:   moveq   #0,d6
.col:   move.w  d7,d0
        add.w   pal_top,d0
        mulu.w  #PAL_COLS,d0
        add.w   d6,d0
        subq.w  #1,d0                           ; (−1: none)
        cmp.w   shown_tiles,d0
        bge     .done
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  #PAL_CELL,d1
        add.w   pal_x,d1
        addq.l  #1,d1
        moveq   #0,d2
        move.w  d7,d2
        mulu.w  #PAL_CELL,d2
        add.l   #VIEW_Y+19,d2
        moveq   #PAL_TILE,d3
        tst.w   d0
        bmi.s   .empty
        bsr     draw_tile
        bra.s   .next
.empty: moveq   #PAL_TILE,d4                    ; none: a cross
        moveq   #0,d0
.cross: movem.l d1-d2,-(sp)
        add.l   d0,d1
        add.l   d0,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_SILVER,d5
        movem.l d0,-(sp)
        rom     ROM_GFXFILL
        movem.l (sp)+,d0
        movem.l (sp)+,d1-d2
        movem.l d1-d2,-(sp)
        add.l   #PAL_TILE-1,d1
        sub.l   d0,d1
        add.l   d0,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_SILVER,d5
        movem.l d0,-(sp)
        rom     ROM_GFXFILL
        movem.l (sp)+,d0
        movem.l (sp)+,d1-d2
        addq.w  #1,d0
        cmp.w   #PAL_TILE,d0
        blo.s   .cross
.next:  addq.w  #1,d6
        cmp.w   #PAL_COLS,d6
        blo     .col
        addq.w  #1,d7
        cmp.w   pal_rows,d7
        blo     .row
.done:  movem.l (sp)+,d0-d7/a0
        rts

; At the foot: the cell under the pointer and its tile, the tile chosen; a message, or the file
draw_status:
        movem.l d0-d5/a0-a1,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     line_buf,a1
        move.w  hover_x,d0
        bmi.s   .nohover
        lea     txt_cell,a0                     ; "Cell 12, 4: tile 37"
        bsr     append
        and.l   #$FFFF,d0
        bsr     put_num
        move.b  #',',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  hover_y,d0
        bsr     put_num
        move.b  #':',(a1)+
        move.b  #' ',(a1)+
        move.w  hover_x,d0
        move.w  hover_y,d1
        bsr     cell_at
        move.w  (a0),d0
        bsr     tile_text
        lea     txt_sep,a0
        bsr     append
.nohover:
        lea     txt_drawing,a0                  ; "Drawing with tile 5"
        bsr     append
        move.w  chosen,d0
        bsr     tile_text
        lea     line_buf,a0
        moveq   #VIEW_X,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H-3,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  msg,d0                          ; at the right: a message, or the map's file
        bne.s   .msg
        lea     map_path,a0
        bsr     last_part
        tst.b   (a0)
        bne.s   .said
        lea     txt_untitled_name,a0
        bra.s   .said
.msg:   move.l  d0,a0
.said:  move.l  a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,a0
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   d0,d1
        sub.l   #16,d1                          ; (clear of the window's sizing corner)
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H-3,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d5/a0-a1
        rts

; Tile D0 as words at A1 ("tile 37", or "empty"), A1 after them
tile_text:
        move.l  a0,-(sp)
        tst.w   d0
        bmi.s   .empty
        lea     txt_tile,a0
        bsr     append
        and.l   #$FFFF,d0
        bsr     put_num
        bra.s   .done
.empty: lea     txt_empty,a0
        bsr     append
.done:  move.l  (sp)+,a0
        rts

; The window's title: the map's file (a dot before it when it is changed and not saved)
make_title:
        movem.l a0-a1,-(sp)
        lea     title,a1
        tst.w   modified
        beq.s   .name
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
.name:  lea     map_path,a0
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

; The path at new_path cut after its last / (A1 left at its end)
cut_name:
        move.l  a0,-(sp)
        lea     new_path,a0
        move.l  a0,a1
.scan:  tst.b   (a0)
        beq.s   .cut
        cmp.b   #'/',(a0)+
        bne.s   .scan
        move.l  a0,a1
        bra.s   .scan
.cut:   clr.b   (a1)
        move.l  (sp)+,a0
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

; PNG: png_decode, as NovaOS reads them; the file sheet
        include "../png.s"
        include "../files.s"

        data

menu:   dc.l    txt_menu
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_TILESET
        dc.l    txt_m_tileset
        dc.w    0
        dc.l    0
        dc.w    M_UNDO
        dc.l    txt_m_undo
        dc.w    M_REDO
        dc.l    txt_m_redo
mi_grid:
        dc.w    M_GRID                          ; (MENU_CHECKED: the grid shown, ticks sets it)
        dc.l    txt_m_grid
        dc.w    -1

; The cells' sizes the zoom chooses among, in pixels
cell_sizes:
        dc.w    8,12,16,24,32,48,64
ZOOMS   equ     7

; Colours for tiles without a tileset (the cube's), by their number
tile_colours:
        dc.b    201,127,100,175,246,120,232,155,190,236,148,215
COLOURS equ     12
        even

tool_labels:    dc.b    "Pencil",0,"Line",0,"Box",0,"Fill",0,"Pick",0,0
tool_keys:      dc.b    "plbfi",0
map_types:      dc.b    "amosmap",0,"tmx",0,"tmj",0,0
kinds_map:      dc.b    ".amosmap",0,".tmx",0,".tmj",0,0
kinds_png:      dc.b    ".png",0,0
txt_dotmap:     dc.b    ".amosmap",0
title:          dc.b    "Map Editor"
                dcb.b   64-10,0
txt_title:      dc.b    "Map Editor",0
txt_menu:       dc.b    "Map",0
txt_m_new:      dc.b    "New Map",9,"Cmd+N",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_tileset:  dc.b    "Tileset",9,"Cmd+T",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_m_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_m_grid:     dc.b    "Grid",9,"G",0
txt_t_open:     dc.b    "Open a Map",0
txt_t_save:     dc.b    "Save the Map As",0
txt_t_tileset:  dc.b    "Choose a Tileset (a PNG)",0
txt_untitled:   dc.b    "/untitled.amosmap",0
txt_untitled_name:
                dc.b    "A new map, not saved yet",0
txt_hello:      dc.b    "Map > Tileset chooses the tiles: a PNG",0
txt_tilesof:    dc.b    "Tiles",0
txt_notiles:    dc.b    "No tileset",0          ; (in its column's width, in a look's wide letters too)
txt_w:          dc.b    "W ",0
txt_h:          dc.b    "H ",0
txt_tiles:      dc.b    "Tiles ",0
txt_zoom:       dc.b    "Zoom ",0
txt_cell:       dc.b    "Cell ",0
txt_tile:       dc.b    "tile ",0
txt_empty:      dc.b    "empty",0
txt_sep:        dc.b    "   ",0
txt_drawing:    dc.b    "Drawing with ",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "Not saved: the file could not be written",0
txt_readonly:   dc.b    "Not saved: the drive there is read only",0
txt_notmap:     dc.b    "Not a map that can be read",0
txt_toolarge:   dc.b    "That map is larger than 256 x 256",0
txt_nosheet:    dc.b    "Not a tileset that can be read (a PNG)",0
txt_sheetlarge: dc.b    "That picture is larger than 1024 x 1024",0
txt_sheetsmall: dc.b    "That picture is smaller than a tile",0
txt_ask:        dc.b    "Save the changes to the map before it closes?",0
txt_ask_buttons:
                dc.b    "Save|Don't Save|Cancel",0
txt_asknew:     dc.b    "Throw away the changes to this map for a new one?",0
txt_asknew_buttons:
                dc.b    "Throw Away|Cancel",0
        even
dither:         incbin  "../dither.bin"         ; (png.s: the cube's parts for each place in a 4 × 4 matrix)
icon_pic:       incbin  "mapedit_icon.bin"      ; (make_assets.py draws it)

        bss

keep:           ds.b    APP_KEEPSIZE            ; (its start: the map's file, opened again)
map_img:        ds.l    1                       ; its memory: the map's image (HOST_MAPREAD's) …
undo_mem:       ds.l    1                       ; … the maps kept to be undone …
redo_mem:       ds.l    1                       ; … and done again …
before:         ds.l    1                       ; … a map's cells being made …
fbuf:           ds.l    1                       ; … a file read …
sheet:          ds.l    1                       ; … the tileset's pixels …
stack:          ds.l    1                       ; … a fill's cells still to look at
canvas:         ds.l    1                       ; the window's pixels …
stride:         ds.l    1                       ; … and its bytes a line
msg:            ds.l    1                       ; a message at the status line's right, or 0
win_w:          ds.w    1
win_h:          ds.w    1
view_w:         ds.w    1                       ; the map's view in pixels …
view_h:         ds.w    1
vw:             ds.w    1                       ; … its whole cells across and down
vh:             ds.w    1
mw:             ds.w    1                       ; the map: its width and height in cells
mh:             ds.w    1
scroll_x:       ds.w    1                       ; the cell at the view's top left
scroll_y:       ds.w    1
tile_sz:        ds.w    1                       ; the tiles: their size …
zoom:           ds.w    1                       ; … the zoom (a place in cell_sizes) …
dsz:            ds.w    1                       ; … and a cell's size shown
has_sheet:      ds.w    1                       ; 1: a tileset read …
sheet_w:        ds.w    1
sheet_h:        ds.w    1
sheet_cols:     ds.w    1                       ; … its tiles a row …
tile_count:     ds.w    1                       ; … and in all
shown_tiles:    ds.w    1                       ; (the tiles at the right: the tileset's, or 64)
pal_x:          ds.w    1                       ; the tiles at the right: their left …
pal_top:        ds.w    1                       ; … the first row seen …
pal_rows:       ds.w    1                       ; … the rows seen
chosen:         ds.w    1                       ; the tile drawn with (−1: none)
tool:           ds.w    1                       ; T_…
grid:           ds.w    1
drawing:        ds.w    1                       ; the button held: 1 left, 2 right (0: not)
d_value:        ds.w    1                       ; (what it draws)
edge_only:      ds.w    1                       ; (Box with Shift)
start_x:        ds.w    1                       ; where it went down …
start_y:        ds.w    1
last_x:         ds.w    1                       ; … and the cell it was at last
last_y:         ds.w    1
hover_x:        ds.w    1                       ; the cell under the pointer (−1 none)
hover_y:        ds.w    1
modified:       ds.w    1
after_save:     ds.w    1                       ; (saved as it was to close)
undo_head:      ds.w    1                       ; the undo ring: its next place …
undo_n:         ds.w    1                       ; … and how many are kept (after it, as push_snap has it)
redo_head:      ds.w    1
redo_n:         ds.w    1
map_path:       ds.b    PATH                    ; the map's file ("" none yet)
tileset_abs:    ds.b    PATH                    ; the tileset's, from the drive's top
new_path:       ds.b    PATH
num_buf:        ds.b    16
num_buf2:       ds.b    16
line_buf:       ds.b    128
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
