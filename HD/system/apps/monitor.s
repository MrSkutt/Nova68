; Activity Monitor: what NovaOS and its apps are doing, an app (see the manual's Apps).
;
; The CPU: how much of it was used in each of the last 128 seconds, a graph drawn again each second
; (all the CPU did: NovaOS, its apps and the interrupts, as the ROM's music player's), and its
; share of the last second, the system's (NovaOS and the interrupts) and the apps'. Then NovaOS
; and its windows, each with its kind, its app's share of the CPU and the
; memory its app has; Show brings the one chosen to the front (a double-click does too), Close
; closes it as its close button does (an app with changes asks first). At the bottom the memory:
; the ROM's, NovaOS's (its program, its screens and buffers), the apps' (each one's room in their
; pool) and the rest.
;
; NovaOS tells it all in its information (NI_…, nova68.i), whose address EV_OPEN gives in D2: the
; CPU's share from the cycles it waited in STOP (SYS_IDLE_COUNT), the apps' from the time NovaOS
; measures around each call of an app with the beam (VID_BEAM) and the frame counter.
;
; Build:  rmac -p -m68040 -i../../../sdk -o monitor.app monitor.s

        include "nova68.i"

W               equ     460                     ; its contents' size, at first
H               equ     300
PAD             equ     8
GRAPH_W         equ     256                     ; the CPU's seconds: two pixels each
GRAPH_H         equ     48
NSAMPLES        equ     128
ROW_H           equ     16
HEAD_Y          equ     (PAD+GRAPH_H+10)        ; the list's headings …
ROWS_Y          equ     (HEAD_Y+ROW_H)          ; … and its rows
KIND_X          equ     230
CPU_R           equ     330                     ; the CPU's column: its right edge
BTN_W           equ     58                      ; (the memory's three names beside them, in Phosphor's letters too)
BTN_H           equ     22
BAR_H           equ     14
MAX_ROWS        equ     16
FONT_H          equ     10

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_RED           equ     19
C_GREYDARK      equ     22
C_GREEN         equ     24
C_GREENDARK     equ     25
C_GRID          equ     40                      ; (an icon's dark outline)
C_INK           equ     13                      ; (the colours that stay as they are, whatever the
C_SNOW          equ     255                     ; look: dark, the graph's ground, and white)

KEY_HOME        equ     $4A

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_SIZE|APPK_SYSTEM

; D0 = what happened, D1, D2, D3 its values → D0 = the answer (A0 a window's number)
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: NovaOS's information kept (D2), if it is that
open:   clr.l   info
        move.l  d2,a0
        cmp.l   #0,a0
        beq.s   .none
        cmp.l   #"NOSI",NI_MAGIC(a0)
        bne.s   .none
        cmp.w   #2,NI_VERSION(a0)               ; (1: its history was of frames)
        blo.s   .none
        move.l  a0,info
.none:  move.w  #W,win_w
        move.w  #H,win_h
        move.w  #-1,sel
        bra     none

; Every frame: drawn again when NovaOS has told another second
tick:   move.l  info,d0
        beq     none
        move.l  d0,a0
        move.w  NI_HISTORY_AT(a0),d0
        cmp.w   seen_at,d0
        beq     none
        move.w  d0,seen_at
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        move.l  info,d0
        bne.s   .info
        lea     txt_noinfo,a0                   ; an older NovaOS: nothing to show
        moveq   #PAD,d1
        moveq   #PAD,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     none
.info:  move.l  d0,a5
        bsr     make_rows
        moveq   #0,d0                           ; the bottom: the buttons at its right, the memory
        move.w  win_h,d0                        ; at its left
        sub.l   #PAD+BTN_H,d0
        move.w  d0,buttons_y
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #PAD+FONT_H+4+BAR_H,d0
        move.w  d0,bar_y
        bsr     draw_graph
        bsr     draw_shares
        bsr     draw_list
        bsr     draw_buttons
        bsr     draw_memory
        bra     none

; The rows: NovaOS first (−2), then its windows (their numbers), in rows; the one chosen still
; there, or none
make_rows:
        movem.l d0-d2/a0-a1,-(sp)
        lea     rows,a1
        move.w  #-2,(a1)+
        moveq   #1,d1
        moveq   #0,d2                           ; (the one chosen: seen)
        lea     NI_LIST(a5),a0
        moveq   #0,d0
.each:  cmp.w   NI_WINDOWS(a5),d0
        bhs.s   .done
        tst.w   WI_KIND(a0)
        beq.s   .next
        cmp.w   #MAX_ROWS,d1
        bhs.s   .done
        move.w  d0,(a1)+
        addq.w  #1,d1
        cmp.w   sel,d0
        bne.s   .next
        moveq   #1,d2
.next:  lea     WI_SIZE(a0),a0
        addq.w  #1,d0
        bra.s   .each
.done:  move.w  d1,nrows
        tst.w   d2
        bne.s   .kept
        cmp.w   #-2,sel
        beq.s   .kept
        move.w  #-1,sel
.kept:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The CPU's last seconds: a line, the oldest at the left, filled under it; on a dark ground with a
; line at each quarter
draw_graph:
        moveq   #PAD-1,d1                       ; its frame, dark inside, lines at a quarter each
        moveq   #PAD-1,d2
        move.l  #GRAPH_W+2,d3
        moveq   #GRAPH_H+2,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        moveq   #PAD,d1
        moveq   #PAD,d2
        move.l  #GRAPH_W,d3
        moveq   #GRAPH_H,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        moveq   #1,d4
        moveq   #C_GRID,d5
        moveq   #2,d6
.grid:  move.l  d6,d0
        addq.l  #1,d0
        moveq   #GRAPH_H/4,d2
        mulu.w  d0,d2
        add.l   #PAD,d2
        rom     ROM_GFXFILL
        dbf     d6,.grid
        moveq   #-1,d7                          ; the second before: its y (none yet)
        moveq   #0,d6                           ; the seconds, the oldest first
.second:
        move.w  NI_HISTORY_AT(a5),d0
        sub.w   #NSAMPLES-1,d0
        add.w   d6,d0
        and.w   #NSAMPLES-1,d0
        moveq   #0,d4
        move.b  NI_HISTORY(a5,d0.w),d4
        cmp.w   #100,d4                         ; (before NovaOS started: nothing)
        bhi     .next
        mulu.w  #GRAPH_H,d4                     ; its height
        add.l   #50,d4
        divu.w  #100,d4
        and.l   #$FFFF,d4
        move.l  d6,d1                           ; under it: filled
        add.l   d1,d1
        add.l   #PAD,d1
        moveq   #PAD+GRAPH_H,d2
        sub.l   d4,d2
        moveq   #2,d3
        moveq   #C_GREENDARK,d5
        tst.l   d4
        beq.s   .line
        rom     ROM_GFXFILL
.line:  move.l  d2,d0                           ; the line: from the second before's y to its own
        cmp.w   #PAD+GRAPH_H-1,d0
        ble.s   .in
        moveq   #PAD+GRAPH_H-1,d0
        move.l  d0,d2
.in:    tst.l   d7
        bpl.s   .from
        move.l  d0,d7
.from:  cmp.l   d7,d2                           ; D2 the top, D4 the height (2 at least)
        ble.s   .top
        move.l  d7,d2
.top:   move.l  d0,d4
        add.l   d7,d4
        sub.l   d2,d4
        sub.l   d2,d4
        addq.l  #2,d4
        move.l  d0,d7
        move.l  #PAD+GRAPH_H,d3                 ; (not below the ground)
        sub.l   d2,d3
        cmp.l   d3,d4
        ble.s   .high
        move.l  d3,d4
.high:  moveq   #2,d3
        moveq   #C_GREEN,d5
        rom     ROM_GFXFILL
.next:  addq.w  #1,d6
        cmp.w   #NSAMPLES,d6
        blo     .second
        rts

; Beside the graph: the CPU's share of the last second, NovaOS's and the apps'
draw_shares:
        bsr     apps_cpu                        ; → D6
        lea     line_buf,a1                     ; "CPU in use  23.4 %"
        lea     txt_inuse,a0
        bsr     append
        moveq   #0,d0
        move.w  NI_CPU(a5),d0
        bsr     tenths
        lea     line_buf,a0
        move.l  #PAD+GRAPH_W+16,d1
        moveq   #PAD,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        lea     line_buf,a1                     ; "System  5.1 %"
        lea     txt_novaos_share,a0
        bsr     append
        moveq   #0,d0
        move.w  NI_CPU(a5),d0
        sub.l   d6,d0
        bpl.s   .own
        moveq   #0,d0
.own:   bsr     tenths
        moveq   #PAD+13,d2
        bsr     .line
        lea     line_buf,a1                     ; "Apps  18.3 %"
        lea     txt_apps_share,a0
        bsr     append
        move.l  d6,d0
        bsr     tenths
        moveq   #PAD+25,d2
        bsr     .line
        lea     line_buf,a1                     ; "Free  76.6 %"
        lea     txt_free_share,a0
        bsr     append
        move.l  #1000,d0
        moveq   #0,d1
        move.w  NI_CPU(a5),d1
        sub.l   d1,d0
        bpl.s   .free
        moveq   #0,d0
.free:  bsr     tenths
        moveq   #PAD+37,d2
.line:  lea     line_buf,a0
        move.l  #PAD+GRAPH_W+16,d1
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; → D6: the apps' share of the CPU, all of them, tenths of a percent
apps_cpu:
        movem.l d0/a0,-(sp)
        moveq   #0,d6
        lea     NI_LIST(a5),a0
        moveq   #0,d0
.each:  cmp.w   NI_WINDOWS(a5),d0
        bhs.s   .done
        tst.w   WI_KIND(a0)
        beq.s   .next
        add.w   WI_CPU(a0),d6
.next:  lea     WI_SIZE(a0),a0
        addq.w  #1,d0
        bra.s   .each
.done:  movem.l (sp)+,d0/a0
        rts

; The list: its headings, then a row for NovaOS and each window
draw_list:
        moveq   #PAD,d1                         ; the headings
        moveq   #HEAD_Y,d2
        lea     txt_h_name,a0
        moveq   #C_TEXTDIM,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  #KIND_X,d1
        lea     txt_h_kind,a0
        rom     ROM_GFXTEXT
        lea     txt_h_cpu,a0
        move.l  #CPU_R,d1
        bsr     right
        lea     txt_h_memory,a0
        bsr     memory_r                        ; → D1
        bsr     right
        moveq   #PAD,d1                         ; a line under them
        moveq   #HEAD_Y+FONT_H+3,d2
        bsr     list_w                          ; → D3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     fit_top                         ; the rows from top, as many as there is room for
        move.w  top,d7
.row:   cmp.w   nrows,d7
        bhs     .done
        bsr     row_top                         ; → D2
        moveq   #0,d0
        move.w  bar_y,d0
        sub.l   #ROW_H+6,d0
        cmp.l   d0,d2
        bgt     .done
        lea     rows,a0
        move.w  d7,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d6                    ; its window (−2 NovaOS)
        moveq   #PAD,d1                         ; its ground: chosen, or every other one striped
        bsr     list_w
        moveq   #ROW_H,d4
        moveq   #0,d5
        btst    #0,d7
        beq.s   .plain
        moveq   #2,d5
.plain: cmp.w   sel,d6
        bne.s   .ground
        moveq   #1,d5
.ground:
        lea     txt_none,a0
        rom     ROM_GUILISTROW
        moveq   #C_TEXT,d3                      ; its letters: white on the chosen one
        cmp.w   #1,d5
        bne.s   .colour
        move.l  #C_SNOW,d3
.colour:
        addq.l  #(ROW_H-FONT_H)/2,d2
        cmp.w   #-2,d6
        beq     .novaos
        move.w  d6,d0                           ; a window: its entry
        mulu.w  #WI_SIZE,d0
        lea     NI_LIST(a5),a4
        add.l   d0,a4
        lea     WI_NAME(a4),a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: moveq   #PAD+6,d1
        moveq   #0,d4
        btst    #1,WI_FLAGS+1(a4)               ; (in the Dock: dim)
        beq.s   .name
        cmp.w   #C_SNOW,d3
        beq.s   .name
        moveq   #C_TEXTDIM,d3
.name:  bsr     clipped                         ; (cut at the kind's column)
        lea     kind_names-4,a0                 ; its kind
        move.w  WI_KIND(a4),d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),a0
        move.l  #KIND_X,d1
        rom     ROM_GFXTEXT
        tst.l   WI_ROOMSIZE(a4)                 ; an app: its share and its memory
        beq     .next
        lea     line_buf,a1
        moveq   #0,d0
        move.w  WI_CPU(a4),d0
        bsr     tenths
        lea     line_buf,a0
        move.l  #CPU_R,d1
        bsr     right
        lea     line_buf,a1
        move.l  WI_ROOMSIZE(a4),d0              ; (its room and what it asked for since)
        add.l   WI_BLOCKS(a4),d0
        bsr     size_text
        lea     line_buf,a0
        bsr     memory_r
        bsr     right
        bra.s   .next
.novaos:
        lea     txt_novaos,a0                   ; NovaOS: its own share, and its memory
        moveq   #PAD+6,d1
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #0,d4
        lea     txt_k_system,a0
        move.l  #KIND_X,d1
        rom     ROM_GFXTEXT
        movem.l d6,-(sp)
        bsr     apps_cpu
        lea     line_buf,a1
        moveq   #0,d0
        move.w  NI_CPU(a5),d0
        sub.l   d6,d0
        bpl.s   .own
        moveq   #0,d0
.own:   bsr     tenths
        movem.l (sp)+,d6
        lea     line_buf,a0
        move.l  #CPU_R,d1
        bsr     right
        lea     line_buf,a1
        move.l  NI_SYSSIZE(a5),d0
        bsr     size_text
        lea     line_buf,a0
        bsr     memory_r
        bsr     right
.next:  addq.w  #1,d7
        bra     .row
.done:  rts

; Row D7's top → D2 (the rows scrolled: top the first shown)
row_top:
        moveq   #0,d2
        move.w  d7,d2
        sub.w   top,d2
        mulu.w  #ROW_H,d2
        add.l   #ROWS_Y,d2
        rts

; → D0: how many rows there is room for
room_rows:
        moveq   #0,d0
        move.w  bar_y,d0
        sub.l   #ROWS_Y+6,d0
        bpl.s   .some
        moveq   #0,d0
.some:  divu.w  #ROW_H,d0
        and.l   #$FFFF,d0
        bne.s   .done
        moveq   #1,d0
.done:  rts

; top kept within the rows, and the row chosen shown
fit_top:
        movem.l d0-d3/a0,-(sp)
        bsr     room_rows                       ; → D0
        move.w  sel,d2                          ; the row chosen: shown
        moveq   #0,d1
        lea     rows,a0
.find:  cmp.w   nrows,d1
        bhs.s   .clamp
        move.w  d1,d3
        add.w   d3,d3
        cmp.w   (a0,d3.w),d2
        beq.s   .found
        addq.w  #1,d1
        bra.s   .find
.found: tst.w   follow
        beq.s   .clamp
        cmp.w   top,d1
        bhs.s   .below
        move.w  d1,top
.below: move.w  d1,d3
        sub.w   d0,d3
        addq.w  #1,d3                           ; (the first top that shows it)
        cmp.w   top,d3
        ble.s   .clamp
        move.w  d3,top
.clamp: clr.w   follow
        move.w  nrows,d1                        ; no further than the last rows fill it
        sub.w   d0,d1
        bpl.s   .most
        moveq   #0,d1
.most:  cmp.w   top,d1
        bge.s   .least
        move.w  d1,top
.least: tst.w   top
        bpl.s   .done
        clr.w   top
.done:  movem.l (sp)+,d0-d3/a0
        rts

; The wheel: the rows scrolled
wheel:  add.w   d1,top
        bra     redraw

; → D3: the list's width
list_w: moveq   #0,d3
        move.w  win_w,d3
        sub.l   #PAD*2,d3
        rts

; → D3: the memory's bar's width (the buttons at its right)
bar_w:  bsr     list_w
        sub.l   #(BTN_W*2)+8+16,d3
        rts

; → D1: the memory column's right edge
memory_r:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #PAD+6,d1
        rts

; The text A0 drawn with its right edge at D1 (D2, D3, D4 as GfxText's)
right:  movem.l d0-d1,-(sp)
        move.l  d1,-(sp)
        move.l  d4,d1
        rom     ROM_GFXTEXTW
        move.l  (sp)+,d1
        sub.l   d0,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d1
        rts

; The text A0 at D1, D2 (D3, D4 as GfxText's), cut at the kind's column
clipped:
        movem.l d0-d4,-(sp)
        move.l  d1,d0
        moveq   #0,d1
        moveq   #0,d2
        move.l  #KIND_X-8,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp),d0-d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; Show and Close, at the bottom right
draw_buttons:
        moveq   #1,d7
.btn:   bsr     button_place                    ; → D1 … D4, A0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        dbf     d7,.btn
        rts

; Button D7 (0 Close, 1 Show) → D1 … D4 its place, A0 its label
button_place:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #PAD+BTN_W,d1
        lea     txt_close,a0
        tst.w   d7
        beq.s   .place
        sub.l   #BTN_W+8,d1
        lea     txt_show,a0
.place: moveq   #0,d2
        move.w  buttons_y,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        rts

; The memory: a bar for all of it, NovaOS's and each app's in their colours, and what they are
draw_memory:
        moveq   #0,d7
        move.w  bar_y,d7                        ; the bar's top
        moveq   #PAD,d1                         ; all of it: free
        move.l  d7,d2
        bsr     bar_w
        moveq   #BAR_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #0,d0                           ; the ROM's below NovaOS
        move.l  NI_SYSTEM(a5),d1
        moveq   #C_GREYDARK,d5
        bsr     segment
        move.l  NI_SYSTEM(a5),d0                ; NovaOS's
        move.l  NI_SYSSIZE(a5),d1
        moveq   #C_ACCENT,d5
        bsr     segment
        move.l  NI_POOL(a5),d0                  ; the apps' pool …
        move.l  NI_POOLSIZE(a5),d1
        moveq   #C_TRACK,d5
        bsr     segment
        lea     NI_LIST(a5),a4                  ; … and each app's room in it
        moveq   #0,d6
.app:   cmp.w   NI_WINDOWS(a5),d6
        bhs.s   .apps
        tst.w   WI_KIND(a4)                     ; (its window open)
        beq.s   .nextapp
        move.l  WI_ROOMSIZE(a4),d1
        beq.s   .nextapp
        move.l  WI_ROOM(a4),d0
        moveq   #C_GREEN,d5
        bsr     segment
.nextapp:
        lea     WI_SIZE(a4),a4
        addq.w  #1,d6
        bra.s   .app
.apps:  move.l  NI_BLOCKS(a5),a4                ; … and the blocks they asked for
        move.w  NI_BLOCKCOUNT(a5),d6
        bra.s   .nextblock
.block: move.l  BI_ADDR(a4),d0
        move.l  BI_LEN(a4),d1
        moveq   #C_GREEN,d5
        bsr     segment
        lea     BI_SIZE(a4),a4
.nextblock:
        dbf     d6,.block
        move.l  NI_POOL(a5),d0                  ; after the pool: the stack's, the system's
        add.l   NI_POOLSIZE(a5),d0
        move.l  NI_RAM(a5),d1
        sub.l   d0,d1
        ble.s   .framed
        moveq   #C_GREYDARK,d5
        bsr     segment
.framed:
        moveq   #PAD-1,d1                       ; framed
        move.l  d7,d2
        subq.l  #1,d2
        bsr     bar_w
        addq.l  #2,d3
        moveq   #BAR_H+2,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        add.l   #BAR_H+4,d7                     ; under it: what each is
        moveq   #PAD,d6
        moveq   #C_ACCENT,d5
        lea     txt_m_novaos,a0
        move.l  NI_SYSSIZE(a5),d0
        bsr     legend
        moveq   #C_GREEN,d5
        lea     txt_m_apps,a0
        bsr     used_by_apps                    ; → D0
        bsr     legend
        moveq   #C_TRACK,d5                     ; free: what the apps have not of their pool
        lea     txt_m_free,a0
        bsr     used_by_apps
        neg.l   d0
        add.l   NI_POOLSIZE(a5),d0
        bra     legend

; The bytes from D0, D1 of them, as a part of the bar (whose top is D7) in colour D5
segment:
        movem.l d0-d7,-(sp)
        bsr     bar_w                           ; → D3
        move.l  d3,d6
        lsr.l   #8,d0                           ; (in 256 bytes: no overflow)
        lsr.l   #8,d1
        move.l  NI_RAM(a5),d4
        lsr.l   #8,d4
        mulu.l  d6,d0                           ; its start …
        divu.l  d4,d0
        mulu.l  d6,d1                           ; … and its width, at least a pixel
        divu.l  d4,d1
        bne.s   .wide
        moveq   #1,d1
.wide:  move.l  d1,d3
        move.l  d0,d1
        add.l   #PAD,d1
        move.l  d7,d2
        moveq   #BAR_H,d4
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d7
        rts

; A square of colour D5 at D6, D7, the name A0 and the size D0 after it: D6 moves on
legend: movem.l d0-d5/a0-a1,-(sp)
        lea     line_buf,a1
        bsr     append
        bsr     size_text
        clr.b   (a1)
        move.l  d6,d1
        move.l  d7,d2
        addq.l  #1,d2
        moveq   #8,d3
        moveq   #8,d4
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        lea     line_buf,a0
        move.l  d6,d1
        add.l   #12,d1
        move.l  d7,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT                     ; → D0 after it
        move.l  d0,d6
        addq.l  #6,d6                           ; (the next one's place)
        movem.l (sp)+,d0-d5/a0-a1
        rts

; → D0: the memory the apps have, all of them
used_by_apps:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
        lea     NI_LIST(a5),a0
        moveq   #0,d1
.each:  cmp.w   NI_WINDOWS(a5),d1
        bhs.s   .done
        tst.w   WI_KIND(a0)                     ; (its window open)
        beq.s   .closed
        add.l   WI_ROOMSIZE(a0),d0
        add.l   WI_BLOCKS(a0),d0
.closed:
        lea     WI_SIZE(a0),a0
        addq.w  #1,d1
        bra.s   .each
.done:  movem.l (sp)+,d1/a0
        rts

; ── Pressed, typed ──────────────────────────────────────────────────────────

; Pressed at D1, D2 (D3: a double-click …): a row chosen (twice: shown), or a button
press:  move.l  d1,d5
        move.l  d2,d6
        tst.l   info
        beq     none
        moveq   #1,d7                           ; the buttons
.btn:   bsr     button_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .button
        dbf     d7,.btn
        move.l  d6,d0                           ; a row
        sub.l   #ROWS_Y,d0
        bmi     none
        divu.w  #ROW_H,d0
        cmp.w   nrows,d0
        bhs     none
        moveq   #0,d1
        move.w  buttons_y,d1
        cmp.l   d1,d6
        bge     none
        add.w   top,d0
        cmp.w   nrows,d0
        bhs     none
        lea     rows,a0
        add.w   d0,d0
        move.w  (a0,d0.w),sel
        btst    #4,d3                           ; a double-click: shown
        bne     show
        bra     redraw
.button:
        tst.w   d7
        bne     show
        bra     quit

; A character (D1), or a key (D1 = 0, D2): Up and Down choose, Return shows, Delete closes
key:    tst.l   d1
        bne     none
        tst.l   info
        beq     none
        cmp.w   #KEY_RETURN,d2
        beq     show
        cmp.w   #KEY_ENTER,d2
        beq     show
        cmp.w   #KEY_DELETE,d2
        beq     quit
        cmp.w   #KEY_BACKSPACE,d2
        beq     quit
        moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        bne     none
.move:  move.l  info,a5
        bsr     make_rows
        moveq   #0,d1                           ; the row chosen now (none: before the first)
        lea     rows,a0
.find:  cmp.w   nrows,d1
        bhs.s   .from
        move.w  d1,d2
        add.w   d2,d2
        move.w  sel,d3
        cmp.w   (a0,d2.w),d3
        beq.s   .found
        addq.w  #1,d1
        bra.s   .find
.from:  moveq   #-1,d1
        tst.w   d0
        bpl.s   .found
        move.w  nrows,d1
.found: add.w   d0,d1
        bmi     none
        cmp.w   nrows,d1
        bhs     none
        add.w   d1,d1
        move.w  (a0,d1.w),sel
        move.w  #1,follow
        bra     redraw

; Show: the window chosen brought to the front
show:   move.w  sel,d0
        bmi     beep_none
        ext.l   d0
        move.l  d0,a0
        move.l  #APP_FRONT|APP_REDRAW,d0
        rts

; Close: the window chosen closed, as its close button closes it
quit:   move.w  sel,d0
        bmi     beep_none
        ext.l   d0
        move.l  d0,a0
        move.l  #APP_QUIT|APP_REDRAW,d0
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The tenths of a percent D0 after A1: "23.4 %"
tenths: movem.l d0-d1,-(sp)
        divu.w  #10,d0
        move.l  d0,d1
        swap    d1
        and.l   #$FFFF,d0
        bsr     number
        move.b  #'.',(a1)+
        moveq   #0,d0
        move.w  d1,d0
        bsr     number
        lea     txt_percent,a0
        bsr     append
        movem.l (sp)+,d0-d1
        rts

; The bytes D0 after A1: "512 KB", "3.1 MB"
size_text:
        movem.l d0-d1/a0,-(sp)
        cmp.l   #$100000,d0
        bhs.s   .mb
        add.l   #512,d0
        lsr.l   #8,d0
        lsr.l   #2,d0
        bsr     number
        lea     txt_kb,a0
        bsr     append
        bra.s   .done
.mb:    lsr.l   #8,d0                           ; tenths of a MB: (bytes / 1024) · 10 / 1024
        lsr.l   #2,d0
        mulu.l  #10,d0
        add.l   #512,d0
        lsr.l   #8,d0
        lsr.l   #2,d0
        divu.w  #10,d0
        move.l  d0,d1
        swap    d1
        and.l   #$FFFF,d0
        bsr     number
        move.b  #'.',(a1)+
        moveq   #0,d0
        move.w  d1,d0
        bsr     number
        lea     txt_mb,a0
        bsr     append
.done:  movem.l (sp)+,d0-d1/a0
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
        bra     none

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

        data

kind_names:
        dc.l    txt_k_folder,txt_k_app,txt_k_picture,txt_k_other

title:          dc.b    "Activity Monitor",0
txt_noinfo:     dc.b    "This NovaOS does not tell what it is doing.",0
txt_inuse:      dc.b    "CPU in use  ",0
txt_novaos_share:
                dc.b    "System  ",0
txt_apps_share: dc.b    "Apps  ",0
txt_free_share: dc.b    "Free  ",0
txt_h_name:     dc.b    "Window",0
txt_h_kind:     dc.b    "Kind",0
txt_h_cpu:      dc.b    "CPU",0
txt_h_memory:   dc.b    "Memory",0
txt_novaos:     dc.b    "NovaOS",0
txt_k_system:   dc.b    "System",0
txt_k_folder:   dc.b    "Folder",0
txt_k_app:      dc.b    "App",0
txt_k_picture:  dc.b    "Picture",0
txt_k_other:    dc.b    "Window",0
txt_untitled:   dc.b    "Untitled",0
txt_show:       dc.b    "Show",0
txt_close:      dc.b    "Close",0
txt_m_novaos:   dc.b    "NovaOS ",0
txt_m_apps:     dc.b    "Apps ",0
txt_m_free:     dc.b    "Free ",0
txt_percent:    dc.b    " %",0
txt_kb:         dc.b    " KB",0
txt_mb:         dc.b    " MB",0
txt_none:       dc.b    0
        even
icon_pic:       incbin  "monitor_icon.bin"

        bss

info:           ds.l    1                       ; NovaOS's information (NI_…), or 0
rows:           ds.w    MAX_ROWS                ; the rows' windows (−2 NovaOS)
nrows:          ds.w    1
sel:            ds.w    1                       ; the window chosen (−2 NovaOS, −1 none)
seen_at:        ds.w    1                       ; the second last drawn
win_w:          ds.w    1
win_h:          ds.w    1
buttons_y:      ds.w    1
top:            ds.w    1                       ; the first row shown
follow:         ds.w    1                       ; the row chosen to be shown
bar_y:          ds.w    1
line_buf:       ds.b    64
num_buf:        ds.b    16
