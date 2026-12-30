; Draft: drawings to scale, an app (see the manual's Apps). Lines, rectangles, circles, arcs, measures
; and texts on a sheet of paper, in millimetres, on eight layers; printed to scale.
;
; A tool at the left (or its letter: V, L, R, C, A, D, T, U, N, X, O, B); then its points are pressed, or the first
; pressed and the button let go at the next. The pointer goes to the grid's points and to the ends,
; middles, centres and crossings of what is drawn, which a sign tells of; with Shift straight along,
; up or halfway between. A number typed is the next point: 120 so long towards the pointer, 120,50 so
; far along and up, 120<45 so long at an angle. Return is it.
;
; The arrow chooses: a press, or a box round them; what is chosen is dragged, by its points if it is
; one alone, copied (Cmd+D), mirrored, turned, hatched or taken away; 10,5 typed moves it, <30 turns
; it. Trim takes away a line between those that cross it, with Shift makes it longer to the next one;
; Parallel draws another beside it. Parts opens a box of ready ones, screws to sofas, and one's own.
; Cmd+Z takes a change back, Shift+Cmd+Z makes it again. The wheel comes closer to where the pointer is;
; Alt and a drag moves the sheet.
;
; A drawing is an .n68d: 32 bytes of head (DOC_HEAD), then 32 bytes an item (IT_…); with texts,
; layers or hatching (version 2) a tail after them (TAIL_…); and last, for the programs that show a
; drawing as a picture, one of all that is shown (../vector.s). Cmd+C copies, for them too.
;
; draft_lines.i draws lines, draft_text.i letters, draft_edit.i has the layers, the hatching and what
; is done with what is chosen, draft_cut.i the tools that begin with a line there is (trimmed, beside
; it, a radius, an angle), draft_parts.i the box of parts, draft_print.i prints (../printout.s sends it),
; draft_picture.i copies, pastes and makes the picture.
;
; Build:  rmac -p -m68040 -i../../../sdk -i.. -o draft.app draft.s

        include "nova68.i"

W               equ     600                     ; its contents' size at first
H               equ     270
BAND_H          equ     28                      ; the choices above …
TOOLS_W         equ     28                      ; … the tools at the left …
RULER_W         equ     32                      ; … the rulers …
RULER_H         equ     13
STATUS_H        equ     16                      ; … and the line under it all
VIEW_X          equ     (TOOLS_W+RULER_W)
VIEW_Y          equ     (BAND_H+RULER_H)
ROWS_MAX        equ     3000                    ; (a printed page's)
PATH            equ     192

IT_TYPE         equ     0                       ; B  an item: T_…
IT_STYLE        equ     1                       ; B  S_…
IT_CHOSEN       equ     2                       ; W  (0 in a file)
IT_X1           equ     4                       ; L  its points, in hundredths of a millimetre: a line's
IT_Y1           equ     8                       ;    ends, a rectangle's corners, an arc's ends and a point
IT_X2           equ     12                      ;    it goes through, a measure's two and one its line is
IT_Y2           equ     16                      ;    at; a circle's centre, and its radius in IT_X2
IT_X3           equ     20                      ; a text's left end, its size in tenths of a point (X2),
IT_Y3           equ     24                      ;    its angle in hundredths of a degree (Y2), where its
                                                ;    (a radius: its centre, how far to the right of it,
                                                ;    or for a diameter over it, the circle is, and where
                                                ;    its number is; an angle: where its two lines meet,
                                                ;    and where its arc meets each; an arrow: how
                                                ;    far its middle is moved aside, and its looks)
IT_LAYER        equ     28                      ;    letters are among the texts (X3), its looks.w (bit 0
IT_HATCH        equ     29                      ;    bold, 1 italic) and font.w (Y3)
IT_PATTERN      equ     30                      ; B  its layer; the hatched part it goes round (1–255), and
                                                ;    that one's pattern (0 none)
IT_GROUP        equ     31                      ; B  those with the same number are chosen as one (0: alone)
IT_SIZE         equ     32
ITEMS_MAX       equ     16000
T_LINE          equ     1
T_RECT          equ     2
T_CIRCLE        equ     3
T_ARC           equ     4
T_DIM           equ     5
T_TEXT          equ     6
T_RADIUS        equ     7
T_ANGLE         equ     8
T_ARROW         equ     9                       ; (from one thing to another: draft_join.i)
T_TRIM          equ     10                      ; (tools only)
T_PARALLEL      equ     11
T_PART          equ     12
TOOLS           equ     13                      ; (0 to choose with, then as T_…)
T_HOLD          equ     13                      ; (not at the left: where a new part is held is pressed)
S_THICK         equ     0
S_THIN          equ     1
S_DASHED        equ     2
S_CENTRE        equ     3
S_MIDDLE        equ     4                       ; (a text only: its middle is at its place)

NFONTS          equ     24                      ; the fonts there may be, each upright and bold
FAM_NAME        equ     24
FONT_MAX        equ     131072
TEXTS_MAX       equ     200000                  ; the texts there have been since it was opened
ED_MAX          equ     240                     ; one text's bytes
FE_MAX          equ     1600                    ; a letter's edges, FE_SIZE each: x, y at its top, y at its
FE_SIZE         equ     40                      ;   bottom, how far aside a pixel down is, −1 or 1.l
LEADING         equ     1200                    ; from line to line
LAYERS          equ     8
LAYER_NAME      equ     18
LF_HIDDEN       equ     1
LF_LOCKED       equ     2
HA_EDGES        equ     6000                    ; the lines round one part, 32 bytes each …
HA_CROSS        equ     8000                    ; … and how often its hatching meets them, 8 bytes each

DOC_HEAD        equ     32                      ; a file: "N68D", 1.w (2, 3 with a tail), the sheet.w, the scale
DOC_MAX         equ     (DOC_HEAD+(ITEMS_MAX*IT_SIZE)) ; 1:n.w, 0.w, the grid.l, the items.l, the tail's bytes.l,
                                                ; and for a part (draft_parts.i) where it is held.l,.l
TAIL_LAYERS     equ     0                       ; the tail: each layer's flags.w (LF_…) and name, LAYER_NAME;
TAIL_LAYER      equ     (LAYERS*(LAYER_NAME+2)) ; the one drawn on.w;
TAIL_FONTS      equ     (TAIL_LAYER+2)          ; the fonts.w, their names, FAM_NAME each (a text's font is
TAIL_HEAD       equ     (TAIL_FONTS+2)          ; its number there); then the texts, each ending with 0
HIST_MAX        equ     4000000                 ; what it was before: whole drawings, the last ones
HIST_N          equ     100
UNIT            equ     100                     ; a millimetre

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_PAPER         equ     255                     ; and the cube's: 76 + r·30 + g·5 + b
C_GROUND        equ     (76+(3*30)+(3*5)+3)
C_SHADE         equ     (76+(2*30)+(2*5)+2)
C_RULER         equ     (76+(5*30)+(5*5)+3)
C_TICK          equ     (76+(2*30)+(2*5)+2)
C_DOT           equ     (76+(3*30)+(3*5)+3)
C_LINE          equ     (76+(4*30)+(4*5)+4)
C_HAIR          equ     (76+(3*30)+(4*5)+4)
C_FRAME         equ     (76+(1*30)+(1*5)+2)
PO_INKS         equ     8                       ; (the layers' colours, for a colour printer)

KEEP_LEFT       equ     200                     ; (APP_KEEP, after the path) 1: what had no file put by

M_NEW           equ     1                       ; its menus
M_OPEN          equ     2
M_SAVE          equ     3
M_SAVEAS        equ     4
M_KEEPPART      equ     20
M_CUT           equ     21
M_COPY          equ     22
M_PASTE         equ     23
M_GROUP         equ     24
M_UNGROUP       equ     25
M_DXF           equ     26
M_UNDO          equ     5
M_REDO          equ     6
M_DOUBLE        equ     7
M_DELETE        equ     8
M_ALL           equ     9
M_CLOSER        equ     10
M_FARTHER       equ     11
M_WHOLE         equ     12
M_TOGRID        equ     13
M_TOPOINTS      equ     14
KEY_I           equ     $0C
KEY_P           equ     $13
M_PRINT         equ     15
M_PRINTFIT      equ     16
M_MIRRORX       equ     17
M_MIRRORY       equ     18
M_QUARTER       equ     19
M_TURN          equ     27
M_ROUND         equ     28
M_STYLE         equ     30                      ; … + S_…
M_HATCH         equ     34                      ; … + the pattern, 0 none
M_GRID          equ     40                      ; … + its number in grids
M_BENT          equ     55                      ; an arrow's looks, in arrow_sets' order
M_STRAIGHT      equ     56
M_HEADEND       equ     57
M_HEADBOTH      equ     58
M_HEADNONE      equ     59
M_SCALE         equ     60                      ; … in scales
M_LAYER         equ     70                      ; … + the layer
M_HIDE          equ     78
M_ONLY          equ     79
M_SHEET         equ     80                      ; … in sheets
M_SHOWALL       equ     84
M_LOCK          equ     85
M_LAYERNAME     equ     86
M_BOLD          equ     87
M_ITALIC        equ     88
M_SIZE          equ     90                      ; … in text_sizes
M_FONT          equ     110                     ; … + the font
M_TOOL          equ     140                     ; … + the tool
M_KIND          equ     160                     ; … + the kind of parts
S_OPEN          equ     1

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    kinds_app                       ; the files it opens
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPF_FILLS|APPK_GRAPHICS

event:  tst.w   fs_on
        beq.s   app_event
        jmp     fs_event
app_event:
        move.w  #1,gb_old
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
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
        cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, closed ───────────────────────────────────────────────────────────

; Opened: an empty sheet, or (D1 = 1, NovaOS started again) what it had
open:   move.l  d1,d7
        bsr     make_dark
        move.l  #DOC_MAX,d1
        moveq   #1,d2
        rom     ROM_MEMALLOC
        move.l  d0,doc
        beq     .full
        add.l   #DOC_HEAD,d0
        move.l  d0,items
        move.l  #HIST_MAX,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,hist
        beq     .full
        move.l  #TEXTS_MAX+(HA_EDGES*32)+(HA_CROSS*8)+(ITEMS_MAX*IT_SIZE),d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,texts
        beq     .full
        add.l   #TEXTS_MAX,d0
        move.l  d0,ha_edges
        add.l   #HA_EDGES*32,d0
        move.l  d0,ha_cross
        add.l   #HA_CROSS*8,d0
        move.l  d0,part
        bsr     list_fonts
        move.l  #100,tx_size
        move.l  #5*UNIT,round_r
        move.l  #4500,turn_a
        move.w  #1,to_grid
        move.w  #1,to_points
        bsr     new_doc
        tst.l   d7
        beq.s   .ready
        lea     kept_path,a0
        tst.b   keep+KEEP_LEFT
        bne.s   .left
        lea     keep,a0
        tst.b   (a0)
        beq.s   .ready
        bsr     load_doc
        bra.s   .ready
.left:  bsr     load_doc
        bne.s   .ready
        clr.b   keep                            ; (it has no file of its own yet)
        move.w  #1,modified
.ready: clr.b   keep+KEEP_LEFT
        bsr     ticks
        bsr     make_title
        bra     none
.full:  bsr     beep
        moveq   #APP_CLOSE,d0
        rts

file:   move.l  d1,a0
        bsr     load_doc
        bsr     ticks
        bsr     make_title
        bra     redraw

close:  bsr     end_text
        tst.w   modified
        beq     none
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Save, 2 Don't Save, 3 Cancel
        cmp.l   #2,d0
        beq     none
        cmp.l   #1,d0
        bne.s   .stay
        lea     keep,a0
        tst.b   (a0)
        beq.s   .sheet
        bsr     save_doc
        beq     none
        bra.s   .stay
.sheet: move.w  #1,after_save
        bsr     ask_save_as
.stay:  moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: changes saved in the file, or put by if it has none
leave:  bsr     end_text
        tst.w   modified
        bne.s   .changed
        tst.b   offered                         ; (from a DXF: not in a file that opens as it is here)
        beq     none
.changed:
        lea     keep,a0
        tst.b   (a0)
        beq.s   .left
        bsr     save_doc
        bra     none
.left:  lea     kept_path,a0
        bsr     write_doc
        bne     none
        move.b  #1,keep+KEEP_LEFT
        bra     none

; An empty A4 on its side, 1:1
new_doc:
        clr.b   keep
        clr.b   offered
        clr.w   sheet
        move.w  #1,den
        move.l  #10*UNIT,grid
        clr.l   count
        clr.w   base_kind
        clr.l   base_x
        clr.l   base_y
        clr.w   modified
        clr.l   msg
        clr.l   texts_n
        bsr     new_layers
fresh:  clr.w   tool                            ; (another drawing: seen whole, nothing begun)
        clr.w   n
        clr.b   typed
        clr.w   doing
        clr.w   writing
        clr.w   asking
        clr.l   jo_n
        clr.l   hist_n
        clr.l   hist_i
        bsr     hist_push
        move.w  #1,unfit
        move.w  #1,stale
        rts

; ── What it was before ───────────────────────────────────────────────────────

; The drawing as it is now put after the one shown (those undone after it are gone): hist_at has
; where each begins, and the last one's end
hist_push:
        movem.l d0-d4/a0-a2,-(sp)
        move.l  hist_i,d4                       ; D4 its number
        tst.l   hist_n
        beq.s   .first
        addq.l  #1,d4
.first: move.l  count,d3                        ; D3 its bytes
        lsl.l   #5,d3
        add.l   #16,d3
        lea     hist_at,a2
        tst.l   d4
        bne.s   .room
        clr.l   (a2)
.room:  cmp.l   #HIST_N,d4                      ; the oldest gone until there is room
        bge.s   .drop
        move.l  (a2,d4.l*4),d0
        add.l   d3,d0
        cmp.l   #HIST_MAX,d0
        ble.s   .put
        tst.l   d4
        beq     .done
.drop:  move.l  4(a2),d1
        move.l  hist,a0
        lea     (a0,d1.l),a1
        move.l  (a2,d4.l*4),d2
        sub.l   d1,d2
        lsr.l   #2,d2
        bra.s   .next
.move:  move.l  (a1)+,(a0)+
.next:  subq.l  #1,d2
        bpl.s   .move
        moveq   #0,d2
.shift: move.l  4(a2,d2.l*4),d0
        sub.l   d1,d0
        move.l  d0,(a2,d2.l*4)
        addq.l  #1,d2
        cmp.l   d4,d2
        blt.s   .shift
        subq.l  #1,d4
        bra.s   .room
.put:   move.l  (a2,d4.l*4),d1
        add.l   d1,d3
        move.l  d3,4(a2,d4.l*4)
        move.l  hist,a1
        add.l   d1,a1
        move.l  count,d0
        move.l  d0,(a1)+
        move.w  sheet,(a1)+
        move.w  den,(a1)+
        clr.l   (a1)+
        clr.l   (a1)+
        move.l  items,a0
        lsl.l   #3,d0
        bra.s   .cnext
.copy:  move.l  (a0)+,(a1)+
.cnext: subq.l  #1,d0
        bpl.s   .copy
        move.l  d4,hist_i
        addq.l  #1,d4
        move.l  d4,hist_n
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; The drawing number hist_i of them shown
hist_show:
        movem.l d0/a0-a1,-(sp)
        move.l  hist_i,d0
        lea     hist_at,a0
        move.l  (a0,d0.l*4),d0
        move.l  hist,a0
        add.l   d0,a0
        move.l  (a0)+,d0
        move.l  d0,count
        move.w  (a0)+,sheet
        move.w  (a0)+,den
        addq.l  #8,a0
        move.l  items,a1
        lsl.l   #3,d0
        bra.s   .next
.copy:  move.l  (a0)+,(a1)+
.next:  subq.l  #1,d0
        bpl.s   .copy
        clr.w   n
        clr.b   typed
        clr.w   doing
        clr.l   jo_n
        move.w  #1,gb_old
        move.w  #1,modified
        move.w  #1,stale
        bsr     ticks
        bsr     make_title
        movem.l (sp)+,d0/a0-a1
        rts

undo:   tst.l   hist_i
        beq.s   nothing
        subq.l  #1,hist_i
        bsr     hist_show
        bra     redraw
redo:   move.l  hist_i,d0
        addq.l  #1,d0
        cmp.l   hist_n,d0
        bhs.s   nothing
        move.l  d0,hist_i
        bsr     hist_show
        bra     redraw
nothing:
        bsr     beep
        bra     none

; Something was changed: kept, and drawn anew
changed:
        clr.l   jo_n
        move.w  #1,gb_old
        move.w  #1,modified
        move.w  #1,stale
        bsr     hist_push
        bra     make_title

; ── Seen ─────────────────────────────────────────────────────────────────────

; The sheet's size on the drawing → D0, D1
sheet_size:
        move.l  a0,-(sp)
        moveq   #0,d0
        move.w  sheet,d0
        lea     sheets,a0
        movem.w (a0,d0.l*4),d0-d1
        mulu.w  den,d0
        mulu.w  den,d1
        mulu.l  #UNIT,d0
        mulu.l  #UNIT,d1
        move.l  (sp)+,a0
        rts

; All of the sheet in the view, a little free around it
fit:    bsr     sheet_size
        move.l  view_r,d2
        sub.l   #VIEW_X+16,d2
        move.l  win_h,d3
        sub.l   #VIEW_Y+STATUS_H+16,d3
        fmove.l d2,fp0
        fmove.l d0,fp1
        fdiv.x  fp1,fp0
        fmove.l d3,fp2
        fmove.l d1,fp3
        fdiv.x  fp3,fp2
        fcmp.x  fp2,fp0
        fble    .narrow
        fmove.x fp2,fp0
.narrow:
        fmove.d fp0,v_scale
        fmove.l d2,fp1                          ; in its middle
        fmove.l d0,fp3
        fmul.x  fp0,fp3
        fsub.x  fp3,fp1
        fmul.d  half,fp1
        fadd.l  #VIEW_X+8,fp1
        fmove.d fp1,v_ox
        fmove.l d3,fp1
        fmove.l d1,fp3
        fmul.x  fp0,fp3
        fadd.x  fp3,fp1
        fmul.d  half,fp1
        fadd.l  #VIEW_Y+8,fp1
        fmove.d fp1,v_oy
        clr.w   unfit
scaled: fmove.d v_scale,fp0                     ; a millimetre of paper in pixels
        moveq   #0,d0
        move.w  den,d0
        mulu.l  #UNIT,d0
        fmul.l  d0,fp0
        fmove.d fp0,v_ppm
        move.w  #1,stale
        rts

; Closer (FP0 > 1) or farther, D0, D1 on the screen staying where it is
zoom:   fmove.d v_scale,fp1
        fmul.x  fp0,fp1
        fcmp.d  zoom_max,fp1
        fbgt    .out
        fcmp.d  zoom_min,fp1
        fblt    .out
        fmove.d fp1,v_scale
        fmove.l d0,fp1
        fmove.x fp1,fp2
        fsub.d  v_ox,fp2
        fmul.x  fp0,fp2
        fsub.x  fp2,fp1
        fmove.d fp1,v_ox
        fmove.l d1,fp1
        fmove.x fp1,fp2
        fsub.d  v_oy,fp2
        fmul.x  fp0,fp2
        fsub.x  fp2,fp1
        fmove.d fp1,v_oy
        bra     scaled
.out:   rts
zoom_middle:
        move.l  view_r,d0
        add.l   #VIEW_X,d0
        lsr.l   #1,d0
        move.l  win_h,d1
        add.l   #VIEW_Y-STATUS_H,d1
        lsr.l   #1,d1
        bra     zoom

; The sheet moved D0, D1 pixels
pan:    fmove.d v_ox,fp0
        fadd.l  d0,fp0
        fmove.d fp0,v_ox
        fmove.d v_oy,fp0
        fadd.l  d1,fp0
        fmove.d fp0,v_oy
        move.w  #1,stale
        rts

; D0, D1 on the screen → D0, D1 on the drawing
to_world:
        fmove.l d0,fp0
        fadd.d  half,fp0
        fsub.d  v_ox,fp0
        fdiv.d  v_scale,fp0
        fmove.l fp0,d0
        fmove.d v_oy,fp0
        fsub.l  d1,fp0
        fsub.d  half,fp0
        fdiv.d  v_scale,fp0
        fmove.l fp0,d1
        rts

; D0, D1 on the drawing → D0, D1 the pixel there
to_pixel:
        bsr     to_sx
        fsub.d  half,fp0
        fmove.l fp0,d0
        move.l  d0,-(sp)
        move.l  d1,d0
        bsr     to_sy
        fsub.d  half,fp0
        fmove.l fp0,d1
        move.l  (sp)+,d0
        rts

; ── Where the pointer points ─────────────────────────────────────────────────

; cur_x, cur_y: the place on the drawing the pointer (at_x, at_y) means, sn_kind what is there (0
; nothing, 1 an end, 2 a middle, 3 a centre, 4 a crossing, 5 a quarter of a circle)
point:  movem.l d0-d7/a0-a3,-(sp)
        clr.w   sn_kind
        clr.l   sn_box
        move.l  at_x,d0
        move.l  at_y,d1
        bsr     to_world
        move.l  d0,raw_x
        move.l  d1,raw_y
        move.l  d0,cur_x
        move.l  d1,cur_y
        tst.w   tool                            ; (only looking for something to choose: as it is)
        bne.s   .meant
        cmp.w   #D_MOVE,doing
        blt     .done
.meant: jsr     picking                         ; (or for a line: as it is too)
        bne     .done
        tst.w   to_points
        beq.s   .grid
        bsr     near_points
        jsr     box_here                        ; (an arrow's end in a box: to the box)
        tst.w   sn_kind
        bne.s   .held
.grid:  tst.w   to_grid
        beq.s   .held
        move.l  raw_x,d0
        bsr     .round
        move.l  d0,cur_x
        move.l  raw_y,d0
        bsr     .round
        move.l  d0,cur_y
.held:  btst    #0,INP+INP_MODS+1               ; Shift: straight from the last point
        beq     .done
        move.w  n,d0
        beq     .done
        lea     pts,a0                          ; (an arc's and a measure's third: anywhere)
        cmp.w   #1,d0
        bne     .done
        cmp.w   #T_TEXT,tool
        bhi     .done
        move.l  cur_x,d2
        sub.l   (a0),d2
        move.l  cur_y,d3
        sub.l   4(a0),d3
        move.l  d2,d4                           ; D4, D5: how far along and up
        bpl.s   .px
        neg.l   d4
.px:    move.l  d3,d5
        bpl.s   .py
        neg.l   d5
.py:    cmp.w   #T_RECT,tool                    ; (a rectangle: a square)
        beq.s   .slant
        move.l  d4,d0                           ; less than 22.5° up: along
        mulu.l  #106,d0
        lsr.l   #8,d0
        cmp.l   d0,d5
        ble.s   .flat
        move.l  d5,d0
        mulu.l  #106,d0
        lsr.l   #8,d0
        cmp.l   d0,d4
        ble.s   .steep
.slant: cmp.l   d4,d5
        bge.s   .most
        move.l  d4,d5
.most:  move.l  d5,d0
        tst.l   d2
        bpl.s   .sx
        neg.l   d0
.sx:    add.l   (a0),d0
        move.l  d0,cur_x
        move.l  d5,d0
        tst.l   d3
        bpl.s   .sy
        neg.l   d0
.sy:    add.l   4(a0),d0
        move.l  d0,cur_y
        bra.s   .straight
.flat:  move.l  4(a0),cur_y
        bra.s   .straight
.steep: move.l  (a0),cur_x
.straight:
        clr.w   sn_kind
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
; D0 to the grid
.round: move.l  grid,d1
        move.l  d1,d2
        lsr.l   #1,d2
        tst.l   d0
        bpl.s   .pos
        neg.l   d0
        add.l   d2,d0
        divul.l d1,d2:d0
        mulu.l  d1,d0
        neg.l   d0
        rts
.pos:   add.l   d2,d0
        divul.l d1,d2:d0
        mulu.l  d1,d0
        rts

; The nearest point of what is drawn, within SNAP pixels of the pointer → sn_kind, cur_x, cur_y
SNAP            equ     8
near_points:
        fmove.l #SNAP,fp0                       ; so far on the drawing
        fdiv.d  v_scale,fp0
        fmove.l fp0,d7
        addq.l  #1,d7
        move.l  d7,sn_tol
        fmul.x  fp0,fp0
        fmove.d fp0,sn_best
        clr.w   nsegs
        move.l  items,a0
        move.l  count,d6
        beq     .none
.item:  cmp.w   #D_MOVE,doing                   ; (not to what is being moved itself)
        blt.s   .seen
        tst.w   IT_CHOSEN(a0)
        bne     .next
.seen:  bsr     shown
        beq     .next
        moveq   #0,d0
        move.b  IT_TYPE(a0),d0
        cmp.w   #T_LINE,d0
        beq     .line
        cmp.w   #T_RECT,d0
        beq     .rect
        cmp.w   #T_CIRCLE,d0
        beq     .circle
        cmp.w   #T_ARC,d0
        beq     .arc
        cmp.w   #T_TEXT,d0
        bhi     .next
        movem.l IT_X1(a0),d0-d1                 ; a measure: its two points; a text: where it begins
        moveq   #1,d2
        jsr     middle_text
        bne.s   .begins
        moveq   #3,d2                           ; (or its middle)
.begins:
        bsr     try
        cmp.b   #T_TEXT,IT_TYPE(a0)
        beq     .next
        movem.l IT_X2(a0),d0-d1
        bsr     try
        bra     .next
.line:  movem.l IT_X1(a0),d0-d1
        moveq   #1,d2
        bsr     try
        movem.l IT_X2(a0),d0-d1
        bsr     try
        movem.l IT_X1(a0),d0-d3
        bsr     .side
        bra     .next
.rect:  movem.l IT_X1(a0),d2-d5                 ; its corners, its sides' middles, its own
        move.l  d2,d0
        move.l  d3,d1
        movem.l d2-d5,-(sp)
        moveq   #1,d2
        bsr     try
        movem.l (sp),d2-d5
        move.l  d4,d0
        move.l  d3,d1
        moveq   #1,d2
        bsr     try
        movem.l (sp),d2-d5
        move.l  d4,d0
        move.l  d5,d1
        moveq   #1,d2
        bsr     try
        movem.l (sp),d2-d5
        move.l  d2,d0
        move.l  d5,d1
        moveq   #1,d2
        bsr     try
        movem.l (sp),d2-d5
        move.l  d2,d0
        add.l   d4,d0
        asr.l   #1,d0
        move.l  d3,d1
        add.l   d5,d1
        asr.l   #1,d1
        moveq   #3,d2
        bsr     try
        movem.l (sp),d0-d3                      ; (x1 y1 x2 y2)
        move.l  d1,d3
        bsr     .side
        movem.l (sp),d0-d3
        move.l  d2,d0
        bsr     .side
        movem.l (sp),d0-d3
        move.l  d3,d1
        bsr     .side
        movem.l (sp),d0-d3
        move.l  d0,d2
        bsr     .side
        lea     16(sp),sp
        bra     .next
.circle:
        movem.l IT_X1(a0),d0-d1
        moveq   #3,d2
        bsr     try
        moveq   #5,d2
        add.l   IT_X2(a0),d0
        bsr     try
        sub.l   IT_X2(a0),d0
        sub.l   IT_X2(a0),d0
        bsr     try
        add.l   IT_X2(a0),d0
        add.l   IT_X2(a0),d1
        bsr     try
        sub.l   IT_X2(a0),d1
        sub.l   IT_X2(a0),d1
        bsr     try
        bra     .next
.arc:   movem.l IT_X1(a0),d0-d1
        moveq   #1,d2
        bsr     try
        movem.l IT_X2(a0),d0-d1
        bsr     try
        bsr     arc_of
        bne.s   .next
        fmove.d aw_cx,fp0
        fmove.l fp0,d0
        fmove.d aw_cy,fp0
        fmove.l fp0,d1
        moveq   #3,d2
        bsr     try
.next:  lea     IT_SIZE(a0),a0
        subq.l  #1,d6
        bne     .item
        jsr     near_groups
        bsr     crossings
.none:  rts
; A side from D0, D1 to D2, D3: its middle, and it itself kept if it goes by near the pointer
.side:  movem.l d0-d5,-(sp)
        add.l   d2,d0
        asr.l   #1,d0
        add.l   d3,d1
        asr.l   #1,d1
        moveq   #2,d2
        bsr     try
        movem.l (sp),d0-d3
        cmp.w   #SEGS_MAX,nsegs
        bhs.s   .far
        cmp.l   d0,d2
        bge.s   .xs
        exg     d0,d2
.xs:    cmp.l   d1,d3
        bge.s   .ys
        exg     d1,d3
.ys:    move.l  raw_x,d4
        move.l  raw_y,d5
        sub.l   d7,d0
        cmp.l   d0,d4
        blt.s   .far
        sub.l   d7,d1
        cmp.l   d1,d5
        blt.s   .far
        add.l   d7,d2
        cmp.l   d2,d4
        bgt.s   .far
        add.l   d7,d3
        cmp.l   d3,d5
        bgt.s   .far
        movem.l (sp),d0-d3
        lea     segs,a1
        moveq   #0,d4
        move.w  nsegs,d4
        lsl.l   #4,d4
        movem.l d0-d3,(a1,d4.l)
        addq.w  #1,nsegs
.far:   movem.l (sp)+,d0-d5
        rts

; Is D0, D1 (of the kind D2) nearer the pointer than the best so far?
try:    movem.l d3-d4,-(sp)
        move.l  d0,d3
        sub.l   raw_x,d3
        bpl.s   .xok
        neg.l   d3
.xok:   cmp.l   sn_tol,d3
        bhi.s   .no
        move.l  d1,d4
        sub.l   raw_y,d4
        bpl.s   .yok
        neg.l   d4
.yok:   cmp.l   sn_tol,d4
        bhi.s   .no
        fmove.l d3,fp0
        fmul.x  fp0,fp0
        fmove.l d4,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.d  sn_best,fp0
        fbge    .no
        fmove.d fp0,sn_best
        move.l  d0,cur_x
        move.l  d1,cur_y
        move.w  d2,sn_kind
.no:    movem.l (sp)+,d3-d4
        rts

; Where two of the sides kept cross
SEGS_MAX        equ     16
crossings:
        movem.l d0-d7/a0-a1,-(sp)
        lea     segs,a0
        move.w  nsegs,d6
.one:   subq.w  #1,d6
        ble     .done
        lea     16(a0),a1
        move.w  d6,d7
.two:   fmove.l 8(a0),fp0                       ; r = the one's way, s = the other's
        fsub.l  (a0),fp0
        fmove.l 12(a0),fp1
        fsub.l  4(a0),fp1
        fmove.l 8(a1),fp2
        fsub.l  (a1),fp2
        fmove.l 12(a1),fp3
        fsub.l  4(a1),fp3
        fmove.x fp0,fp4
        fmul.x  fp3,fp4
        fmove.x fp1,fp5
        fmul.x  fp2,fp5
        fsub.x  fp5,fp4                         ; r × s
        fabs.x  fp4,fp5
        fcmp.d  one,fp5
        fblt    .nothere
        fmove.l (a1),fp5                        ; how far along the one: (q − p) × s / (r × s)
        fsub.l  (a0),fp5
        fmul.x  fp5,fp3
        fmove.l 4(a1),fp6
        fsub.l  4(a0),fp6
        fmove.x fp6,fp7
        fmul.x  fp2,fp7
        fsub.x  fp7,fp3
        fdiv.x  fp4,fp3
        ftst.x  fp3
        fblt    .nothere
        fcmp.d  one,fp3
        fbgt    .nothere
        fmul.x  fp1,fp5                         ; and along the other: (q − p) × r / (r × s)
        fmul.x  fp0,fp6
        fsub.x  fp6,fp5
        fdiv.x  fp4,fp5
        ftst.x  fp5
        fblt    .nothere
        fcmp.d  one,fp5
        fbgt    .nothere
        fmul.x  fp3,fp0
        fadd.l  (a0),fp0
        fmove.l fp0,d0
        fmul.x  fp3,fp1
        fadd.l  4(a0),fp1
        fmove.l fp1,d1
        moveq   #4,d2
        bsr     try
.nothere:
        lea     16(a1),a1
        subq.w  #1,d7
        bne     .two
        lea     16(a0),a0
        bra     .one
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; ── The drawing drawn ────────────────────────────────────────────────────────

draw:   ext.l   d1
        ext.l   d2
        move.l  d1,win_w
        move.l  d2,win_h
        jsr     box_wide                        ; (view_r: as far to the right as the drawing is seen)
        moveq   #0,d1                           ; the window's pixels
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_base
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_bpl
        move.l  win_w,d0
        cmp.l   #VIEW_X+40,d0
        blt     .small
        move.l  win_h,d1
        cmp.l   #VIEW_Y+STATUS_H+40,d1
        blt     .small
        cmp.l   pic_w,d0                        ; the picture of the drawing as large as the window
        bne.s   .size
        cmp.l   pic_h,d1
        beq.s   .sized
.size:  move.l  d0,pic_w
        move.l  pic,d2
        beq.s   .none
        move.l  d2,a0
        rom     ROM_MEMFREE
        move.l  pic_w,d0
.none:
        move.l  d1,pic_h
        mulu.l  d0,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,pic
        beq     .nomem
        move.w  #1,stale
        tst.w   seen_whole                      ; seen whole: still so
        beq.s   .sized
        move.w  #1,unfit
.sized: tst.w   unfit
        beq.s   .fitted
        bsr     fit
        move.w  #1,seen_whole
.fitted:
        move.l  #VIEW_X,clip_l
        move.l  #VIEW_Y,clip_t
        move.l  view_r,clip_r
        move.l  win_h,d0
        sub.l   #STATUS_H,d0
        move.l  d0,clip_b
        tst.w   stale
        beq.s   .drawn
        clr.w   stale
        bsr     render
.drawn: bsr     point
        lea     BLT,a0                          ; the picture into the window
        move.l  pic,d0
        move.l  #(BAND_H),d1
        move.l  d1,d2
        mulu.l  pic_w,d1
        add.l   d1,d0
        add.l   #TOOLS_W,d0
        move.l  d0,BLT_SRC(a0)
        move.l  pic_w,BLT_SRC_STRIDE(a0)
        mulu.l  cv_bpl,d2
        add.l   cv_base,d2
        add.l   #TOOLS_W,d2
        move.l  d2,BLT_DST(a0)
        move.l  cv_bpl,BLT_DST_STRIDE(a0)
        move.l  win_w,d0
        sub.l   #TOOLS_W,d0
        move.w  d0,BLT_W(a0)
        move.l  clip_b,d0
        sub.l   #BAND_H,d0
        move.w  d0,BLT_H(a0)
        clr.w   BLT_SRC_W(a0)
        clr.w   BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.wait:  btst    #0,BLT_CMD+3(a0)
        bne.s   .wait
        move.l  cv_base,a0
        move.l  cv_bpl,d1
        move.l  win_h,d2
        bsr     target
        bsr     overlay
.nomem: jsr     draw_box
        bsr     draw_band
        bsr     draw_tools
        bsr     draw_status
        bra     none
.small: moveq   #0,d1
        moveq   #0,d2
        move.l  win_w,d3
        move.l  win_h,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        bra     none

; The sheet, its grid, its frame, the items and the rulers, in pic
render: movem.l d0-d7/a0-a4,-(sp)
        move.l  pic,a0
        move.l  pic_w,d1
        move.l  pic_h,d2
        bsr     target
        move.l  d1,d3                           ; the ROM draws there too
        move.l  d2,d4
        move.l  d3,d2
        move.l  d4,d3
        rom     ROM_GFXCANVAS
        bsr     rom_clip
        moveq   #VIEW_X,d1
        moveq   #VIEW_Y,d2
        move.l  clip_r,d3
        sub.l   d1,d3
        move.l  clip_b,d4
        sub.l   d2,d4
        move.l  #C_GROUND,d5
        rom     ROM_GFXFILL
        bsr     sheet_size                      ; the paper, its shade beside it: pa_l, pa_t, pa_r, pa_b its
        move.l  d0,d2                           ;   edges on the screen
        move.l  d1,d3
        moveq   #0,d0
        moveq   #0,d1
        bsr     to_pixel
        bsr     .within
        move.l  d0,pa_l
        move.l  d1,pa_b
        move.l  d2,d0
        move.l  d3,d1
        bsr     to_pixel
        bsr     .within
        move.l  d0,pa_r
        move.l  d1,pa_t
        move.l  pa_l,d1
        move.l  pa_t,d2
        move.l  pa_r,d3
        sub.l   d1,d3
        addq.l  #1,d3
        move.l  pa_b,d4
        sub.l   d2,d4
        addq.l  #1,d4
        addq.l  #3,d1
        addq.l  #3,d2
        move.l  #C_SHADE,d5
        rom     ROM_GFXFILL
        subq.l  #3,d1
        subq.l  #3,d2
        move.l  #C_PAPER,d5
        rom     ROM_GFXFILL
        bsr     draw_grid
        bsr     draw_frame
        bsr     draw_hatches
        move.l  items,a0
        move.l  count,d6
        beq.s   .rulers
        moveq   #0,d5
.item:  bsr     shown
        beq.s   .not
        cmp.w   #2,writing                      ; (a text written on is drawn over it all)
        bne.s   .is
        cmp.l   ed_item,d5
        beq.s   .not
.is:    bsr     draw_item
.not:   lea     IT_SIZE(a0),a0
        addq.l  #1,d5
        subq.l  #1,d6
        bne.s   .item
.rulers:
        bsr     draw_rulers
        move.l  cv_base,a0                      ; the window's again
        move.l  cv_bpl,d1
        move.l  win_w,d2
        move.l  win_h,d3
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d0-d7/a0-a4
        rts
; D0, D1 no further out than −1000 to 4000
.within:
        exg     d0,d1
        bsr.s   .edge
        exg     d0,d1
.edge:  cmp.l   #-1000,d0
        bge.s   .low
        move.l  #-1000,d0
.low:   cmp.l   #4000,d0
        ble.s   .high
        move.l  #4000,d0
.high:  rts

rom_clip:
        movem.l d1-d4,-(sp)
        movem.l clip_l,d1-d4                    ; (left, right, top, bottom)
        exg     d2,d3
        rom     ROM_GFXCLIP
        movem.l (sp)+,d1-d4
        rts
rom_noclip:
        movem.l d1-d4,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        move.l  win_w,d3
        move.l  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d1-d4
        rts

; A dot at each of the grid's points that are far enough apart to be seen, every tenth in lines
draw_grid:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     sheet_size                      ; gr_l, gr_r, gr_b, gr_t: what is seen of the sheet
        move.l  d0,d2
        move.l  d1,d3
        move.l  clip_l,d0
        move.l  clip_b,d1
        bsr     to_world
        tst.l   d0
        bpl.s   .left
        moveq   #0,d0
.left:  tst.l   d1
        bpl.s   .bottom
        moveq   #0,d1
.bottom:
        move.l  d0,gr_l
        move.l  d1,gr_b
        move.l  clip_r,d0
        move.l  clip_t,d1
        bsr     to_world
        cmp.l   d0,d2
        bge.s   .right
        move.l  d2,d0
.right: cmp.l   d1,d3
        bge.s   .top
        move.l  d3,d1
.top:   move.l  d0,gr_r
        move.l  d1,gr_t
        cmp.l   gr_l,d0
        ble     .done
        cmp.l   gr_b,d1
        ble     .done
        move.l  grid,d5
.wider: fmove.l d5,fp0
        fmul.d  v_scale,fp0
        fcmp.d  c_grid,fp0
        fbge    .seen
        move.l  d5,d0                           ; the next wider of 1, 5, 10, 50 …: from 5 twice, else 5 times
.lead:  cmp.l   #10,d0
        blo.s   .digit
        divu.l  #10,d0
        bra.s   .lead
.digit: moveq   #5,d4
        cmp.l   #5,d0
        bne.s   .times
        moveq   #2,d4
.times: mulu.l  d4,d5
        bra.s   .wider
.seen:  move.l  d5,d7                           ; the lines first, D7 apart
        mulu.l  #10,d7
        move.l  gr_l,d6
        bsr     .first
.vert:  cmp.l   gr_r,d6
        bgt.s   .across
        move.l  d6,d0
        moveq   #0,d1
        bsr     to_pixel
        move.l  d0,d1
        move.l  pa_t,d2
        moveq   #1,d3
        move.l  pa_b,d4
        sub.l   d2,d4
        move.l  d5,-(sp)
        move.l  #C_LINE,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        add.l   d7,d6
        bra.s   .vert
.across:
        move.l  gr_b,d6
        bsr     .first
.horiz: cmp.l   gr_t,d6
        bgt.s   .dots
        moveq   #0,d0
        move.l  d6,d1
        bsr     to_pixel
        move.l  d1,d2
        move.l  pa_l,d1
        move.l  pa_r,d3
        sub.l   d1,d3
        moveq   #1,d4
        move.l  d5,-(sp)
        move.l  #C_LINE,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        add.l   d7,d6
        bra.s   .horiz
.dots:  move.l  d5,d7                           ; then the dots, D5 apart
        lea     rows,a3
        fmove.l d5,fp1
        fmul.d  v_scale,fp1                     ; FP1 so many pixels
        move.l  gr_l,d6
        bsr     .first
        move.l  d6,a2                           ; A2 a row's first
        move.l  gr_b,d6
        bsr     .first
        move.b  #C_DOT,d3
.row:   cmp.l   gr_t,d6
        bgt.s   .done
        move.l  a2,d0
        move.l  d6,d1
        bsr     to_pixel
        cmp.l   clip_t,d1
        blt.s   .done
        cmp.l   clip_b,d1
        bge.s   .up
        move.l  (a3,d1.l*4),a1
        move.l  a2,d0
        bsr     to_sx
        fsub.d  half,fp0
        move.l  a2,d2
.dot:   fmove.l fp0,d0
        cmp.l   clip_l,d0
        blt.s   .next
        cmp.l   clip_r,d0
        bge.s   .up
        move.b  d3,(a1,d0.l)
.next:  fadd.x  fp1,fp0
        add.l   d5,d2
        cmp.l   gr_r,d2
        ble.s   .dot
.up:    add.l   d5,d6
        bra.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
; D6 up to a multiple of D7
.first: add.l   d7,d6
        subq.l  #1,d6
        divu.l  d7,d6
        mulu.l  d7,d6
        rts

; The frame, five millimetres of paper inside the sheet's edge, and the box at its bottom right:
; the drawing's name, its scale and the sheet, where they are large enough to be read
draw_frame:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  #ramp_frame,st_ramp
        clr.l   st_dash
        fmove.d c_thin,fp0
        tst.w   printing                        ; (on paper black, a quarter of a millimetre)
        beq.s   .screen
        move.l  #prn_ramps+17,st_ramp
        fmove.d widths+8,fp0
        fmul.d  v_ppm,fp0
.screen:
        fmove.d fp0,st_half
        move.l  #stroke,em_to
        bsr     sheet_size
        moveq   #0,d5
        move.w  den,d5
        mulu.l  #UNIT,d5                        ; D5 a millimetre of paper
        move.l  d5,d2
        mulu.l  #5,d2
        sub.l   d2,d0
        sub.l   d2,d1
        move.l  d2,d6                           ; D6 its left and bottom, A2 its right, A3 its top
        move.l  d0,a2
        move.l  d1,a3
        move.l  d6,d0
        move.l  d6,d1
        move.l  a2,d2
        move.l  a3,d3
        bsr     .box
        move.l  d5,d3                           ; the box: 100 × 12
        mulu.l  #12,d3
        add.l   d6,d3
        move.l  d5,d0
        mulu.l  #100,d0
        neg.l   d0
        add.l   a2,d0
        move.l  d0,a4                           ; A4 its left
        move.l  d6,d1
        move.l  a2,d2
        bsr     .box
        move.l  d5,d0                           ; its two walls
        mulu.l  #58,d0
        add.l   a4,d0
        move.l  d0,d2
        bsr     world_line
        move.l  d5,d0
        mulu.l  #82,d0
        add.l   a4,d0
        move.l  d0,d2
        bsr     world_line
        fmove.d v_ppm,fp0
        fcmp.d  c_read,fp0
        fblt    .done
        lea     title_plain,a0
        moveq   #29,d4
        moveq   #56,d3
        bsr     .word
        lea     line,a1                         ; 1:10
        move.b  #'1',(a1)+
        move.b  #':',(a1)+
        moveq   #0,d0
        move.w  den,d0
        bsr     put_num
        clr.b   (a1)
        lea     line,a0
        tst.w   printing                        ; (printed as large as the paper takes: no longer so)
        beq.s   .true
        lea     txt_notscale,a0
.true:  moveq   #70,d4
        moveq   #23,d3
        bsr     .word
        moveq   #0,d0
        move.w  sheet,d0
        lsr.w   #1,d0
        lea     txt_a4,a0
        tst.w   d0
        beq.s   .a4
        lea     txt_a3,a0
.a4:    moveq   #91,d4
        moveq   #17,d3
        bsr     .word
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
.box:   movem.l d0-d3,-(sp)
        move.l  d1,d3
        bsr     world_line
        movem.l (sp),d0-d3
        move.l  d3,d1
        bsr     world_line
        movem.l (sp),d0-d3
        move.l  d0,d2
        bsr     world_line
        movem.l (sp),d0-d3
        move.l  d2,d0
        bsr     world_line
        movem.l (sp)+,d0-d3
        rts
; The text A0 with its middle D4 millimetres into the box, if it is no wider than D3
.word:  tst.w   printing
        bne.s   .large
        fmove.d v_ppm,fp0
        fcmp.d  c_near,fp0
        fblt    .rom
.large: fmove.l d3,fp0                          ; in letters of its own size, smaller if it is too wide
        fmul.d  v_ppm,fp0
        fmove.l fp0,d2
        move.l  #350,d0
        bsr     word_width
        beq.s   .rom
        cmp.l   d2,d1
        ble.s   .sized
        mulu.l  d2,d0
        divu.l  d1,d0
.sized: move.l  d0,-(sp)
        move.l  d5,d0
        mulu.l  d4,d0
        add.l   a4,d0
        bsr     to_sx
        fmove.x fp0,fp7
        move.l  d5,d0
        mulu.l  #6,d0
        add.l   d6,d0
        bsr     to_sy
        fmove.x fp0,fp1
        fmove.x fp7,fp0
        move.l  (sp)+,d0
        bra     word
.rom:   tst.w   printing
        bne     .wide
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d7
        fmove.l d3,fp0
        fmul.d  v_ppm,fp0
        fmove.l fp0,d1
        cmp.l   d1,d7
        bgt.s   .wide
        move.l  d5,d0
        mulu.l  d4,d0
        add.l   a4,d0
        move.l  d5,d1
        mulu.l  #6,d1
        add.l   d6,d1
        bsr     to_pixel
        cmp.l   clip_t,d1
        blt.s   .wide
        cmp.l   #4000,d1
        bgt.s   .wide
        cmp.l   #-1000,d0
        blt.s   .wide
        cmp.l   #4000,d0
        bgt.s   .wide
        lsr.l   #1,d7
        move.l  d1,d2
        subq.l  #4,d2
        move.l  d0,d1
        sub.l   d7,d1
        move.l  #C_FRAME,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.wide:  rts

; The rulers: millimetres from the sheet's bottom left, a number at each long line; metres when it is a metre or
; more from one to the next
draw_rulers:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     rom_noclip
        moveq   #TOOLS_W,d1
        moveq   #BAND_H,d2
        move.l  win_w,d3
        sub.l   d1,d3
        moveq   #RULER_H,d4
        move.l  #C_RULER,d5
        rom     ROM_GFXFILL
        moveq   #RULER_W,d3
        move.l  clip_b,d4
        sub.l   d2,d4
        rom     ROM_GFXFILL
        lea     ruler_steps,a0                  ; A2 from number to number, 46 pixels apart at least
.step:  move.l  (a0)+,d0
        tst.l   (a0)
        beq.s   .steps
        fmove.l d0,fp0
        fmul.d  v_scale,fp0
        fcmp.d  c_ruler,fp0
        fblt    .step
.steps: move.l  d0,a2
        fmove.l d0,fp0                          ; D7 as many parts of each as are 4 pixels wide
        fmul.d  v_scale,fp0
        fmove.l fp0,d1
        moveq   #10,d7
        cmp.l   #45,d1
        bge.s   .parts
        moveq   #5,d7
.parts: ; along the top
        move.l  clip_l,d1
        move.l  #VIEW_X,d0
        moveq   #0,d1
        bsr     to_world
        move.l  a2,d1
        bsr     .floor
        move.l  d0,d6                           ; D6 the first number's place
        move.l  clip_r,d3
        move.l  d3,a3
        moveq   #VIEW_X,d1                      ; (letters not over the corner)
        moveq   #BAND_H,d2
        move.l  clip_b,d4
        rom     ROM_GFXCLIP
.along: moveq   #0,d5
.tick:  move.l  a2,d0
        mulu.l  d5,d0
        divu.l  d7,d0
        add.l   d6,d0
        moveq   #0,d1
        bsr     to_pixel
        cmp.l   a3,d0
        bge.s   .side
        move.l  d0,d1
        tst.l   d5
        bne.s   .short
        moveq   #BAND_H,d2
        moveq   #RULER_H,d4
        bsr     .mark
        lea     line,a1
        move.l  d6,d0
        bsr     .number
        clr.b   (a1)
        lea     line,a0
        addq.l  #3,d1
        moveq   #BAND_H+1,d2
        move.l  #C_TICK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra.s   .ticked
.short: moveq   #VIEW_Y-3,d2
        moveq   #3,d4
        bsr     .mark
.ticked:
        addq.l  #1,d5
        cmp.l   d7,d5
        blt.s   .tick
        add.l   a2,d6
        bra.s   .along
        ; up the side
.side:  moveq   #TOOLS_W,d1
        moveq   #VIEW_Y,d2
        moveq   #VIEW_X,d3
        move.l  clip_b,d4
        rom     ROM_GFXCLIP
        moveq   #0,d0
        move.l  clip_b,d1
        bsr     to_world
        move.l  d1,d0
        move.l  a2,d1
        bsr     .floor
        move.l  d0,d6
.up:    moveq   #0,d5
.tick2: move.l  a2,d1
        mulu.l  d5,d1
        divu.l  d7,d1
        add.l   d6,d1
        moveq   #0,d0
        bsr     to_pixel
        cmp.l   #VIEW_Y-12,d1
        blt     .ruled
        move.l  d1,d2
        tst.l   d5
        bne.s   .short2
        moveq   #TOOLS_W,d1
        moveq   #RULER_W,d3
        bsr     .mark2
        lea     line,a1
        move.l  d6,d0
        bsr     .number
        clr.b   (a1)
        lea     line,a0
        moveq   #TOOLS_W+2,d1
        addq.l  #1,d2
        move.l  #C_TICK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra.s   .ticked2
.short2:
        moveq   #VIEW_X-3,d1
        moveq   #3,d3
        bsr     .mark2
.ticked2:
        addq.l  #1,d5
        cmp.l   d7,d5
        blt.s   .tick2
        add.l   a2,d6
        bra.s   .up
.ruled: bsr     rom_noclip                      ; the corner, and the lines along the view
        moveq   #TOOLS_W,d1
        moveq   #BAND_H,d2
        moveq   #RULER_W,d3
        moveq   #RULER_H,d4
        move.l  #C_RULER,d5
        rom     ROM_GFXFILL
        lea     txt_mm,a0
        cmp.l   #100000,a2
        blt.s   .unit
        lea     txt_metre,a0
.unit:  moveq   #TOOLS_W+8,d1
        moveq   #BAND_H+1,d2
        move.l  #C_TICK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #TOOLS_W,d1
        moveq   #VIEW_Y-1,d2
        move.l  win_w,d3
        moveq   #1,d4
        move.l  #C_TICK,d5
        rom     ROM_GFXFILL
        moveq   #VIEW_X-1,d1
        moveq   #BAND_H,d2
        moveq   #1,d3
        move.l  clip_b,d4
        sub.l   d2,d4
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d7/a0-a4
        rts
.mark:  movem.l d3/d5,-(sp)
        moveq   #1,d3
        move.l  #C_TICK,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d3/d5
        rts
.mark2: movem.l d4/d5,-(sp)
        moveq   #1,d4
        move.l  #C_TICK,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d4/d5
        rts
; The number D0 at (A1)+, in metres if they are that far apart (A2)
.number:
        cmp.l   #100000,a2
        blt     put_mm
        divs.l  #1000,d0
        bra     put_mm
; D0 down to a multiple of D1
.floor: move.l  d2,-(sp)
        tst.l   d0
        bpl.s   .pos
        sub.l   d1,d0
        addq.l  #1,d0
.pos:   divs.l  d1,d0
        muls.l  d1,d0
        move.l  (sp)+,d2
        rts

; ── What is over it: chosen, begun, pointed at ───────────────────────────────

overlay:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     rom_clip
        clr.b   told
        move.l  at_x,d0                         ; is the pointer in the view?
        move.l  at_y,d1
        moveq   #0,d7
        cmp.l   clip_l,d0
        blt.s   .outside
        cmp.l   clip_r,d0
        bge.s   .outside
        cmp.l   clip_t,d1
        blt.s   .outside
        cmp.l   clip_b,d1
        bge.s   .outside
        moveq   #1,d7
.outside:
        move.w  d7,inside
        tst.w   front
        beq.s   .nohair
        tst.w   d7
        beq.s   .nohair
        tst.w   tool
        beq.s   .nohair
        bsr     picking
        bne.s   .nohair
        move.l  cur_x,d0                        ; the cross, through the whole view
        move.l  cur_y,d1
        bsr     to_pixel
        movem.l d0-d1,-(sp)
        move.l  d0,d1
        move.l  clip_t,d2
        moveq   #1,d3
        move.l  clip_b,d4
        sub.l   d2,d4
        move.l  #C_HAIR,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d1
        move.l  d1,d2
        move.l  clip_l,d1
        move.l  clip_r,d3
        sub.l   d1,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
.nohair:
        bsr     draw_chosen
        cmp.w   #D_BOX,doing
        bne.s   .nobox
        move.l  box_x,d1
        move.l  box_y,d2
        move.l  at_x,d3
        move.l  at_y,d4
        cmp.l   d1,d3
        bge.s   .xs
        exg     d1,d3
.xs:    cmp.l   d2,d4
        bge.s   .ys
        exg     d2,d4
.ys:    sub.l   d1,d3
        addq.l  #1,d3
        sub.l   d2,d4
        addq.l  #1,d4
        moveq   #0,d5
        move.b  ramp_ghost+16,d5
        rom     ROM_GFXFRAME
.nobox: bsr     draw_written
        tst.w   tool
        beq.s   .notdrawing
        cmp.w   #T_TEXT,tool
        bls.s   .plain
        cmp.w   #T_ARROW,tool
        beq.s   .plain
        bsr     more_over
        bra.s   .notdrawing
.plain: bsr     make_ghost                      ; what the point here would make
        beq.s   .notdrawing
        lea     ghost,a0
        lea     ramp_ghost,a1
        bsr     draw_as
        bsr     tell
.notdrawing:
        jsr     box_signs
        bsr     draw_sign
        tst.w   d7                              ; where the pointer is, on the rulers
        beq.s   .done
        bsr     rom_noclip
        move.l  cur_x,d0
        move.l  cur_y,d1
        bsr     to_pixel
        move.l  d1,d6
        move.l  d0,d1
        cmp.l   clip_l,d1
        blt.s   .noalong
        moveq   #BAND_H,d2
        moveq   #1,d3
        moveq   #RULER_H-1,d4
        moveq   #0,d5
        move.b  ramp_accent+16,d5
        rom     ROM_GFXFILL
.noalong:
        cmp.l   clip_t,d6
        blt.s   .done
        cmp.l   clip_b,d6
        bge.s   .done
        moveq   #TOOLS_W,d1
        move.l  d6,d2
        moveq   #RULER_W-1,d3
        moveq   #1,d4
        moveq   #0,d5
        move.b  ramp_accent+16,d5
        rom     ROM_GFXFILL
.done:  bsr     rom_noclip
        bsr     draw_ask
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The text being written, and a line where the next letter comes
draw_written:
        tst.w   writing
        beq.s   .not
        bsr     text_ghost
        bsr     style_of
        move.l  st_ramp,a1
        bsr     draw_as
        move.l  #ramp_accent,st_ramp
        clr.l   st_dash
        move.w  #1,st_over
        fmove.d c_sign,fp0
        fmove.d fp0,st_half
        lea     tx_ex,a0
        lea     ln,a1
        moveq   #8-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        bsr     seg
        clr.w   st_over
.not:   rts

; What is chosen, over itself, or where it is being dragged; one alone with its points
draw_chosen:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     dragged_by                      ; → D4, D5
        cmp.w   #D_POINT,doing
        bne.s   .joins
        jsr     point_new
.joins: jsr     draw_joins
        move.l  items,a3
        move.l  count,d6
        beq     .done
.item:  tst.w   IT_CHOSEN(a3)
        beq.s   .next
        bsr.s   .now
        lea     ramp_accent,a1
        bsr     draw_as
.next:  lea     IT_SIZE(a3),a3
        subq.l  #1,d6
        bne.s   .item
        bsr     chosen_one
        bne.s   .done
        move.l  a0,a3
        bsr.s   .now
        moveq   #0,d6
.point: move.l  d6,d0
        bsr     get_point
        bne.s   .done
        move.l  d1,d0
        move.l  d2,d1
        bsr     to_pixel
        move.l  d1,d2
        move.l  d0,d1
        subq.l  #3,d1
        subq.l  #3,d2
        moveq   #7,d3
        moveq   #7,d4
        moveq   #0,d5
        move.b  ramp_accent+16,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #5,d3
        moveq   #5,d4
        move.l  #C_PAPER,d5
        rom     ROM_GFXFILL
        addq.l  #1,d6
        bra.s   .point
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
; Item A3 as it is while something is dragged → A0 = moved
.now:   move.l  a3,a2
        bsr.s   copy_item                       ; (into moved)
        lea     moved,a0
        cmp.w   #D_MOVE,doing
        bne.s   .notmoved
        bsr     move_item
.notmoved:
        cmp.w   #D_POINT,doing
        bne.s   .nopoint
        jsr     point_item
.nopoint:
        rts

; Item A2 → moved
copy_item:
        movem.l d0/a1-a2,-(sp)
        lea     moved,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a2)+,(a1)+
        dbf     d0,.copy
        movem.l (sp)+,d0/a1-a2
        rts

; How far what is chosen is dragged → D4, D5
dragged_by:
        moveq   #0,d4
        moveq   #0,d5
        cmp.w   #D_MOVE,doing
        bne.s   .not
        move.l  cur_x,d4
        sub.l   from_x,d4
        move.l  cur_y,d5
        sub.l   from_y,d5
.not:   rts

; Item A0 D4 along and D5 up
move_item:
        add.l   d4,IT_X1(a0)
        add.l   d5,IT_Y1(a0)
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq.s   .done
        cmp.b   #T_TEXT,IT_TYPE(a0)
        beq.s   .done
        add.l   d4,IT_X2(a0)
        add.l   d5,IT_Y2(a0)
        cmp.b   #T_ARC,IT_TYPE(a0)
        blo.s   .done
        cmp.b   #T_ARROW,IT_TYPE(a0)
        beq.s   .done
        add.l   d4,IT_X3(a0)
        add.l   d5,IT_Y3(a0)
.done:  rts

; Item A0's point D0 (from 0), to drag it by → D1, D2, Z set if there is one
get_point:
        movem.l d0/d3-d4,-(sp)
        moveq   #0,d3
        move.b  IT_TYPE(a0),d3
        cmp.w   #T_CIRCLE,d3
        beq.s   .circle
        cmp.w   #T_RECT,d3
        beq     .rect
        cmp.w   #T_TEXT,d3
        beq.s   .text
        bhi.s   .more
        moveq   #2,d4                           ; a line's two, an arc's and a measure's three
        cmp.w   #T_LINE,d3
        beq.s   .some
        moveq   #3,d4
.some:  cmp.l   d4,d0
        bhs     .none
        movem.l IT_X1(a0,d0.l*8),d1-d2
.one:   movem.l (sp)+,d0/d3-d4
        cmp.w   d0,d0
        rts
.arrow: jsr     arrow_get                       ; an arrow's ends, and its middle part
        beq     .one
        bra     .none
.more:  cmp.w   #T_ARROW,d3
        beq.s   .arrow
        tst.l   d0                              ; a radius' number; where an angle's arc is
        bne     .none
        movem.l IT_X3(a0),d1-d2
        cmp.w   #T_RADIUS,d3
        beq.s   .one
        bsr     angle_middle
        bra.s   .one
.text:  movem.l IT_X1(a0),d1-d2                 ; where a text begins, and its other end, to turn it by
        tst.l   d0
        beq.s   .one
        subq.l  #1,d0
        bne     .none
        bsr     text_end
        bra.s   .one
.circle:
        move.l  IT_X1(a0),d1                    ; its centre, and to its right for its radius
        move.l  IT_Y1(a0),d2
        tst.l   d0
        beq.s   .one
        add.l   IT_X2(a0),d1
        subq.l  #1,d0
        beq.s   .one
        bra.s   .none
.rect:  cmp.l   #4,d0                           ; its corners: 0 the first, 1 the second, 2, 3 the others
        bhs.s   .none
        move.l  IT_X1(a0),d1
        move.l  IT_Y1(a0),d2
        tst.l   d0
        beq.s   .one
        cmp.l   #3,d0
        beq.s   .up
        move.l  IT_X2(a0),d1
        cmp.l   #2,d0
        beq     .one
.up:    move.l  IT_Y2(a0),d2
        bra     .one
.none:  movem.l (sp)+,d0/d3-d4
        move.w  #0,ccr
        rts

; … put at D1, D2
set_point:
        movem.l d0-d3,-(sp)
        ext.l   d0
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        beq     .circle
        cmp.b   #T_RECT,IT_TYPE(a0)
        beq     .rect
        cmp.b   #T_TEXT,IT_TYPE(a0)
        beq.s   .text
        bhi.s   .more
        movem.l d1-d2,IT_X1(a0,d0.l*8)
        bra     .done
.arrow: jsr     arrow_point
        bra     .done
.more:  cmp.b   #T_RADIUS,IT_TYPE(a0)
        beq.s   .number
        cmp.b   #T_ARROW,IT_TYPE(a0)
        beq.s   .arrow
        bsr     angle_through
        bra     .done
.number:
        movem.l d1-d2,IT_X3(a0)
        bra     .done
.text:  tst.l   d0
        beq.s   .first
        fmove.l d1,fp1                          ; turned towards there, in whole degrees
        fsub.l  IT_X1(a0),fp1
        fmove.l d2,fp0
        fsub.l  IT_Y1(a0),fp0
        bsr     atan2
        fmul.d  c_radians,fp0
        fdiv.l  #100,fp0
        fmove.l fp0,d0
        mulu.l  #100,d0
        bsr     round_angle
        move.l  d0,IT_Y2(a0)
        bra.s   .done
.circle:
        tst.l   d0
        beq.s   .first
        bsr     from_centre
        tst.l   d0
        beq.s   .done
        move.l  d0,IT_X2(a0)
        bra.s   .done
.first: movem.l d1-d2,IT_X1(a0)
        bra.s   .done
.rect:  tst.l   d0
        beq.s   .first
        cmp.l   #3,d0
        beq.s   .left
        move.l  d1,IT_X2(a0)
        cmp.l   #2,d0
        beq.s   .low
        move.l  d2,IT_Y2(a0)
        bra.s   .done
.low:   move.l  d2,IT_Y1(a0)
        bra.s   .done
.left:  move.l  d1,IT_X1(a0)
        move.l  d2,IT_Y2(a0)
.done:  movem.l (sp)+,d0-d3
        rts

; From circle A0's centre to D1, D2 → D0
from_centre:
        fmove.l d1,fp0
        fsub.l  IT_X1(a0),fp0
        fmove.l d2,fp1
        fsub.l  IT_Y1(a0),fp1
hypot:  fmul.x  fp0,fp0
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d0
        rts

; ghost: what the points so far and the pointer's would make → Z clear if there is something
make_ghost:
        movem.l d0-d3/a0-a1,-(sp)
        lea     ghost,a0
        lea     pts,a1
        move.w  tool,d0
        move.b  d0,IT_TYPE(a0)
        move.b  style+1,IT_STYLE(a0)
        clr.w   IT_CHOSEN(a0)
        clr.l   IT_LAYER(a0)
        move.b  cur_layer+1,IT_LAYER(a0)
        move.w  n,d1
        beq     .none
        move.l  cur_x,d2
        move.l  cur_y,d3
        cmp.w   #T_ARROW,d0
        beq     .arrow
        cmp.w   #T_ARC,d0
        bhs.s   .three
        movem.l (a1),d0-d1
        movem.l d0-d3,IT_X1(a0)
        clr.l   IT_X3(a0)
        clr.l   IT_Y3(a0)
        cmp.w   #T_CIRCLE,tool
        bne.s   .some
        move.l  d2,d1
        move.l  d3,d2
        bsr     from_centre
        move.l  d0,IT_X2(a0)
        clr.l   IT_Y2(a0)
        bra.s   .some
.three: cmp.w   #2,d1
        beq.s   .whole
        movem.l (a1),d0-d1                      ; (its first two: a line between them)
        movem.l d0-d3,IT_X1(a0)
        move.b  #T_LINE,IT_TYPE(a0)
        move.b  #S_THIN,IT_STYLE(a0)
        bra.s   .some
.whole: movem.l (a1),d0-d1
        movem.l d0-d1,IT_X1(a0)
        movem.l 8(a1),d0-d1
        movem.l d0-d3,IT_X2(a0)
.some:  movem.l (sp)+,d0-d3/a0-a1
        move.w  #0,ccr
        rts
.none:  movem.l (sp)+,d0-d3/a0-a1
        cmp.w   d0,d0
        rts
.arrow: movem.l (a1),d0-d1
        movem.l d0-d3,IT_X1(a0)
        clr.l   IT_X3(a0)
        move.l  ar_look,IT_Y3(a0)
        move.l  ar_from,jo_a
        move.l  sn_box,jo_b
        jsr     arrow_ends
        bra     .some

; Beside the pointer, and in the line under it all: how long, wide or round the ghost is
tell:   movem.l d0-d7/a0-a1,-(sp)
        lea     ghost,a0
        lea     told,a1
        cmp.w   #T_PARALLEL,tool                ; (one beside another: how far from it)
        bne.s   .itself
        move.l  pl_apart,d0
        bsr     put_mm
        lea     txt_mm,a0
        bsr     append
        clr.b   (a1)
        bra.s   .said
.itself:
        bsr     describe
.said:  tst.b   told
        beq     .done
        lea     told,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d6
        move.l  at_x,d1
        add.l   #14,d1
        move.l  at_y,d2
        add.l   #12,d2
        move.l  clip_r,d0                       ; (not outside the view)
        sub.l   d6,d0
        subq.l  #6,d0
        cmp.l   d0,d1
        ble.s   .fits
        move.l  at_x,d1
        sub.l   d6,d1
        sub.l   #10,d1
.fits:  move.l  clip_b,d0
        sub.l   #14,d0
        cmp.l   d0,d2
        ble.s   .low
        move.l  at_y,d2
        sub.l   #20,d2
.low:   movem.l d1-d2,-(sp)
        subq.l  #3,d1
        subq.l  #2,d2
        move.l  d6,d3
        addq.l  #6,d3
        moveq   #14,d4
        moveq   #0,d5
        move.b  ramp_ghost+16,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d2
        lea     told,a0
        move.l  #C_PAPER,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Item A0 in words after A1: 120 mm  45° …
describe:
        movem.l d0-d5/a0/a2,-(sp)
        moveq   #0,d0
        move.b  IT_TYPE(a0),d0
        cmp.w   #T_LINE,d0
        beq.s   .line
        cmp.w   #T_RECT,d0
        beq     .rect
        cmp.w   #T_DIM,d0
        beq     .dim
        cmp.w   #T_TEXT,d0
        beq     .text
        cmp.w   #T_CIRCLE,d0
        beq.s   .circle
        cmp.w   #T_RADIUS,d0
        beq.s   .across
        cmp.w   #T_ANGLE,d0
        beq.s   .angle
        cmp.w   #T_ARROW,d0
        beq     .done
        bsr     arc_of
        bne     .done
        fmove.d aw_r,fp0
        fmove.l fp0,d0
        bra.s   .radius
.across:
        bsr     radius_text
.last:  tst.b   (a1)+
        bne.s   .last
        subq.l  #1,a1
        bra     .mm
.angle: bsr     angle_text
        bra     .ended
.circle:
        move.l  IT_X2(a0),d0
.radius:
        move.b  #'R',(a1)+
        move.b  #' ',(a1)+
        bsr     put_mm
        bra     .mm
.line:  fmove.l IT_X2(a0),fp1
        fsub.l  IT_X1(a0),fp1
        fmove.l IT_Y2(a0),fp0
        fsub.l  IT_Y1(a0),fp0
        fmove.x fp0,fp4
        fmove.x fp1,fp5
        bsr     hypot
        bsr     put_mm
        move.l  a0,-(sp)
        lea     txt_mm,a0
        bsr     append
        move.l  (sp)+,a0
        tst.l   d0
        beq     .done
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        fmove.x fp4,fp0
        fmove.x fp5,fp1
        bsr     atan2
        fmul.d  c_degrees,fp0                   ; in tenths, 0 to 360
        fmove.l fp0,d0
        tst.l   d0
        bpl.s   .deg
        add.l   #3600,d0
.deg:   mulu.l  #10,d0
        bsr     put_hundredths
        lea     txt_degree,a0
        bsr     append
        bra     .done
.rect:  move.l  IT_X2(a0),d0
        sub.l   IT_X1(a0),d0
        bpl.s   .wide
        neg.l   d0
.wide:  bsr     put_mm
        move.l  a0,-(sp)
        lea     txt_by,a0
        bsr     append
        move.l  (sp)+,a0
        move.l  IT_Y2(a0),d0
        sub.l   IT_Y1(a0),d0
        bpl.s   .high
        neg.l   d0
.high:  bsr     put_mm
        bra.s   .mm
.text:  move.l  a0,a2                           ; Sans 12 pt  30°
        moveq   #0,d0
        move.w  IT_Y3+2(a2),d0
        bsr     fam_label
        bsr     append
        move.b  #' ',(a1)+
        move.l  IT_X2(a2),d0
        mulu.l  #10,d0
        bsr     put_hundredths
        lea     txt_pt,a0
        bsr     append
        move.l  IT_Y2(a2),d0
        beq.s   .done
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        bsr     put_hundredths
        lea     txt_degree,a0
        bsr     append
        bra.s   .done
.dim:   bsr     dim_value
        bsr     put_mm
.mm:    lea     txt_mm,a0
        bsr     append
.done:  clr.b   (a1)
.ended: movem.l (sp)+,d0-d5/a0/a2
        rts

; The sign of what the pointer has gone to: a square an end, a triangle a middle, a ring a centre,
; a cross a crossing, a diamond a circle's quarter; and its name
draw_sign:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d6
        move.w  sn_kind,d6
        beq     .done
        move.l  cur_x,d0
        move.l  cur_y,d1
        bsr     to_pixel
        move.l  d0,d4
        move.l  d1,d5
        move.l  #ramp_mark,st_ramp
        clr.l   st_dash
        move.w  #1,st_over
        fmove.d c_sign,fp0
        fmove.d fp0,st_half
        lea     signs,a2
        move.l  -4(a2,d6.l*4),a2
.line:  move.b  (a2)+,d0                        ; its lines, each its two ends
        cmp.b   #127,d0
        beq.s   .named
        lea     ln,a3
        ext.w   d0
        ext.l   d0
        add.l   d4,d0
        bsr.s   .put
        bsr.s   .next
        add.l   d5,d0
        bsr.s   .put
        bsr.s   .next
        add.l   d4,d0
        bsr.s   .put
        bsr.s   .next
        add.l   d5,d0
        bsr.s   .put
        bsr     seg
        bra.s   .line
.next:  move.b  (a2)+,d0
        ext.w   d0
        ext.l   d0
        rts
.put:   fmove.l d0,fp0
        fadd.d  half,fp0
        fmove.d fp0,(a3)+
        rts
.named: clr.w   st_over
        lea     sign_names,a0
        move.l  -4(a0,d6.l*4),a0
        move.l  d4,d1
        add.l   #8,d1
        move.l  d5,d2
        sub.l   #14,d2
        moveq   #0,d3
        move.b  ramp_mark+16,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; ── Around it ────────────────────────────────────────────────────────────────

STYLE_X         equ     8                       ; the choices in the band
STYLE_W         equ     88
GRID_X          equ     (STYLE_X+STYLE_W+6)
GRID_W          equ     86
SCALE_X         equ     (GRID_X+GRID_W+6)
SCALE_W         equ     58
SHEET_X         equ     (SCALE_X+SCALE_W+6)
SHEET_W         equ     76
LAYER_X         equ     (SHEET_X+SHEET_W+6)
LAYER_W         equ     106
CHECK1_X        equ     (LAYER_X+LAYER_W+10)
CHECK2_X        equ     (CHECK1_X+64)
POP_Y           equ     4
POP_H           equ     19

draw_band:
        moveq   #0,d1
        moveq   #0,d2
        move.l  win_w,d3
        moveq   #BAND_H-1,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #BAND_H-1,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     about_texts                     ; a text's font and size, or a line's kind
        beq.s   .style
        moveq   #0,d0
        move.w  tx_look+2,d0
        bsr     fam_label
        lea     line,a1
        moveq   #10-1,d1                        ; (the size is to be seen: a long name cut)
.font:  move.b  (a0)+,(a1)+
        dbeq    d1,.font
        bne.s   .cut
        subq.l  #1,a1
.cut:   move.b  #' ',(a1)+
        move.l  tx_size,d0
        mulu.l  #10,d0
        bsr     put_hundredths
        clr.b   (a1)
        lea     line,a0
        bra.s   .kind
.style: moveq   #0,d0
        move.w  style,d0
        lea     style_names,a0
        move.l  (a0,d0.l*4),a0
.kind:  moveq   #STYLE_X,d1
        moveq   #STYLE_W,d3
        bsr     .popup
        lea     line,a1                         ; Grid 10 mm
        lea     txt_grid,a0
        bsr     append
        move.l  grid,d0
        lea     txt_mm,a0
        cmp.l   #100000,d0
        blt.s   .fine
        divs.l  #1000,d0
        lea     txt_metre,a0
.fine:  bsr     put_mm
        bsr     append
        clr.b   (a1)
        lea     line,a0
        moveq   #GRID_X,d1
        moveq   #GRID_W,d3
        bsr     .popup
        lea     line,a1                         ; 1:10
        move.b  #'1',(a1)+
        move.b  #':',(a1)+
        moveq   #0,d0
        move.w  den,d0
        bsr     put_num
        clr.b   (a1)
        lea     line,a0
        move.l  #SCALE_X,d1
        moveq   #SCALE_W,d3
        bsr     .popup
        moveq   #0,d0
        move.w  sheet,d0
        lea     sheet_names,a0
        move.l  (a0,d0.l*4),a0
        move.l  #SHEET_X,d1
        moveq   #SHEET_W,d3
        bsr     .popup
        lea     line,a1                         ; the layer drawn on, a line of its colour under its name
        moveq   #0,d0
        move.w  cur_layer,d0
        bsr     layer_name
        bsr     append
        clr.b   (a1)
        lea     line,a0
        move.l  #LAYER_X,d1
        moveq   #LAYER_W,d3
        bsr     .popup
        moveq   #0,d0
        move.w  cur_layer,d0
        mulu.w  #17,d0
        lea     layer_ramps,a0
        moveq   #0,d5
        move.b  16(a0,d0.l),d5
        move.l  #LAYER_X+6,d1
        moveq   #POP_Y+POP_H-4,d2
        moveq   #LAYER_W-26,d3
        moveq   #2,d4
        rom     ROM_GFXFILL
        lea     txt_c_grid,a0
        move.l  #CHECK1_X,d1
        moveq   #POP_Y+3,d2
        moveq   #0,d5
        move.w  to_grid,d5
        rom     ROM_GUICHECKBOX
        lea     txt_c_points,a0
        move.l  #CHECK2_X,d1
        moveq   #0,d5
        move.w  to_points,d5
        rom     ROM_GUICHECKBOX
        rts
.popup: moveq   #POP_Y,d2
        moveq   #POP_H,d4
        rom     ROM_GUIPOPUP
        rts

TOOL_LEAST      equ     13                      ; (all of them in a window of the small screen's)
TOOL_MOST       equ     22
TOOLS_Y         equ     (BAND_H+1)
; How high each tool is → D0: as there is room for them
tool_high:
        move.l  win_h,d0
        sub.l   #TOOLS_Y+STATUS_H,d0
        divs.w  #TOOLS,d0
        ext.l   d0
        cmp.l   #TOOL_LEAST,d0
        bge.s   .least
        moveq   #TOOL_LEAST,d0
.least: cmp.l   #TOOL_MOST,d0
        ble.s   .most
        moveq   #TOOL_MOST,d0
.most:  rts

draw_tools:
        moveq   #0,d1
        moveq   #BAND_H,d2
        moveq   #TOOLS_W-1,d3
        move.l  win_h,d4
        sub.l   #BAND_H+STATUS_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #TOOLS_W-1,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d6
.tool:  bsr     tool_high
        move.l  d0,d4                           ; (D4 its height)
        move.l  d6,d7
        mulu.w  d0,d7
        add.l   #TOOLS_Y,d7                     ; D7 its top
        moveq   #C_TEXT,d5
        cmp.w   tool,d6
        bne.s   .icon
        moveq   #3,d1
        move.l  d7,d2
        moveq   #TOOLS_W-7,d3
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        move.l  #C_PAPER,d5
.icon:  move.l  d6,d0                           ; sixteen rows of sixteen
        lsl.l   #5,d0
        lea     tool_icons,a0
        add.l   d0,a0
        sub.l   #16,d4                          ; (in the middle of it)
        asr.l   #1,d4
        add.l   d4,d7
        moveq   #0,d4
.row:   move.w  (a0)+,d0
        move.l  d7,d2
        add.l   d4,d2
        cmp.l   clip_b,d2
        bge.s   .next
        mulu.l  cv_bpl,d2
        add.l   cv_base,d2
        move.l  d2,a1
        addq.l  #5,a1
        moveq   #16-1,d1
.dot:   add.w   d0,d0
        bcc.s   .clear
        move.b  d5,(a1)
.clear: addq.l  #1,a1
        dbf     d1,.dot
        addq.l  #1,d4
        cmp.l   #16,d4
        blo.s   .row
.next:  addq.l  #1,d6
        cmp.l   #TOOLS,d6
        blo     .tool
        rts

draw_status:
        moveq   #0,d1
        move.l  win_h,d2
        sub.l   #STATUS_H,d2
        move.l  win_w,d3
        moveq   #STATUS_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     line,a1                         ; at the right where the pointer is: X 120  Y 45.5
        move.b  #'X',(a1)+
        move.b  #' ',(a1)+
        move.l  cur_x,d0
        bsr     put_mm
        lea     txt_y,a0
        bsr     append
        move.l  cur_y,d0
        bsr     put_mm
        clr.b   (a1)
        move.l  win_h,d2
        sub.l   #STATUS_H-4,d2
        moveq   #0,d4
        tst.w   inside
        beq.s   .away
        move.l  win_w,d1
        sub.l   #130,d1
        lea     line,a0
        moveq   #C_TEXTDIM,d3
        rom     ROM_GFXTEXT
.away:  lea     line,a1                         ; at the left: a number typed, or what to do
        tst.b   typed
        beq.s   .hint
        lea     txt_typed,a0
        bsr     append
        lea     typed,a0
        bsr     append
        move.b  #'_',(a1)+
        clr.b   (a1)
        moveq   #C_TEXT,d3
        bra     .say
.hint:  moveq   #C_TEXTDIM,d3
        move.l  msg,d0
        bne.s   .msg
        tst.w   tool
        bne.s   .tool
        bsr     chosen_one                      ; one chosen: what it is; several: how many
        beq.s   .what
        bsr     how_many
        beq.s   .tool
        bsr     put_num
        lea     txt_chosen,a0
        bsr     append
        bra.s   .say
.what:
        moveq   #0,d0
        move.b  IT_TYPE(a0),d0
        move.l  a0,a2
        lea     type_names,a0
        move.l  -4(a0,d0.l*4),a0
        bsr     append
        move.l  a2,a0
        bsr     describe
        bra.s   .say
.msg:   move.l  d0,a0
        bsr     append
        clr.b   (a1)
        bra.s   .say
.tool:  moveq   #0,d0
        move.w  tool,d0
        mulu.w  #3,d0
        add.w   n,d0
        cmp.w   #T_PART,tool                    ; (a part in the hand)
        bne.s   .step
        tst.l   part_n
        beq.s   .step
        addq.w  #1,d0
.step:
        tst.w   writing
        beq.s   .hinted
        moveq   #(T_TEXT*3)+1,d0
.hinted:
        lea     hints,a0
        move.l  (a0,d0.l*4),a0
        bsr     append
        clr.b   (a1)
.say:   lea     line,a0
        moveq   #8,d1
        rom     ROM_GFXTEXT
        rts

; → A0 the one item chosen, Z set if there is one alone, or one box with the text in its middle: the box
chosen_one:
        movem.l d0-d5/a1-a3,-(sp)
        move.l  a0,a1                           ; (A0 else as it was)
        moveq   #0,d4                           ; D4 how many, D5 how many of them texts with a middle
        moveq   #0,d5
        sub.l   a2,a2                           ; A2 the last text, A3 the last that is not
        sub.l   a3,a3
        move.l  items,a0
        move.l  count,d0
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        addq.l  #1,d4
        jsr     middle_text
        beq.s   .text
        move.l  a0,a3
        bra.s   .not
.text:  addq.l  #1,d5
        move.l  a0,a2
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d0
        bpl.s   .item
        cmp.l   #1,d4
        beq.s   .one
        cmp.l   #2,d4
        bne.s   .none
        cmp.l   #1,d5
        bne.s   .none
        move.l  a3,a0
        tst.b   IT_GROUP(a0)
        bne.s   .none
        jsr     box_middle
        bne.s   .none
        movem.l IT_X1(a2),d2-d3
        jsr     same_place
        beq.s   .found
.none:  move.l  a1,a0
        movem.l (sp)+,d0-d5/a1-a3
        move.w  #0,ccr
        rts
.one:   move.l  a3,a0
        tst.l   d5
        beq.s   .found
        move.l  a2,a0
.found: movem.l (sp)+,d0-d5/a1-a3
        cmp.w   d0,d0
        rts

; ── The mouse ────────────────────────────────────────────────────────────────

D_NOTHING       equ     0                       ; what the button held does (doing): nothing …
D_PLACE         equ     1                       ; … a point just pressed: let go elsewhere, the next one
D_PAN           equ     2                       ; … the sheet moved
D_BOX           equ     3                       ; … a box round what is to be chosen
D_MOVE          equ     4                       ; … what is chosen moved
D_POINT         equ     5                       ; … a point of it
D_PART          equ     6                       ; … a part out of the box
D_SCROLL        equ     7                       ; … the box's rows

; Each frame: the pointer followed, the button seen let go
tick:   move.w  front,d4
        move.w  d1,front
        move.l  d2,d0
        move.l  d3,d1
        ext.l   d0
        ext.l   d1
        moveq   #0,d5
        cmp.w   front,d4
        bne.s   .new
        cmp.l   at_x,d0
        bne.s   .new
        cmp.l   at_y,d1
        bne.s   .new
        move.w  INP+INP_MODS,d2                 ; (Shift: another place)
        and.w   #1,d2
        cmp.w   shift,d2
        beq.s   .same
        move.w  d2,shift
.new:   move.l  d0,at_x
        move.l  d1,at_y
        moveq   #1,d5
.same:  tst.w   doing
        beq.s   .free
        tst.w   held
        bne.s   .held
        bsr     let_go
        moveq   #1,d5
        bra.s   .free
.held:  clr.w   held
.free:  tst.w   d5
        beq     none
        bra     redraw

press:  clr.l   msg
        clr.w   asking
        move.l  d1,at_x
        move.l  d2,at_y
        move.w  #1,held
        cmp.l   #BAND_H,d2
        blt     band_press
        cmp.l   clip_b,d2
        bge     none
        cmp.l   #TOOLS_W,d1
        blt     tools_press
        tst.w   box_shown
        beq.s   .view
        cmp.l   view_r,d1
        blt.s   .view
        jmp     box_press
.view:
        cmp.l   #VIEW_X,d1
        blt     none
        cmp.l   #VIEW_Y,d2
        blt     none
        move.l  d1,box_x
        move.l  d2,box_y
        btst    #2,d3                           ; Alt: the sheet moved
        beq.s   .draws
        move.w  #D_PAN,doing
        bra     redraw
.draws: tst.w   tool
        beq     press_choose
        cmp.w   #T_TEXT,tool                    ; a text begun, or the one there written on
        beq     press_text
        bsr     point                           ; the next point
        bsr     place
        move.w  #D_PLACE,doing
        bra     redraw

press_text:
        bsr     end_text
        bsr     item_at
        beq.s   .new
        cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .new
        bsr     choose_none
        move.w  #1,IT_CHOSEN(a0)
        bsr     edit_text
        bra     redraw
.new:   bsr     point
        cmp.w   #3,sn_kind                      ; (at a box's middle: its text)
        bne.s   .free
        move.l  cur_x,d0
        move.l  cur_y,d1
        jsr     box_about
        beq.s   .free
        bsr     choose_none
        move.w  #1,IT_CHOSEN(a0)
        jsr     write_in
        beq     redraw
.free:  bsr     begin_text
        bra     redraw

drag:   move.w  #1,held
        move.l  at_x,d4
        move.l  at_y,d5
        ext.l   d1
        ext.l   d2
        move.l  d1,at_x
        move.l  d2,at_y
        cmp.w   #D_PAN,doing
        bne.s   .not
        move.l  d1,d0
        sub.l   d4,d0
        move.l  d2,d1
        sub.l   d5,d1
        move.l  d0,d2
        or.l    d1,d2
        beq     none
        clr.w   seen_whole
        bsr     pan
        bra     redraw
.not:   cmp.w   #D_SCROLL,doing
        bne.s   .other
        jmp     box_drag
.other: cmp.l   d1,d4
        bne     redraw
        cmp.l   d2,d5
        bne     redraw
        bra     none

; The button let go
let_go: move.w  doing,d0
        cmp.w   #D_PLACE,d0
        beq.s   .place
        cmp.w   #D_BOX,d0
        beq     .box
        cmp.w   #D_MOVE,d0
        beq     .move
        cmp.w   #D_POINT,d0
        beq     .point
        cmp.w   #D_PART,d0
        bne     .done
        tst.l   part_n                          ; dragged out of the box: put there, and none in the hand
        beq     .done
        move.l  at_x,d0
        cmp.l   view_r,d0
        bge     .done
        clr.w   doing
        cmp.l   #VIEW_X,d0
        blt.s   .back
        move.l  at_y,d1
        cmp.l   #VIEW_Y,d1
        blt.s   .back
        cmp.l   clip_b,d1
        bge.s   .back
        bsr     point
        jsr     place_part
.back:  clr.l   part_n
        bra     .done
.place: bsr     .far                            ; far from where it was pressed: the next point there
        beq     .done
        tst.w   n
        beq     .done
        bsr     point
        bsr     place
        cmp.w   #T_LINE,tool                    ; (a line drawn so is one alone)
        bne     .done
        clr.w   n
        bra     .done
.box:   bsr     .far
        beq     .done
        bsr     choose_box
        bra     .done
.move:  bsr     .far
        beq     .done
        bsr     point
        bsr     dragged_by
        move.l  d4,d0
        or.l    d5,d0
        beq     .done
        jsr     join_end                        ; (noted anew: it may be another drawing by now)
        jsr     move_all
        clr.w   doing
        bsr     changed
        bra.s   .done
.point: bsr     .far
        beq     .done
        bsr     point
        jsr     join_end
        bsr     chosen_one
        bne.s   .done
        jsr     join_note
        jsr     point_new
        jsr     point_put
        clr.w   doing
        bsr     changed
.done:  clr.w   doing
        jmp     join_end
; → Z set if the pointer is where it was pressed, or almost
.far:   move.l  at_x,d0
        sub.l   box_x,d0
        bpl.s   .xok
        neg.l   d0
.xok:   move.l  at_y,d1
        sub.l   box_y,d1
        bpl.s   .yok
        neg.l   d1
.yok:   add.l   d1,d0
        lsr.l   #2,d0
        rts

; The point cur_x, cur_y is the tool's next: with its last one, an item
place:  cmp.w   #T_ARROW,tool
        bne.s   .notarrow
        jmp     arrow_place
.notarrow:
        cmp.w   #T_TEXT,tool
        bhi     more_place
        movem.l d0-d3/a0-a1,-(sp)
        clr.b   typed
        moveq   #0,d0
        move.w  n,d0
        lea     pts,a0
        move.l  cur_x,d2
        move.l  cur_y,d3
        tst.w   d0
        beq     .keep
        movem.l -8(a0,d0.l*8),d1/a1             ; the same again: a line's end, else not a point
        cmp.l   d1,d2
        bne.s   .other
        cmp.l   a1,d3
        bne.s   .other
        cmp.w   #T_LINE,tool
        bne     .done
        clr.w   n
        bra     .done
.other: cmp.w   #T_ARC,tool
        blo.s   .last
        cmp.w   #1,d0
        beq     .keep
.last:  bsr     make_ghost
        lea     ghost,a0
        cmp.b   #T_RECT,IT_TYPE(a0)             ; (a rectangle without a side, an arc that is a line,
        bne.s   .notrect                        ;   a circle of nothing: no)
        movem.l IT_X1(a0),d0-d3
        cmp.l   d0,d2
        beq     .no
        cmp.l   d1,d3
        beq     .no
.notrect:
        cmp.b   #T_ARC,IT_TYPE(a0)
        bne.s   .notarc
        bsr     arc_of
        bne     .no
.notarc:
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        bne.s   .add
        tst.l   IT_X2(a0)
        beq     .no
.add:   bsr     add_item
        clr.w   n
        cmp.w   #T_LINE,tool                    ; a line goes on from its end, until it is where it began
        bne.s   .done
        move.l  cur_x,d2
        move.l  cur_y,d3
        cmp.l   start_x,d2
        bne.s   .on
        cmp.l   start_y,d3
        beq.s   .done
.on:    lea     pts,a0
        move.l  d2,(a0)+
        move.l  d3,(a0)
        move.w  #1,n
        bra.s   .done
.keep:  movem.l d2-d3,(a0,d0.l*8)
        addq.w  #1,n
        tst.w   d0
        bne.s   .done
        move.l  d2,start_x
        move.l  d3,start_y
        bra.s   .done
.no:    bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; Item A0 after the others
add_item:
        movem.l d0/a0-a1,-(sp)
        move.l  count,d0
        cmp.l   #ITEMS_MAX,d0
        bhs.s   .full
        lsl.l   #5,d0
        move.l  items,a1
        add.l   d0,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        addq.l  #1,count
        bsr     changed
        bra.s   .done
.full:  move.l  #txt_full,msg
        bsr     beep
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Chosen ───────────────────────────────────────────────────────────────────

; Pressed with the arrow, the keys D3: a point of the one chosen, an item, or nothing: a box begins
press_choose:
        move.l  d3,d7
        bsr     end_text
        bsr     chosen_one
        bne.s   .items
        moveq   #0,d6
.point: move.l  d6,d0
        bsr     get_point
        bne.s   .items
        move.l  d1,d0
        move.l  d2,d1
        bsr     to_pixel
        sub.l   at_x,d0
        addq.l  #5,d0
        cmp.l   #10,d0
        bhi.s   .notthis
        sub.l   at_y,d1
        addq.l  #5,d1
        cmp.l   #10,d1
        bhi.s   .notthis
        move.w  d6,grabbed
        jsr     join_note
        move.w  #D_POINT,doing
        bra     redraw
.notthis:
        addq.l  #1,d6
        bra.s   .point
.items: bsr     item_at
        beq.s   .nothing
        tst.w   IT_CHOSEN(a0)
        beq.s   .fresh
        btst    #0,d7                           ; (Shift: no longer)
        beq.s   .moves
        moveq   #0,d1
        jsr     choose_with
        bra     redraw
.fresh: btst    #0,d7
        bne.s   .also
        bsr     choose_none
.also:  moveq   #1,d1                           ; (with its group, and the text in its middle)
        jsr     choose_with
.moves: clr.w   doing
        btst    #4,d7                           ; (pressed twice: written in, or on)
        beq.s   .drags
        jsr     write_in
        beq     redraw
.drags:                                         ; dragged by the point of it that is nearest, if one is
        move.w  tool,-(sp)
        move.w  #1,tool
        bsr     point
        move.w  (sp)+,tool
        move.l  cur_x,from_x
        move.l  cur_y,from_y
        jsr     join_note
        move.w  #D_MOVE,doing
        bra     redraw
.nothing:
        btst    #4,d7                           ; (pressed twice inside a box: written in)
        beq.s   .once
        bsr     point
        move.l  raw_x,d0
        move.l  raw_y,d1
        jsr     box_at
        beq.s   .once
        bsr     choosable
        beq.s   .once
        bsr     choose_none
        moveq   #1,d1
        jsr     choose_with
        jsr     write_in
        beq     redraw
.once:  btst    #0,d7
        bne.s   .box
        bsr     choose_none
.box:   move.w  #D_BOX,doing
        bra     redraw

choose_none:
        moveq   #0,d0
choose_all:                                     ; (D0 = 1)
        movem.l d1/a0,-(sp)
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  clr.w   IT_CHOSEN(a0)
        tst.l   d0
        beq.s   .not
        bsr     choosable
        beq.s   .not
        move.w  d0,IT_CHOSEN(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        movem.l (sp)+,d1/a0
        rts

; The item nearest the pointer, within five pixels → A0, Z clear; Z set if there is none
item_at:
        movem.l d0-d1/a1-a2,-(sp)
        fmove.d c_reach,fp0
        fmove.d fp0,ht_best
        move.l  #hit_line,em_to
        clr.w   em_draw
        sub.l   a2,a2
        move.l  items,a0
        move.l  count,d0
        bra.s   .next
.item:  clr.w   ht_hit
        cmp.w   #AT_SHOWN,at_lines
        bhs.s   .shown
        bsr     choosable
        beq.s   .not
        tst.w   at_lines
        beq.s   .may
        bra.s   .lines
.shown: bsr     shown
        beq.s   .not
.lines: cmp.b   #T_DIM,IT_TYPE(a0)              ; (a tool that takes lines, or some of them only)
        bhs.s   .not
        cmp.w   #AT_ROUND,at_lines
        blo.s   .may
        beq.s   .bent
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        bhs.s   .not
        bra.s   .may
.bent:  cmp.b   #T_CIRCLE,IT_TYPE(a0)
        blo.s   .not
.may:   bsr     walk
        tst.w   ht_hit
        beq.s   .not
        move.l  a0,a2
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d0
        bpl.s   .item
        move.l  a2,a0
        cmp.l   #0,a2
        movem.l (sp)+,d0-d1/a1-a2               ; (the flags kept)
        rts

; em_to: how far the pointer is from the line ln, squared; nearer than ht_best: ht_hit
hit_line:
        fmove.d ln+16,fp0
        fsub.d  ln,fp0
        fmove.d ln+24,fp1
        fsub.d  ln+8,fp1
        fmove.l at_x,fp2
        fadd.d  half,fp2
        fsub.d  ln,fp2
        fmove.l at_y,fp3
        fadd.d  half,fp3
        fsub.d  ln+8,fp3
        fmove.x fp0,fp4
        fmul.x  fp4,fp4
        fmove.x fp1,fp5
        fmul.x  fp5,fp5
        fadd.x  fp5,fp4                         ; its length squared
        fcmp.d  tiny,fp4
        fble    .end
        fmove.x fp0,fp5                         ; how far along it, 0 to 1
        fmul.x  fp2,fp5
        fmove.x fp1,fp6
        fmul.x  fp3,fp6
        fadd.x  fp6,fp5
        fdiv.x  fp4,fp5
        ftst.x  fp5
        fblt    .end
        fcmp.d  one,fp5
        fble    .on
        fmove.d one,fp5
.on:    fmul.x  fp5,fp0
        fsub.x  fp0,fp2
        fmul.x  fp5,fp1
        fsub.x  fp1,fp3
.end:   fmul.x  fp2,fp2
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fcmp.d  ht_best,fp2
        fbge    .no
        fmove.d fp2,ht_best
        move.w  #1,ht_hit
.no:    rts

; Those all inside the box from box_x, box_y to the pointer chosen too
choose_box:
        movem.l d0-d7/a0,-(sp)
        move.l  box_x,d4
        move.l  at_x,d6
        cmp.l   d4,d6
        bge.s   .xs
        exg     d4,d6
.xs:    move.l  box_y,d5
        move.l  at_y,d7
        cmp.l   d5,d7
        bge.s   .ys
        exg     d5,d7
.ys:    movem.l d4-d7,in_l
        move.l  #in_line,em_to
        clr.w   em_draw
        move.l  items,a0
        move.l  count,d0
        bra.s   .next
.item:  move.w  #1,in_all
        bsr     choosable
        beq.s   .not
        bsr     walk
        tst.w   in_all
        beq.s   .not
        move.w  #1,IT_CHOSEN(a0)
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d0
        bpl.s   .item
        jsr     whole_groups
        movem.l (sp)+,d0-d7/a0
        rts
in_line:
        movem.l d0-d1/a0,-(sp)
        lea     ln,a0
        moveq   #2-1,d1
.end:   fmove.d (a0)+,fp0
        fmove.l fp0,d0
        cmp.l   in_l,d0
        blt.s   .out
        cmp.l   in_r,d0
        bgt.s   .out
        fmove.d (a0)+,fp0
        fmove.l fp0,d0
        cmp.l   in_t,d0
        blt.s   .out
        cmp.l   in_b,d0
        bgt.s   .out
        dbf     d1,.end
        bra.s   .done
.out:   clr.w   in_all
.done:  movem.l (sp)+,d0-d1/a0
        rts

; What is chosen taken away
delete: move.l  items,a0
        move.l  a0,a1
        move.l  count,d0
        moveq   #0,d1
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .stays
        lea     IT_SIZE(a0),a0
        bra.s   .next
.stays: moveq   #(IT_SIZE/4)-1,d2
.copy:  move.l  (a0)+,(a1)+
        dbf     d2,.copy
        addq.l  #1,d1
.next:  subq.l  #1,d0
        bpl.s   .item
        cmp.l   count,d1
        beq     nothing
        move.l  d1,count
        clr.w   doing
        bsr     changed
        bra     redraw

; What is chosen once more, a step of the grid along and down; the new ones chosen
double: move.l  count,d6
        beq     nothing
        bsr     more_groups
        moveq   #0,d5
        move.l  items,a2
.item:  tst.w   IT_CHOSEN(a2)
        beq.s   .next
        cmp.l   #ITEMS_MAX,count
        bhs.s   .next
        bsr     copy_item
        clr.w   IT_CHOSEN(a2)
        lea     moved,a0
        move.l  d5,-(sp)
        move.l  grid,d4
        move.l  d4,d5
        neg.l   d5
        bsr     move_item
        move.l  (sp)+,d5
        bsr     one_more
        moveq   #1,d5
.next:  lea     IT_SIZE(a2),a2
        subq.l  #1,d6
        bne.s   .item
        tst.l   d5
        beq     nothing
        bsr     changed
        bra     redraw

; Several items are to be put once more after the others (more_groups, then one_more for each, A0 it; there
; is room): what is hatched among them, and what is a group, gets numbers of its own
more_groups:
        movem.l d0/a0-a1,-(sp)
        lea     ha_map,a0
        lea     gr_map,a1
        move.w  #(256/4)-1,d0
.clear: clr.l   (a0)+
        clr.l   (a1)+
        dbf     d0,.clear
        movem.l (sp)+,d0/a0-a1
        rts
one_more:
        movem.l d0/a0-a1,-(sp)
        jsr     more_group
        tst.b   IT_PATTERN(a0)
        beq.s   .plain
        moveq   #0,d0
        move.b  IT_HATCH(a0),d0
        lea     ha_map,a1
        add.l   d0,a1
        tst.b   (a1)
        bne.s   .mapped
        bsr     new_group
        move.b  d0,(a1)
.mapped:
        move.b  (a1),IT_HATCH(a0)
.plain: move.l  count,d0
        lsl.l   #5,d0
        move.l  items,a1
        add.l   d0,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        addq.l  #1,count
        movem.l (sp)+,d0/a0-a1
        rts

; ── The band and the tools pressed ───────────────────────────────────────────

band_press:
        move.w  #0,held
        moveq   #0,d5
        bsr     about_texts
        beq.s   .lines
        bsr     text_menu
        lea     pop_text,a0
        bra.s   .first
.lines: lea     pop_style,a0
.first: cmp.l   #STYLE_X,d1
        blt     none
        cmp.l   #STYLE_X+STYLE_W,d1
        blt     .popup
        lea     pop_grid,a0
        cmp.l   #GRID_X,d1
        blt     none
        cmp.l   #GRID_X+GRID_W,d1
        blt.s   .popup
        lea     pop_scale,a0
        cmp.l   #SCALE_X,d1
        blt     none
        cmp.l   #SCALE_X+SCALE_W,d1
        blt.s   .popup
        lea     pop_sheet,a0
        cmp.l   #SHEET_X,d1
        blt     none
        cmp.l   #SHEET_X+SHEET_W,d1
        blt.s   .popup
        lea     pop_layer,a0
        cmp.l   #LAYER_X,d1
        blt     none
        cmp.l   #LAYER_X+LAYER_W,d1
        blt.s   .popup
        cmp.l   #CHECK1_X,d1
        blt     none
        cmp.l   #CHECK2_X,d1
        blt     flip_grid
        cmp.l   #CHECK2_X+66,d1
        blt     flip_points
        bra     none
.popup: move.l  #APP_POPUP,d0
        rts
flip_grid:
        eor.w   #1,to_grid
        bsr     ticks
        bra     redraw
flip_points:
        eor.w   #1,to_points
        bsr     ticks
        bra     redraw

tools_press:
        sub.l   #TOOLS_Y,d2
        bmi     none
        bsr     tool_high
        divu.w  d0,d2
        cmp.w   #TOOLS,d2
        bhs     none
        move.w  d2,d0
; Tool D0 taken
take_tool:
        bsr     end_text
        cmp.w   #T_PART,d0
        bne.s   .takes
        cmp.w   tool,d0                         ; (the box closed again)
        bne.s   .opens
        moveq   #0,d0
        bra.s   .takes
.opens: jsr     open_box
        bne     redraw
.takes: move.w  d0,tool
        clr.w   n
        clr.b   typed
        tst.w   d0
        beq.s   .arrow
        bsr     choose_none
.arrow: bsr     ticks
        bra     redraw

wheel:  move.l  d1,d4
        move.l  d2,d0
        fmove.d wheel_in,fp0
        tst.l   d1
        bmi.s   .closer
        fmove.d wheel_out,fp0
.closer:
        move.l  d3,d1
        cmp.l   #VIEW_X,d0
        blt     none
        cmp.l   #VIEW_Y,d1
        blt     none
        tst.w   box_shown
        beq.s   .view
        cmp.l   view_r,d0
        blt.s   .view
        move.l  d4,d1
        jmp     box_wheel
.view:  clr.w   seen_whole
        bsr     zoom
        bra     redraw

; ── The keys ─────────────────────────────────────────────────────────────────

key:    clr.l   msg
        tst.w   writing
        bne     write_key
        tst.w   asking
        bne     ask_key
        btst    #3,d3
        bne     command
        cmp.l   #KEY_RETURN,d2
        beq     enter
        cmp.l   #KEY_ENTER,d2
        beq     enter
        cmp.l   #KEY_ESC,d2
        beq     escape
        cmp.l   #KEY_BACKSPACE,d2
        beq     back
        cmp.l   #KEY_DELETE,d2
        beq     delete
        tst.l   d1
        beq     arrows
        cmp.l   #13,d1
        beq     enter
        cmp.l   #27,d1
        beq     escape
        cmp.w   #T_PART,tool                    ; a part in the hand: Space turns it, M mirrors it
        bne.s   .nopart
        tst.l   part_n
        beq.s   .nopart
        cmp.l   #' ',d1
        bne.s   .mirror
        jmp     part_quarter
.mirror:
        move.l  d1,d0
        or.l    #$20,d0
        cmp.l   #'m',d0
        bne.s   .digit
        jmp     part_mirror
.nopart:
        tst.w   tool                            ; a number, while something is drawn or chosen (then - too
        bne.s   .number                         ; is one's beginning: so far to the left)
        bsr     how_many
        beq.s   .letter
        cmp.l   #'-',d1
        beq     type
        bra.s   .digit
.number:
        cmp.w   #T_TEXT,tool                    ; (of the rest a parallel's distance only)
        bls.s   .digit
        cmp.w   #T_PARALLEL,tool
        bne.s   .letter
        tst.w   n
        beq.s   .letter
.digit: cmp.l   #'0',d1
        blo.s   .sign
        cmp.l   #'9',d1
        bls     type
.sign:  cmp.l   #'.',d1
        beq     type
        cmp.l   #',',d1
        beq     type
        cmp.l   #'<',d1
        beq     type
        tst.w   n
        bne.s   .minus
        tst.b   typed
        beq.s   .letter
.minus: cmp.l   #'-',d1
        beq     type
.letter:
        fmove.d closer,fp0
        cmp.l   #'+',d1
        beq     .zoom
        cmp.l   #'=',d1
        beq     .zoom
        fmove.d farther,fp0
        cmp.l   #'-',d1
        beq     .zoom
        or.l    #$20,d1
        cmp.l   #'f',d1
        beq     whole
        cmp.l   #'g',d1
        beq     flip_grid
        cmp.l   #'p',d1
        beq     flip_points
        lea     tool_keys,a0
        moveq   #0,d0
.tool:  cmp.b   (a0)+,d1
        beq     take_tool
        addq.l  #1,d0
        cmp.l   #TOOLS,d0
        blo.s   .tool
        bra     none
.zoom:  clr.w   seen_whole
        bsr     zoom_middle
        bra     redraw

whole:  move.w  #1,unfit
        bra     redraw

; An arrow: what is chosen a step of the grid that way, or the sheet moved
arrows: cmp.w   #T_PART,tool                    ; (the box open: another part, another kind)
        bne.s   .items
        jmp     box_arrow
.items: moveq   #0,d4
        moveq   #0,d5
        move.l  grid,d0
        cmp.l   #KEY_RIGHT,d2
        bne.s   .left
        move.l  d0,d4
.left:  cmp.l   #KEY_LEFT,d2
        bne.s   .up
        move.l  d0,d4
        neg.l   d4
.up:    cmp.l   #KEY_UP,d2
        bne.s   .down
        move.l  d0,d5
.down:  cmp.l   #KEY_DOWN,d2
        bne.s   .which
        move.l  d0,d5
        neg.l   d5
.which: move.l  d4,d0
        or.l    d5,d0
        beq     none
        jsr     move_all
        tst.l   d7
        beq.s   .sheet
        bsr     changed
        bra     redraw
.sheet: moveq   #0,d0                           ; (the view goes that way: the sheet the other)
        moveq   #0,d1
        tst.l   d4
        beq.s   .updown
        moveq   #-40,d0
        tst.l   d4
        bpl.s   .updown
        moveq   #40,d0
.updown:
        tst.l   d5
        beq.s   .panned
        moveq   #40,d1
        tst.l   d5
        bpl.s   .panned
        moveq   #-40,d1
.panned:
        clr.w   seen_whole
        bsr     pan
        bra     redraw

type:   lea     typed,a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        sub.l   a1,a0
        cmp.l   #-20,a0
        ble     nothing
        move.b  d1,(a1)+
        clr.b   (a1)
        bra     redraw

back:   lea     typed,a0                        ; a letter typed away, the point before, what is chosen
        tst.b   (a0)
        bne.s   .typed
        tst.w   n
        beq     delete
        subq.w  #1,n
        bra     redraw
.typed: tst.b   (a0)+
        bne.s   .typed
        clr.b   -2(a0)
        bra     redraw

escape: tst.b   typed
        beq.s   .begun
        clr.b   typed
        bra     redraw
.begun: tst.w   n
        beq.s   .part
        clr.w   n
        bra     redraw
.part:  cmp.w   #T_PART,tool                    ; (a part put back in the box)
        bne.s   .tool
        tst.l   part_n
        beq.s   .tool
        clr.l   part_n
        bra     redraw
.tool:  moveq   #0,d0
        tst.w   tool
        bne     take_tool
        bsr     choose_none
        bra     redraw

; Return: the number typed is the next point; without one a line ends
enter:  cmp.w   #T_PARALLEL,tool
        beq     enter_beside
        tst.b   typed
        bne.s   .number
        tst.w   tool                            ; (a text or a box chosen: written on, or in)
        bne.s   .ends
        jsr     write_in
.ends:  clr.w   n
        bra     redraw
.number:
        tst.w   tool
        beq     typed_chosen
        cmp.w   #T_PART,tool                    ; (<30: the part in the hand turned)
        bne.s   .place
        lea     typed,a0
        cmp.b   #'<',(a0)+
        bne.s   .place
        bsr     read_number
        bne.s   .wrong
        tst.b   (a0)
        bne.s   .wrong
        clr.b   typed
        jmp     part_turn
.wrong: clr.b   typed
        bra     nothing
.place: bsr     read_typed
        clr.b   typed
        tst.l   d0
        bne     nothing
        bsr     place
        bra     redraw

; typed → cur_x, cur_y: "a,b" from the last point (or the sheet's corner), "a<b" so long at an angle,
; "a" so long towards the pointer; a circle's radius, a rectangle's sides → D0 = 0, or 1 not a number
read_typed:
        movem.l d1-d7/a0-a2,-(sp)
        lea     typed,a0
        bsr     read_number
        bne     .bad
        move.l  d0,d4                           ; D4 the first number
        move.b  (a0)+,d6                        ; D6 what is between, 0 nothing
        beq.s   .alone
        bsr     read_number
        bne     .bad
        move.l  d0,d5
        tst.b   (a0)
        bne     .bad
.alone: moveq   #0,d2                           ; D2, D3 the last point
        moveq   #0,d3
        moveq   #0,d0
        move.w  n,d0
        beq.s   .from
        lea     pts,a1
        movem.l -8(a1,d0.l*8),d2-d3
.from:  cmp.b   #',',d6
        beq     .pair
        cmp.b   #'<',d6
        beq     .angle
        tst.b   d6
        bne     .bad
        tst.w   n
        beq     .bad                            ; (one number alone: not a place)
        cmp.w   #2,n
        beq     .bad
        cmp.w   #T_CIRCLE,tool
        beq     .right
        cmp.w   #T_RECT,tool
        beq     .square
        fmove.l cur_x,fp0                       ; towards the pointer
        fsub.l  d2,fp0
        fmove.l cur_y,fp1
        fsub.l  d3,fp1
        bsr     unit
        bra.s   .long
.angle: fmove.l d5,fp2                          ; hundredths of a degree
        fdiv.d  c_radians,fp2
        fcos.x  fp2,fp0
        fsin.x  fp2,fp1
.long:  fmul.l  d4,fp0
        fadd.l  d2,fp0
        fmove.l fp0,d0
        fmul.l  d4,fp1
        fadd.l  d3,fp1
        fmove.l fp1,d1
        bra.s   .there
.right: move.l  d2,d0
        add.l   d4,d0
        move.l  d3,d1
        bra.s   .there
.square:
        move.l  d4,d5
.pair:  cmp.w   #T_RECT,tool                    ; a rectangle's sides go the way the pointer is
        bne.s   .plain
        tst.w   n
        beq.s   .plain
        cmp.l   cur_x,d2
        ble.s   .rightwards
        neg.l   d4
.rightwards:
        cmp.l   cur_y,d3
        ble.s   .plain
        neg.l   d5
.plain: move.l  d2,d0
        add.l   d4,d0
        move.l  d3,d1
        add.l   d5,d1
.there: move.l  d0,cur_x
        move.l  d1,cur_y
        moveq   #0,d0
        bra.s   .done
.bad:   moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a2
        rts
; The number at A0 → D0 in hundredths, A0 after it, Z set if there was one
read_number:
        movem.l d1-d4,-(sp)
        moveq   #0,d0
        moveq   #0,d1                           ; its digits
        moveq   #0,d3                           ; − before it
        cmp.b   #'-',(a0)
        bne.s   .digit
        moveq   #1,d3
        addq.l  #1,a0
.digit: moveq   #0,d2
        move.b  (a0),d2
        sub.b   #'0',d2
        cmp.b   #9,d2
        bhi.s   .point
        addq.l  #1,a0
        addq.l  #1,d1
        cmp.l   #1000000,d0
        bhs.s   .wrong
        mulu.l  #10,d0
        add.l   d2,d0
        bra.s   .digit
.point: mulu.l  #100,d0
        cmp.b   #'.',(a0)
        bne.s   .whole
        addq.l  #1,a0
        moveq   #10,d4
.part:  moveq   #0,d2
        move.b  (a0),d2
        sub.b   #'0',d2
        cmp.b   #9,d2
        bhi.s   .whole
        addq.l  #1,a0
        addq.l  #1,d1
        mulu.l  d4,d2
        add.l   d2,d0
        cmp.l   #10,d4
        bne.s   .fine
        moveq   #1,d4
        bra.s   .part
.fine:  moveq   #0,d4
        bra.s   .part
.whole: tst.l   d3
        beq.s   .signed
        neg.l   d0
.signed:
        tst.l   d1
        beq.s   .wrong
        movem.l (sp)+,d1-d4
        cmp.w   d0,d0
        rts
.wrong: movem.l (sp)+,d1-d4
        move.w  #0,ccr
        rts

command:
        cmp.l   #KEY_Z,d2
        beq     .undo
        cmp.l   #KEY_S,d2
        beq     .save
        cmp.l   #KEY_O,d2
        beq     menu_open
        cmp.l   #KEY_N,d2
        beq     menu_new
        cmp.l   #KEY_D,d2
        beq     double
        cmp.l   #KEY_G,d2
        beq.s   .group
        cmp.l   #KEY_X,d2
        beq.s   .cut
        cmp.l   #KEY_C,d2
        beq.s   .copy
        cmp.l   #KEY_V,d2
        beq.s   .paste
        cmp.l   #KEY_A,d2
        beq     all
        cmp.l   #KEY_P,d2
        beq.s   .print
        cmp.l   #KEY_B,d2
        beq     flip_bold
        cmp.l   #KEY_I,d2
        beq     flip_italic
        bra     none
.group: bsr     end_text
        btst    #0,d3
        bne.s   .apart
        jmp     group
.apart: jmp     ungroup
.cut:   bsr     end_text
        jmp     cut
.copy:  bsr     end_text
        jmp     copy
.paste: bsr     end_text
        jmp     paste
.print: btst    #0,d3
        bne     print_fit
        bra     print_scale
.undo:  btst    #0,d3
        bne     redo
        bra     undo
.save:  btst    #0,d3
        bne     menu_saveas
        bra     menu_save

all:    bsr     end_text
        clr.w   tool
        clr.w   n
        moveq   #1,d0
        bsr     choose_all
        bsr     ticks
        bra     redraw

; ── The menus ────────────────────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        clr.w   asking
        cmp.w   #M_BOLD,d1                      ; a text's looks (the one being written still is)
        beq     flip_bold
        cmp.w   #M_ITALIC,d1
        beq     flip_italic
        cmp.w   #M_KIND,d1
        bhs     .kind
        cmp.w   #M_TOOL,d1
        bhs     .tool
        cmp.w   #M_FONT,d1
        bhs     take_font
        cmp.w   #M_SIZE,d1
        bhs     take_size
        bsr     end_text
        cmp.w   #M_PRINT,d1
        beq     print_scale
        cmp.w   #M_PRINTFIT,d1
        beq     print_fit
        cmp.w   #M_MIRRORX,d1
        beq     mirror_x
        cmp.w   #M_MIRRORY,d1
        beq     mirror_y
        cmp.w   #M_QUARTER,d1
        beq     turn_quarter
        cmp.w   #M_TURN,d1
        beq     ask_angle
        cmp.w   #M_ROUND,d1
        beq     ask_radius
        cmp.w   #M_HIDE,d1
        beq     hide_layer
        cmp.w   #M_ONLY,d1
        beq     only_layer
        cmp.w   #M_SHOWALL,d1
        beq     all_layers
        cmp.w   #M_LOCK,d1
        beq     lock_layer
        cmp.w   #M_LAYERNAME,d1
        beq     ask_name
        cmp.w   #M_KEEPPART,d1
        beq     .keeps
        cmp.w   #M_CUT,d1
        beq     .cut
        cmp.w   #M_COPY,d1
        beq     .copy
        cmp.w   #M_PASTE,d1
        beq     .paste
        cmp.w   #M_GROUP,d1
        beq     .group
        cmp.w   #M_UNGROUP,d1
        beq     .apart
        cmp.w   #M_BENT,d1
        blo.s   .notarrow
        cmp.w   #M_HEADNONE,d1
        bls     .arrow
.notarrow:
        moveq   #0,d0
        move.w  d1,d0
        sub.w   #M_LAYER,d0
        cmp.w   #LAYERS,d0
        blo     take_layer
        move.w  d1,d0
        sub.w   #M_HATCH,d0
        cmp.w   #5,d0
        blo     set_hatch
        cmp.w   #M_SHEET,d1
        bhs     .sheet
        cmp.w   #M_SCALE,d1
        bhs     .scale
        cmp.w   #M_GRID,d1
        bhs     .grid
        cmp.w   #M_STYLE,d1
        bhs     .style
        cmp.w   #M_NEW,d1
        beq     menu_new
        cmp.w   #M_OPEN,d1
        beq     menu_open
        cmp.w   #M_SAVE,d1
        beq     menu_save
        cmp.w   #M_SAVEAS,d1
        beq     menu_saveas
        cmp.w   #M_DXF,d1
        beq     .dxf
        cmp.w   #M_UNDO,d1
        beq     undo
        cmp.w   #M_REDO,d1
        beq     redo
        cmp.w   #M_DOUBLE,d1
        beq     double
        cmp.w   #M_DELETE,d1
        beq     delete
        cmp.w   #M_ALL,d1
        beq     all
        cmp.w   #M_WHOLE,d1
        beq     whole
        cmp.w   #M_TOGRID,d1
        beq     flip_grid
        cmp.w   #M_TOPOINTS,d1
        beq     flip_points
        fmove.d closer,fp0
        cmp.w   #M_CLOSER,d1
        beq.s   .zoom
        fmove.d farther,fp0
        cmp.w   #M_FARTHER,d1
        bne     none
.zoom:  clr.w   seen_whole
        bsr     zoom_middle
        bra     redraw
.dxf:   jmp     menu_dxf
.keeps: jmp     ask_part
.cut:   jmp     cut
.copy:  jmp     copy
.paste: jmp     paste
.group: jmp     group
.apart: jmp     ungroup
.arrow: jmp     set_arrow
.kind:  moveq   #0,d0
        move.w  d1,d0
        sub.w   #M_KIND,d0
        jmp     take_kind
.tool:  move.w  d1,d0
        sub.w   #M_TOOL,d0
        bra     take_tool
.style: sub.w   #M_STYLE,d1                     ; the lines to come, and those chosen
        move.w  d1,style
        moveq   #0,d7
        move.l  items,a0
        move.l  count,d6
        bra.s   .next
.item:  tst.w   IT_CHOSEN(a0)
        beq.s   .not
        cmp.b   #T_TEXT,IT_TYPE(a0)             ; (a text has no lines)
        beq.s   .not
        move.b  d1,IT_STYLE(a0)
        moveq   #1,d7
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d6
        bpl.s   .item
        tst.l   d7
        beq.s   .ticked
        bsr     changed
.ticked:
        bsr     ticks
        bra     redraw
.grid:  sub.w   #M_GRID,d1
        ext.l   d1
        lea     grids,a0
        move.l  (a0,d1.l*4),grid
        move.w  #1,stale
        bra.s   .ticked
.scale: sub.w   #M_SCALE,d1                     ; (what is drawn stays as large as it is: the sheet
        ext.l   d1                              ;   holds more of it, or less)
        lea     scales,a0
        moveq   #0,d0
        move.w  (a0,d1.l*2),d0
        move.w  d0,den
        mulu.l  #10*UNIT,d0                     ; (the grid ten millimetres of paper)
        move.l  d0,grid
        jsr     part_scaled
        bra.s   .paper
.sheet: sub.w   #M_SHEET,d1
        move.w  d1,sheet
.paper: move.w  #1,unfit
        bsr     changed
        bra.s   .ticked

; Ticks before what is chosen
ticks:  movem.l d0-d3/a0-a1,-(sp)
        bsr     layer_menu
        lea     menu_tools,a0
        move.l  #M_TOOL,d0
        moveq   #0,d1
        move.w  tool,d1
        moveq   #TOOLS,d2
        bsr     .list
        lea     pop_style,a0
        moveq   #M_STYLE,d0
        move.w  style,d1
        moveq   #4,d2
        bsr     .list
        lea     grids,a1
        moveq   #0,d1
.gri:   move.l  (a1)+,d3
        beq.s   .grid
        cmp.l   grid,d3
        beq.s   .grid
        addq.l  #1,d1
        bra.s   .gri
.grid:  lea     pop_grid,a0
        moveq   #M_GRID,d0
        moveq   #GRIDS,d2
        bsr     .list
        lea     scales,a1
        moveq   #0,d1
.sca:   move.w  (a1)+,d3
        beq.s   .scale
        cmp.w   den,d3
        beq.s   .scale
        addq.l  #1,d1
        bra.s   .sca
.scale: lea     pop_scale,a0
        moveq   #M_SCALE,d0
        moveq   #SCALES,d2
        bsr     .list
        lea     pop_sheet,a0
        moveq   #M_SHEET,d0
        moveq   #0,d1
        move.w  sheet,d1
        moveq   #4,d2
        bsr     .list
        moveq   #M_TOGRID,d0
        tst.w   to_grid
        beq.s   .free
        or.w    #MENU_CHECKED,d0
.free:  move.w  d0,menu_togrid
        moveq   #M_TOPOINTS,d0
        tst.w   to_points
        beq.s   .loose
        or.w    #MENU_CHECKED,d0
.loose: move.w  d0,menu_topoints
        jsr     arrow_ticks
        movem.l (sp)+,d0-d3/a0-a1
        rts
; D2 items from A0, their ids from D0: a tick before number D1
.list:  moveq   #0,d3
.item:  move.w  d0,(a0)
        cmp.l   d3,d1
        bne.s   .not
        or.w    #MENU_CHECKED,(a0)
.not:   addq.l  #6,a0
        addq.w  #1,d0
        addq.l  #1,d3
        cmp.l   d2,d3
        blo.s   .item
        rts

; The fonts, the looks and the sizes a text may have, as a menu: pop_text
text_menu:
        movem.l d0-d3/a0-a2,-(sp)
        lea     pop_text,a2
        moveq   #0,d3
.font:  move.w  #M_FONT,d0
        add.w   d3,d0
        cmp.w   tx_look+2,d3
        bne.s   .id
        or.w    #MENU_CHECKED,d0
.id:    move.w  d0,(a2)+
        move.l  d3,d0
        bsr     fam_label
        move.l  a0,(a2)+
        addq.w  #1,d3
        cmp.w   nfams,d3
        blo.s   .font
        clr.w   (a2)+
        clr.l   (a2)+
        move.w  #M_BOLD,d0
        btst    #0,tx_look+1
        beq.s   .light
        or.w    #MENU_CHECKED,d0
.light: move.w  d0,(a2)+
        move.l  #txt_m_bold,(a2)+
        move.w  #M_ITALIC,d0
        btst    #1,tx_look+1
        beq.s   .upright
        or.w    #MENU_CHECKED,d0
.upright:
        move.w  d0,(a2)+
        move.l  #txt_m_italic,(a2)+
        clr.w   (a2)+
        clr.l   (a2)+
        move.w  #MENU_SUB,(a2)+
        move.l  #menu_sizes,(a2)+
        move.w  #-1,(a2)+
        lea     menu_sizes+4,a2
        lea     text_sizes,a1
        moveq   #0,d3
.size:  move.w  #M_SIZE,d0
        add.w   d3,d0
        move.w  (a1)+,d1
        beq.s   .done
        ext.l   d1
        cmp.l   tx_size,d1
        bne.s   .sid
        or.w    #MENU_CHECKED,d0
.sid:   move.w  d0,(a2)
        addq.l  #6,a2
        addq.w  #1,d3
        bra.s   .size
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts
flip_bold:
        moveq   #1,d2
        bra.s   flip_look
flip_italic:
        moveq   #2,d2
flip_look:
        bsr     about_texts
        beq     nothing
        swap    d2
        move.l  tx_look,d0
        eor.l   d2,d0
        move.l  tx_size,d1
        bra.s   looked
take_font:
        bsr     about_texts
        move.l  tx_look,d0
        move.w  d1,d0
        sub.w   #M_FONT,d0
        move.l  tx_size,d1
        bra.s   looked
take_size:
        bsr     about_texts
        lea     text_sizes,a0
        sub.w   #M_SIZE,d1
        moveq   #0,d0
        move.w  (a0,d1.w*2),d0
        move.l  d0,d1
        move.l  tx_look,d0
looked: bsr     set_look
        bra     redraw

; ── Files ────────────────────────────────────────────────────────────────────

menu_new:
        bsr     thrown_away
        bne     redraw
        bsr     new_doc
        bsr     ticks
        bsr     make_title
        bra     redraw

menu_open:
        bsr     thrown_away
        bne     redraw
        moveq   #FS_OPEN,d0
        moveq   #M_OPEN,d1
        lea     keep,a0
        tst.b   (a0)
        bne.s   .from
        lea     txt_drawings,a0
.from:  lea     kinds_open,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

; Changes that would be lost asked about → Z set if they may be
thrown_away:
        tst.w   modified
        beq.s   .may
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Throw Away, 2 Cancel
        cmp.l   #1,d0
.may:   rts

menu_save:
        bsr     end_text
        lea     keep,a0
        tst.b   (a0)
        beq.s   menu_saveas
        bsr     save_doc
        bra.s   saved
menu_saveas:
        bsr     end_text
        bsr     ask_save_as
        bra     redraw
ask_save_as:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .named
        lea     offered,a0                      ; (opened from a DXF: by its name)
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: moveq   #FS_SAVE,d0
        moveq   #M_SAVEAS,d1
        lea     kinds,a1
        lea     txt_t_save,a2
        bra     fs_start

fs_chosen:
        cmp.w   #M_OPEN,d1
        bne.s   .save
        bsr     load_doc
        bsr     ticks
        bsr     make_title
        bra     redraw
.save:  cmp.w   #M_DXF,d1
        beq.s   .dxf
        jsr     is_dxf                          ; (a name that says it is one)
        bne.s   .own
.dxf:   clr.w   after_save
        jsr     save_dxf
        bra     redraw
.own:   bsr     save_doc
saved:  bne     redraw
        tst.w   after_save
        beq.s   .stay
        clr.w   after_save
        moveq   #APP_CLOSE,d0
        rts
.stay:  bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; The drawing saved at A0, its file from then on → Z set if it was
save_doc:
        bsr     write_doc
        bne.s   .not
        movem.l a0-a1,-(sp)
        lea     keep,a1
        cmp.l   a0,a1
        beq.s   .same
        bsr     append
.same:  clr.w   modified
        clr.b   offered
        move.l  #txt_saved,msg
        movem.l (sp)+,a0-a1
        cmp.w   d0,d0
.not:   rts

; The drawing in the file A0 → Z set if it was written. Version 1, unless there is something in it that
; needs a tail: a text, a layer, a hatched part, a group (2); 3 with an arrow, or a text in a box's middle
write_doc:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a6
        bsr     tail_size                       ; → D5 the tail's bytes, 0 none
        move.l  count,d4
        lsl.l   #5,d4
        add.l   #DOC_HEAD,d4
        move.l  d4,d1
        add.l   d5,d1
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d6                           ; D6 where it is made
        beq     .none
        move.l  d6,a1
        move.l  #"N68D",(a1)+
        move.w  #1,(a1)+
        tst.l   d5
        beq.s   .first
        move.w  #2,-2(a1)
        jsr     newer
        beq.s   .first
        move.w  #3,-2(a1)
.first: move.w  sheet,(a1)+
        move.w  den,(a1)+
        move.w  base_kind,(a1)+
        move.l  grid,(a1)+
        move.l  count,(a1)+
        move.l  d5,(a1)+
        move.l  base_x,(a1)+
        move.l  base_y,(a1)+
        move.l  items,a0
        move.l  a1,a4                           ; A4 the items there
        move.l  count,d0
        lsl.l   #3,d0
        bra.s   .inext
.icopy: move.l  (a0)+,(a1)+
.inext: subq.l  #1,d0
        bpl.s   .icopy
        move.l  a4,a0
        move.l  count,d0
        bra.s   .cnext
.chosen:
        clr.w   IT_CHOSEN(a0)                   ; (what is chosen is not the file's business)
        lea     IT_SIZE(a0),a0
.cnext: subq.l  #1,d0
        bpl.s   .chosen
        tst.l   d5
        beq.s   .made
        bsr     put_tail
.made:  move.l  a6,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        add.l   d5,d4
        btst    #0,d4                           ; its picture after it, on an even place
        beq.s   .even
        move.l  d6,a0
        clr.b   (a0,d4.l)
.even:  moveq   #0,d0
        move.l  doc_stamp,d1
        jsr     make_picture
        beq.s   .alone
        move.l  a0,a5                           ; A5 it, D5 its bytes
        move.l  d0,d5
        addq.l  #1,d4
        and.b   #$FE,d4
        bra.s   .write
.alone: sub.l   a5,a5
.write: move.l  d3,d1
        move.l  d6,a0
        move.l  d4,d2
        rom     ROM_WRITE
        sub.l   d4,d0                           ; D7 0: all of it is there
        move.l  d0,d7
        move.l  a5,d0
        beq.s   .close
        move.l  d3,d1
        move.l  a5,a0
        move.l  d5,d2
        rom     ROM_WRITE
        sub.l   d5,d0
        or.l    d0,d7
        move.l  a5,a0
        rom     ROM_MEMFREE
.close: move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0
        bmi.s   .fail
        tst.l   d7
        beq.s   .free
.fail:  moveq   #1,d7
.free:  move.l  d6,a0
        rom     ROM_MEMFREE
        tst.l   d7
        beq.s   .done
.none:  move.l  #txt_notsaved,msg
        moveq   #1,d7
.done:  movem.l (sp)+,d1-d7/a0-a6               ; (the flags kept)
        rts

; How long the tail is → D5: 0 if nothing in the drawing needs one
tail_size:
        movem.l d0-d4/a0-a3,-(sp)
        moveq   #0,d5
        moveq   #0,d4                           ; D4 is anything of version 2 here?
        lea     layer_flags,a0
        moveq   #LAYERS-1,d0
.flag:  or.w    (a0)+,d4
        dbf     d0,.flag
        or.w    cur_layer,d4
        lea     txt_layer_names,a0
        lea     layer_names,a1
        moveq   #LAYERS-1,d1
.name:  move.l  a1,a2
.same:  move.b  (a2)+,d0
        cmp.b   (a0)+,d0
        bne.s   .named
        tst.b   d0
        bne.s   .same
        lea     LAYER_NAME(a1),a1
        dbf     d1,.name
        bra.s   .items
.named: moveq   #1,d4
.items: move.l  items,a2
        move.l  count,d3
        bra.s   .next
.item:  tst.l   IT_LAYER(a2)
        beq.s   .plain
        moveq   #1,d4
.plain: cmp.b   #T_TEXT,IT_TYPE(a2)
        blo.s   .not
        moveq   #1,d4
        cmp.b   #T_TEXT,IT_TYPE(a2)             ; (a radius or an angle: of version 2, but no letters)
        bne.s   .not
        bsr     earlier_text                    ; (the same letters as one before: once in the file)
        bne.s   .not
        move.l  a2,a0
        bsr     text_at
.letter:
        addq.l  #1,d5
        tst.b   (a0)+
        bne.s   .letter
.not:   lea     IT_SIZE(a2),a2
.next:  subq.l  #1,d3
        bpl.s   .item
        tst.l   d4
        beq.s   .none
        bsr.s   used_fams
        mulu.w  #FAM_NAME,d0
        add.l   d0,d5
        add.l   #TAIL_HEAD,d5
        bra.s   .done
.none:  moveq   #0,d5
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; How many of the fonts a file names → D0: those up to the last its texts are in, one at least
used_fams:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        move.l  items,a0
        move.l  count,d1
        bra.s   .next
.item:  cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .not
        cmp.w   IT_Y3+2(a0),d0
        bhs.s   .not
        move.w  IT_Y3+2(a0),d0
.not:   lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d1
        bpl.s   .item
        addq.w  #1,d0
        movem.l (sp)+,d1/a0
        rts

; Has an item before A2 the same letters? → Z clear, A3 the first that has
earlier_text:
        move.l  d0,-(sp)
        move.l  IT_X3(a2),d0
        move.l  items,a3
.item:  cmp.l   a2,a3
        beq.s   .none
        cmp.b   #T_TEXT,IT_TYPE(a3)
        bne.s   .next
        cmp.l   IT_X3(a3),d0
        beq.s   .found
.next:  lea     IT_SIZE(a3),a3
        bra.s   .item
.found: moveq   #1,d0
        movem.l (sp)+,d0
        rts
.none:  moveq   #0,d0
        movem.l (sp)+,d0
        rts

; The tail put at A1, and where its letters are into the texts among the items A4 made ready
put_tail:
        movem.l d0-d3/a0-a5,-(sp)
        moveq   #0,d1
.layer: lea     layer_flags,a0
        move.w  (a0,d1.l*2),(a1)+
        move.l  d1,d0
        bsr     layer_name
        moveq   #LAYER_NAME-1,d0
.lname: move.b  (a0)+,(a1)+
        dbf     d0,.lname
        addq.l  #1,d1
        cmp.l   #LAYERS,d1
        blo.s   .layer
        move.w  cur_layer,(a1)+
        bsr     used_fams
        move.w  d0,(a1)+
        mulu.w  #FAM_NAME,d0
        lea     fams,a0
        bra.s   .fnext
.font:  move.b  (a0)+,(a1)+
.fnext: dbf     d0,.font
        moveq   #0,d2                           ; D2 the letters so far
        move.l  items,a2
        move.l  a4,a5
        move.l  count,d3
        bra.s   .next
.item:  cmp.b   #T_TEXT,IT_TYPE(a2)
        bne.s   .not
        bsr     earlier_text
        beq.s   .new
        move.l  a3,d0                           ; (as the one before it)
        sub.l   items,d0
        move.l  IT_X3(a4,d0.l),IT_X3(a5)
        bra.s   .not
.new:   move.l  d2,IT_X3(a5)
        move.l  a2,a0
        bsr     text_at
.letter:
        addq.l  #1,d2
        move.b  (a0)+,(a1)+
        bne.s   .letter
.not:   lea     IT_SIZE(a2),a2
        lea     IT_SIZE(a5),a5
.next:  subq.l  #1,d3
        bpl.s   .item
        movem.l (sp)+,d0-d3/a0-a5
        rts

; The drawing A0 opened in place of what there was → Z set if it was (else said, all as before): read,
; looked through, and only then taken
LOAD_MAX        equ     (DOC_MAX+TAIL_HEAD+(NFONTS*FAM_NAME)+TEXTS_MAX)
load_doc:
        jsr     is_dxf
        bne.s   .own
        jmp     load_dxf
.own:   movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a3
        bsr     read_doc
        bne     .not
        move.l  a1,d5
        move.w  6(a1),sheet                     ; taken
        move.w  8(a1),den
        move.w  10(a1),base_kind
        move.l  12(a1),grid
        move.l  24(a1),base_x
        move.l  28(a1),base_y
        move.l  d1,count
        clr.l   texts_n
        bsr     new_layers
        tst.l   d7
        beq.s   .plain
        bsr     take_tail
.plain: lea     DOC_HEAD(a1),a0
        move.l  items,a2
        lsl.l   #3,d1
        bra.s   .cnext
.copy:  move.l  (a0)+,(a2)+
.cnext: subq.l  #1,d1
        bpl.s   .copy
        move.l  a3,a0
        lea     keep,a1
        cmp.l   a0,a1
        beq.s   .path
        bsr     append
.path:  clr.w   modified
        clr.b   offered
        clr.l   msg
        bsr     fresh
        move.l  d5,a0
        rom     ROM_MEMFREE
        movem.l (sp)+,d0-d7/a0-a6
        cmp.w   d0,d0
        rts
.not:   move.l  #txt_notdrawing,msg
        bsr     beep
        movem.l (sp)+,d0-d7/a0-a6
        move.w  #0,ccr
        rts

; The file A0 read and looked through → Z set if it is a drawing: A1 its bytes (to be freed), D1 its items
; (none chosen), D7 its tail's bytes and A4 the tail (0 none), D6 its letters' bytes and A5 them
read_doc:
        movem.l d0/d2-d5/a0/a2-a3,-(sp)
        move.l  a0,a3
        move.l  #LOAD_MAX+8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d5
        beq     .not
        move.l  d5,a1
        move.l  #LOAD_MAX+6,d1                  ; (its picture need not all be read)
        move.l  a3,a0
        rom     ROM_LOAD
        move.l  d5,a1
        cmp.l   #DOC_HEAD,d0
        blt     .wrong
        cmp.l   #"N68D",(a1)
        bne     .wrong
        moveq   #0,d7                           ; D7 its tail's bytes, A4 the tail
        sub.l   a4,a4
        cmp.w   #1,4(a1)
        beq.s   .known
        cmp.w   #3,4(a1)
        bhi     .wrong
        tst.w   4(a1)
        beq     .wrong
        move.l  20(a1),d7
        cmp.l   #TAIL_HEAD,d7
        blo     .wrong
        cmp.l   #LOAD_MAX,d7
        bhi     .wrong
.known: cmp.w   #4,6(a1)                        ; the sheet
        bhs     .wrong
        move.w  8(a1),d1
        beq     .wrong
        cmp.w   #1000,d1
        bhi     .wrong
        move.l  12(a1),d1                       ; the grid
        beq     .wrong
        cmp.l   #1000000,d1
        bhi     .wrong
        cmp.w   #1,10(a1)
        bhi     .wrong
        movem.l 24(a1),d1-d2                    ; where a part is held
        add.l   #100000000,d1
        cmp.l   #200000000,d1
        bhi     .wrong
        add.l   #100000000,d2
        cmp.l   #200000000,d2
        bhi     .wrong
        move.l  16(a1),d1                       ; as many items as there are bytes for
        cmp.l   #ITEMS_MAX,d1
        bhi     .wrong
        move.l  d1,d2
        lsl.l   #5,d2
        add.l   #DOC_HEAD,d2
        move.l  d2,d3
        add.l   d7,d3
        cmp.l   d0,d3
        beq.s   .long
        bhi     .wrong
        addq.l  #1,d3                           ; more: only its picture
        and.b   #$FE,d3
        move.l  d3,d4
        addq.l  #4,d4
        cmp.l   d0,d4
        bhi     .wrong
        cmp.l   #"N68V",(a1,d3.l)
        bne     .wrong
.long:
        moveq   #0,d6                           ; D6 the letters' bytes, A5 them
        tst.l   d7
        beq.s   .looked
        lea     (a1,d2.l),a4
        bsr     .tail
        bne     .wrong
.looked:
        lea     DOC_HEAD(a1),a0
        move.l  d1,d2
        bra     .next
.item:  move.b  IT_TYPE(a0),d3
        beq     .wrong
        cmp.b   #T_ARROW,d3
        bhi     .wrong
        bne.s   .notarrow
        cmp.l   #AR_ALL,IT_Y3(a0)
        bhi     .wrong
.notarrow:
        cmp.b   #T_TEXT,d3
        bne.s   .shape
        tst.l   d7                              ; (a text only where there are letters)
        beq     .wrong
        move.l  IT_X3(a0),d4
        cmp.l   d6,d4
        bhs     .wrong
        move.l  IT_X2(a0),d4
        ble     .wrong
        cmp.l   #20000,d4
        bhi     .wrong
        cmp.w   #3,IT_Y3(a0)
        bhi     .wrong
        move.w  IT_Y3+2(a0),d4
        cmp.w   TAIL_FONTS(a4),d4
        bhs     .wrong
.shape: tst.l   d7
        bne.s   .layered
        clr.l   IT_LAYER(a0)
.layered:
        cmp.b   #LAYERS,IT_LAYER(a0)
        bhs     .wrong
        cmp.b   #4,IT_PATTERN(a0)
        bhi     .wrong
        cmp.b   #S_CENTRE,IT_STYLE(a0)
        bls.s   .styled
        jsr     middle_text
        bne     .wrong
.styled:
        clr.w   IT_CHOSEN(a0)
        lea     IT_X1(a0),a2                    ; a kilometre each way at most
        moveq   #5-1,d4
.place: move.l  (a2)+,d3
        add.l   #100000000,d3
        cmp.l   #200000000,d3
        bhi     .wrong
        dbf     d4,.place
        cmp.b   #T_TEXT,IT_TYPE(a0)
        beq.s   .fine
        move.l  (a2)+,d3
        add.l   #100000000,d3
        cmp.l   #200000000,d3
        bhi     .wrong
        cmp.b   #T_CIRCLE,IT_TYPE(a0)
        bne.s   .fine
        tst.l   IT_X2(a0)
        ble     .wrong
.fine:  lea     IT_SIZE(a0),a0
.next:  subq.l  #1,d2
        bpl     .item
        movem.l (sp)+,d0/d2-d5/a0/a2-a3
        cmp.w   d0,d0
        rts
.wrong: move.l  d5,a0
        rom     ROM_MEMFREE
.not:   movem.l (sp)+,d0/d2-d5/a0/a2-a3
        move.w  #0,ccr
        rts

; The tail A4, D7 bytes, looked through → Z set if it is good, D6 its letters' bytes, A5 them
.tail:  move.l  a4,a5
        moveq   #LAYERS-1,d3
.layer: cmp.w   #LF_HIDDEN|LF_LOCKED,(a5)+
        bhi     .bad
        tst.b   (a5)
        beq     .bad
        moveq   #LAYER_NAME-1,d4
        bsr     .ends
        bne     .bad
        dbf     d3,.layer
        cmp.w   #LAYERS,(a5)+
        bhs     .bad
        moveq   #0,d3
        move.w  (a5)+,d3
        beq     .bad
        cmp.w   #NFONTS,d3
        bhi     .bad
        move.l  d3,d4
        mulu.w  #FAM_NAME,d4
        move.l  d7,d6
        sub.l   #TAIL_HEAD,d6
        sub.l   d4,d6
        bmi     .bad
        cmp.l   #TEXTS_MAX,d6
        bhi     .bad
        subq.w  #1,d3
.font:  tst.b   (a5)
        beq     .bad
        moveq   #FAM_NAME-1,d4
        bsr     .ends
        bne     .bad
        dbf     d3,.font
        tst.l   d6                              ; the last letter's end is there
        beq.s   .good
        tst.b   -1(a5,d6.l)
        bne     .bad
.good:  moveq   #0,d3
        rts
.bad:   moveq   #1,d3
        rts
; A name of D4 + 1 bytes at A5: does it end within them (without a folder's /)? → Z set; A5 after it
.ends:  movem.l d3/a0,-(sp)
        move.l  a5,a0
        lea     1(a5,d4.w),a5
.byte:  move.b  (a0)+,d3
        beq.s   .ended
        cmp.b   #'/',d3
        beq.s   .slash
        dbf     d4,.byte
.slash: moveq   #1,d3
.ended: movem.l (sp)+,d3/a0
        rts

; The tail's (A4) layers, fonts and letters taken
take_tail:
        movem.l d0-d2/a0-a5,-(sp)
        move.l  a4,a2
        lea     layer_flags,a0
        lea     layer_names,a3
        moveq   #LAYERS-1,d0
.tlayer:
        move.w  (a2)+,(a0)+
        moveq   #LAYER_NAME-1,d2
.tname: move.b  (a2)+,(a3)+
        dbf     d2,.tname
        dbf     d0,.tlayer
        move.w  (a2)+,cur_layer
        bsr     take_fonts
        move.l  texts,a0                        ; its letters
        move.l  d6,texts_n
        move.l  d6,d0
        bra.s   .lnext
.lcopy: move.b  (a5)+,(a0)+
.lnext: subq.l  #1,d0
        bpl.s   .lcopy
        movem.l (sp)+,d0-d2/a0-a5
        rts

; The texts' fonts (at A1 + DOC_HEAD, D1 items; A4 the tail) numbered as here
take_fonts:
        movem.l d0-d1/d3/a0/a2-a3,-(sp)
        lea     TAIL_FONTS(a4),a2
        move.w  (a2)+,d3
        lea     line,a3                         ; line: each of its fonts, the number here
        subq.w  #1,d3
.tfont: move.l  a2,a0
        bsr     add_fam
        move.w  d0,(a3)+
        lea     FAM_NAME(a2),a2
        dbf     d3,.tfont
        lea     DOC_HEAD(a1),a0
        lea     line,a3
        bra.s   .tnext
.titem: cmp.b   #T_TEXT,IT_TYPE(a0)
        bne.s   .tnot
        moveq   #0,d0
        move.w  IT_Y3+2(a0),d0
        move.w  (a3,d0.l*2),IT_Y3+2(a0)
.tnot:  lea     IT_SIZE(a0),a0
.tnext: subq.l  #1,d1
        bpl.s   .titem
        movem.l (sp)+,d0-d1/d3/a0/a2-a3
        rts

; ── Small things ─────────────────────────────────────────────────────────────

; Its window's title: the file's name, a star before it when it is changed; title_plain without the
; star and its ending, for the box on the sheet
make_title:
        movem.l d0/a0-a3,-(sp)
        lea     keep,a0
        tst.b   (a0)
        bne.s   .its
        lea     offered,a0
.its:
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.found: lea     title,a1
        tst.b   (a2)
        bne.s   .named
        clr.b   title_plain
        lea     txt_title,a2
        bra.s   .whole
.named: move.l  a2,a0
        lea     title_plain,a3
        moveq   #40,d0
.plain: move.b  (a0)+,(a3)+
        dbeq    d0,.plain
        clr.b   (a3)
        lea     title_plain,a0
.dot:   move.b  (a0)+,d0
        beq.s   .whole
        cmp.b   #'.',d0
        bne.s   .dot
        clr.b   -1(a0)
.whole: tst.w   modified
        beq.s   .put
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
.put:   moveq   #58,d0
.copy:  move.b  (a2)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        movem.l (sp)+,d0/a0-a3
        rts

; The text A0 after A1, which is left at its end
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; The number D0 at A1
put_num:
        movem.l d0-d2,-(sp)
        moveq   #0,d2
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(sp)
        addq.w  #1,d2
        tst.l   d0
        bne.s   .digit
.put:   move.b  (sp)+,(a1)+
        subq.w  #1,d2
        bne.s   .put
        movem.l (sp)+,d0-d2
        rts

; D0 hundredths at A1, as few digits as it needs: 120, 84.85, -2.5
put_mm:
put_hundredths:
        movem.l d0-d1,-(sp)
        tst.l   d0
        bpl.s   .pos
        neg.l   d0
        move.b  #'-',(a1)+
.pos:   divul.l #100,d1:d0
        bsr     put_num
        tst.l   d1
        beq.s   .done
        move.b  #'.',(a1)+
        divu.w  #10,d1
        add.b   #'0',d1
        move.b  d1,(a1)+
        swap    d1
        tst.w   d1
        beq.s   .done
        add.b   #'0',d1
        move.b  d1,(a1)+
.done:  movem.l (sp)+,d0-d1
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

        include "draft_lines.i"
        include "draft_text.i"
        include "draft_edit.i"
        include "draft_cut.i"
        include "draft_parts.i"
        include "draft_print.i"
        include "../printout.s"
; (files.s goes on to the app's events at fs_app: here, as they are too far for a branch)
fs_app: pea     app_event
        rts
        include "../files.s"
        include "draft_picture.i"
        include "draft_join.i"
        include "draft_dxf.i"
        include "draft_dxfout.i"
        include "../vector.s"

        data
        even

menu:   dc.l    txt_title
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    M_DXF
        dc.l    txt_m_dxf
        dc.w    0
        dc.l    0
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    M_PRINTFIT
        dc.l    txt_m_printfit
        dc.w    MENU_MORE
        dc.l    txt_m_edit
        dc.w    M_UNDO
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
        dc.w    M_DOUBLE
        dc.l    txt_m_double
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    M_ALL
        dc.l    txt_m_all
        dc.w    0
        dc.l    0
        dc.w    M_GROUP
        dc.l    txt_m_group
        dc.w    M_UNGROUP
        dc.l    txt_m_ungroup
        dc.w    0
        dc.l    0
        dc.w    M_MIRRORX
        dc.l    txt_m_mirrorx
        dc.w    M_MIRRORY
        dc.l    txt_m_mirrory
        dc.w    M_QUARTER
        dc.l    txt_m_quarter
        dc.w    M_TURN
        dc.l    txt_m_turn
        dc.w    M_ROUND
        dc.l    txt_m_round
        dc.w    MENU_SUB
        dc.l    menu_hatch
        dc.w    MENU_MORE
        dc.l    txt_m_tools
menu_tools:
        dc.w    M_TOOL
        dc.l    txt_m_choose
        dc.w    M_TOOL+1
        dc.l    txt_m_line
        dc.w    M_TOOL+2
        dc.l    txt_m_rect
        dc.w    M_TOOL+3
        dc.l    txt_m_circle
        dc.w    M_TOOL+4
        dc.l    txt_m_arc
        dc.w    M_TOOL+5
        dc.l    txt_m_dim
        dc.w    M_TOOL+6
        dc.l    txt_m_text
        dc.w    M_TOOL+T_RADIUS
        dc.l    txt_m_radius
        dc.w    M_TOOL+T_ANGLE
        dc.l    txt_m_angle
        dc.w    M_TOOL+T_ARROW
        dc.l    txt_m_arrow
        dc.w    M_TOOL+T_TRIM
        dc.l    txt_m_trim
        dc.w    M_TOOL+T_PARALLEL
        dc.l    txt_m_parallel
        dc.w    M_TOOL+T_PART
        dc.l    txt_m_part
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    menu_arrows
        dc.w    M_KEEPPART
        dc.l    txt_m_keep
        dc.w    MENU_MORE
        dc.l    txt_m_view
        dc.w    M_CLOSER
        dc.l    txt_m_closer
        dc.w    M_FARTHER
        dc.l    txt_m_farther
        dc.w    M_WHOLE
        dc.l    txt_m_whole
        dc.w    0
        dc.l    0
menu_togrid:
        dc.w    M_TOGRID
        dc.l    txt_m_togrid
menu_topoints:
        dc.w    M_TOPOINTS
        dc.l    txt_m_topoints
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB
        dc.l    menu_layers
        dc.w    -1

menu_hatch:
        dc.l    txt_m_hatch
        dc.w    M_HATCH+1
        dc.l    txt_ha_up
        dc.w    M_HATCH+2
        dc.l    txt_ha_down
        dc.w    M_HATCH+3
        dc.l    txt_ha_cross
        dc.w    M_HATCH+4
        dc.l    txt_ha_close
        dc.w    0
        dc.l    0
        dc.w    M_HATCH
        dc.l    txt_ha_none
        dc.w    -1
menu_arrows:                                    ; (as arrow_ticks makes them)
        dc.l    txt_m_arrows
        dc.w    M_BENT
        dc.l    txt_ar_bent
        dc.w    M_STRAIGHT
        dc.l    txt_ar_straight
        dc.w    0
        dc.l    0
        dc.w    M_HEADEND
        dc.l    txt_ar_end
        dc.w    M_HEADBOTH
        dc.l    txt_ar_both
        dc.w    M_HEADNONE
        dc.l    txt_ar_none
        dc.w    -1
menu_layers:                                    ; (the first eight as layer_menu makes them)
        dc.l    txt_m_layers
pop_layer:
        dcb.w   LAYERS*3,0
        dc.w    0
        dc.l    0
        dc.w    M_HIDE
        dc.l    txt_l_hide
        dc.w    M_ONLY
        dc.l    txt_l_only
        dc.w    M_SHOWALL
        dc.l    txt_l_all
pop_lock:
        dc.w    M_LOCK
        dc.l    txt_l_lock
        dc.w    M_LAYERNAME
        dc.l    txt_l_name
        dc.w    -1
menu_sizes:
        dc.l    txt_m_size
        dc.w    M_SIZE
        dc.l    txt_z1
        dc.w    M_SIZE+1
        dc.l    txt_z2
        dc.w    M_SIZE+2
        dc.l    txt_z3
        dc.w    M_SIZE+3
        dc.l    txt_z4
        dc.w    M_SIZE+4
        dc.l    txt_z5
        dc.w    M_SIZE+5
        dc.l    txt_z6
        dc.w    M_SIZE+6
        dc.l    txt_z7
        dc.w    M_SIZE+7
        dc.l    txt_z8
        dc.w    M_SIZE+8
        dc.l    txt_z9
        dc.w    M_SIZE+9
        dc.l    txt_z10
        dc.w    -1

pop_style:
        dc.w    M_STYLE
        dc.l    txt_thick
        dc.w    M_STYLE+1
        dc.l    txt_thin
        dc.w    M_STYLE+2
        dc.l    txt_dashed
        dc.w    M_STYLE+3
        dc.l    txt_centre
        dc.w    -1
GRIDS           equ     14
pop_grid:
        dc.w    M_GRID
        dc.l    txt_g1
        dc.w    M_GRID+1
        dc.l    txt_g2
        dc.w    M_GRID+2
        dc.l    txt_g3
        dc.w    M_GRID+3
        dc.l    txt_g4
        dc.w    M_GRID+4
        dc.l    txt_g5
        dc.w    M_GRID+5
        dc.l    txt_g6
        dc.w    M_GRID+6
        dc.l    txt_g7
        dc.w    M_GRID+7
        dc.l    txt_g8
        dc.w    M_GRID+8
        dc.l    txt_g9
        dc.w    M_GRID+9
        dc.l    txt_g10
        dc.w    M_GRID+10
        dc.l    txt_g11
        dc.w    M_GRID+11
        dc.l    txt_g12
        dc.w    M_GRID+12
        dc.l    txt_g13
        dc.w    M_GRID+13
        dc.l    txt_g14
        dc.w    -1
SCALES          equ     10
pop_scale:
        dc.w    M_SCALE
        dc.l    txt_s1
        dc.w    M_SCALE+1
        dc.l    txt_s2
        dc.w    M_SCALE+2
        dc.l    txt_s5
        dc.w    M_SCALE+3
        dc.l    txt_s10
        dc.w    M_SCALE+4
        dc.l    txt_s20
        dc.w    M_SCALE+5
        dc.l    txt_s50
        dc.w    M_SCALE+6
        dc.l    txt_s100
        dc.w    M_SCALE+7
        dc.l    txt_s200
        dc.w    M_SCALE+8
        dc.l    txt_s500
        dc.w    M_SCALE+9
        dc.l    txt_s1000
        dc.w    -1
pop_sheet:
        dc.w    M_SHEET
        dc.l    txt_a4l
        dc.w    M_SHEET+1
        dc.l    txt_a4p
        dc.w    M_SHEET+2
        dc.l    txt_a3l
        dc.w    M_SHEET+3
        dc.l    txt_a3p
        dc.w    -1

        even
grids:  dc.l    50,100,200,500,1000,2000,5000,10000,20000,50000,100000,200000,500000,1000000,0
scales: dc.w    1,2,5,10,20,50,100,200,500,1000,0
text_sizes:
        dc.w    70,80,100,120,140,180,240,360,480,720,0
sheets: dc.w    297,210,210,297,420,297,297,420
ruler_steps:
        dc.l    100,200,500,1000,2000,5000,10000,20000,50000,100000,200000,500000,1000000,2000000,5000000,0
style_names:
        dc.l    txt_thick,txt_thin,txt_dashed,txt_centre
sheet_names:
        dc.l    txt_b_a4l,txt_b_a4p,txt_b_a3l,txt_b_a3p
type_names:
        dc.l    txt_i_line,txt_i_rect,txt_i_circle,txt_i_arc,txt_i_dim,txt_i_text,txt_i_radius,txt_i_angle
        dc.l    txt_i_arrow
hints:  dc.l    txt_h_choose,txt_h_choose,txt_h_choose
        dc.l    txt_h_line,txt_h_line2,txt_h_line2
        dc.l    txt_h_rect,txt_h_rect2,txt_h_rect2
        dc.l    txt_h_circle,txt_h_circle2,txt_h_circle2
        dc.l    txt_h_arc,txt_h_arc2,txt_h_arc3
        dc.l    txt_h_dim,txt_h_dim2,txt_h_dim3
        dc.l    txt_h_text,txt_h_text2,txt_h_text2
        dc.l    txt_h_radius,txt_h_radius2,txt_h_radius2
        dc.l    txt_h_angle,txt_h_angle2,txt_h_angle3
        dc.l    txt_h_arrow,txt_h_arrow2,txt_h_arrow2
        dc.l    txt_h_trim,txt_h_trim,txt_h_trim
        dc.l    txt_h_beside,txt_h_beside2,txt_h_beside2
        dc.l    txt_h_parts,txt_h_part,txt_h_part
        dc.l    txt_h_hold,txt_h_hold,txt_h_hold
sign_names:
        dc.l    txt_n_end,txt_n_middle,txt_n_centre,txt_n_cross,txt_n_quarter
signs:  dc.l    sign_end,sign_middle,sign_centre,sign_cross,sign_quarter

; numbers for the FPU (whole ones with a point: rmac)
        even
zero:           dc.d    0.0
tiny:           dc.d    0.000001
one:            dc.d    1.0
two:            dc.d    2.0
three:          dc.d    3.0
half:           dc.d    0.5
pi:             dc.d    3.14159265358979
half_pi:        dc.d    1.5707963267949
two_pi:         dc.d    6.28318530717959
c65536:         dc.d    65536.0
c_round:        dc.d    0.8                     ; (eight times a tenth of a pixel)
c_flat:         dc.d    1000000000.0
c_curve:        dc.d    3.0                     ; (a letter 25 pixels high: its curves in three lines)
c_curves:       dc.d    10.0
c_quarter:      dc.d    0.25
c_eighth:       dc.d    0.125
c_sixteen:      dc.d    16.0
c_point:        dc.d    0.0000352777777777778   ; (a tenth of a point in millimetres, a thousandth of it)
c_unit:         dc.d    0.00352777777777778     ; (… in hundredths of them)
c_100000:       dc.d    100000.0
c_middle:       dc.d    358.0
c_capital:      dc.d    716.0
c_near:         dc.d    2.9
c_ground:       dc.d    3.4
c_inch:         dc.d    2540.0
c_root:         dc.d    0.707106781186548
c_hair:         dc.d    0.075
c_half4:        dc.d    0.4
c_far:          dc.d    100000000.0
c_gap:          dc.d    1.5
c_arrow:        dc.d    7.0
c_short:        dc.d    2.6
c_sixth:        dc.d    0.17
c_thin:         dc.d    0.5
c_sign:         dc.d    0.8
c_dash:         dc.d    1.4
c_grid:         dc.d    5.0
c_read:         dc.d    0.85
c_ruler:        dc.d    42.0
c_reach:        dc.d    30.0
c_degrees:      dc.d    572.957795130823
c_radians:      dc.d    5729.57795130823
c_huge:         dc.d    1000000000000.0
c_parallel:     dc.d    0.00001                 ; (two ways so nearly one: they never meet)
c_meet:         dc.d    3.0                     ; (so near an end is at it, in hundredths of a millimetre)
c_touch:        dc.d    1.5                     ; (so near a circle touches it)
c_tries:        dc.d    66.0
c_eight100:     dc.d    800.0
c_least:        dc.d    20.0
c_dozen:        dc.d    12.0
c_forty:        dc.d    40.0
c_picw:         dc.d    40.0                    ; (a part's picture, a little free round it)
c_pich:         dc.d    26.0
c_third:        dc.d    0.333333333333333
closer:         dc.d    1.25
farther:        dc.d    0.8
wheel_in:       dc.d    1.15
wheel_out:      dc.d    0.869565217391304
zoom_min:       dc.d    0.00005
zoom_max:       dc.d    1.0
widths:         dc.d    0.25,0.125,0.125,0.125  ; half a line's width on paper, in millimetres …
least:          dc.d    0.8,0.5,0.5,0.5         ; … and in pixels at least
dashed:         dc.d    3.0,1.5,3.0,1.5
centred:        dc.d    8.0,1.5,1.5,1.5
dashes:         dc.l    0,0,dashed,centred

; by how much of a pixel is covered (0 leaves it as it is): black, blue, the frame's grey; over
; others: chosen, begun, and the signs
ramp_ink:       dc.b    255,255,220,219,219,184,184,183,148,148,148,147,112,112,112,76,76
ramp_blue:      dc.b    255,255,225,220,220,190,190,185,154,154,154,149,119,119,119,84,84
ramp_frame:     dc.b    255,255,255,220,219,219,219,219,184,184,184,184,183,148,148,148,148
ramp_accent:    dc.b    0,0,0,0,0,249,249,248,243,243,243,242,242,237,237,236,236
ramp_ghost:     dc.b    0,0,0,0,0,190,190,190,160,155,155,155,125,125,125,90,90
ramp_mark:      dc.b    0,0,0,0,0,245,244,244,209,209,209,209,204,204,204,199,199

; the layers' colours, by how much of a pixel is covered (0 leaves it): the first is ramp_ink
layer_ramps:
                dc.b    255,255,220,219,219,184,184,183,148,148,148,147,112,112,112,76,76
                dc.b    255,255,250,249,249,249,244,243,213,208,208,207,207,202,202,202,196 ; Red
                dc.b    255,255,225,220,220,220,190,185,184,154,154,149,149,119,119,114,84 ; Blue
                dc.b    255,255,225,224,219,189,189,189,158,158,153,153,122,122,122,92,92 ; Green
                dc.b    255,255,255,249,249,249,248,248,248,243,243,242,242,242,211,206,206 ; Orange
                dc.b    255,255,250,250,220,220,215,214,214,214,209,179,179,174,174,174,174 ; Violet
                dc.b    255,255,225,225,220,189,189,189,159,159,159,154,124,124,124,93,93 ; Turquoise
                dc.b    255,255,255,220,219,219,219,219,219,184,184,183,183,183,183,148,148 ; Grey

; the signs' lines from the point, each x, y, x, y; 127 the end
sign_end:       dc.b    -4,-4,4,-4, 4,-4,4,4, 4,4,-4,4, -4,4,-4,-4, 127
sign_middle:    dc.b    -5,4,5,4, 5,4,0,-5, 0,-5,-5,4, 127
sign_centre:    dc.b    -2,-5,2,-5, 2,-5,5,-2, 5,-2,5,2, 5,2,2,5, 2,5,-2,5, -2,5,-5,2, -5,2,-5,-2, -5,-2,-2,-5, 127
sign_cross:     dc.b    -5,-5,5,5, -5,5,5,-5, 127
sign_quarter:   dc.b    0,-5,5,0, 5,0,0,5, 0,5,-5,0, -5,0,0,-5, 127

tool_keys:      dc.b    "vlrcadtunwxob"
fonts_folder:   dc.b    "/system/fonts",0
txt_n68o:       dc.b    ".n68o",0
txt_bold_end:   dc.b    "_bold",0
txt_sans:       dc.b    "sans",0
txt_serif:      dc.b    "serif",0
txt_sans_n:     dc.b    "Sans",0
txt_serif_n:    dc.b    "Serif",0
txt_layer_names: dc.b   "Drawing",0,"Red",0,"Blue",0,"Green",0,"Orange",0,"Violet",0,"Turquoise",0,"Grey",0
kinds_app:      dc.b    "n68d",0,"dxf",0,0
kinds:          dc.b    ".n68d",0,0
kinds_open:     dc.b    ".n68d",0,".dxf",0,0
kept_path:      dc.b    "/system/draft.kept",0
txt_title:      dc.b    "Draft",0
txt_drawings:   dc.b    "/examples/drawings/",0
txt_untitled:   dc.b    "/drawing.n68d",0
txt_t_open:     dc.b    "Open a Drawing",0
txt_t_save:     dc.b    "Save the Drawing As",0
txt_ask:        dc.b    "Save the changes to this drawing?",0
txt_ask_buttons: dc.b   "Save|Don't Save|Cancel",0
txt_asknew:     dc.b    "The changes to this drawing are not saved.",0
txt_asknew_buttons: dc.b "Throw Away|Cancel",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "It could not be saved",0
txt_notdrawing: dc.b    "That is not a drawing, or it is damaged",0
txt_full:       dc.b    "No more: a drawing has at most 16000 lines and shapes",0
txt_noround:    dc.b    "Choose two lines that meet, or one rectangle, and a radius there is room for",0
txt_notround:   dc.b    "The lines chosen do not go all the way round: their ends must meet",0
txt_nohatch:    dc.b    "Choose what goes round it first: a rectangle, a circle, or lines that meet",0
txt_noprint:    dc.b    "There is nothing to print",0
txt_manysheets: dc.b    "That is more than 60 sheets of paper: choose a smaller scale",0
txt_nomemory:   dc.b    "There is not enough memory to print it",0
txt_noprinter:  dc.b    "It could not be printed",0
txt_notscale:   dc.b    "Not to scale",0
txt_sheet_no:   dc.b    "Sheet ",0
txt_sheet_of:   dc.b    " of ",0
txt_sheet_row:  dc.b    ": row ",0
txt_sheet_col:  dc.b    ", column ",0
txt_ask_radius: dc.b    "Radius in mm (0 a corner): ",0
txt_ask_angle:  dc.b    "Turn so many degrees: ",0
txt_ask_name:   dc.b    "The layer's name: ",0
txt_ask_part:   dc.b    "The part's name: ",0
not_in_names:   dc.b    "/",92,":*?<>|",34,0           ; (what a file's name cannot have, here or on some computer)
txt_parts:      dc.b    "/system/parts",0
txt_own_folder: dc.b    "/system/parts/Own",0
txt_own_path:   dc.b    "/system/parts/Own/",0
txt_own:        dc.b    "Own",0
txt_none:       dc.b    0
txt_nobox:      dc.b    "There is no box: the folder /system/parts is not there",0
txt_empty:      dc.b    "Nothing in it",0
txt_larger:     dc.b    "It is larger than the sheet: choose a smaller scale above",0
txt_nopart:     dc.b    "That part is not there any longer, or it is damaged",0
txt_nochosen:   dc.b    "First choose what the part is to be made of",0
txt_kept:       dc.b    "Kept in the box, among your own",0
txt_replace:    dc.b    "There is a part with that name already.",0
txt_replace_buttons: dc.b "Replace|Cancel",0
txt_chosen:     dc.b    " chosen. Type 10,5 to move them, <30 to turn them",0
txt_m_new:      dc.b    "New",9,"Cmd+N",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_print:    dc.b    "Print to Scale",9,"Cmd+P",0
txt_m_printfit: dc.b    "Print to Fit the Paper",9,"Shift+Cmd+P",0
txt_m_edit:     dc.b    "Edit",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_m_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_m_cut:      dc.b    "Cut",9,"Cmd+X",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_m_double:   dc.b    "Duplicate",9,"Cmd+D",0
txt_m_delete:   dc.b    "Delete",9,"Backspace",0
txt_m_all:      dc.b    "Choose All",9,"Cmd+A",0
txt_m_group:    dc.b    "Group",9,"Cmd+G",0
txt_m_ungroup:  dc.b    "Ungroup",9,"Shift+Cmd+G",0
txt_m_mirrorx:  dc.b    "Mirror Left to Right",0
txt_m_mirrory:  dc.b    "Mirror Top to Bottom",0
txt_m_quarter:  dc.b    "Turn a Quarter",0
txt_m_turn:     dc.b    "Turn by an Angle...",0
txt_m_round:    dc.b    "Round the Corner...",0
txt_m_hatch:    dc.b    "Hatching",0
txt_ha_up:      dc.b    "Rising",0
txt_ha_down:    dc.b    "Falling",0
txt_ha_cross:   dc.b    "Crossed",0
txt_ha_close:   dc.b    "Rising, Close",0
txt_ha_none:    dc.b    "None",0
txt_m_layers:   dc.b    "Layers",0
txt_l_hide:     dc.b    "Hide This Layer",0
txt_l_only:     dc.b    "Show Only This Layer",0
txt_l_all:      dc.b    "Show All",0
txt_l_lock:     dc.b    "Lock This Layer",0
txt_l_name:     dc.b    "Name This Layer...",0
txt_l_hidden:   dc.b    " (hidden)",0
txt_l_locked:   dc.b    " (locked)",0
txt_m_bold:     dc.b    "Bold",9,"Cmd+B",0
txt_m_italic:   dc.b    "Italic",9,"Cmd+I",0
txt_m_size:     dc.b    "Size",0
txt_z1:         dc.b    "7 pt",0
txt_z2:         dc.b    "8 pt",0
txt_z3:         dc.b    "10 pt",0
txt_z4:         dc.b    "12 pt",0
txt_z5:         dc.b    "14 pt",0
txt_z6:         dc.b    "18 pt",0
txt_z7:         dc.b    "24 pt",0
txt_z8:         dc.b    "36 pt",0
txt_z9:         dc.b    "48 pt",0
txt_z10:        dc.b    "72 pt",0
txt_m_tools:    dc.b    "Tools",0
txt_m_choose:   dc.b    "Choose",9,"V",0
txt_m_line:     dc.b    "Line",9,"L",0
txt_m_rect:     dc.b    "Rectangle",9,"R",0
txt_m_circle:   dc.b    "Circle",9,"C",0
txt_m_arc:      dc.b    "Arc",9,"A",0
txt_m_dim:      dc.b    "Measure",9,"D",0
txt_m_text:     dc.b    "Text",9,"T",0
txt_m_radius:   dc.b    "Radius",9,"U",0
txt_m_angle:    dc.b    "Angle",9,"N",0
txt_m_arrow:    dc.b    "Arrow",9,"W",0
txt_m_arrows:   dc.b    "Arrows",0
txt_ar_bent:    dc.b    "With Corners",0
txt_ar_straight: dc.b   "Straight",0
txt_ar_end:     dc.b    "A Head at the End",0
txt_ar_both:    dc.b    "Heads at Both Ends",0
txt_ar_none:    dc.b    "No Head",0
txt_m_trim:     dc.b    "Trim",9,"X",0
txt_m_parallel: dc.b    "Parallel",9,"O",0
txt_m_part:     dc.b    "Box of Parts",9,"B",0
txt_m_keep:     dc.b    "Keep as a Part...",0
txt_m_view:     dc.b    "View",0
txt_m_closer:   dc.b    "Closer",9,"+",0
txt_m_farther:  dc.b    "Farther Away",9,"-",0
txt_m_whole:    dc.b    "Whole Sheet",9,"F",0
txt_m_togrid:   dc.b    "To the Grid",9,"G",0
txt_m_topoints: dc.b    "To Points",9,"P",0
txt_thick:      dc.b    "Thick",0
txt_thin:       dc.b    "Thin",0
txt_dashed:     dc.b    "Dashed",0
txt_centre:     dc.b    "Centre Line",0
txt_g1:         dc.b    "0.5 mm",0
txt_g2:         dc.b    "1 mm",0
txt_g3:         dc.b    "2 mm",0
txt_g4:         dc.b    "5 mm",0
txt_g5:         dc.b    "10 mm",0
txt_g6:         dc.b    "20 mm",0
txt_g7:         dc.b    "50 mm",0
txt_g8:         dc.b    "100 mm",0
txt_g9:         dc.b    "200 mm",0
txt_g10:        dc.b    "500 mm",0
txt_g11:        dc.b    "1 m",0
txt_g12:        dc.b    "2 m",0
txt_g13:        dc.b    "5 m",0
txt_g14:        dc.b    "10 m",0
txt_s1:         dc.b    "1:1",0
txt_s2:         dc.b    "1:2",0
txt_s5:         dc.b    "1:5",0
txt_s10:        dc.b    "1:10",0
txt_s20:        dc.b    "1:20",0
txt_s50:        dc.b    "1:50",0
txt_s100:       dc.b    "1:100",0
txt_s200:       dc.b    "1:200",0
txt_s500:       dc.b    "1:500",0
txt_s1000:      dc.b    "1:1000",0
txt_a4l:        dc.b    "A4 on Its Side",0
txt_a4p:        dc.b    "A4 Upright",0
txt_a3l:        dc.b    "A3 on Its Side",0
txt_a3p:        dc.b    "A3 Upright",0
txt_b_a4l:      dc.b    "A4 Lying",0
txt_b_a4p:      dc.b    "A4 Upright",0
txt_b_a3l:      dc.b    "A3 Lying",0
txt_b_a3p:      dc.b    "A3 Upright",0
txt_a4:         dc.b    "A4",0
txt_a3:         dc.b    "A3",0
txt_grid:       dc.b    "Grid ",0
txt_c_grid:     dc.b    "To Grid",0
txt_c_points:   dc.b    "To Points",0
txt_mm:         dc.b    " mm",0
txt_metre:      dc.b    " m",0
txt_by:         dc.b    " × ",0
txt_degree:     dc.b    "°",0
txt_y:          dc.b    "  Y ",0
txt_typed:      dc.b    "Typed: ",0
txt_i_line:     dc.b    "Line: ",0
txt_i_rect:     dc.b    "Rectangle: ",0
txt_i_circle:   dc.b    "Circle: ",0
txt_i_arc:      dc.b    "Arc: ",0
txt_i_dim:      dc.b    "Measure: ",0
txt_i_text:     dc.b    "Text: ",0
txt_i_radius:   dc.b    "Radius: ",0
txt_i_angle:    dc.b    "Angle: ",0
txt_i_arrow:    dc.b    "Arrow: drag an end to another place or box, or its middle aside",0
txt_across:     dc.b    "Ø ",0
txt_pt:         dc.b    " pt",0
txt_h_choose:   dc.b    "Press a line to choose it, or draw a box round several",0
txt_h_line:     dc.b    "Line: press where it begins",0
txt_h_line2:    dc.b    "Line: press the next point, or type how long",0
txt_h_rect:     dc.b    "Rectangle: press a corner",0
txt_h_rect2:    dc.b    "Rectangle: press the other corner, or type 80,40",0
txt_h_circle:   dc.b    "Circle: press its centre",0
txt_h_circle2:  dc.b    "Circle: press a point on it, or type its radius",0
txt_h_arc:      dc.b    "Arc: press where it begins",0
txt_h_arc2:     dc.b    "Arc: press where it ends",0
txt_h_arc3:     dc.b    "Arc: press a point it goes through",0
txt_h_dim:      dc.b    "Measure: press the first point",0
txt_h_dim2:     dc.b    "Measure: press the second point",0
txt_h_dim3:     dc.b    "Measure: press where its line is to be",0
txt_h_text:     dc.b    "Text: press where it begins, or a text to write on",0
txt_h_text2:    dc.b    "Text: type it. Return ends it, Shift+Return begins another line",0
txt_h_radius:   dc.b    "Radius: press a circle or an arc",0
txt_h_radius2:  dc.b    "Radius: press where its number is to be; Shift: radius or diameter",0
txt_h_angle:    dc.b    "Angle: press the first line",0
txt_h_angle2:   dc.b    "Angle: press the other line",0
txt_h_angle3:   dc.b    "Angle: press where its arc is to be",0
txt_h_arrow:    dc.b    "Arrow: press a box, or a place",0
txt_h_arrow2:   dc.b    "Arrow: press the box it goes to, or a place",0
txt_fewgroup:   dc.b    "Choose what the group is to be made of: two things at least",0
txt_manygroups: dc.b    "There are 255 groups already: no more",0
txt_h_trim:     dc.b    "Trim: press the part to take away; with Shift, an end to make longer",0
txt_h_parts:    dc.b    "Parts: take one out of the box at the right, or drag it to its place",0
txt_h_part:     dc.b    "Press where it goes. Space turns it, M mirrors it, Esc puts it back",0
txt_h_hold:     dc.b    "The new part: press where it is to be held",0
txt_h_beside:   dc.b    "Parallel: press a line",0
txt_h_beside2:  dc.b    "Parallel: press where the other is to be, or type how far away",0
txt_noline:     dc.b    "There is no line there",0
txt_noround2:   dc.b    "There is no circle or arc there",0
txt_notlonger:  dc.b    "Only a line or an arc is made longer",0
txt_nomeet:     dc.b    "It would meet nothing that way",0
txt_never:      dc.b    "Those two never meet",0
txt_n_end:      dc.b    "End",0
txt_n_middle:   dc.b    "Middle",0
txt_n_centre:   dc.b    "Centre",0
txt_n_cross:    dc.b    "Crossing",0
txt_n_quarter:  dc.b    "Quarter",0
        even
; the layers' colours on a colour printer: black, cyan, magenta, yellow (1 all of it, $80 every other dot)
po_inks:        dc.b    1,0,0,0, 0,0,1,1, 0,1,1,0, 0,1,0,1, 0,0,$80,1, 0,$80,1,0, 0,1,0,$80, $80,0,0,0
; the tools' icons, a bit a pixel
tool_icons:
        incbin  "draft_tools.bin"
icon_pic:
        incbin  "draft_icon.bin"

        bss
        even
keep:           ds.b    APP_KEEPSIZE            ; the file's path, and KEEP_…
doc:            ds.l    1                       ; the file's bytes: its head, and …
items:          ds.l    1                       ; … the items
count:          ds.l    1
grid:           ds.l    1
base_x:         ds.l    1                       ; a part's drawing: where it is held (0, 0: at its lower left)
base_y:         ds.l    1
hist:           ds.l    1
hist_n:         ds.l    1                       ; how many there are, and which is shown
hist_i:         ds.l    1
hist_at:        ds.l    HIST_N+2
pic:            ds.l    1                       ; the drawing's picture, as large as the window
pic_w:          ds.l    1
pic_h:          ds.l    1
cv_base:        ds.l    1
cv_bpl:         ds.l    1
win_w:          ds.l    1
win_h:          ds.l    1
clip_l:         ds.l    1                       ; (the four in this order)
clip_r:         ds.l    1
clip_t:         ds.l    1
clip_b:         ds.l    1
pa_l:           ds.l    1                       ; the paper's edges on the screen
pa_t:           ds.l    1
pa_r:           ds.l    1
pa_b:           ds.l    1
gr_l:           ds.l    1                       ; what is seen of it, on the drawing
gr_b:           ds.l    1
gr_r:           ds.l    1
gr_t:           ds.l    1
at_x:           ds.l    1                       ; the pointer in the window
at_y:           ds.l    1
raw_x:          ds.l    1                       ; there on the drawing, and what it means
raw_y:          ds.l    1
cur_x:          ds.l    1
cur_y:          ds.l    1
sn_tol:         ds.l    1
box_x:          ds.l    1                       ; where the button was pressed
box_y:          ds.l    1
from_x:         ds.l    1
from_y:         ds.l    1
start_x:        ds.l    1
start_y:        ds.l    1
in_l:           ds.l    1
in_t:           ds.l    1
in_r:           ds.l    1
in_b:           ds.l    1
pts:            ds.l    6                       ; the points of what is begun
msg:            ds.l    1
em_to:          ds.l    1
st_ramp:        ds.l    1
st_dash:        ds.l    1
segs:           ds.l    SEGS_MAX*4
moved:          ds.b    IT_SIZE
ghost:          ds.b    IT_SIZE
pick_it:        ds.b    IT_SIZE                 ; the line under the pointer, and the two a tool has taken
pk_a:           ds.b    IT_SIZE
pk_b:           ds.b    IT_SIZE
an_x:           ds.l    1                       ; where an angle's lines meet
an_y:           ds.l    1
rd_keep:        ds.l    2
cu_item:        ds.l    1                       ; the item trimmed, which side of it,
cu_side:        ds.l    1
cu_does:        ds.l    1                       ; what a press does, or why nothing
cu_why:         ds.l    1
pl_by:          ds.l    1                       ; how far beside is typed, the one shown is, the last one was
pl_apart:       ds.l    1
pl_last:        ds.l    1
texts:          ds.l    1                       ; the texts there have been, and their bytes
texts_n:        ds.l    1
font_files:     ds.l    NFONTS*2
tx_font:        ds.l    1
tx_size:        ds.l    1                       ; what a new text is: its size, its looks.w and font.w
tx_look:        ds.l    1
tx_pen:         ds.l    1
tx_down:        ds.l    1
tx_steps:       ds.l    1
ed_x:           ds.l    1                       ; the text being written
ed_y:           ds.l    1
ed_angle:       ds.l    1
ed_n:           ds.l    1
ed_item:        ds.l    1
fe_n:           ds.l    1
fe_at:          ds.l    1
fe_wide:        ds.l    1
ha_edges:       ds.l    1
ha_cross:       ds.l    1
ha_n:           ds.l    1
ex_l:           ds.l    1
ex_b:           ds.l    1
ex_r:           ds.l    1
ex_t:           ds.l    1
rd_r:           ds.l    1
rd_it:          ds.l    1
rd_a:           ds.l    4
round_r:        ds.l    1
turn_a:         ds.l    1
pr_across:      ds.l    1
pr_down:        ds.l    1
pr_sheets:      ds.l    1
pr_first:       ds.l    1
pr_last:        ds.l    1
pr_col:         ds.l    1
pr_row:         ds.l    1
pr_x:           ds.l    1
pr_y:           ds.l    1
pr_pix:         ds.l    1
vk_view:        ds.l    12
vk_view2:       ds.l    12
view_r:         ds.l    1
kinds_n:        ds.l    1                       ; the box: its kinds, and the parts of the one shown
parts_n:        ds.l    1
box_top:        ds.l    1                       ; how far down its rows are moved
box_pic:        ds.l    1                       ; their pictures
part:           ds.l    1                       ; the one in the hand: its items, how many (0 none), which it is
part_n:         ds.l    1
part_i:         ds.l    1
sw_items:       ds.l    1
sw_count:       ds.l    1
sw_texts:       ds.l    1
part_w:         ds.l    PARTS_MAX
part_h:         ds.l    PARTS_MAX
v_scale:        ds.l    2                       ; (doubles, from here to ht_best) pixels for a hundredth of a millimetre
v_ox:           ds.l    2
v_oy:           ds.l    2
v_ppm:          ds.l    2                       ; … for a millimetre of paper
ln:             ds.l    8
dl:             ds.l    4
dl_len:         ds.l    2
dl_ux:          ds.l    2
dl_uy:          ds.l    2
dl_at:          ds.l    2
st_half:        ds.l    2
st_unit:        ds.l    2
st_left:        ds.l    2
ar_cx:          ds.l    2
ar_cy:          ds.l    2
ar_r:           ds.l    2
ar_a0:          ds.l    2
ar_span:        ds.l    2
ar_way:         ds.l    2
ar_cd:          ds.l    2
ar_sd:          ds.l    2
ar_c:           ds.l    2
ar_s:           ds.l    2
aw_cx:          ds.l    2
aw_cy:          ds.l    2
aw_r:           ds.l    2
dm:             ds.l    12
dm_a:           ds.l    4
dm_b:           ds.l    4
dm_dx:          ds.l    2
dm_dy:          ds.l    2
dm_gap:         ds.l    2
dm_arrow:       ds.l    2
dm_len:         ds.l    2
dm_side:        ds.l    2
dm_tx:          ds.l    2
dm_ty:          ds.l    2
sn_best:        ds.l    2
cu_it:          ds.b    CU_SIZE                 ; (doubles too) the line trimmed, or one beside which …
cu_other:       ds.b    CU_SIZE                 ; … and one that crosses it
cu_best:        ds.l    2
cu_u:           ds.l    2                       ; how far along it the pointer is, and where it is cut on
cu_lo:          ds.l    2                       ;   each side of that: how far along, and there
cu_lx:          ds.l    2
cu_ly:          ds.l    2
cu_hi:          ds.l    2
cu_hx:          ds.l    2
cu_hy:          ds.l    2
cu_px:          ds.l    2
cu_py:          ds.l    2
cu_at:          ds.l    2
cu_f:           ds.l    2                       ; a piece of it, from … to
cu_t:           ds.l    2
mt_x:           ds.l    2                       ; where two meet, and how far to each side of that
mt_y:           ds.l    2
mt_dx:          ds.l    2
mt_dy:          ds.l    2
an_a:           ds.l    4                       ; an angle's two ways, how large its arc is, an arrow's turn
an_b:           ds.l    4
an_r:           ds.l    2
an_turn:        ds.l    2
ht_best:        ds.l    2
tx_k:           ds.l    2
tx_x:           ds.l    2
tx_y:           ds.l    2
tx_cos:         ds.l    2
tx_sin:         ds.l    2
tx_sx:          ds.l    2
tx_sy:          ds.l    2
tx_cx:          ds.l    2
tx_cy:          ds.l    2
tx_px:          ds.l    2
tx_py:          ds.l    2
tx_qx:          ds.l    2
tx_qy:          ds.l    2
tx_rx:          ds.l    2
tx_ry:          ds.l    2
tx_ex:          ds.l    2                       ; (these four in this order: a line)
tx_ey:          ds.l    2
tx_tx:          ds.l    2
tx_ty:          ds.l    2
fe_left:        ds.l    2
fe_right:       ds.l    2
fe_top:         ds.l    2
fe_bot:         ds.l    2
ha_apart:       ds.l    2
ha_nx:          ds.l    2
ha_ny:          ds.l    2
tu_cos:         ds.l    2
tu_sin:         ds.l    2
tu_x:           ds.l    2
tu_y:           ds.l    2
rd_px:          ds.l    2
rd_py:          ds.l    2
rd_t:           ds.l    2
rd_u:           ds.l    8
rd_v:           ds.l    8
sheet:          ds.w    1                       ; its number in sheets
den:            ds.w    1                       ; the scale 1:den
style:          ds.w    1
tool:           ds.w    1
n:              ds.w    1                       ; the points there are of what is begun
to_grid:        ds.w    1
to_points:      ds.w    1
doing:          ds.w    1                       ; D_…
grabbed:        ds.w    1
held:           ds.w    1
front:          ds.w    1
inside:         ds.w    1
shift:          ds.w    1
stale:          ds.w    1                       ; pic is to be drawn again
unfit:          ds.w    1                       ; the sheet to be seen whole
seen_whole:     ds.w    1
base_kind:      ds.w    1                       ; a part's drawing: 1 a sign
kind:           ds.w    1
box_shown:      ds.w    1
part_sign:      ds.w    1
sw_den:         ds.w    1
pop_kinds:      ds.w    (KINDS_MAX*3)+1
modified:       ds.w    1
after_save:     ds.w    1
sn_kind:        ds.w    1
nsegs:          ds.w    1
ht_hit:         ds.w    1
in_all:         ds.w    1
em_draw:        ds.w    1
st_over:        ds.w    1
st_i:           ds.w    1
dm_outside:     ds.w    1
nfams:          ds.w    1
tx_open:        ds.w    1
tx_slant:       ds.w    1
tx_fill:        ds.w    1
writing:        ds.w    1                       ; a text: 1 a new one, 2 one there was
cu_lo_cut:      ds.w    1                       ; (is it cut there, or is that its end?)
cu_hi_cut:      ds.w    1
cu_longer:      ds.w    1
cu_end:         ds.w    1                       ; the end made longer, 1 its second
at_lines:       ds.w    1                       ; AT_…
asking:         ds.w    1                       ; ASK_…
ask_fresh:      ds.w    1
cur_layer:      ds.w    1
layer_flags:    ds.w    LAYERS
printing:       ds.w    1
pr_fit:         ds.w    1
pr_lying:       ds.w    1
pr_from:        ds.w    1                       ; (these three as Print's sheet gives them)
pr_to:          ds.w    1
pr_copies:      ds.w    1
pop_text:       ds.w    (NFONTS+7)*3
title:          ds.b    64
title_plain:    ds.b    44
typed:          ds.b    24
told:           ds.b    64
dm_text:        ds.b    32
line:           ds.b    160
line2:          ds.b    128
dir_ent:        ds.b    64
kinds_of:       ds.b    KINDS_MAX*KIND_NAME
kind_is:        ds.b    KIND_NAME
parts_of:       ds.b    PARTS_MAX*PART_NAME
own_name:       ds.b    LAYER_NAME
file_path:      ds.b    PATH
fams:           ds.b    NFONTS*FAM_NAME
layer_names:    ds.b    LAYERS*LAYER_NAME
layer_labels:   ds.b    LAYERS*48
ask_buf:        ds.b    32
ed_buf:         ds.b    ED_MAX+8
prn_ramps:      ds.b    (PO_INKS+1)*17
dark:           ds.b    256
        even
ha_done:        ds.l    64
ha_map:         ds.l    64
rows:           ds.l    ROWS_MAX
fe_acc:         ds.l    PO_LINE+8
fe_edges:       ds.b    FE_MAX*FE_SIZE
