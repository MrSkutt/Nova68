; NovaOS: a desktop for Nova 68, in 68040 assembler.
;
; The ROM starts it when the machine starts without a program (hold Shift for the ROM's
; program list). A menu bar with a clock, the drive on the desktop, and windows onto its
; folders: they are dragged by their title bars, sized from their bottom right corner,
; scrolled with the wheel, brought to the front with a click and closed with the red
; button. A double-click opens a folder in a window of its own, a text (source, Basic,
; notes) in a window that shows it with its lines numbered, or starts a program: the ROM
; runs it (ROM_RUN), and when it ends, starts NovaOS again, which finds its windows as they
; were (novaos.cfg). The green button, or a double-click on the title bar, makes a window as
; large as the screen and back; View shows a folder as icons or as a list with sizes and dates.
;
; How it is drawn: each window keeps its own picture in memory, drawn by the CPU when what
; is in it changes. The screen is put together by the blitter whenever something moves:
; the desktop, then each window from the back to the front with its shadow, then the menu
; bar and an open menu, into the screen not shown, which is shown at the next frame. The
; desktop's colour (0) and the shadows' (1) are set on every line by the line list, a
; gradient that costs nothing. The pointer is a sprite.
;
; The keys: Return opens what is chosen, Backspace goes up a folder, the arrows choose,
; Cmd/Ctrl+W closes the front window, Esc closes a menu.
;
; The screen's size is read from the video chip: change SCREEN_MODE for another.
;
; Build:  python3 make_assets.py   (the pictures, already made)
;         rmac -p -m68040 -i../../sdk -o novaos.n68 novaos.s

        include "nova68.i"
        include "assets.i"

SCREEN_MODE     equ     1                       ; 640 × 360, 256 colours
MENU_H          equ     19                      ; the menu bar
TITLE_H         equ     22                      ; a window's title bar
SB_W            equ     10                      ; its scroll bar
GRIP            equ     14                      ; the corner that sizes it
MIN_W           equ     180
MIN_H           equ     110
CELL_W          equ     84                      ; an icon and its name in a window
CELL_H          equ     62
MAX_WIN         equ     12
MAX_ENTRIES     equ     256
ENTRY           equ     64                      ; as HOST_DIRINFO writes it: size.l, time.l, name
PATH_MAX        equ     128
DOUBLE          equ     28                      ; frames between the clicks of a double-click
MENU_BUF_W      equ     256
MENU_BUF_H      equ     256
ITEM_H          equ     17
SEP_H           equ     7
SPR_POINTER     equ     255
DRIVE_W         equ     64                      ; the drive's place on the desktop

; a window
W_FLAGS         equ     0                       ; W  1 = in use
W_KIND          equ     2                       ; W  KIND_…
W_X             equ     4
W_Y             equ     6
W_W             equ     8
W_H             equ     10
W_CONTENT       equ     12                      ; L  the height of all its contents, pixels
W_SEL           equ     46                      ; W  the chosen entry, −1 = none
W_COUNT         equ     16                      ; W  the entries

W_COLS          equ     20
W_PRESSED       equ     22                      ; W  its close button held down
W_BUF           equ     24                      ; L  its picture, W_W a line
W_ENT           equ     28                      ; L  its entries
W_VIEW          equ     32                      ; W  a folder: 0 as icons, 1 as a list
W_ZOOMED        equ     34                      ; W  as large as the screen (its size before in W_SAVE)
W_SAVE          equ     36                      ; 4 × W  x, y, w, h before it was zoomed
W_ZPRESSED      equ     44                      ; W  its zoom button held down
W_BPRESSED      equ     18                      ; W  its back button held down
W_TEXT          equ     48                      ; L  a text window's file
W_LINES         equ     52                      ; L  where each of its lines starts (longs)
W_TEXTLEN       equ     56                      ; L  its length
W_SCROLL        equ     60                      ; L  how far its contents are scrolled, pixels
W_PATH          equ     64                      ; the folder from the drive's top ("" or "asm/demo/"), or the file
W_SIZE          equ     (64+PATH_MAX)
KIND_FOLDER     equ     1
KIND_ABOUT      equ     2
KIND_TEXT       equ     3
TEXT_MAX        equ     $100000                 ; a text window shows files up to 1 MB …
LINES_MAX       equ     32768                   ; … and lines
TEXT_COLS       equ     200
LINE_H          equ     11
LIST_HEAD       equ     18                      ; the list's header
LIST_ROW        equ     18

; dragging
DRAG_NONE       equ     0
DRAG_MOVE       equ     1
DRAG_SIZE       equ     2
DRAG_CLOSE      equ     3
DRAG_ZOOM       equ     4
DRAG_BACK       equ     5

; the menus' actions
ACT_ABOUT       equ     1
ACT_LIST        equ     2
ACT_OPEN        equ     3
ACT_CLOSE       equ     4
ACT_UP          equ     5
ACT_DRIVE       equ     6
ACT_ICONS       equ     7
ACT_LISTV       equ     8
ACT_NEWWIN      equ     9
BACK_X          equ     46                      ; the back button in a folder window's title bar

; what the menu bar holds
MENUS           equ     3

        text
start:  move.l  d0,entry_kind                   ; how the last program ended, if NovaOS is back
        move.l  d1,entry_code
        move.l  a1,heap                         ; the memory after the program is ours
        or.w    #INP_HIDEPOINTER,INP+INP_CTRL   ; NovaOS draws its own pointer
        lea     VID,a5
        move.w  #SCREEN_MODE,VID_MODE(a5)
        move.w  VID_WIDTH(a5),scr_w
        move.w  VID_HEIGHT(a5),scr_h
        moveq   #0,d0
        move.w  scr_w,d0
        mulu.w  scr_h,d0
        move.l  d0,scr_size
        lea     palette,a0
        lea     VID_PALETTE(a5),a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        bsr     allocate
        bsr     build_list
        bsr     clear_sprites
        bsr     layout_menus
        move.l  #-1,click_target
        move.w  #-1,menu_open
        move.w  #-1,menu_hover
        move.w  #-1,clock
        bsr     load_cfg
        tst.w   zcount
        bne.s   .shown
        lea     empty,a0                        ; the first time: the drive's window
        bsr     open_window
.shown: cmp.l   #2,entry_kind                   ; the program could not start
        bne.s   .ok
        bsr     beep
.ok:    bsr     render_desktop
        bsr     render_bar
        bsr     render_all
        bsr     compose
        move.l  #list,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)

; ════════════════════════════════════════════════════════════════════════
; The main loop: wait for the frame, look at the mouse and the keys, draw what changed
; ════════════════════════════════════════════════════════════════════════

main:   rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     update_clock
        bsr     handle_mouse
        bsr     handle_keys
        tst.w   dirty
        beq.s   .still
        clr.w   dirty
        bsr     compose
.still: bsr     draw_pointer
        bra.s   main

; ════════════════════════════════════════════════════════════════════════
; Memory, the screens and the line list
; ════════════════════════════════════════════════════════════════════════

; From the heap: two screens, the desktop, the menu bar, an open menu, and each window's
; picture (as large as the screen) and entries
allocate:
        movem.l d0-d2/a0,-(sp)
        move.l  heap,d0
        add.l   #15,d0
        and.b   #$F0,d0
        move.l  d0,screens
        add.l   scr_size,d0
        move.l  d0,screens+4
        add.l   scr_size,d0
        move.l  d0,desk_buf
        add.l   scr_size,d0
        move.l  d0,bar_buf
        moveq   #0,d1
        move.w  scr_w,d1
        mulu.w  #MENU_H,d1
        add.l   d1,d0
        move.l  d0,menu_buf
        add.l   #MENU_BUF_W*MENU_BUF_H,d0
        lea     wins,a0
        moveq   #MAX_WIN-1,d2
.win:   clr.w   W_FLAGS(a0)
        move.l  d0,W_BUF(a0)
        add.l   scr_size,d0
        move.l  d0,W_ENT(a0)
        add.l   #MAX_ENTRIES*ENTRY,d0
        move.l  d0,W_TEXT(a0)
        add.l   #TEXT_MAX,d0
        move.l  d0,W_LINES(a0)
        add.l   #LINES_MAX*4,d0
        lea     W_SIZE(a0),a0
        dbf     d2,.win
        move.l  d0,heap
        movem.l (sp)+,d0-d2/a0
        rts

; The line list: on every line colour 0, the desktop, and 1, its shadow: a gradient down the screen
DESK_R0         equ     30
DESK_G0         equ     48
DESK_B0         equ     110
DESK_R1         equ     122
DESK_G1         equ     70
DESK_B1         equ     150
build_list:
        movem.l d0-d7/a0,-(sp)
        lea     list,a0
        moveq   #0,d7
.line:  moveq   #0,d6                           ; how far down: 0 – 256
        move.w  d7,d6
        lsl.l   #8,d6
        divu.w  scr_h,d6
        moveq   #DESK_R0,d0
        moveq   #DESK_R1-DESK_R0,d1
        bsr.s   .mix
        move.l  d1,d3
        moveq   #DESK_G0,d0
        moveq   #DESK_G1-DESK_G0,d1
        bsr.s   .mix
        move.l  d1,d4
        moveq   #DESK_B0,d0
        moveq   #DESK_B1-DESK_B0,d1
        bsr.s   .mix
        move.l  d1,d5
        move.l  d3,d0                           ; the desktop: $FF, red, green, blue
        swap    d0
        lsl.l   #8,d4
        or.l    d4,d0
        or.l    d5,d0
        or.l    #$FF000000,d0
        lsr.l   #8,d4
        move.w  d7,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  d0,(a0)+
        mulu.w  #5,d3                           ; its shadow: 5/8 of it
        lsr.l   #3,d3
        mulu.w  #5,d4
        lsr.l   #3,d4
        mulu.w  #5,d5
        lsr.l   #3,d5
        move.l  d3,d0
        swap    d0
        lsl.l   #8,d4
        or.l    d4,d0
        or.l    d5,d0
        or.l    #$FF000000,d0
        move.w  d7,(a0)+
        move.w  #VID_PALETTE+4,(a0)+
        move.l  d0,(a0)+
        addq.w  #1,d7
        cmp.w   scr_h,d7
        blo.s   .line
        move.w  #COP_END,(a0)+
        movem.l (sp)+,d0-d7/a0
        rts
; D0 = the top's, D1 = the change down → D1 = D0 + D1 · D6 / 256
.mix:   muls.w  d6,d1
        asr.l   #8,d1
        add.l   d0,d1
        and.l   #$FF,d1
        rts

; ════════════════════════════════════════════════════════════════════════
; Putting the screen together, with the blitter
; ════════════════════════════════════════════════════════════════════════

compose:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  back,d0
        lsl.w   #2,d0
        lea     screens,a0
        move.l  (a0,d0.w),a3                    ; the screen not shown
        move.l  a3,cv_screen
        ; the desktop
        move.l  desk_buf,a0
        moveq   #0,d0
        move.w  scr_w,d0
        move.l  a3,a1
        move.l  d0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        moveq   #0,d4
        bsr     blt_copy
        ; the windows, from the back, each over its shadow
        lea     zorder,a2
        move.w  zcount,d7
        bra.s   .next
.win:   moveq   #0,d0
        move.b  (a2)+,d0
        bsr     win_ptr
        move.w  W_X(a0),d0
        addq.w  #3,d0
        move.w  W_Y(a0),d1
        addq.w  #4,d1
        move.w  W_W(a0),d2
        subq.w  #2,d2
        move.w  W_H(a0),d3
        subq.w  #2,d3
        moveq   #C_DESKSHADOW,d4
        bsr     screen_fill
        move.l  W_BUF(a0),a1
        move.w  W_X(a0),d0
        move.w  W_Y(a0),d1
        move.w  W_W(a0),d2
        move.w  W_H(a0),d3
        move.w  W_W(a0),d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.next:  dbf     d7,.win
        ; the menu bar, and the menu open under it
        move.l  bar_buf,a1
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #MENU_H,d3
        move.w  scr_w,d5
        moveq   #0,d4
        bsr     screen_blit
        move.w  menu_open,d0
        bmi.s   .flip
        lea     menu_x,a0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        subq.w  #8,d0
        move.w  d0,d6
        addq.w  #3,d0
        moveq   #MENU_H+3,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        moveq   #C_DESKSHADOW,d4
        bsr     screen_fill
        move.l  menu_buf,a1
        move.w  d6,d0
        moveq   #MENU_H-1,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        move.w  #MENU_BUF_W,d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.flip:  bsr     blt_wait
        move.l  a3,VID+VID_BITMAP               ; shown from the next frame
        eor.w   #1,back
        movem.l (sp)+,d0-d7/a0-a3
        rts

; A rectangle of colour D4 at D0, D1 (D2 × D3) on the screen being put together, cut to it
screen_fill:
        movem.l d0-d5/a1,-(sp)
        bsr     clip_screen
        tst.w   d2
        ble.s   .done
        tst.w   d3
        ble.s   .done
        move.l  cv_screen,a1
        moveq   #0,d5
        move.w  d1,d5
        mulu.w  scr_w,d5
        add.l   d5,a1
        ext.l   d0
        add.l   d0,a1
        moveq   #0,d1
        move.w  scr_w,d1
        bsr     blt_fill
.done:  movem.l (sp)+,d0-d5/a1
        rts

; A picture A1 (lines of D5 bytes) at D0, D1 (D2 × D3) on the screen being put together, cut to
; it; D4 = BLT_MASK for colour 0 see-through
screen_blit:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d0,d6                           ; where it should start
        move.w  d1,d7
        bsr     clip_screen
        tst.w   d2
        ble.s   .done
        tst.w   d3
        ble.s   .done
        move.w  d0,a0                           ; skip what was cut at the left and the top
        sub.w   d6,d0
        ext.l   d0
        add.l   d0,a1
        move.w  d1,d0
        sub.w   d7,d0
        mulu.w  d5,d0
        add.l   d0,a1
        move.w  a0,d0
        move.l  a1,a0                           ; the source
        move.l  cv_screen,a1
        moveq   #0,d6
        move.w  d1,d6
        mulu.w  scr_w,d6
        add.l   d6,a1
        ext.l   d0
        add.l   d0,a1
        moveq   #0,d0
        move.w  d5,d0                           ; the source's stride
        moveq   #0,d1
        move.w  scr_w,d1
        bsr     blt_copy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; D0, D1, D2, D3 (x, y, w, h) cut to the screen
clip_screen:
        move.l  d4,-(sp)
        tst.w   d0
        bpl.s   .left
        add.w   d0,d2
        moveq   #0,d0
.left:  tst.w   d1
        bpl.s   .top
        add.w   d1,d3
        moveq   #0,d1
.top:   move.w  d0,d4
        add.w   d2,d4
        sub.w   scr_w,d4
        ble.s   .right
        sub.w   d4,d2
.right: move.w  d1,d4
        add.w   d3,d4
        sub.w   scr_h,d4
        ble.s   .bottom
        sub.w   d4,d3
.bottom:
        move.l  (sp)+,d4
        rts

; The blitter: A0 (stride D0) → A1 (stride D1), D2 × D3, flags D4
blt_copy:
        movem.l d0-d1/a2,-(sp)
        lea     BLT,a2
        move.l  a0,BLT_SRC(a2)
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.l   BLT_SRC_W(a2)
        clr.w   BLT_FORMAT(a2)
        move.w  d4,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        movem.l (sp)+,d0-d1/a2
        rts

; A1 (stride D1), D2 × D3, filled with D4
blt_fill:
        move.l  a2,-(sp)
        lea     BLT,a2
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  d4,BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        move.l  (sp)+,a2
        rts

; Before the CPU draws into what the blitter may still be reading
blt_wait:
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
        rts

; ════════════════════════════════════════════════════════════════════════
; Drawing on a canvas: a picture in memory, a line of cv_stride bytes, cut to the clip
; ════════════════════════════════════════════════════════════════════════

; A0 = the picture, D0 = its line, D1, D2 = its width and height: the canvas, all of it the clip
use_canvas:
        move.l  a0,cv_buf
        move.w  d0,cv_stride
        clr.w   clip_x0
        clr.w   clip_y0
        move.w  d1,clip_x1
        move.w  d2,clip_y1
        rts

; D0, D1 → D2, D3: the clip (D2, D3 not included)
set_clip:
        move.w  d0,clip_x0
        move.w  d1,clip_y0
        move.w  d2,clip_x1
        move.w  d3,clip_y1
        rts

; D0 = x, D1 = y, D2 = w, D3 = h, D4 = colour
fill_rect:
        movem.l d0-d6/a0,-(sp)
        move.w  d0,d5
        add.w   d2,d5                           ; the right edge
        cmp.w   clip_x0,d0
        bge.s   .cl
        move.w  clip_x0,d0
.cl:     cmp.w   clip_x1,d5
        ble.s   .cr
        move.w  clip_x1,d5
.cr:     sub.w   d0,d5                           ; the width
        ble.s   .done
        move.w  d1,d6
        add.w   d3,d6
        cmp.w   clip_y0,d1
        bge.s   .ct
        move.w  clip_y0,d1
.ct:     cmp.w   clip_y1,d6
        ble.s   .bot
        move.w  clip_y1,d6
.bot:   sub.w   d1,d6                           ; the height
        ble.s   .done
        move.l  cv_buf,a0
        mulu.w  cv_stride,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0
        moveq   #0,d2
        move.w  cv_stride,d2
        sub.w   d5,d2                           ; to the next line
        subq.w  #1,d6
        subq.w  #1,d5
.row:   move.w  d5,d3
.px:    move.b  d4,(a0)+
        dbf     d3,.px
        add.l   d2,a0
        dbf     d6,.row
.done:  movem.l (sp)+,d0-d6/a0
        rts

; A frame round D0, D1, D2 × D3 in colour D4, a pixel wide
frame_rect:
        movem.l d0-d3,-(sp)
        move.w  d3,-(sp)
        moveq   #1,d3
        bsr     fill_rect                       ; top
        add.w   (sp),d1
        subq.w  #1,d1
        bsr     fill_rect                       ; bottom
        sub.w   (sp),d1
        addq.w  #1,d1
        move.w  (sp)+,d3
        move.w  d2,-(sp)
        moveq   #1,d2
        bsr     fill_rect                       ; left
        add.w   (sp)+,d0
        subq.w  #1,d0
        bsr     fill_rect                       ; right
        movem.l (sp)+,d0-d3
        rts

; A picture A0 of D2 × D3 at D0, D1; colour 0 see-through
draw_pic:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d2,d6                           ; its line
        moveq   #0,d7
.yy:     move.w  d1,d4
        add.w   d7,d4
        cmp.w   clip_y0,d4
        blt.s   .nexty
        cmp.w   clip_y1,d4
        bge.s   .done
        move.l  cv_buf,a1
        mulu.w  cv_stride,d4
        add.l   d4,a1
        moveq   #0,d5                           ; x in the picture
.xx:     move.b  (a0,d5.w),d4
        beq.s   .nextx
        move.w  d0,d3
        add.w   d5,d3
        cmp.w   clip_x0,d3
        blt.s   .nextx
        cmp.w   clip_x1,d3
        bge.s   .nextx
        move.b  d4,(a1,d3.w)
.nextx: addq.w  #1,d5
        cmp.w   d6,d5
        blo.s   .xx
.nexty: add.w   d6,a0
        addq.w  #1,d7
        move.w  (sp),d4                         ; (the height was D3, saved third: at 12(sp))
        cmp.w   14(sp),d7
        blo.s   .yy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The text A0 (UTF-8) at D0, D1 (the top of its letters' cell) in colour D2 → D0 = after it.
; D3: bit 0 bold, bit 1 every letter MONO_W wide (for code)
MONO_W          equ     6
draw_text:
        movem.l d1-d7/a0-a3,-(sp)
        lea     font,a2
        move.w  d0,d7                           ; x
.char:  bsr     next_glyph
        tst.l   d4
        bmi     .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5                    ; its width
        mulu.w  #FONT_H,d4
        lea     FONT_ROWS(a2),a3
        add.w   d4,a3                           ; its rows
        move.w  d7,-(sp)
        btst    #1,d3                           ; the same width for all: in the middle of its cell
        beq.s   .left
        moveq   #MONO_W-1,d0
        sub.w   d5,d0
        asr.w   #1,d0
        add.w   d0,d7
.left:  moveq   #0,d6                           ; the row
.row:   move.b  (a3)+,d4
        beq.s   .nextrow
        move.w  d1,-(sp)
        add.w   d6,d1
        cmp.w   clip_y0,d1
        blt.s   .skiprow
        cmp.w   clip_y1,d1
        bge.s   .skiprow
        move.l  cv_buf,a1
        move.w  d1,d0
        mulu.w  cv_stride,d0
        add.l   d0,a1
        move.w  d7,d0
.bit:   lsl.b   #1,d4
        bcc.s   .clear
        bsr.s   .plot
        btst    #0,d3
        beq.s   .clear
        addq.w  #1,d0
        bsr.s   .plot
        subq.w  #1,d0
.clear: addq.w  #1,d0
        tst.b   d4
        bne.s   .bit
.skiprow:
        move.w  (sp)+,d1
.nextrow:
        addq.w  #1,d6
        cmp.w   #FONT_H,d6
        blo.s   .row
        move.w  (sp)+,d7
        bsr     advance
        add.w   d5,d7
        bra     .char
.done:  move.w  d7,d0
        movem.l (sp)+,d1-d7/a0-a3
        rts
.plot:  cmp.w   clip_x0,d0
        blt.s   .out
        cmp.w   clip_x1,d0
        bge.s   .out
        move.b  d2,(a1,d0.w)
.out:   rts

; D5 = a letter's width, D3 the text's kind → D5 = how far it moves the pen
advance:
        btst    #1,d3
        beq.s   .prop
        moveq   #MONO_W,d5
        rts
.prop:  addq.w  #1,d5
        btst    #0,d3
        beq.s   .done
        addq.w  #1,d5
.done:  rts

; The width of the text A0, as draw_text would draw it with D3 → D0
text_width:
        movem.l d4-d5/a0/a2,-(sp)
        lea     font,a2
        moveq   #0,d0
.char:  bsr     next_glyph
        tst.l   d4
        bmi.s   .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5
        bsr     advance
        add.w   d5,d0
        bra.s   .char
.done:  movem.l (sp)+,d4-d5/a0/a2
        rts

; A0 = UTF-8 text → D4 = its next letter's glyph (0 – FONT_GLYPHS − 1), −1 at its end; A0 moves on.
; Letters the font does not have are ?, or the nearest it has (– is -, ” is ")
next_glyph:
        movem.l d5/a1,-(sp)
.again: moveq   #0,d4
        move.b  (a0)+,d4
        beq     .end
        cmp.w   #$80,d4
        blo     .ascii
        cmp.w   #$C0,d4
        blo.s   .again                          ; a stray later byte
        cmp.w   #$E0,d4
        bhs.s   .three
        and.w   #$1F,d4                         ; two bytes
        bsr.s   .later
        bra.s   .map
.three: cmp.w   #$F0,d4
        bhs.s   .four
        and.w   #$0F,d4
        bsr.s   .later
        bsr.s   .later
        bra.s   .map
.four:  bsr.s   .later
        bsr.s   .later
        bsr.s   .later
        moveq   #'?'-32,d4
        bra.s   .done
.later: move.b  (a0),d5                         ; a later byte: 6 more bits (not if it is not one)
        and.b   #$C0,d5
        cmp.b   #$80,d5
        bne.s   .notlater
        move.b  (a0)+,d5
        and.l   #$3F,d5
        lsl.l   #6,d4
        or.l    d5,d4
.notlater:
        rts
.map:   lea     unicode(pc),a1                  ; the code point → the glyph
.find:  move.w  (a1)+,d5
        beq.s   .unknown
        cmp.w   d4,d5
        beq.s   .found
        addq.l  #2,a1
        bra.s   .find
.found: move.w  (a1),d4
        bra.s   .done
.unknown:
        moveq   #'?'-32,d4
        bra.s   .done
.ascii: sub.w   #32,d4
        bpl.s   .print
        moveq   #0,d4                           ; a control character: a space
.print: cmp.w   #95,d4
        blo.s   .done
        moveq   #'?'-32,d4
        bra.s   .done
.end:   moveq   #-1,d4
.done:  movem.l (sp)+,d5/a1
        rts

; Unicode code points → glyphs: the font's own letters, and stand-ins from ASCII
unicode:
        dc.w    $00E4,95,$00E5,96,$00F6,97,$00C4,98,$00C5,99,$00D6,100,$00E9,101,$00FC,102
        dc.w    $2013,'-'-32,$2014,'-'-32,$2212,'-'-32,$2018,39-32,$2019,39-32,$201C,'"'-32
        dc.w    $201D,'"'-32,$2026,'.'-32,$00D7,'x'-32,$2192,'>'-32,$2190,'<'-32,$00B7,'.'-32
        dc.w    $00A0,0,$2022,'*'-32,$00B0,'o'-32,$2264,'<'-32,$2265,'>'-32,$00E8,'e'-32
        dc.w    $00F8,97,$00E6,'a'-32,$00D8,100
        dc.w    0

; The text A0 into A1 (at most 63 bytes), shortened with .. to fit D0 pixels (bold if D3)
fit_text:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a1,a2
        moveq   #62,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        move.w  d0,d2
.try:   move.l  a2,a0
        bsr     text_width
        cmp.w   d2,d0
        ble.s   .done
        move.l  a2,a1                           ; too wide: one letter less, and ..
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; the zero
        cmp.l   a2,a1
        beq.s   .done
        cmp.b   #'.',-1(a1)                     ; the .. already there: before it
        bne.s   .cut
        cmp.b   #'.',-2(a1)
        bne.s   .cut
        subq.l  #2,a1
        cmp.l   a2,a1
        beq.s   .done
.cut:   subq.l  #1,a1
        move.b  #'.',(a1)
        move.b  #'.',1(a1)
        clr.b   2(a1)
        bra.s   .try
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; The desktop and the menu bar
; ════════════════════════════════════════════════════════════════════════

render_desktop:
        movem.l d0-d4/a0-a1,-(sp)
        bsr     blt_wait
        move.l  desk_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        move.w  scr_h,d2
        bsr     use_canvas
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        moveq   #C_DESK,d4
        bsr     fill_rect
        ; the drive, at the top right
        bsr     drive_place
        tst.w   desk_sel
        beq.s   .icon
        move.w  d0,d2                           ; chosen: a darker square behind it
        movem.w d0-d1,-(sp)
        add.w   #(DRIVE_W-40)/2,d0
        subq.w  #4,d1
        moveq   #40,d2
        moveq   #40,d3
        moveq   #C_DESKDARK,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
.icon:  movem.w d0-d1,-(sp)
        add.w   #(DRIVE_W-32)/2,d0
        lea     icons+(I_DRIVE*1024),a0
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        movem.w (sp)+,d0-d1
        lea     txt_drive,a0                    ; its name, centred, with a shadow
        moveq   #0,d3
        move.w  d0,d4
        bsr     text_width
        neg.w   d0
        add.w   #DRIVE_W,d0
        asr.w   #1,d0
        add.w   d4,d0
        add.w   #36,d1
        tst.w   desk_sel
        beq.s   .plain
        movem.w d0-d1,-(sp)                     ; chosen: on the accent
        subq.w  #3,d0
        subq.w  #1,d1
        move.w  d0,d2
        bsr     text_width
        exg     d0,d2
        addq.w  #6,d2
        moveq   #FONT_H+2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        bra.s   .white
.plain: addq.w  #1,d0
        addq.w  #1,d1
        moveq   #C_DESKDARK,d2
        bsr     draw_text_keep
        subq.w  #1,d0
        subq.w  #1,d1
.white: moveq   #C_DESKTEXT,d2
        bsr     draw_text_keep
        movem.l (sp)+,d0-d4/a0-a1
        rts

; draw_text, keeping D0
draw_text_keep:
        move.w  d0,-(sp)
        bsr     draw_text
        move.w  (sp)+,d0
        rts

; → D0, D1: the drive's place on the desktop (the top left of its column)
drive_place:
        move.w  scr_w,d0
        sub.w   #DRIVE_W+14,d0
        moveq   #MENU_H+14,d1
        rts

; The menu bar: NovaOS's star, the menus' names, and the clock
render_bar:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     blt_wait
        move.l  bar_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        moveq   #MENU_H,d2
        bsr     use_canvas
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #MENU_H-1,d3
        moveq   #C_MENUBAR,d4
        bsr     fill_rect
        moveq   #MENU_H-1,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        lea     pictures+P_STAR,a0
        moveq   #12,d0
        moveq   #(MENU_H-P_STAR_H)/2,d1
        moveq   #P_STAR_W,d2
        moveq   #P_STAR_H,d3
        bsr     draw_pic
        moveq   #0,d7                           ; the menus
.menu:  lea     menu_x,a1
        move.w  d7,d6
        add.w   d6,d6
        move.w  (a1,d6.w),d0
        lea     menu_titles,a1
        move.w  d7,d6
        lsl.w   #2,d6
        move.l  (a1,d6.w),a0
        moveq   #0,d3
        tst.w   d7
        bne.s   .notfirst
        moveq   #1,d3                           ; NovaOS in bold
.notfirst:
        moveq   #C_TEXT,d2
        cmp.w   menu_open,d7
        bne.s   .title
        movem.w d0/d3,-(sp)                     ; open: on the accent
        subq.w  #8,d0
        move.w  d0,d5
        bsr     text_width
        move.w  d0,d2
        add.w   #16,d2
        move.w  d5,d0
        moveq   #0,d1
        moveq   #MENU_H-1,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0/d3
        moveq   #C_WHITE,d2
.title: moveq   #(MENU_H-FONT_H)/2,d1
        bsr     draw_text
        addq.w  #1,d7
        cmp.w   #MENUS,d7
        blo.s   .menu
        ; the clock
        lea     clock_text,a0
        moveq   #0,d3
        bsr     text_width
        neg.w   d0
        add.w   scr_w,d0
        sub.w   #14,d0
        moveq   #(MENU_H-FONT_H)/2,d1
        moveq   #C_TEXT,d2
        bsr     draw_text
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Where each menu's name goes on the bar
layout_menus:
        movem.l d0-d3/a0-a2,-(sp)
        lea     menu_titles,a1
        lea     menu_x,a2
        moveq   #34,d1                          ; after the star
        moveq   #0,d2
.menu:  move.w  d1,(a2)+
        move.l  (a1)+,a0
        moveq   #0,d3
        tst.w   d2
        bne.s   .plain
        moveq   #1,d3
.plain: bsr     text_width
        add.w   d0,d1
        add.w   #18,d1
        addq.w  #1,d2
        cmp.w   #MENUS,d2
        blo.s   .menu
        movem.l (sp)+,d0-d3/a0-a2
        rts

; The clock in the menu bar, when the minute changes
update_clock:
        movem.l d0-d3/a0,-(sp)
        move.l  frame,d0
        and.w   #31,d0
        bne.s   .done
        lea     HOST,a0
        clr.l   HOST_ARG0(a0)
        move.l  #HOST_TIME,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        move.w  d0,d1
        lsr.w   #8,d1                           ; the minute
        swap    d0                              ; the hour
        move.w  d0,d2
        lsl.w   #8,d2
        or.w    d1,d2
        cmp.w   clock,d2
        beq.s   .done
        move.w  d2,clock
        lea     clock_text,a0
        and.l   #$FF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        move.b  #':',(a0)+
        and.l   #$FF,d1
        divu.w  #10,d1
        add.b   #'0',d1
        move.b  d1,(a0)+
        swap    d1
        add.b   #'0',d1
        move.b  d1,(a0)+
        clr.b   (a0)
        bsr     render_bar
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Menus
; ════════════════════════════════════════════════════════════════════════

; Opens menu D0 (or closes the one open, with −1)
open_menu:
        movem.l d0-d7/a0-a2,-(sp)
        move.w  d0,menu_open
        move.w  #-1,menu_hover
        tst.w   d0
        bmi.s   .shut
        bsr     measure_menu
        bsr     render_menu
.shut:  bsr     render_bar
        st      dirty
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The open menu's items → A2; its size into menu_mw, menu_mh
measure_menu:
        movem.l d0-d3/a0,-(sp)
        move.w  menu_open,d0
        lsl.w   #2,d0
        lea     menu_items,a2
        move.l  (a2,d0.w),a2
        move.l  a2,a1
        moveq   #120,d2                         ; the widest, at least 120
        moveq   #6,d1                           ; the height
.item:  move.w  (a1)+,d0
        bmi.s   .done
        move.l  (a1)+,a0
        tst.w   d0
        bne.s   .text
        addq.w  #SEP_H,d1
        bra.s   .item
.text:  add.w   #ITEM_H,d1
        moveq   #0,d3
        bsr     text_width
        add.w   #30,d0
        cmp.w   d2,d0
        ble.s   .item
        move.w  d0,d2
        bra.s   .item
.done:  move.w  d2,menu_mw
        move.w  d1,menu_mh
        movem.l (sp)+,d0-d3/a0
        rts

render_menu:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     blt_wait
        move.l  menu_buf,a0
        move.w  #MENU_BUF_W,d0
        move.w  #MENU_BUF_W,d1
        move.w  #MENU_BUF_H,d2
        bsr     use_canvas
        bsr     measure_menu
        moveq   #0,d0
        moveq   #0,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        moveq   #1,d0
        moveq   #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        bsr     round_corners
        moveq   #3,d6                           ; the line
        moveq   #0,d7                           ; the item
.item:  move.w  (a2)+,d5
        bmi     .done
        move.l  (a2)+,a0
        tst.w   d5
        bne.s   .text
        moveq   #8,d0                           ; a line between
        move.w  d6,d1
        addq.w  #SEP_H/2,d1
        move.w  menu_mw,d2
        sub.w   #16,d2
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        addq.w  #SEP_H,d6
        addq.w  #1,d7
        bra.s   .item
.text:  moveq   #C_TEXT,d2
        cmp.w   menu_hover,d7
        bne.s   .plain
        moveq   #4,d0                           ; under the pointer: on the accent
        move.w  d6,d1
        move.w  menu_mw,d2
        subq.w  #8,d2
        moveq   #ITEM_H,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        moveq   #C_WHITE,d2
.plain: bsr     checked                         ; the view the front window has: a check by it
        bne.s   .unchecked
        movem.l d2/a0,-(sp)
        lea     pictures+P_CHECK,a0
        moveq   #4,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-P_CHECK_H)/2,d1
        moveq   #P_CHECK_W,d2
        moveq   #P_CHECK_H,d3
        cmp.w   menu_hover,d7
        bne.s   .tick
        lea     pictures+P_CHECKWHITE,a0
.tick:  bsr     draw_pic
        movem.l (sp)+,d2/a0
.unchecked:
        moveq   #14,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-FONT_H)/2,d1
        moveq   #0,d3
        bsr     draw_text
        add.w   #ITEM_H,d6
        addq.w  #1,d7
        bra     .item
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The item of the open menu at the mouse (D0, D1 on the screen) → D0 = its index, or −1; D1 = its action
menu_item_at:
        movem.l d2-d6/a0/a2,-(sp)
        move.w  d0,d4
        move.w  d1,d5
        bsr     measure_menu
        move.w  menu_open,d0
        add.w   d0,d0
        lea     menu_x,a0
        move.w  (a0,d0.w),d0
        subq.w  #8,d0                           ; the menu's left edge
        sub.w   d0,d4
        bmi.s   .none
        cmp.w   menu_mw,d4
        bhs.s   .none
        sub.w   #MENU_H-1+3,d5
        bmi.s   .none
        moveq   #0,d6                           ; the item
.item:  move.w  (a2)+,d1
        bmi.s   .none
        move.l  (a2)+,a0
        moveq   #SEP_H,d2
        tst.w   d1
        beq.s   .size
        moveq   #ITEM_H,d2
.size:  cmp.w   d2,d5
        blt.s   .here
        sub.w   d2,d5
        addq.w  #1,d6
        bra.s   .item
.here:  tst.w   d1
        beq.s   .none                           ; a line
        move.w  d6,d0
        bra.s   .done
.none:  moveq   #-1,d0
        moveq   #0,d1
.done:  movem.l (sp)+,d2-d6/a0/a2
        rts

; The menu whose name is at x D0 on the bar → D0, or −1
menu_title_at:
        movem.l d1-d3/a0-a1,-(sp)
        lea     menu_x,a1
        moveq   #MENUS-1,d1
.menu:  move.w  d1,d2
        add.w   d2,d2
        move.w  (a1,d2.w),d3
        subq.w  #8,d3
        cmp.w   d3,d0
        bge.s   .found
        dbf     d1,.menu
        moveq   #-1,d0
        bra.s   .done
.found: tst.w   d1
        bne.s   .ok
        cmp.w   #8,d0                           ; left of the first: the star
        bge.s   .ok
        moveq   #-1,d0
        bra.s   .done
.ok:    move.w  d1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Windows
; ════════════════════════════════════════════════════════════════════════

; D0 = a window's number → A0 = it
win_ptr:
        move.l  d0,-(sp)
        and.l   #$FF,d0
        mulu.w  #W_SIZE,d0
        lea     wins,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; → D0 = the front window's number, or −1
front:  moveq   #0,d0
        move.w  zcount,d0
        subq.w  #1,d0
        bmi.s   .none
        lea     zorder,a0
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        rts
.none:  moveq   #-1,d0
        rts

; Opens a window on the folder A0 (from the drive's top, "" or "asm/"), or brings its window forward
open_window:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  a0,a2
        lea     wins,a1                         ; open already?
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .nextfind
        cmp.w   #KIND_FOLDER,W_KIND(a1)
        bne.s   .nextfind
        movem.l a1,-(sp)
        lea     W_PATH(a1),a0
        move.l  a2,a1
        bsr     same_text
        movem.l (sp)+,a1                        ; (movem keeps the flags)
        bne.s   .nextfind
        bsr     to_front
        bra     .done
.nextfind:
        lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window                     ; a new one
        bmi     .done
        bsr     win_ptr
        move.l  a0,a1
        move.w  #1,W_FLAGS(a1)
        move.w  #KIND_FOLDER,W_KIND(a1)
        lea     W_PATH(a1),a0
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a0)+
        dbeq    d1,.copy
        clr.b   (a0)
        ; cascaded from the top left, as many as are open
        move.w  zcount,d1
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #48,d1
        move.w  d1,W_X(a1)
        mulu.w  #22,d2
        add.w   #MENU_H+24,d2
        move.w  d2,W_Y(a1)
        move.w  #440,d1
        move.w  scr_w,d2
        sub.w   W_X(a1),d2
        sub.w   #20,d2
        cmp.w   d2,d1
        ble.s   .ww
        move.w  d2,d1
.ww:     move.w  d1,W_W(a1)
        move.w  #270,d1
        move.w  scr_h,d2
        sub.w   W_Y(a1),d2
        sub.w   #16,d2
        cmp.w   d2,d1
        ble.s   .hh
        move.w  d2,d1
.hh:     move.w  d1,W_H(a1)
        clr.l   W_SCROLL(a1)
        move.w  #-1,W_SEL(a1)
        clr.w   W_PRESSED(a1)
        clr.w   W_VIEW(a1)
        clr.w   W_ZOOMED(a1)
        clr.w   W_ZPRESSED(a1)
        clr.w   W_BPRESSED(a1)
        move.l  a1,a0
        bsr     load_folder
        bsr     push_front
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; → D0 = a free window's number (N clear), or −1 (N set)
free_window:
        movem.l d1/a0,-(sp)
        lea     wins,a0
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a0)
        beq.s   .found
        lea     W_SIZE(a0),a0
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        bra.s   .done
.found: tst.l   d0
.done:  movem.l (sp)+,d1/a0
        rts

; Window D0, new, in front of the others: drawn, and the one that was in front drawn as behind
push_front:
        movem.l d0-d1/a0,-(sp)
        move.l  d0,d1
        bsr     front
        lea     zorder,a0
        move.w  zcount,d1
        move.b  3(sp),(a0,d1.w)                 ; (D0's low byte, saved first)
        addq.w  #1,zcount
        tst.l   d0
        bmi.s   .new
        bsr     win_ptr
        bsr     render_window
.new:   move.l  (sp),d0
        bsr     win_ptr
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0-d1/a0
        rts

; Brings window D0 to the front
to_front:
        movem.l d0-d2/a0,-(sp)
        move.l  d0,d2
        bsr     front
        cmp.w   d0,d2
        beq.s   .done
        lea     zorder,a0                       ; taken out where it is …
        move.w  zcount,d1
        subq.w  #1,d1
.find:  cmp.b   (a0),d2
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .put
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.put:   subq.w  #1,zcount
        move.l  d2,d0
        bsr     push_front                      ; … and put in front
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Closes window D0
close_window:
        movem.l d0-d2/a0,-(sp)
        move.l  d0,d2
        bsr     win_ptr
        clr.w   W_FLAGS(a0)
        lea     zorder,a0
        move.w  zcount,d1
        subq.w  #1,d1
        bmi.s   .done
.find:  cmp.b   (a0),d2
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .gone
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.gone:  subq.w  #1,zcount
        bsr     front                           ; the one now in front, drawn as such
        bmi.s   .done
        bsr     win_ptr
        bsr     render_window
.done:  st      dirty
        movem.l (sp)+,d0-d2/a0
        rts

; Draws every window
render_all:
        movem.l d0/d7/a0-a1,-(sp)
        lea     zorder,a1
        move.w  zcount,d7
        bra.s   .next
.win:   moveq   #0,d0
        move.b  (a1)+,d0
        bsr     win_ptr
        bsr     render_window
.next:  dbf     d7,.win
        movem.l (sp)+,d0/d7/a0-a1
        rts

; Reads the folder of window A0 into its entries
load_folder:
        movem.l d0-d2/a1-a2,-(sp)
        lea     HOST,a1
        move.l  W_ENT(a0),a2
        moveq   #0,d2
.entry: lea     W_PATH(a0),a1
        move.l  a1,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  a2,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        lea     ENTRY(a2),a2
        addq.w  #1,d2
        cmp.w   #MAX_ENTRIES,d2
        blo.s   .entry
.done:  move.w  d2,W_COUNT(a0)
        movem.l (sp)+,d0-d2/a1-a2
        rts

; Window A0 drawn into its picture: its frame, title bar, close button, contents and sizing corner
render_window:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  a0,a3
        bsr     blt_wait
        move.l  W_BUF(a3),a0
        move.w  W_W(a3),d0
        move.w  W_W(a3),d1
        move.w  W_H(a3),d2
        bsr     use_canvas
        moveq   #0,d0                           ; the frame and the white inside
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        moveq   #1,d0
        moveq   #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        ; the title bar: darker on the window in front
        moveq   #C_TITLEOFF,d4
        bsr     is_front
        bne.s   .bar
        moveq   #C_TITLE,d4
.bar:   moveq   #TITLE_H-1,d3
        bsr     fill_rect
        moveq   #0,d0
        moveq   #TITLE_H-1,d1
        move.w  W_W(a3),d2
        moveq   #1,d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        moveq   #0,d0
        moveq   #0,d1
        bsr     round_corners
        ; the close button
        lea     pictures+P_CLOSEOFF,a0
        bsr     is_front
        bne.s   .close
        lea     pictures+P_CLOSE,a0
        tst.w   W_PRESSED(a3)
        beq.s   .close
        lea     pictures+P_CLOSEDOWN,a0
.close: moveq   #9,d0
        moveq   #(TITLE_H-P_CLOSE_H)/2,d1
        moveq   #P_CLOSE_W,d2
        moveq   #P_CLOSE_H,d3
        bsr     draw_pic
        cmp.w   #KIND_ABOUT,W_KIND(a3)          ; the zoom button
        beq.s   .nozoom
        lea     pictures+P_ZOOMOFF,a0
        bsr     is_front
        bne.s   .zoom
        lea     pictures+P_ZOOM,a0
        tst.w   W_ZPRESSED(a3)
        beq.s   .zoom
        lea     pictures+P_ZOOMDOWN,a0
.zoom:  moveq   #ZOOM_X,d0
        moveq   #(TITLE_H-P_ZOOM_H)/2,d1
        moveq   #P_ZOOM_W,d2
        moveq   #P_ZOOM_H,d3
        bsr     draw_pic
        bsr     has_back                        ; a folder below the top: the back button
        bne.s   .nozoom
        lea     pictures+P_BACK,a0
        tst.w   W_BPRESSED(a3)
        beq.s   .back
        lea     pictures+P_BACKDOWN,a0
.back:  moveq   #BACK_X,d0
        moveq   #(TITLE_H-P_BACK_H)/2,d1
        moveq   #P_BACK_W,d2
        moveq   #P_BACK_H,d3
        bsr     draw_pic
.nozoom:
        ; the title, centred
        bsr     window_title                    ; → A0
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #70,d0
        moveq   #1,d3
        bsr     fit_text
        lea     line_buf,a0
        bsr     text_width
        neg.w   d0
        add.w   W_W(a3),d0
        asr.w   #1,d0
        moveq   #(TITLE_H-FONT_H)/2,d1
        moveq   #C_TEXT,d2
        bsr     is_front
        beq.s   .ttext
        moveq   #C_TEXTDIM,d2
.ttext: bsr     draw_text
        ; the contents
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        bne.s   .folder
        bsr     render_about
        bra.s   .grip
.folder:
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .files
        bsr     render_text
        bra.s   .grip
.files: tst.w   W_VIEW(a3)
        beq.s   .icons
        bsr     render_list
        bra.s   .grip
.icons: bsr     render_folder
        ; the sizing corner: three short diagonals
.grip:  cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .done
        moveq   #0,d0
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        moveq   #2,d6
.diag:  move.w  d6,d5
        mulu.w  #4,d5
        addq.w  #3,d5                           ; its length
        moveq   #0,d7
.dot:   move.w  W_W(a3),d0
        subq.w  #3,d0
        sub.w   d7,d0
        move.w  W_H(a3),d1
        sub.w   d5,d1
        subq.w  #1,d1
        add.w   d7,d1
        moveq   #1,d2
        moveq   #1,d3
        moveq   #C_GRIP,d4
        bsr     fill_rect
        addq.w  #1,d7
        cmp.w   d5,d7
        blo.s   .dot
        dbf     d6,.diag
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Z set if window A3 is the one in front
is_front:
        movem.l d0-d1/a0,-(sp)
        bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.l   a0,a3
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The four corners of D0, D1, D2 × D3 rounded off: their pixels see-through (0)
round_corners:
        movem.l d0-d7,-(sp)
        move.w  d0,d5
        move.w  d1,d6
        move.w  d2,d7
        move.w  d3,a0
        moveq   #0,d4
        moveq   #1,d2
        moveq   #1,d3
        lea     corner(pc),a1
.next:  move.w  (a1)+,d0                        ; dx, dy from each corner: −1 ends
        bmi.s   .done
        move.w  (a1)+,d1
        ; top left
        movem.w d0-d1,-(sp)
        add.w   d5,d0
        add.w   d6,d1
        bsr     fill_rect
        movem.w (sp),d0-d1
        neg.w   d0                              ; top right
        add.w   d5,d0
        add.w   d7,d0
        subq.w  #1,d0
        add.w   d6,d1
        bsr     fill_rect
        movem.w (sp),d0-d1
        add.w   d5,d0                           ; bottom left
        neg.w   d1
        add.w   d6,d1
        add.w   a0,d1
        subq.w  #1,d1
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        neg.w   d0                              ; bottom right
        add.w   d5,d0
        add.w   d7,d0
        subq.w  #1,d0
        neg.w   d1
        add.w   d6,d1
        add.w   a0,d1
        subq.w  #1,d1
        bsr     fill_rect
        bra.s   .next
.done:  movem.l (sp)+,d0-d7
        rts
corner: dc.w    0,0,1,0,2,0,0,1,0,2,-1

; Window A3's title → A0: its folder's name, the drive's for the top
window_title:
        movem.l d0/a1,-(sp)
        lea     txt_about_title,a0
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .done
        lea     txt_drive,a0
        lea     W_PATH(a3),a1
        tst.b   (a1)
        beq.s   .done
        lea     title_buf,a0                    ; the last part, without its /
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #2,a1                           ; its /
.back:  cmp.l   #0,a1
        lea     W_PATH(a3),a0
        cmp.l   a0,a1
        beq.s   .copy
        cmp.b   #'/',-1(a1)
        beq.s   .copy
        subq.l  #1,a1
        bra.s   .back
.copy:  lea     title_buf,a0
.cp:    move.b  (a1)+,d0
        cmp.b   #'/',d0
        beq.s   .cut
        move.b  d0,(a0)+
        bne.s   .cp
.cut:   clr.b   (a0)
        lea     title_buf,a0
.done:  movem.l (sp)+,d0/a1
        rts

; The folder's entries as icons in rows, scrolled; the chosen one on the accent; the scroll bar
render_folder:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box                     ; → D0–D3
        movem.w d0-d3,-(sp)
        move.w  d2,d4
        sub.w   d0,d4
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        ; how many in a row, and how high they all are
        move.w  d4,d5
        subq.w  #8,d5
        ext.l   d5
        divu.w  #CELL_W,d5
        tst.w   d5
        bne.s   .cols
        moveq   #1,d5
.cols:  move.w  d5,W_COLS(a3)
        moveq   #0,d6
        move.w  W_COUNT(a3),d6
        add.w   d5,d6
        subq.w  #1,d6
        divu.w  d5,d6                           ; rows
        mulu.w  #CELL_H,d6
        add.w   #12,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        ; the icons
        moveq   #0,d7
.entry: cmp.w   W_COUNT(a3),d7
        bhs     .bar
        bsr     cell_place                      ; → D0, D1
        movem.w (sp),d2-d3                      ; (the box's left and top)
        cmp.w   clip_y1,d1
        bge     .nexte
        move.w  d1,d2
        add.w   #CELL_H,d2
        cmp.w   clip_y0,d2
        ble     .nexte
        move.l  W_ENT(a3),a2
        move.w  d7,d2
        mulu.w  #ENTRY,d2
        add.l   d2,a2
        cmp.w   W_SEL(a3),d7
        bne.s   .icon
        movem.w d0-d1,-(sp)                     ; chosen: a light square behind the icon
        add.w   #(CELL_W-40)/2,d0
        subq.w  #3,d1
        moveq   #40,d2
        moveq   #39,d3
        moveq   #C_ACCENTLIGHT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
.icon:  movem.w d0-d1,-(sp)
        lea     8(a2),a0
        bsr     icon_of
        mulu.w  #1024,d0
        lea     icons,a0
        add.l   d0,a0
        movem.w (sp),d0-d1
        add.w   #(CELL_W-32)/2,d0
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        lea     8(a2),a0                        ; the name, centred under it, a folder's without its /
        lea     title_buf,a1
.nm:    move.b  (a0)+,(a1)+
        bne.s   .nm
        cmp.b   #'/',-2(a1)
        bne.s   .slash
        clr.b   -2(a1)
.slash: lea     title_buf,a0
        lea     line_buf,a1
        move.w  #CELL_W-6,d0
        moveq   #0,d3
        bsr     fit_text
        lea     line_buf,a0
        bsr     text_width
        move.w  d0,d4
        movem.w (sp)+,d0-d1
        add.w   #38,d1
        neg.w   d4
        add.w   #CELL_W,d4
        asr.w   #1,d4
        add.w   d4,d0
        moveq   #C_TEXT,d2
        cmp.w   W_SEL(a3),d7
        bne.s   .name
        movem.w d0-d1,-(sp)
        subq.w  #3,d0
        subq.w  #1,d1
        bsr     text_width
        move.w  d0,d2
        addq.w  #6,d2
        movem.w (sp),d0-d1
        subq.w  #3,d0
        subq.w  #1,d1
        moveq   #FONT_H+2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        moveq   #C_WHITE,d2
.name:  moveq   #0,d3
        bsr     draw_text
.nexte: addq.w  #1,d7
        bra     .entry
        ; the scroll bar at the right, and its thumb when there is more than shows
.bar:   addq.l  #8,sp
        bsr     scroll_bar
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Window A3's scroll bar at the right of its contents, and its thumb when there is more than shows
scroll_bar:
        movem.l d0-d7,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        bsr     content_box
        move.w  d0,d5
        add.w   d2,d5                           ; the bar's x
        move.w  d5,d0
        moveq   #SB_W,d2
        moveq   #0,d6
        move.w  d3,d6                           ; the visible height
        moveq   #C_TRACK,d4
        bsr     fill_rect
        move.l  W_CONTENT(a3),d7
        cmp.l   d6,d7
        ble.s   .done
        move.l  d6,d4                           ; the thumb's height: visible² / all
        mulu.l  d6,d4
        divul.l d7,d4
        cmp.l   #16,d4
        bge.s   .th
        moveq   #16,d4
.th:    move.l  d6,d2                           ; its place: scroll · (visible − thumb) / (all − visible)
        sub.l   d4,d2
        mulu.l  W_SCROLL(a3),d2
        sub.l   d6,d7
        divul.l d7,d2
        add.w   d2,d1
        move.w  d5,d0
        addq.w  #2,d0
        addq.w  #2,d1
        moveq   #SB_W-4,d2
        move.w  d4,d3
        subq.w  #4,d3
        moveq   #C_THUMB,d4
        bsr     fill_rect
.done:  movem.l (sp)+,d0-d7
        rts

; Window A3's contents → D0, D1 (its top left in the window), D2, D3 (its size, without the scroll bar)
content_box:
        moveq   #1,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        sub.w   #SB_W+2,d2
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        rts

; Entry D7's cell in window A3 → D0, D1 (its top left in the window)
cell_place:
        movem.l d2-d5,-(sp)
        bsr     content_box
        tst.w   W_VIEW(a3)
        beq.s   .icons
        move.w  d7,d2                           ; a list: a row each, under the header
        mulu.w  #LIST_ROW,d2
        add.w   #LIST_HEAD,d2
        add.w   d2,d1
        sub.w   W_SCROLL+2(a3),d1
        movem.l (sp)+,d2-d5
        rts
.icons: move.w  d2,d4                           ; centred: the room left over, halved
        move.w  W_COLS(a3),d5
        mulu.w  #CELL_W,d5
        sub.w   d5,d4
        asr.w   #1,d4
        add.w   d4,d0
        moveq   #0,d4
        move.w  d7,d4
        divu.w  W_COLS(a3),d4                   ; row, column
        move.w  d4,d5
        mulu.w  #CELL_H,d5
        add.w   d5,d1
        addq.w  #8,d1
        sub.w   W_SCROLL+2(a3),d1
        swap    d4
        mulu.w  #CELL_W,d4
        add.w   d4,d0
        movem.l (sp)+,d2-d5
        rts

; Keeps window A3's scroll within its contents
clamp_scroll:
        movem.l d0-d3,-(sp)
        bsr     content_box
        move.l  W_CONTENT(a3),d0
        ext.l   d3
        sub.l   d3,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.l   W_SCROLL(a3),d0
        bge.s   .least
        move.l  d0,W_SCROLL(a3)
.least: tst.l   W_SCROLL(a3)
        bpl.s   .done
        clr.l   W_SCROLL(a3)
.done:  movem.l (sp)+,d0-d3
        rts

; The entry of window A3 at D0, D1 (in the window) → D0, or −1
entry_at:
        movem.l d1-d7,-(sp)
        move.w  d0,d5
        move.w  d1,d6
        tst.w   W_VIEW(a3)
        beq.s   .icons
        bsr     content_box                     ; a list: the row under the pointer
        add.w   #LIST_HEAD,d1
        sub.w   d1,d6
        bmi.s   .none
        sub.w   d0,d5
        bmi.s   .none
        cmp.w   d2,d5
        bge.s   .none
        add.w   W_SCROLL+2(a3),d6
        ext.l   d6
        divu.w  #LIST_ROW,d6
        cmp.w   W_COUNT(a3),d6
        bhs.s   .none
        move.w  d6,d0
        bra.s   .done
.icons: moveq   #0,d7
.entry: cmp.w   W_COUNT(a3),d7
        bhs.s   .none
        bsr     cell_place
        move.w  d5,d2
        sub.w   d0,d2
        bmi.s   .next
        cmp.w   #CELL_W,d2
        bge.s   .next
        move.w  d6,d2
        sub.w   d1,d2
        bmi.s   .next
        cmp.w   #CELL_H-8,d2
        bge.s   .next
        move.w  d7,d0
        bra.s   .done
.next:  addq.w  #1,d7
        bra.s   .entry
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7
        rts

; The icon for the name A0 → D0: a folder (/ at its end), or by its extension
icon_of:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  a0,a1
        sub.l   a2,a2                           ; the last .
.end:   move.b  (a1)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a1,a2
        bra.s   .end
.ended: moveq   #I_FOLDER,d0
        cmp.b   #'/',-2(a1)
        beq.s   .done
        moveq   #I_FILE,d0
        move.l  a2,d1
        beq.s   .done
        lea     extensions,a1                   ; "ext",0, kind.b … "",0
.ext:   tst.b   (a1)
        beq.s   .done
        move.l  a2,a0
.cmp:   move.b  (a0)+,d1
        cmp.b   #'A',d1                         ; as lower case
        blo.s   .low
        cmp.b   #'Z',d1
        bhi.s   .low
        add.b   #32,d1
.low:   move.b  (a1)+,d2
        cmp.b   d1,d2
        bne.s   .skip
        tst.b   d2
        bne.s   .cmp
        moveq   #0,d0
        move.b  (a1),d0                         ; the same: its kind
        bra.s   .done
.skip:  tst.b   d2                              ; to the next in the table
        beq.s   .kind
.rest:  tst.b   (a1)+
        bne.s   .rest
.kind:  addq.l  #1,a1
        bra.s   .ext
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; Texts: a file in a window, its lines numbered
; ════════════════════════════════════════════════════════════════════════

NUM_W           equ     (5*MONO_W)              ; the numbers' column

; Opens a window on the file A0 (from the drive's top), or brings its window forward
open_text:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a0,a2
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .nextfind
        cmp.w   #KIND_TEXT,W_KIND(a1)
        bne.s   .nextfind
        movem.l a1,-(sp)
        lea     W_PATH(a1),a0
        move.l  a2,a1
        bsr     same_text
        movem.l (sp)+,a1
        bne.s   .nextfind
        bsr     to_front
        bra     .done
.nextfind:
        lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        move.w  #KIND_TEXT,W_KIND(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a0)+
        dbeq    d1,.copy
        clr.b   (a0)
        move.w  zcount,d1                       ; cascaded, as the folders are
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #64,d1
        move.w  d1,W_X(a3)
        mulu.w  #22,d2
        add.w   #MENU_H+30,d2
        move.w  d2,W_Y(a3)
        move.w  #500,W_W(a3)
        move.w  #290,W_H(a3)
        bsr     fit_window
        move.w  scr_w,d1                        ; within the screen
        sub.w   W_X(a3),d1
        cmp.w   W_W(a3),d1
        bge.s   .fitw
        move.w  d1,W_W(a3)
.fitw:  move.w  scr_h,d1
        sub.w   W_Y(a3),d1
        cmp.w   W_H(a3),d1
        bge.s   .fith
        move.w  d1,W_H(a3)
.fith:  clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_VIEW(a3)
        bsr     load_text
        bne.s   .cannot
        move.w  #1,W_FLAGS(a3)
        bsr     push_front
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Reads window A3's file and finds where its lines start → Z set if it was read
load_text:
        movem.l d0-d3/a0-a2,-(sp)
        lea     file_buf,a1                     ; "/" and its path: from the drive's top
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
.path:  move.b  (a0)+,(a1)+
        bne.s   .path
        lea     file_buf,a0
        move.l  W_TEXT(a3),a1
        move.l  #TEXT_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .fail
        move.l  d0,W_TEXTLEN(a3)
        move.l  W_TEXT(a3),a0
        move.l  W_LINES(a3),a1
        clr.l   (a1)+                           ; the first line, at 0
        moveq   #1,d2
        moveq   #0,d1
.scan:  cmp.l   d0,d1
        bhs.s   .counted
        cmp.b   #10,(a0,d1.l)
        bne.s   .nextc
        move.l  d1,d3                           ; a line after it, if there is more
        addq.l  #1,d3
        cmp.l   d0,d3
        bhs.s   .counted
        cmp.w   #LINES_MAX,d2
        bhs.s   .counted
        move.l  d3,(a1)+
        addq.w  #1,d2
.nextc: addq.l  #1,d1
        bra.s   .scan
.counted:
        move.w  d2,W_COUNT(a3)
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; Line D7 of window A3's text into text_buf: tabs out to every eighth column, at most TEXT_COLS
text_line:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  W_LINES(a3),a0
        move.l  d7,d0
        and.l   #$FFFF,d0
        lsl.l   #2,d0
        move.l  W_TEXT(a3),a1
        add.l   (a0,d0.l),a1
        move.l  W_TEXT(a3),a2
        add.l   W_TEXTLEN(a3),a2
        lea     text_buf,a0
        moveq   #0,d2                           ; the column
.char:  cmp.l   a2,a1
        bhs.s   .end
        cmp.w   #TEXT_COLS,d2
        bhs.s   .end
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

; Window A3's text: the numbers in a light column, the lines beside them
render_text:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box
        movem.w d0-d3,-(sp)
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d3
        move.w  #NUM_W+8,d2
        moveq   #C_STRIPE,d4
        bsr     fill_rect
        moveq   #0,d6                           ; how high it all is
        move.w  W_COUNT(a3),d6
        mulu.w  #LINE_H,d6
        addq.w  #8,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        move.l  W_SCROLL(a3),d7                 ; the first line seen, and how much of it is above
        divul.l #LINE_H,d5:d7
        movem.w (sp),d0-d1
        move.w  d1,d6
        addq.w  #4,d6
        sub.w   d5,d6                           ; its line on the screen
.line:  cmp.w   W_COUNT(a3),d7
        bhs.s   .done
        cmp.w   clip_y1,d6
        bge.s   .done
        lea     line_buf,a1                     ; its number, right-aligned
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
        movem.w (sp),d0
        addq.w  #3,d0
        move.w  d6,d1
        moveq   #C_TEXTDIM,d2
        moveq   #2,d3
        bsr     draw_text
        bsr     text_line
        lea     text_buf,a0
        movem.w (sp),d0
        add.w   #NUM_W+14,d0
        move.w  d6,d1
        moveq   #C_TEXT,d2
        moveq   #2,d3
        bsr     draw_text
        add.w   #LINE_H,d6
        addq.w  #1,d7
        bra.s   .line
.done:  addq.l  #8,sp
        bsr     scroll_bar
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The key D0 in a text window in front: it scrolls → Z set if it was one
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
text_keys:
        movem.l d0-d4/a0/a3,-(sp)
        move.w  d0,d4
        bsr     front
        bmi     .no
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .no
        bsr     content_box                     ; D3 = a page
        sub.w   #LINE_H,d3
        moveq   #-LINE_H,d1
        cmp.w   #KEY_UP,d4
        beq.s   .by
        moveq   #LINE_H,d1
        cmp.w   #KEY_DOWN,d4
        beq.s   .by
        move.w  d3,d1
        neg.w   d1
        cmp.w   #KEY_PAGEUP,d4
        beq.s   .by
        move.w  d3,d1
        cmp.w   #KEY_PAGEDOWN,d4
        beq.s   .by
        move.w  #-$7FFF,d1
        cmp.w   #KEY_HOME,d4
        beq.s   .by
        move.w  #$7FFF,d1
        cmp.w   #KEY_END,d4
        bne.s   .no
.by:    move.l  W_SCROLL(a3),d0
        ext.l   d1
        cmp.w   #-$7FFF,d1                      ; the top, or the end
        bne.s   .home
        moveq   #0,d0
        bra.s   .set
.home:  cmp.w   #$7FFF,d1
        bne.s   .step
        move.l  W_CONTENT(a3),d0
        bra.s   .set
.step:  add.l   d1,d0
        bpl.s   .set
        moveq   #0,d0
.set:   move.l  d0,W_SCROLL(a3)
        bsr     clamp_scroll
        move.l  a3,a0
        bsr     render_window
        st      dirty
        moveq   #0,d0                           ; Z: done
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d4/a0/a3
        rts

; ════════════════════════════════════════════════════════════════════════
; A folder as a list: a small icon, the name, the size and when it changed
; ════════════════════════════════════════════════════════════════════════

render_list:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box
        movem.w d0-d3,-(sp)
        move.w  #1,W_COLS(a3)
        moveq   #0,d6
        move.w  W_COUNT(a3),d6
        mulu.w  #LIST_ROW,d6
        add.w   #LIST_HEAD+4,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        ; the columns: the date from the right, the size before it
        move.w  d0,d4
        add.w   d2,d4
        sub.w   #96,d4
        move.w  d4,list_date
        sub.w   #14,d4
        move.w  d4,list_size
        ; the rows, under the header
        move.w  d1,d4
        add.w   #LIST_HEAD,d4
        add.w   d0,d2
        add.w   d1,d3
        move.w  d4,d1
        bsr     set_clip
        moveq   #0,d7
.row:   cmp.w   W_COUNT(a3),d7
        bhs     .header
        bsr     cell_place                      ; → D0, D1
        cmp.w   clip_y1,d1
        bge     .header
        move.w  d1,d5
        add.w   #LIST_ROW,d5
        cmp.w   clip_y0,d5
        ble     .nextr
        move.l  W_ENT(a3),a2
        move.w  d7,d2
        mulu.w  #ENTRY,d2
        add.l   d2,a2
        move.w  d1,d6                           ; the row's top
        ; its background: chosen on the accent, every other a little grey
        moveq   #-1,d4
        cmp.w   W_SEL(a3),d7
        bne.s   .stripe
        moveq   #C_ACCENT,d4
        bra.s   .fill
.stripe:
        btst    #0,d7
        beq.s   .bg
        moveq   #C_STRIPE,d4
.fill:  movem.w (sp),d0/d1/d2
        move.w  d6,d1
        moveq   #LIST_ROW,d3
        bsr     fill_rect
.bg:    movem.w (sp),d0
        addq.w  #6,d0                           ; its icon, small
        move.w  d6,d1
        addq.w  #1,d1
        movem.l d0-d1,-(sp)
        lea     8(a2),a0
        bsr     icon_of
        lsl.w   #8,d0
        lea     icons+SMALL_ICONS,a0
        add.w   d0,a0
        movem.l (sp)+,d0-d1
        moveq   #16,d2
        moveq   #16,d3
        bsr     draw_pic
        moveq   #C_TEXT,d5                      ; the colours: white on the accent
        moveq   #C_TEXTDIM,d4
        cmp.w   W_SEL(a3),d7
        bne.s   .colours
        moveq   #C_WHITE,d5
        moveq   #C_WHITE,d4
.colours:
        lea     8(a2),a0                        ; the name, without a folder's /
        lea     title_buf,a1
.nm:    move.b  (a0)+,(a1)+
        bne.s   .nm
        cmp.b   #'/',-2(a1)
        bne.s   .slash
        clr.b   -2(a1)
.slash: lea     title_buf,a0
        lea     line_buf,a1
        move.w  list_size,d0
        movem.w (sp),d1
        sub.w   d1,d0
        sub.w   #84,d0
        moveq   #0,d3
        bsr     fit_text
        lea     line_buf,a0
        movem.w (sp),d0
        add.w   #28,d0
        move.w  d6,d1
        addq.w  #4,d1
        move.w  d5,d2
        bsr     draw_text
        lea     line_buf,a1                     ; the size, right-aligned
        move.l  (a2),d0
        bsr     format_size
        lea     line_buf,a0
        bsr     text_width
        neg.w   d0
        add.w   list_size,d0
        move.w  d6,d1
        addq.w  #4,d1
        move.w  d4,d2
        bsr     draw_text
        lea     line_buf,a1                     ; when it changed
        move.l  4(a2),d0
        bsr     format_date
        lea     line_buf,a0
        move.w  list_date,d0
        move.w  d6,d1
        addq.w  #4,d1
        bsr     draw_text
.nextr: addq.w  #1,d7
        bra     .row
        ; the header, over the rows
.header:
        movem.w (sp),d0-d3
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d2
        moveq   #LIST_HEAD-1,d3
        moveq   #C_TITLEOFF,d4
        bsr     fill_rect
        add.w   d3,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        movem.w (sp),d0-d1
        addq.w  #4,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        add.w   #28,d0
        lea     txt_h_name,a0
        bsr     draw_text
        lea     txt_h_size,a0
        bsr     text_width
        neg.w   d0
        add.w   list_size,d0
        bsr     draw_text
        lea     txt_h_date,a0
        move.w  list_date,d0
        bsr     draw_text
        addq.l  #8,sp
        bsr     scroll_bar
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The size D0 (−1 a folder) as text into A1: "--", "512 B", "12 KB", "1.4 MB"
format_size:
        movem.l d0-d2/a0-a1,-(sp)
        tst.l   d0
        bpl.s   .file
        lea     txt_dashes,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        bra.s   .done
.file:  cmp.l   #1024,d0
        bhs.s   .kb
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'B',(a1)+
        bra.s   .end
.kb:    cmp.l   #1024*1024,d0
        bhs.s   .mb
        add.l   #1023,d0
        moveq   #10,d1
        lsr.l   d1,d0
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'K',(a1)+
        move.b  #'B',(a1)+
        bra.s   .end
.mb:    move.l  d0,d2                           ; whole megabytes, and a tenth
        moveq   #20,d1
        lsr.l   d1,d0
        bsr     put_number
        and.l   #$FFFFF,d2
        mulu.l  #10,d2
        moveq   #20,d1
        lsr.l   d1,d2
        move.b  #'.',(a1)+
        add.b   #'0',d2
        move.b  d2,(a1)+
        move.b  #' ',(a1)+
        move.b  #'M',(a1)+
        move.b  #'B',(a1)+
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; D0 = a number, D1 = how many digits: written to A1, which moves on
digits: movem.l d0-d3,-(sp)
        add.l   d1,a1
        move.l  a1,d3
        subq.w  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  d3,a1
        movem.l (sp)+,d0-d3
        rts

; D0 as a number into A1, which moves on
put_number:
        movem.l d0-d2/a0,-(sp)
        lea     -12(sp),sp
        move.l  sp,a0
        moveq   #0,d2
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,(a0)+
        addq.w  #1,d2
        tst.l   d0
        bne.s   .digit
.out:   move.b  -(a0),(a1)+
        subq.w  #1,d2
        bne.s   .out
        lea     12(sp),sp
        movem.l (sp)+,d0-d2/a0
        rts

; A time (local, seconds since 1970) as "2026-12-10 14:32" into A1. The day becomes a date as in
; Howard Hinnant's days_from_civil, backwards: from the year 0000-03-01, in 400-year eras
format_date:
        movem.l d0-d7/a1,-(sp)
        move.l  d0,d7
        divul.l #86400,d6:d7                    ; D7 = days, D6 = the second of the day
        add.l   #719468,d7
        move.l  d7,d0
        divul.l #146097,d0                      ; the era
        move.l  d0,d1
        mulu.l  #146097,d1
        move.l  d7,d2
        sub.l   d1,d2                           ; the day of the era
        move.l  d2,d3                           ; the year of the era
        divul.l #1460,d3
        move.l  d2,d4
        sub.l   d3,d4
        move.l  d2,d3
        divul.l #36524,d3
        add.l   d3,d4
        move.l  d2,d3
        divul.l #146096,d3
        sub.l   d3,d4
        divul.l #365,d4
        move.l  d0,d5                           ; the year
        mulu.l  #400,d5
        add.l   d4,d5
        move.l  d4,d3                           ; the day of the year (from March)
        mulu.l  #365,d3
        move.l  d4,d1
        lsr.l   #2,d1
        add.l   d1,d3
        move.l  d4,d1
        divul.l #100,d1
        sub.l   d1,d3
        move.l  d2,d1
        sub.l   d3,d1
        move.l  d1,d3                           ; the month (from March)
        mulu.l  #5,d3
        addq.l  #2,d3
        divul.l #153,d3
        move.l  d3,d4                           ; the day
        mulu.l  #153,d4
        addq.l  #2,d4
        divul.l #5,d4
        sub.l   d4,d1
        addq.l  #1,d1
        move.l  d3,d4                           ; the month, 1–12
        addq.l  #3,d4
        cmp.l   #12,d4
        ble.s   .month
        sub.l   #12,d4
.month: cmp.l   #2,d4                           ; January and February: the next year
        bhi.s   .year
        addq.l  #1,d5
.year:  move.l  d5,d0
        bsr     put_number
        move.b  #'-',(a1)+
        move.l  d4,d0
        bsr     two_digits
        move.b  #'-',(a1)+
        move.l  d1,d0
        bsr     two_digits
        move.b  #' ',(a1)+
        move.l  d6,d0
        divul.l #3600,d0
        bsr     two_digits
        move.b  #':',(a1)+
        move.l  d6,d0
        divul.l #3600,d1:d0
        move.l  d1,d0
        divul.l #60,d0
        bsr     two_digits
        clr.b   (a1)
        movem.l (sp)+,d0-d7/a1
        rts

; D0 (0–99) as two digits into A1, which moves on
two_digits:
        movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        movem.l (sp)+,d0-d1
        rts

; D7 = a menu item: Z set if it is the View that the front window has
checked:
        movem.l d0/a0,-(sp)
        cmp.w   #ACT_NEWWIN,d5                  ; folders in new windows
        bne.s   .notnew
        tst.w   new_windows
        beq.s   .no
        cmp.w   d0,d0
        bra.s   .done
.notnew:
        cmp.w   #ACT_ICONS,d5
        beq.s   .view
        cmp.w   #ACT_LISTV,d5
        bne.s   .no
.view:  bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .no
        moveq   #ACT_ICONS,d0
        tst.w   W_VIEW(a0)
        beq.s   .cmp
        moveq   #ACT_LISTV,d0
.cmp:   cmp.w   d0,d5
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0/a0
        rts

; The About box: NovaOS's star, its name and an OK button
render_about:
        movem.l d0-d4/a0,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        lea     pictures+P_BIGSTAR,a0
        move.w  W_W(a3),d0
        sub.w   #P_BIGSTAR_W,d0
        asr.w   #1,d0
        moveq   #TITLE_H+10,d1
        moveq   #P_BIGSTAR_W,d2
        moveq   #P_BIGSTAR_H,d3
        bsr     draw_pic
        lea     about_lines,a2
        move.w  #TITLE_H+64,d1
.line:  move.l  (a2)+,d0
        beq.s   .button
        move.l  d0,a0
        moveq   #0,d3
        move.w  (a2)+,d3                        ; bold?
        bsr     text_width
        neg.w   d0
        add.w   W_W(a3),d0
        asr.w   #1,d0
        moveq   #C_TEXT,d2
        tst.w   d3
        bne.s   .say
        moveq   #C_TEXTDIM,d2
.say:   bsr     draw_text
        add.w   #14,d1
        bra.s   .line
.button:
        bsr     ok_button                       ; → D0–D3
        moveq   #C_BUTTONEDGE,d4
        bsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        bsr     round_corners
        lea     txt_ok,a0
        moveq   #1,d3
        move.w  d0,d4
        bsr     text_width
        neg.w   d0
        add.w   #70,d0
        asr.w   #1,d0
        add.w   d4,d0
        addq.w  #6,d1
        moveq   #C_WHITE,d2
        bsr     draw_text
        movem.l (sp)+,d0-d4/a0
        rts

; The About box's OK button in window A3 → D0–D3
ok_button:
        move.w  W_W(a3),d0
        sub.w   #70,d0
        asr.w   #1,d0
        move.w  W_H(a3),d1
        sub.w   #34,d1
        moveq   #70,d2
        moveq   #22,d3
        rts

; Opens the About box, in the middle of the screen
open_about:
        movem.l d0-d1/a0-a1,-(sp)
        lea     wins,a1                         ; open already: forward
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   #KIND_ABOUT,W_KIND(a1)
        bne.s   .next
        bsr     to_front
        bra.s   .done
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi.s   .done
        bsr     win_ptr
        move.w  #1,W_FLAGS(a0)
        move.w  #KIND_ABOUT,W_KIND(a0)
        clr.b   W_PATH(a0)
        move.w  #260,W_W(a0)
        move.w  #200,W_H(a0)
        move.w  scr_w,d1
        sub.w   #260,d1
        asr.w   #1,d1
        move.w  d1,W_X(a0)
        move.w  scr_h,d1
        sub.w   #200,d1
        asr.w   #1,d1
        move.w  d1,W_Y(a0)
        clr.w   W_PRESSED(a0)
        clr.w   W_ZPRESSED(a0)
        clr.w   W_BPRESSED(a0)
        clr.w   W_ZOOMED(a0)
        clr.w   W_COUNT(a0)
        bsr     push_front
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The mouse
; ════════════════════════════════════════════════════════════════════════

handle_mouse:
        movem.l d0-d7/a0-a3,-(sp)
        lea     INP,a0
        move.w  INP_MOUSE_X(a0),d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   scr_w,d0
        blt.s   .x1
        move.w  scr_w,d0
        subq.w  #1,d0
.x1:    move.w  INP_MOUSE_Y(a0),d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    cmp.w   scr_h,d1
        blt.s   .y1
        move.w  scr_h,d1
        subq.w  #1,d1
.y1:    move.w  d0,mouse_x
        move.w  d1,mouse_y
        move.w  INP_MOUSE_WHEEL(a0),d2
        beq.s   .nowheel
        bsr     wheel
.nowheel:
        move.w  INP_MOUSE_BTN(a0),d2
        and.w   #1,d2
        move.w  buttons,d3
        move.w  d2,buttons
        ; held: dragging
        tst.w   d2
        beq.s   .up
        tst.w   d3
        bne     .held
        bsr     press
        bra     .done
.up:    tst.w   d3
        beq.s   .hover
        bsr     release
.hover: tst.w   menu_open                       ; a menu open: what is under the pointer
        bmi     .done
        bsr     menu_item_at
        cmp.w   menu_hover,d0
        beq     .done
        move.w  d0,menu_hover
        bsr     render_menu
        st      dirty
        bra     .done
.held:  move.w  drag,d4
        cmp.w   #DRAG_MOVE,d4
        bne.s   .notmove
        move.w  drag_win,d0
        bsr     win_ptr
        move.w  mouse_x,d1
        sub.w   drag_dx,d1
        move.w  mouse_y,d2
        sub.w   drag_dy,d2
        cmp.w   #MENU_H,d2                      ; the title bar stays on the screen
        bge.s   .ytop
        moveq   #MENU_H,d2
.ytop:  move.w  scr_h,d3
        sub.w   #TITLE_H,d3
        cmp.w   d3,d2
        ble.s   .ybot
        move.w  d3,d2
.ybot:  move.w  W_W(a0),d3
        neg.w   d3
        add.w   #60,d3
        cmp.w   d3,d1
        bge.s   .xl
        move.w  d3,d1
.xl:    move.w  scr_w,d3
        sub.w   #60,d3
        cmp.w   d3,d1
        ble.s   .xr
        move.w  d3,d1
.xr:    cmp.w   W_X(a0),d1
        bne.s   .moved
        cmp.w   W_Y(a0),d2
        beq     .done
.moved: move.w  d1,W_X(a0)
        move.w  d2,W_Y(a0)
        clr.w   W_ZOOMED(a0)
        st      dirty
        bra     .done
.notmove:
        cmp.w   #DRAG_SIZE,d4
        bne     .notsize
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  mouse_x,d1
        add.w   drag_dx,d1
        sub.w   W_X(a3),d1                      ; the new width
        cmp.w   #MIN_W,d1
        bge.s   .wmin
        move.w  #MIN_W,d1
.wmin:  move.w  scr_w,d2
        sub.w   W_X(a3),d2
        cmp.w   d2,d1
        ble.s   .wmax
        move.w  d2,d1
.wmax:  move.w  mouse_y,d2
        add.w   drag_dy,d2
        sub.w   W_Y(a3),d2
        cmp.w   #MIN_H,d2
        bge.s   .hmin
        move.w  #MIN_H,d2
.hmin:  move.w  scr_h,d3
        sub.w   W_Y(a3),d3
        cmp.w   d3,d2
        ble.s   .hmax
        move.w  d3,d2
.hmax:  cmp.w   W_W(a3),d1
        bne.s   .sized
        cmp.w   W_H(a3),d2
        beq     .done
.sized: move.w  d1,W_W(a3)
        move.w  d2,W_H(a3)
        clr.w   W_ZOOMED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notsize:
        cmp.w   #DRAG_ZOOM,d4
        bne.s   .notzoom
        move.w  drag_win,d0                     ; the zoom button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_zoom
        cmp.w   W_ZPRESSED(a3),d0
        beq     .done
        move.w  d0,W_ZPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notzoom:
        cmp.w   #DRAG_BACK,d4
        bne.s   .notbackb
        move.w  drag_win,d0                     ; the back button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_back
        cmp.w   W_BPRESSED(a3),d0
        beq     .done
        move.w  d0,W_BPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notbackb:
        cmp.w   #DRAG_CLOSE,d4
        bne     .done
        move.w  drag_win,d0                     ; the button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_close
        cmp.w   W_PRESSED(a3),d0
        beq     .done
        move.w  d0,W_PRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

ZOOM_X          equ     27

; → D0 = 1 if the pointer is on window A3's zoom button, else 0
on_zoom:
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #ZOOM_X-2,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Z set if window A3 is a folder below the drive's top (it has a back button)
has_back:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        tst.b   W_PATH(a3)
        beq.s   .no
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    moveq   #1,d0
.done:  rts

; → D0 = 1 if the pointer is on window A3's back button, else 0
on_back:
        bsr     has_back
        bne.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #BACK_X,d0
        cmp.w   #P_BACK_W,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Window A3 shows the folder A0 instead (a path from the drive's top)
go_into:
        movem.l d0/a0-a1,-(sp)
        lea     W_PATH(a3),a1
        moveq   #PATH_MAX-2,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0/a0-a1
        rts

; Window A3 as large as the screen under the menu bar, or back to the size it had
toggle_zoom:
        movem.l d0/a0,-(sp)
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .done
        tst.w   W_ZOOMED(a3)
        beq.s   .zoom
        move.w  W_SAVE(a3),W_X(a3)
        move.w  W_SAVE+2(a3),W_Y(a3)
        move.w  W_SAVE+4(a3),W_W(a3)
        move.w  W_SAVE+6(a3),W_H(a3)
        clr.w   W_ZOOMED(a3)
        bra.s   .shown
.zoom:  move.w  W_X(a3),W_SAVE(a3)
        move.w  W_Y(a3),W_SAVE+2(a3)
        move.w  W_W(a3),W_SAVE+4(a3)
        move.w  W_H(a3),W_SAVE+6(a3)
        clr.w   W_X(a3)
        move.w  #MENU_H,W_Y(a3)
        move.w  scr_w,W_W(a3)
        move.w  scr_h,d0
        sub.w   #MENU_H,d0
        move.w  d0,W_H(a3)
        move.w  #1,W_ZOOMED(a3)
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0
        rts

; → D0 = 1 if the pointer is on window A3's close button, else 0
on_close:
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #7,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; The button pressed at mouse_x, mouse_y
press:  movem.l d0-d7/a0-a3,-(sp)
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        ; a menu open: an item does its work, anywhere else closes it
        tst.w   menu_open
        bmi.s   .nomenu
        cmp.w   #MENU_H,d1
        bge.s   .inmenu
        bsr     menu_title_at
        cmp.w   menu_open,d0
        beq.s   .shut
        tst.w   d0
        bmi.s   .shut
        bsr     open_menu
        bra     .done
.inmenu:
        bsr     menu_item_at
        move.w  d1,d2
        moveq   #-1,d0
        bsr     open_menu
        tst.w   d2
        beq     .done
        move.w  d2,d0
        bsr     do_action
        bra     .done
.shut:  moveq   #-1,d0
        bsr     open_menu
        bra     .done
.nomenu:
        cmp.w   #MENU_H,d1
        bge.s   .below
        bsr     menu_title_at
        tst.w   d0
        bmi     .done
        bsr     open_menu
        bra     .done
.below: bsr     window_at                       ; → D0, the window, or −1
        bmi     .desktop
        move.w  d0,d7
        bsr     to_front
        bsr     win_ptr
        move.l  a0,a3
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  mouse_y,d1
        sub.w   W_Y(a3),d1
        cmp.w   #TITLE_H,d1
        bge     .notitle
        bsr     on_close
        tst.w   d0
        beq.s   .notclose
        move.w  #DRAG_CLOSE,drag
        move.w  d7,drag_win
        move.w  #1,W_PRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notclose:
        bsr     on_zoom
        tst.w   d0
        beq.s   .title
        move.w  #DRAG_ZOOM,drag
        move.w  d7,drag_win
        move.w  #1,W_ZPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.title: bsr     on_back
        tst.w   d0
        beq.s   .notback
        move.w  #DRAG_BACK,drag
        move.w  d7,drag_win
        move.w  #1,W_BPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notback:
        move.w  d7,d0                           ; a double-click on the title: zoom
        swap    d0
        move.w  #$7FFF,d0
        bsr     clicked
        bne.s   .move
        bsr     toggle_zoom
        bra     .done
.move:  move.w  #DRAG_MOVE,drag
        move.w  d7,drag_win
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  d0,drag_dx
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        move.w  d0,drag_dy
        bra     .done
.notitle:
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        bne.s   .corner
        movem.w d0-d1,-(sp)                     ; the About box: OK closes it
        bsr     ok_button
        movem.w (sp)+,d4-d5
        sub.w   d0,d4
        bmi     .done
        cmp.w   d2,d4
        bge     .done
        sub.w   d1,d5
        bmi     .done
        cmp.w   d3,d5
        bge     .done
        move.w  d7,d0
        bsr     close_window
        bra     .done
.corner:
        move.w  W_W(a3),d2                      ; the sizing corner
        sub.w   d0,d2
        cmp.w   #GRIP,d2
        bgt.s   .content
        move.w  W_H(a3),d3
        sub.w   d1,d3
        cmp.w   #GRIP,d3
        bgt.s   .content
        move.w  #DRAG_SIZE,drag
        move.w  d7,drag_win
        move.w  d2,drag_dx
        move.w  d3,drag_dy
        bra     .done
.content:
        bsr     entry_at
        move.w  d0,d6
        cmp.w   W_SEL(a3),d6
        beq.s   .same
        move.w  d6,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.same:  tst.w   d6
        bmi.s   .nodouble
        move.w  d7,d0                           ; a double-click on it opens it
        swap    d0
        move.w  d6,d0
        bsr     clicked
        bne.s   .nodouble
        move.w  d6,d0
        bsr     open_entry
.nodouble:
        tst.w   desk_sel
        beq     .done
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
        bra     .done
.desktop:
        bsr     drive_place                     ; the drive?
        move.w  mouse_x,d2
        sub.w   d0,d2
        bmi.s   .nodrive
        cmp.w   #DRIVE_W,d2
        bge.s   .nodrive
        move.w  mouse_y,d2
        sub.w   d1,d2
        bmi.s   .nodrive
        cmp.w   #50,d2
        bge.s   .nodrive
        tst.w   desk_sel
        bne.s   .chosen
        move.w  #1,desk_sel
        bsr     render_desktop
        st      dirty
.chosen:
        move.l  #$FFFF0000,d0
        bsr     clicked
        bne     .done
        lea     empty,a0
        bsr     open_window
        bra     .done
.nodrive:
        tst.w   desk_sel
        beq     .done
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; A click on D0 (what it hit) → Z set if it is the second of a double-click
clicked:
        movem.l d1,-(sp)
        move.l  frame,d1
        sub.l   click_time,d1
        cmp.l   click_target,d0
        bne.s   .first
        cmp.l   #DOUBLE,d1
        bhi.s   .first
        move.l  #-1,click_target                ; (a third click starts again)
        moveq   #0,d1
        bra.s   .done
.first: move.l  d0,click_target
        move.l  frame,click_time
        moveq   #1,d1
.done:  movem.l (sp)+,d1
        rts

; The button let go
release:
        movem.l d0-d1/a0/a3,-(sp)
        cmp.w   #DRAG_BACK,drag                 ; the back button let go on it: up a folder
        bne.s   .notback
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_BPRESSED(a3)
        bsr     on_back
        tst.w   d0
        beq.s   .stay
        bsr     go_up
        bra.s   .end
.notback:
        cmp.w   #DRAG_ZOOM,drag
        bne.s   .notzoom
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_ZPRESSED(a3)
        bsr     on_zoom
        tst.w   d0
        beq.s   .stay
        bsr     toggle_zoom
        bra.s   .end
.notzoom:
        cmp.w   #DRAG_CLOSE,drag
        bne.s   .end
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_PRESSED(a3)
        bsr     on_close
        tst.w   d0
        beq.s   .stay
        move.w  drag_win,d0
        bsr     close_window
        bra.s   .end
.stay:  move.l  a3,a0
        bsr     render_window
        st      dirty
.end:   clr.w   drag
        movem.l (sp)+,d0-d1/a0/a3
        rts

; The window at mouse_x, mouse_y → D0 (N clear), or −1 (N set)
window_at:
        movem.l d1-d3/a0-a1,-(sp)
        lea     zorder,a1
        move.w  zcount,d3
        subq.w  #1,d3
        bmi.s   .none
.win:   moveq   #0,d0
        move.b  (a1,d3.w),d0
        bsr     win_ptr
        move.w  mouse_x,d1
        sub.w   W_X(a0),d1
        bmi.s   .next
        cmp.w   W_W(a0),d1
        bge.s   .next
        move.w  mouse_y,d1
        sub.w   W_Y(a0),d1
        bmi.s   .next
        cmp.w   W_H(a0),d1
        bge.s   .next
        tst.l   d0
        bra.s   .done
.next:  dbf     d3,.win
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts

; The wheel turned D2 steps over the pointer's window: its contents scroll
wheel:  movem.l d0-d2/a0/a3,-(sp)
        bsr     window_at
        bmi.s   .done
        bsr     win_ptr
        move.l  a0,a3
        moveq   #-24,d0                         ; a folder: 24 pixels a step, a text three lines
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        beq.s   .step
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .done
        moveq   #-(3*LINE_H),d0
.step:  muls.w  d0,d2
        move.l  W_SCROLL(a3),d0
        ext.l   d2
        add.l   d2,W_SCROLL(a3)
        bsr     clamp_scroll
        cmp.l   W_SCROLL(a3),d0
        beq.s   .done
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d2/a0/a3
        rts

; ════════════════════════════════════════════════════════════════════════
; The keys
; ════════════════════════════════════════════════════════════════════════

KEY_W           equ     $1A
KEY_O           equ     $12
KEY_RETURN      equ     $28
KEY_ESC         equ     $29
KEY_BACKSPACE   equ     $2A
KEY_RIGHT       equ     $4F
KEY_LEFT        equ     $50
KEY_DOWN        equ     $51
KEY_UP          equ     $52
KEY_ENTER       equ     $58

handle_keys:
        movem.l d0-d3/a0/a3,-(sp)
.drain: tst.l   INP+INP_CHAR                    ; typed text is not wanted
        bne.s   .drain
.next:  move.l  INP+INP_KEY,d0
        beq     .done
        bpl.s   .next                           ; let go of
        and.l   #$FFFF,d0
        move.w  INP+INP_MODS,d1
        and.w   #INP_CTRL_KEY|INP_GUI,d1
        beq.s   .plain
        cmp.w   #KEY_W,d0
        bne.s   .notw
        moveq   #ACT_CLOSE,d0
        bsr     do_action
        bra.s   .next
.notw:  cmp.w   #KEY_O,d0
        bne.s   .next
        moveq   #ACT_OPEN,d0
        bsr     do_action
        bra.s   .next
.plain: cmp.w   #KEY_ESC,d0
        bne.s   .notesc
        tst.w   menu_open
        bmi.s   .next
        moveq   #-1,d0
        bsr     open_menu
        bra.s   .next
.notesc:
        cmp.w   #KEY_RETURN,d0
        beq.s   .open
        cmp.w   #KEY_ENTER,d0
        bne.s   .notret
.open:  moveq   #ACT_OPEN,d0
        bsr     do_action
        bra.s   .next
.notret:
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notback
        moveq   #ACT_UP,d0
        bsr     do_action
        bra.s   .next
.notback:
        bsr     text_keys                       ; a text window in front: it scrolls
        beq     .next
        moveq   #-1,d2                          ; the arrows: the choice moves
        cmp.w   #KEY_LEFT,d0
        beq.s   .arrow
        moveq   #1,d2
        cmp.w   #KEY_RIGHT,d0
        beq.s   .arrow
        cmp.w   #KEY_UP,d0
        beq.s   .rowup
        cmp.w   #KEY_DOWN,d0
        bne     .next
        moveq   #0,d2
        bra.s   .rows
.rowup: moveq   #-1,d2
.rows:  bsr     front
        bmi     .next
        bsr     win_ptr
        move.l  a0,a3
        move.w  W_COLS(a3),d3
        tst.w   d2
        beq.s   .down
        neg.w   d3
.down:  move.w  d3,d2
.arrow: bsr     front
        bmi     .next
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .next
        move.w  W_SEL(a3),d0
        bpl.s   .move
        moveq   #0,d0
        bra.s   .chosen
.move:  add.w   d2,d0
        bmi     .next
        cmp.w   W_COUNT(a3),d0
        bhs     .next
.chosen:
        move.w  d0,W_SEL(a3)
        bsr     show_entry
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .next
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Scrolls window A3 so that its chosen entry shows
show_entry:
        movem.l d0-d7,-(sp)
        move.w  W_SEL(a3),d7
        bmi.s   .done
        bsr     cell_place                      ; D1 = its top, now
        move.w  d1,d4
        bsr     content_box
        moveq   #CELL_H,d5
        tst.w   W_VIEW(a3)
        beq.s   .seen
        add.w   #LIST_HEAD,d1                   ; a list: below its header, a row high
        sub.w   #LIST_HEAD,d3
        moveq   #LIST_ROW,d5
.seen:  cmp.w   d1,d4
        bge.s   .below
        sub.w   d4,d1
        ext.l   d1
        sub.l   d1,W_SCROLL(a3)
        bra.s   .clamp
.below: add.w   d3,d1                           ; the box's bottom
        add.w   d5,d4
        sub.w   d1,d4
        ble.s   .done
        ext.l   d4
        add.l   d4,W_SCROLL(a3)
.clamp: bsr     clamp_scroll
.done:  movem.l (sp)+,d0-d7
        rts

; ════════════════════════════════════════════════════════════════════════
; What things do
; ════════════════════════════════════════════════════════════════════════

; Action D0 (ACT_…)
do_action:
        movem.l d0-d2/a0/a3,-(sp)
        cmp.w   #ACT_ABOUT,d0
        bne.s   .notabout
        bsr     open_about
        bra     .done
.notabout:
        cmp.w   #ACT_LIST,d0
        bne.s   .notlist
        bsr     save_cfg                        ; the ROM's program list
        moveq   #0,d1
        rom     ROM_EXIT
        bra     .done
.notlist:
        cmp.w   #ACT_DRIVE,d0
        bne.s   .notdrive
        lea     empty,a0
        bsr     open_window
        bra     .done
.notdrive:
        cmp.w   #ACT_NEWWIN,d0                  ; the setting: folders in new windows or not, kept
        bne.s   .notnew
        eor.w   #1,new_windows
        bsr     save_cfg
        bra     .done
.notnew:
        move.w  d0,d2
        bsr     front
        bmi.s   .nowin
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #ACT_ICONS,d2                   ; the front folder as icons or as a list
        beq.s   .view
        cmp.w   #ACT_LISTV,d2
        bne.s   .notview
.view:  cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        moveq   #0,d0
        cmp.w   #ACT_LISTV,d2
        bne.s   .setview
        moveq   #1,d0
.setview:
        cmp.w   W_VIEW(a3),d0
        beq.s   .done
        move.w  d0,W_VIEW(a3)
        clr.l   W_SCROLL(a3)
        bsr     show_entry
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra.s   .done
.notview:
        cmp.w   #ACT_CLOSE,d2
        bne.s   .notclose
        bsr     close_window
        bra.s   .done
.notclose:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        cmp.w   #ACT_UP,d2
        bne.s   .notup
        bsr     go_up
        bra.s   .done
.notup: cmp.w   #ACT_OPEN,d2
        bne.s   .done
        move.w  W_SEL(a3),d0
        bmi.s   .done
        bsr     open_entry
        bra.s   .done
.nowin: cmp.w   #ACT_OPEN,d2                    ; no window: the drive, if it is chosen
        bne.s   .done
        tst.w   desk_sel
        beq.s   .done
        lea     empty,a0
        bsr     open_window
.done:  movem.l (sp)+,d0-d2/a0/a3
        rts

; Entry D0 of window A3 opened: a folder in a window, a program started, other files not yet
open_entry:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  W_ENT(a3),a2
        mulu.w  #ENTRY,d0
        lea     8(a2,d0.l),a2                   ; its name
        lea     path_buf,a1                     ; its path: the window's, then its name
        lea     W_PATH(a3),a0
.dir:   move.b  (a0)+,(a1)+
        bne.s   .dir
        subq.l  #1,a1
        move.l  a2,a0
.name:  move.b  (a0)+,(a1)+
        bne.s   .name
        move.l  a2,a0
        bsr     icon_of
        cmp.w   #I_FOLDER,d0
        bne.s   .notfolder
        move.w  new_windows,d1                  ; a new window, or this one; Cmd, Ctrl or Alt: the other
        move.w  INP+INP_MODS,d0
        and.w   #INP_CTRL_KEY|INP_GUI|INP_ALT,d0
        beq.s   .asset
        eor.w   #1,d1
.asset: lea     path_buf,a0
        tst.w   d1
        beq.s   .here
        bsr     open_window
        bra.s   .done
.here:  bsr     go_into
        bra.s   .done
.notfolder:
        cmp.w   #I_APP,d0
        bne.s   .other
        lea     path_buf,a0
        bsr     launch
        bra.s   .done
.other: cmp.w   #I_PIC,d0                       ; pictures and music: not yet
        beq.s   .cannot
        cmp.w   #I_MUSIC,d0
        beq.s   .cannot
        lea     path_buf,a0                     ; the rest as text
        bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; Window A3 shows the folder above its own
go_up:  movem.l d0/a0-a1,-(sp)
        lea     W_PATH(a3),a0
        tst.b   (a0)
        beq.s   .done
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #2,a1                           ; the last /
.back:  cmp.l   a0,a1
        beq.s   .cut
        cmp.b   #'/',-1(a1)
        beq.s   .cut
        subq.l  #1,a1
        bra.s   .back
.cut:   clr.b   (a1)
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Starts the program A0 (a path from the drive's top): the windows kept, the busy pointer shown
launch: movem.l d0-d1/a0,-(sp)
        bsr     save_cfg
        move.w  #1,busy
        bsr     draw_pointer
        rom     ROM_WAITVBL
        movem.l (sp),d0-d1/a0
        rom     ROM_RUN                         ; returns only if it cannot
        clr.w   busy
        bsr     beep
        movem.l (sp)+,d0-d1/a0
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

; ════════════════════════════════════════════════════════════════════════
; The windows kept between programs: novaos.cfg beside NovaOS
; ════════════════════════════════════════════════════════════════════════

CFG_WIN         equ     (16+PATH_MAX)            ; kind, x, y, w, h, scroll.l, view; the path

save_cfg:
        movem.l d0-d3/a0-a3,-(sp)
        lea     cfg_buf,a1
        move.l  #"NOS3",(a1)+
        move.w  new_windows,(a1)+
        move.w  zcount,(a1)+
        lea     zorder,a2
        move.w  zcount,d3
        bra.s   .next
.win:   moveq   #0,d0
        move.b  (a2)+,d0
        bsr     win_ptr
        move.w  W_KIND(a0),(a1)+
        move.w  W_X(a0),(a1)+
        move.w  W_Y(a0),(a1)+
        move.w  W_W(a0),(a1)+
        move.w  W_H(a0),(a1)+
        move.l  W_SCROLL(a0),(a1)+
        move.w  W_VIEW(a0),(a1)+
        lea     W_PATH(a0),a0
        moveq   #PATH_MAX/4-1,d0
.path:  move.l  (a0)+,(a1)+
        dbf     d0,.path
.next:  dbf     d3,.win
        lea     txt_cfg,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d3
        move.l  d3,d1
        lea     cfg_buf,a0
        move.l  a1,d2
        sub.l   a0,d2
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; The windows as they were, each folder read again
load_cfg:
        movem.l d0-d3/a0-a3,-(sp)
        lea     txt_cfg,a0
        lea     cfg_buf,a1
        move.l  #CFG_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #6,d0
        blt     .done
        lea     cfg_buf,a1
        cmp.l   #"NOS3",(a1)+
        bne     .done
        move.w  (a1)+,new_windows
        move.w  (a1)+,d3
        cmp.w   #MAX_WIN,d3
        bhi     .done
        bra     .next
.win:   bsr     free_window
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        move.w  #1,W_FLAGS(a3)
        move.w  (a1)+,W_KIND(a3)
        move.w  (a1)+,W_X(a3)
        move.w  (a1)+,W_Y(a3)
        move.w  (a1)+,W_W(a3)
        move.w  (a1)+,W_H(a3)
        move.l  (a1)+,W_SCROLL(a3)
        move.w  (a1)+,W_VIEW(a3)
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_COUNT(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX/4-1,d1
.path:  move.l  (a1)+,(a0)+
        dbf     d1,.path
        clr.b   W_PATH+PATH_MAX-1(a3)
        bsr     fit_window
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .notext
        bsr     load_text                       ; a text: read again, or gone
        beq.s   .front
        clr.w   W_FLAGS(a3)
        bra.s   .next
.notext:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .front
        move.l  a3,a0
        bsr     load_folder
.front: lea     zorder,a0
        move.w  zcount,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,zcount
.next:  dbf     d3,.win
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Window A3 kept on the screen, whatever size the screen now is
fit_window:
        movem.l d0,-(sp)
        cmp.w   #MIN_W,W_W(a3)
        bge.s   .w0
        move.w  #MIN_W,W_W(a3)
.w0:    move.w  scr_w,d0
        cmp.w   W_W(a3),d0
        bge.s   .w1
        move.w  d0,W_W(a3)
.w1:    cmp.w   #MIN_H,W_H(a3)
        bge.s   .h0
        move.w  #MIN_H,W_H(a3)
.h0:    move.w  scr_h,d0
        sub.w   #MENU_H,d0
        cmp.w   W_H(a3),d0
        bge.s   .h1
        move.w  d0,W_H(a3)
.h1:    move.w  scr_w,d0
        sub.w   #60,d0
        cmp.w   W_X(a3),d0
        bge.s   .xx
        move.w  d0,W_X(a3)
.xx:     cmp.w   #MENU_H,W_Y(a3)
        bge.s   .y0
        move.w  #MENU_H,W_Y(a3)
.y0:    move.w  scr_h,d0
        sub.w   #TITLE_H,d0
        cmp.w   W_Y(a3),d0
        bge.s   .y1
        move.w  d0,W_Y(a3)
.y1:    movem.l (sp)+,d0
        rts

; ════════════════════════════════════════════════════════════════════════
; The pointer, a sprite
; ════════════════════════════════════════════════════════════════════════

draw_pointer:
        movem.l d0/a0-a1,-(sp)
        lea     VID+VID_SPRITE+(SPR_POINTER*VID_SPRITE_SIZE),a1
        lea     pictures+P_POINTER,a0
        move.l  #(P_POINTER_W<<16)|P_POINTER_H,d0
        tst.w   busy
        beq.s   .arrow
        lea     pictures+P_BUSY,a0
        move.l  #(P_BUSY_W<<16)|P_BUSY_H,d0
.arrow: move.l  a0,SPR_IMAGE(a1)
        move.l  d0,SPR_W(a1)
        moveq   #0,d0
        move.w  mouse_x,d0
        tst.w   busy
        beq.s   .xx
        subq.w  #8,d0
.xx:     swap    d0
        move.l  d0,SPR_X(a1)
        moveq   #0,d0
        move.w  mouse_y,d0
        tst.w   busy
        beq.s   .yy
        subq.w  #8,d0
.yy:     swap    d0
        move.l  d0,SPR_Y(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
        movem.l (sp)+,d0/a0-a1
        rts

clear_sprites:
        movem.l d0/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.w   SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        movem.l (sp)+,d0/a0
        rts

; Z set if the texts A0 and A1 are the same
same_text:
        movem.l a0-a1,-(sp)
.cmp:   cmpm.b  (a0)+,(a1)+
        bne.s   .done
        tst.b   -1(a0)
        bne.s   .cmp
.done:  movem.l (sp)+,a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Texts and tables
; ════════════════════════════════════════════════════════════════════════

menu_titles:
        dc.l    txt_m_novaos,txt_m_file,txt_m_view
menu_items:
        dc.l    items_novaos,items_file,items_view
items_novaos:
        dc.w    ACT_ABOUT
        dc.l    txt_i_about
        dc.w    0
        dc.l    0
        dc.w    ACT_LIST
        dc.l    txt_i_list
        dc.w    -1
items_file:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_CLOSE
        dc.l    txt_i_close
        dc.w    0
        dc.l    0
        dc.w    ACT_UP
        dc.l    txt_i_up
        dc.w    ACT_DRIVE
        dc.l    txt_i_drive
        dc.w    -1
items_view:
        dc.w    ACT_ICONS
        dc.l    txt_i_icons
        dc.w    ACT_LISTV
        dc.l    txt_i_listv
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWWIN
        dc.l    txt_i_newwin
        dc.w    -1

about_lines:
        dc.l    txt_a1
        dc.w    1
        dc.l    txt_a2
        dc.w    0
        dc.l    txt_a3
        dc.w    0
        dc.l    0

; the extensions and their icons: "name",0, the icon
extensions:
        dc.b    "n68",0,I_APP
        dc.b    "bas",0,I_BAS
        dc.b    "s",0,I_SRC
        dc.b    "i",0,I_SRC
        dc.b    "asm",0,I_SRC
        dc.b    "py",0,I_SRC
        dc.b    "cs",0,I_SRC
        dc.b    "txt",0,I_TEXT
        dc.b    "md",0,I_TEXT
        dc.b    "cfg",0,I_TEXT
        dc.b    "png",0,I_PIC
        dc.b    "jpg",0,I_PIC
        dc.b    "n68i",0,I_PIC
        dc.b    "svg",0,I_PIC
        dc.b    "gif",0,I_PIC
        dc.b    "n68s",0,I_MUSIC
        dc.b    "amostrk",0,I_MUSIC
        dc.b    "amosinst",0,I_MUSIC
        dc.b    "wav",0,I_MUSIC
        dc.b    "mod",0,I_MUSIC
        dc.b    0

txt_m_novaos:   dc.b    "NovaOS",0
txt_m_file:     dc.b    "File",0
txt_i_about:    dc.b    "About NovaOS",0
txt_i_list:     dc.b    "Program List",0
txt_i_open:     dc.b    "Open",0
txt_i_close:    dc.b    "Close Window",0
txt_i_up:       dc.b    "Enclosing Folder",0
txt_i_drive:    dc.b    "Nova HD",0
txt_m_view:     dc.b    "View",0
txt_i_icons:    dc.b    "as Icons",0
txt_i_listv:    dc.b    "as List",0
txt_i_newwin:   dc.b    "Folders in New Windows",0
txt_h_name:     dc.b    "Name",0
txt_h_size:     dc.b    "Size",0
txt_h_date:     dc.b    "Modified",0
txt_dashes:     dc.b    "--",0
txt_drive:      dc.b    "Nova HD",0
txt_about_title:
                dc.b    "About NovaOS",0
txt_a1:         dc.b    "NovaOS 0.1",0
txt_a2:         dc.b    "A desktop for Nova 68",0
txt_a3:         dc.b    "68040 - 128 MB",0
txt_ok:         dc.b    "OK",0
txt_cfg:        dc.b    "novaos.cfg",0
empty:          dc.b    0
        even

        data
palette:    incbin  "palette.bin"
font:       incbin  "font.bin"
        even
icons:      incbin  "icons.bin"
pictures:   incbin  "pictures.bin"
        even

        bss
CFG_SIZE        equ     (8+(MAX_WIN*CFG_WIN))
frame:      ds.l    1
heap:       ds.l    1
entry_kind: ds.l    1
entry_code: ds.l    1
scr_size:   ds.l    1
screens:    ds.l    2
desk_buf:   ds.l    1
bar_buf:    ds.l    1
menu_buf:   ds.l    1
cv_buf:     ds.l    1
cv_screen:  ds.l    1
click_time: ds.l    1
click_target:
            ds.l    1
scr_w:      ds.w    1
scr_h:      ds.w    1
back:       ds.w    1
dirty:      ds.w    1
cv_stride:  ds.w    1
clip_x0:    ds.w    1
clip_y0:    ds.w    1
clip_x1:    ds.w    1
clip_y1:    ds.w    1
mouse_x:    ds.w    1
mouse_y:    ds.w    1
buttons:    ds.w    1
drag:       ds.w    1
drag_win:   ds.w    1
drag_dx:    ds.w    1
drag_dy:    ds.w    1
desk_sel:   ds.w    1
menu_open:  ds.w    1
menu_hover: ds.w    1
menu_mw:    ds.w    1
menu_mh:    ds.w    1
menu_x:     ds.w    MENUS
list_size:  ds.w    1
list_date:  ds.w    1
clock:      ds.w    1
busy:       ds.w    1
new_windows:
            ds.w    1                           ; 0: a folder opens in its window, 1: in a new one
zcount:     ds.w    1
zorder:     ds.b    MAX_WIN
clock_text: ds.b    8
line_buf:   ds.b    64
title_buf:  ds.b    64
path_buf:   ds.b    PATH_MAX*2
file_buf:   ds.b    PATH_MAX+2
text_buf:   ds.b    TEXT_COLS*3+8
        even
wins:       ds.b    MAX_WIN*W_SIZE
cfg_buf:    ds.b    CFG_SIZE
        even
list:       ds.l    (720*4)+1                   ; two colours a line, up to 720 lines
