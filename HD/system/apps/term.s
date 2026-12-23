; Term: a terminal for other computers, an app for NovaOS (see the manual's Apps): a telnet BBS, a
; Unix computer's login, anything that speaks VT100 or ANSI. Over a connection the host makes
; (HOST_OPEN of tcp:// or tls://, the manual's System); the screen is the app's own.
;
; At the top the address: typed and Return connects (host, host:port, telnet://host:port: port 23
; when it says none; tls://host:port encrypted; ssh://user@host[:port] or user@host: SSH, the host
; logging in and asking for the password through the screen, HOST_NETSIZE telling it the size). Below it the screen, as many columns and rows as
; the window has room for (the other end told, telnet's NAWS): VT100's and ANSI's codes (the cursor
; moved, lines and screens erased, lines put in and taken out, a scrolling region, 16 colours, 256
; and 24-bit ones as near as NovaOS has them, bold, reverse, the second screen full-screen programs
; use, DEC's line drawing), UTF-8 or the IBM PC's characters (CP437, for BBSes): their lines, boxes,
; blocks and shades drawn by the app, as the font has none. Telnet's options answered: its type
; (ANSI), its size, echo and suppress-go-ahead.
;
; Its addresses: /system/Term Addresses.txt, a line each, a name | the address | a user | a password
; (the last two if wanted), in Term's menu (Addresses): one chosen connects; Add This Address puts the
; address field's in, Edit Addresses opens the file in the editor. Connected to one of them, its user
; and password are given when the line the cursor is on ends with login: (user:, username:, name:)
; or password:, each once.
;
; Keys go to the other computer: letters, Return, Backspace (DEL, or ^H: Term's menu), Tab, Esc,
; Ctrl+letters, the arrows, Home, End, Page Up and Down, Delete, F1 to F12; Cmd+V pastes. Shift+Page
; Up and Down and the wheel scroll back through what went off the top. The address and the
; character set are kept with its window.
;
; Build:  double-click term.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../sdk -o term.app term.s

        include "nova68.i"

PAD             equ     4
CW              equ     6                       ; a cell: a letter's width (STYLE_FIXED) …
CH              equ     11                      ; … and a line's height
BAR_H           equ     15                      ; the address, at the top
TOP             equ     BAR_H+2                 ; the screen's top
COLS_MAX        equ     160
ROWS_MAX        equ     64
ROW_BYTES       equ     COLS_MAX*4              ; a row: each cell a long, its character << 16 | fg << 8 | bg
SCR_BYTES       equ     ROWS_MAX*ROW_BYTES
SB_MAX          equ     500                     ; rows kept that went off the top
W               equ     (80*CW)+(2*PAD)             ; its contents' size at first: 80 × 24
H               equ     TOP+(24*CH)+PAD
ADDR_MAX        equ     120
RX_CHUNK        equ     4096
PARAMS_MAX      equ     16
BOOK_MAX        equ     24                      ; the addresses, at most
B_NAME          equ     0                       ; each: its name …
B_ADDR          equ     40                      ; … the address (ADDR_MAX) …
B_USER          equ     B_ADDR+ADDR_MAX         ; … a user …
B_PASS          equ     B_USER+40               ; … a password
BOOK_ENTRY      equ     B_PASS+56
BOOK_FILE_MAX   equ     8192

; The keep block (NovaOS keeps it with its window): no file, then
K_ADDR          equ     4                       ; the last address (ADDR_MAX)
K_CP437         equ     K_ADDR+ADDR_MAX         ; 1: the IBM PC's characters
K_BS            equ     K_CP437+1               ; 1: Backspace sends ^H

; NovaOS's palette, and its colour cube (76 + r·30 + g·5 + b)
C_BAR           equ     112                     ; the address bar: a dark grey
C_BARTEXT       equ     67                      ; silver: a light grey, in every look
C_DIMTEXT       equ     8
C_CURSOR        equ     67
FG_DEFAULT      equ     184                     ; ANSI's white (170, 170, 170) …
BG_DEFAULT      equ     76                      ; … on black

; The parser's states
S_GROUND        equ     0
S_ESC           equ     1
S_CSI           equ     2
S_OSC           equ     3                       ; (until BEL or ESC \)
S_CHARSET0      equ     4                       ; ESC ( : G0's set
S_CHARSET1      equ     5                       ; ESC ) : G1's
S_SKIP1         equ     6                       ; ESC # and the like: one more byte left out
S_DCS           equ     7                       ; (until ESC \)
S_OSC_ESC       equ     8

; Telnet
IAC             equ     255
T_SE            equ     240
T_SB            equ     250
T_WILL          equ     251
T_WONT          equ     252
T_DO            equ     253
T_DONT          equ     254
O_BINARY        equ     0
O_ECHO          equ     1
O_SGA           equ     3
O_TTYPE         equ     24
O_NAWS          equ     31
TN_DATA         equ     0                       ; its states
TN_IAC          equ     1
TN_OPT          equ     2                       ; after WILL, WONT, DO or DONT
TN_SB           equ     3
TN_SB_IAC       equ     4

; Keys beyond nova68.i's
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_F1          equ     $3A
KEY_F12         equ     $45
KEY_TAB         equ     $2B

; Its menu's items
M_CONNECT       equ     1
M_DISCONNECT    equ     2
M_CP437         equ     3
M_UTF8          equ     4
M_BS            equ     5
M_DEL           equ     6
M_CLEAR         equ     7
M_ADD           equ     8                       ; the address field's into the addresses
M_EDITBOOK      equ     9                       ; the addresses' file in the editor
M_NOBOOK        equ     10                      ; (none yet)
M_ADDR0         equ     16                      ; … to M_ADDR0+BOOK_MAX−1: one of them

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (2*SCR_BYTES)+(SB_MAX*ROW_BYTES)    ; memory after its BSS: its two screens and what scrolled off
        dc.l    0
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_FILLS|APPK_INTERNET

event:  bsr     ticks
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     close
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, closed ──────────────────────────────────────────────────────────

open:   move.l  d1,d7
        lea     room,a0
        move.l  a0,scr_main
        add.l   #SCR_BYTES,a0
        move.l  a0,scr_alt
        add.l   #SCR_BYTES,a0
        move.l  a0,sback
        move.w  #80,cols
        move.w  #24,rows
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     term_reset
        clr.b   keep                            ; (no file)
        tst.l   d7
        bne.s   .kept
        clr.b   keep+K_ADDR
        clr.b   keep+K_CP437
        clr.b   keep+K_BS
.kept:  lea     keep+K_ADDR,a0                  ; the last address, to connect again with Return
        lea     addr,a1
        bsr     copy_str
        bsr     addr_end
        move.l  #-1,acur                        ; (the cursor at its end)
        bsr     book_made                       ; (its addresses' file, made the first time)
        bsr     read_book
        lea     txt_welcome,a0
        bsr     local
        bra     none

; Its window closes, or NovaOS makes way: the connection closed
close:  tst.l   link
        beq     none
        move.l  link,d1
        rom     ROM_CLOSE
        clr.l   link
        bra     none

; ── The screen: its state ───────────────────────────────────────────────────

; As switched on: the main screen, empty, the cursor at the top left, colours as they were
term_reset:
        move.l  scr_main,scr
        clr.w   alt_on
        bsr     sgr_reset
        clr.w   cx
        clr.w   cy
        clr.w   wrap_next
        clr.w   region_top
        move.w  rows,d0
        subq.w  #1,d0
        move.w  d0,region_bot
        move.w  #1,cursor_on
        clr.w   app_cursor
        clr.w   g0_gfx
        clr.w   g1_gfx
        clr.w   shifted
        clr.w   state
        clr.w   utf_left
        move.l  scr_main,a0
        bsr     clear_screen_at
        move.l  scr_alt,a0
        bsr     clear_screen_at
        move.w  #1,dirty
        rts

; The screen A0 all spaces in the default colours
clear_screen_at:
        movem.l d0-d1/a0,-(sp)
        move.l  #(' '<<16)|(FG_DEFAULT<<8)|BG_DEFAULT,d0
        move.l  #SCR_BYTES/4-1,d1
.c:     move.l  d0,(a0)+
        subq.l  #1,d1
        bpl.s   .c
        movem.l (sp)+,d0-d1/a0
        rts

sgr_reset:
        move.w  #16,s_fg                        ; (16: the default)
        move.w  #16,s_bg
        clr.w   s_bold
        clr.w   s_rev
        bra     sgr_colours

; The colours a cell is written in, from the SGR state: bold makes ANSI's dark colours bright,
; reverse swaps them → cur_fg, cur_bg (palette indices); blank: a space in them (erasing)
sgr_colours:
        movem.l d0-d1/a0,-(sp)
        move.w  s_fg,d0
        cmp.w   #16,d0
        bne.s   .fg
        moveq   #7,d0                           ; (the default: white, bright when bold)
.fg:    cmp.w   #8,d0
        bhs.s   .fgok
        tst.w   s_bold
        beq.s   .fgok
        addq.w  #8,d0
.fgok:  bsr     colour_of                       ; → D0
        move.w  d0,d1
        move.w  s_bg,d0
        cmp.w   #16,d0
        bne.s   .bg
        move.w  #256+BG_DEFAULT,d0
.bg:    bsr     colour_of
        tst.w   s_rev
        beq.s   .set
        exg     d0,d1
.set:   move.b  d1,cur_fg
        move.b  d0,cur_bg
        moveq   #0,d0
        move.b  cur_fg,d0
        lsl.l   #8,d0
        move.b  cur_bg,d0
        or.l    #' '<<16,d0
        move.l  d0,blank
        movem.l (sp)+,d0-d1/a0
        rts

; D0 = an ANSI colour (0–15), or 256 + a palette index → D0 = the palette index
colour_of:
        cmp.w   #256,d0
        blo.s   .ansi
        sub.w   #256,d0
        rts
.ansi:  and.w   #15,d0
        move.l  a0,-(sp)
        lea     ansi_colours,a0
        move.b  (a0,d0.w),d0
        and.w   #$FF,d0
        move.l  (sp)+,a0
        rts

; Row D0 of the screen shown → A0
row_at: move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #ROW_BYTES,d0
        move.l  scr,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Cell (cx, cy) → A0
cell_at:
        move.l  d0,-(sp)
        move.w  cy,d0
        bsr     row_at
        moveq   #0,d0
        move.w  cx,d0
        lsl.l   #2,d0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Cells D1 to D2 (not included) of row D0 blank
blank_cells:
        movem.l d1-d2/a0,-(sp)
        bsr     row_at
        sub.w   d1,d2
        ble.s   .done
        and.l   #$FFFF,d1
        lsl.l   #2,d1
        add.l   d1,a0
        subq.w  #1,d2
.c:     move.l  blank,(a0)+
        dbf     d2,.c
.done:  movem.l (sp)+,d1-d2/a0
        rts

; Row D0 blank, all of it
blank_row:
        movem.l d1-d2,-(sp)
        moveq   #0,d1
        move.w  cols,d2
        bsr     blank_cells
        movem.l (sp)+,d1-d2
        rts

; The rows from D0 to D1 (included) scrolled up D2 rows, those coming in at the foot blank; the top
; row of the whole main screen kept to scroll back to
scroll_up:
        movem.l d0-d4/a0-a1,-(sp)
        tst.w   d2
        ble     .done
.one:   tst.w   d0                              ; off the top of the main screen: kept
        bne.s   .move
        tst.w   alt_on
        bne.s   .move
        bsr     keep_row
.move:  move.w  d0,d3
.row:   cmp.w   d1,d3
        bhs.s   .last
        move.w  d3,d0
        addq.w  #1,d0
        bsr     row_at
        move.l  a0,a1
        move.w  d3,d0
        bsr     row_at
        move.w  #COLS_MAX-1,d4
.cp:    move.l  (a1)+,(a0)+
        dbf     d4,.cp
        addq.w  #1,d3
        bra.s   .row
.last:  move.w  d1,d0
        bsr     blank_row
        movem.l (sp),d0-d1                      ; (the region again)
        subq.w  #1,d2
        bne.s   .one
.done:  move.w  #1,dirty
        movem.l (sp)+,d0-d4/a0-a1
        rts

; The rows from D0 to D1 scrolled down D2 rows, those coming in at the top blank
scroll_down:
        movem.l d0-d4/a0-a1,-(sp)
        tst.w   d2
        ble.s   .done
.one:   move.w  d1,d3
.row:   cmp.w   d0,d3
        bls.s   .first
        movem.l d0,-(sp)
        move.w  d3,d0
        subq.w  #1,d0
        bsr     row_at
        move.l  a0,a1
        move.w  d3,d0
        bsr     row_at
        movem.l (sp)+,d0
        move.w  #COLS_MAX-1,d4
.cp:    move.l  (a1)+,(a0)+
        dbf     d4,.cp
        subq.w  #1,d3
        bra.s   .row
.first: bsr     blank_row
        subq.w  #1,d2
        bne.s   .one
.done:  move.w  #1,dirty
        movem.l (sp)+,d0-d4/a0-a1
        rts

; Row 0 of the main screen kept, the oldest forgotten when there are SB_MAX
keep_row:
        movem.l d0-d1/a0-a1,-(sp)
        cmp.w   #SB_MAX,sb_count
        blo.s   .more
        addq.w  #1,sb_top
        cmp.w   #SB_MAX,sb_top
        blo.s   .slot
        clr.w   sb_top
        bra.s   .slot
.more:  addq.w  #1,sb_count
.slot:  move.w  sb_count,d0
        subq.w  #1,d0
        bsr     sb_row                          ; → A1
        move.l  scr_main,a0
        move.w  #COLS_MAX-1,d1
.cp:    move.l  (a0)+,(a1)+
        dbf     d1,.cp
        tst.w   sb_view                         ; scrolled back: what is shown stays
        beq.s   .done
        addq.w  #1,sb_view
        move.w  sb_count,d0
        cmp.w   sb_view,d0
        bhs.s   .done
        move.w  d0,sb_view
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Kept row D0 (from the oldest) → A1
sb_row: move.l  d0,-(sp)
        and.l   #$FFFF,d0
        add.w   sb_top,d0
        cmp.w   #SB_MAX,d0
        blo.s   .in
        sub.w   #SB_MAX,d0
.in:    mulu.w  #ROW_BYTES,d0
        move.l  sback,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; ── What comes: the parser ──────────────────────────────────────────────────

; The byte D0 from the other end (after telnet's): a character's (UTF-8, or the IBM PC's), or a
; code's
term_byte:
        movem.l d0-d7/a0-a2,-(sp)
        and.l   #$FF,d0
        cmp.w   #S_GROUND,state                 ; in a code's sequence: bytes as they are
        bne     .code
        tst.b   keep+K_CP437
        bne     .cp437
        tst.w   utf_left                        ; UTF-8
        beq.s   .first
        move.b  d0,d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .bad
        move.l  utf_cp,d1
        lsl.l   #6,d1
        and.b   #$3F,d0
        or.b    d0,d1
        move.l  d1,utf_cp
        subq.w  #1,utf_left
        bne     .done
        move.l  d1,d0
        bra     .char
.bad:   clr.w   utf_left                        ; (not UTF-8 after all: a ? for it, then this byte)
        move.l  d0,-(sp)
        moveq   #'?',d0
        bsr     put_char
        move.l  (sp)+,d0
.first: cmp.b   #$80,d0
        blo.s   .char
        moveq   #0,d1
        move.b  d0,d1
        cmp.b   #$E0,d1
        bhs.s   .three
        cmp.b   #$C0,d1
        blo.s   .latin
        and.l   #$1F,d1
        move.w  #1,utf_left
        bra.s   .start
.three: cmp.b   #$F0,d1
        bhs.s   .four
        and.l   #$0F,d1
        move.w  #2,utf_left
        bra.s   .start
.four:  and.l   #$07,d1
        move.w  #3,utf_left
.start: move.l  d1,utf_cp
        bra     .done
.latin: bra.s   .char                           ; (a lone later byte: as Latin-1)
.cp437: cmp.b   #$80,d0
        blo.s   .char
        lea     cp437,a0
        sub.w   #$80,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        and.l   #$FFFF,d0
.char:  bsr     term_char
        bra.s   .done
.code:  bsr     term_char
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The character D0 (Unicode): a control code, part of an escape sequence, or one to show
term_char:
        move.w  state,d1
        cmp.w   #S_GROUND,d1
        beq.s   .ground
        cmp.w   #S_ESC,d1
        beq     esc_char
        cmp.w   #S_CSI,d1
        beq     csi_char
        cmp.w   #S_OSC,d1
        beq     osc_char
        cmp.w   #S_OSC_ESC,d1
        beq     osc_esc
        cmp.w   #S_DCS,d1
        beq     osc_char
        cmp.w   #S_CHARSET0,d1
        beq     charset0
        cmp.w   #S_CHARSET1,d1
        beq     charset1
        clr.w   state                           ; (S_SKIP1: this one left out)
        rts
.ground:
        cmp.l   #32,d0
        blo.s   control
        cmp.l   #127,d0
        beq.s   .none
        bra     put_char
.none:  rts

; A control code (C0)
control:
        cmp.b   #27,d0
        beq.s   .esc
        cmp.b   #13,d0
        beq.s   .cr
        cmp.b   #10,d0
        beq     line_feed
        cmp.b   #11,d0
        beq     line_feed
        cmp.b   #12,d0
        beq     line_feed
        cmp.b   #8,d0
        beq.s   .bs
        cmp.b   #9,d0
        beq.s   .tab
        cmp.b   #7,d0
        beq     beep
        cmp.b   #14,d0
        beq.s   .so
        cmp.b   #15,d0
        beq.s   .si
        rts
.esc:   move.w  #S_ESC,state
        rts
.cr:    clr.w   cx
        clr.w   wrap_next
        rts
.bs:    clr.w   wrap_next
        tst.w   cx
        beq.s   .xx
        subq.w  #1,cx
.xx:    rts
.tab:   move.w  cx,d0
        addq.w  #8,d0
        and.w   #~7,d0
        move.w  cols,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        bls.s   .t
        move.w  d1,d0
.t:     move.w  d0,cx
        rts
.so:    move.w  #1,shifted
        rts
.si:    clr.w   shifted
        rts

; LF: the next row, the region scrolled at its foot
line_feed:
        clr.w   wrap_next
        move.w  cy,d0
        cmp.w   region_bot,d0
        bne.s   .down
        move.w  region_top,d0
        move.w  region_bot,d1
        moveq   #1,d2
        bra     scroll_up
.down:  move.w  rows,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        bhs.s   .done
        addq.w  #1,cy
.done:  rts

; RI: the row above, the region scrolled down at its top
reverse_index:
        move.w  cy,d0
        cmp.w   region_top,d0
        bne.s   .up
        move.w  region_top,d0
        move.w  region_bot,d1
        moveq   #1,d2
        bra     scroll_down
.up:    tst.w   cy
        beq.s   .done
        subq.w  #1,cy
.done:  rts

; The character D0 put at the cursor in the colours now, the cursor on (to the next line first if
; the last went in the last column)
put_char:
        movem.l d0-d1/a0,-(sp)
        tst.w   shifted                         ; DEC's line drawing, in the set chosen
        bne.s   .g1
        tst.w   g0_gfx
        beq.s   .plain
        bra.s   .gfx
.g1:    tst.w   g1_gfx
        beq.s   .plain
.gfx:   cmp.l   #$5F,d0
        blo.s   .plain
        cmp.l   #$7E,d0
        bhi.s   .plain
        lea     dec_gfx,a0
        sub.w   #$5F,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        and.l   #$FFFF,d0
.plain: cmp.l   #$FFFF,d0                       ; (beyond the BMP: a ?)
        bls.s   .bmp
        moveq   #'?',d0
.bmp:   tst.w   wrap_next
        beq.s   .put
        clr.w   wrap_next
        clr.w   cx
        move.l  d0,-(sp)
        bsr     line_feed
        move.l  (sp)+,d0
.put:   bsr     cell_at
        swap    d0
        clr.w   d0
        move.b  cur_fg,d1
        lsl.w   #8,d1
        move.b  cur_bg,d1
        move.w  d1,d0
        move.l  d0,(a0)
        move.w  cx,d0
        addq.w  #1,d0
        cmp.w   cols,d0
        blo.s   .on
        move.w  #1,wrap_next                    ; (the last column: the next one wraps)
        bra.s   .done
.on:    move.w  d0,cx
.done:  move.w  #1,dirty
        movem.l (sp)+,d0-d1/a0
        rts

; After ESC
esc_char:
        clr.w   state
        cmp.b   #'[',d0
        beq.s   .csi
        cmp.b   #']',d0
        beq.s   .osc
        cmp.b   #'P',d0
        beq.s   .dcs
        cmp.b   #'(',d0
        beq.s   .g0
        cmp.b   #')',d0
        beq.s   .g1
        cmp.b   #'#',d0
        beq     .skip
        cmp.b   #'%',d0
        beq.s   .skip
        cmp.b   #'7',d0
        beq     save_cursor
        cmp.b   #'8',d0
        beq     restore_cursor
        cmp.b   #'D',d0
        beq     line_feed
        cmp.b   #'M',d0
        beq     reverse_index
        cmp.b   #'E',d0
        beq.s   .nel
        cmp.b   #'c',d0
        beq     term_reset
        rts                                     ; (ESC = and ESC >, the keypad's modes: as they are)
.csi:   move.w  #S_CSI,state
        clr.w   nparams
        clr.w   params
        clr.w   csi_private
        clr.w   csi_digits
        rts
.osc:   move.w  #S_OSC,state
        rts
.dcs:   move.w  #S_DCS,state
        rts
.g0:    move.w  #S_CHARSET0,state
        rts
.g1:    move.w  #S_CHARSET1,state
        rts
.skip:  move.w  #S_SKIP1,state
        rts
.nel:   clr.w   cx
        bra     line_feed

; ESC ( and ESC ): 0 DEC's line drawing, else (B …) plain
charset0:
        clr.w   state
        clr.w   g0_gfx
        cmp.b   #'0',d0
        bne.s   .done
        move.w  #1,g0_gfx
.done:  rts
charset1:
        clr.w   state
        clr.w   g1_gfx
        cmp.b   #'0',d0
        bne.s   .done
        move.w  #1,g1_gfx
.done:  rts

; An OSC (a title …) or DCS: left out, to BEL or ESC \
osc_char:
        cmp.b   #7,d0
        beq.s   .end
        cmp.b   #27,d0
        bne.s   .done
        move.w  #S_OSC_ESC,state
.done:  rts
.end:   clr.w   state
        rts
osc_esc:
        clr.w   state
        rts

; In a CSI: its params (numbers between ;), a ? (or > =) before them, then its letter
csi_char:
        cmp.b   #'0',d0
        blo.s   .notdigit
        cmp.b   #'9',d0
        bhi.s   .notdigit
        moveq   #0,d1
        move.w  nparams,d1
        cmp.w   #PARAMS_MAX,d1
        bhs.s   .done
        lea     params,a0
        move.w  (a0,d1.w*2),d2
        mulu.w  #10,d2
        sub.b   #'0',d0
        add.w   d0,d2
        move.w  d2,(a0,d1.w*2)
        move.w  #1,csi_digits
.done:  rts
.notdigit:
        cmp.b   #';',d0
        beq.s   .next
        cmp.b   #':',d0
        beq.s   .next
        cmp.b   #'?',d0
        beq.s   .private
        cmp.b   #'>',d0
        beq.s   .private
        cmp.b   #'=',d0
        beq.s   .private
        cmp.b   #$40,d0
        blo.s   .done                           ; (intermediates: left out)
        clr.w   state
        cmp.w   #PARAMS_MAX,nparams             ; the last param counted
        bhs.s   .final
        addq.w  #1,nparams
.final: bra     csi_final
.next:  cmp.w   #PARAMS_MAX-1,nparams
        bhs.s   .done
        addq.w  #1,nparams
        moveq   #0,d1
        move.w  nparams,d1
        lea     params,a0
        clr.w   (a0,d1.w*2)
        rts
.private:
        move.w  d0,csi_private
        rts

; Param D1 → D0, or D2 if it is not there or 0
param:  cmp.w   nparams,d1
        bhs.s   .none
        move.l  a0,-(sp)
        lea     params,a0
        moveq   #0,d0
        move.w  (a0,d1.w*2),d0
        move.l  (sp)+,a0
        tst.w   d0
        bne.s   .done
.none:  move.l  d2,d0
.done:  rts

; Param 0 → D0, 1 if it is none or 0
param1: moveq   #0,d1
        moveq   #1,d2
        bra.s   param

; The CSI's letter D0: what it does
csi_final:
        tst.w   csi_private
        bne     csi_private_final
        lea     csi_table,a0
.find:  move.w  (a0)+,d1
        beq.s   .none
        move.l  (a0)+,a1
        cmp.b   d1,d0
        bne.s   .find
        jmp     (a1)
.none:  rts

csi_cuu:
        bsr     param1
        move.w  cy,d1
        sub.w   d0,d1
        move.w  region_top,d2                   ; (within the region, if it is in it)
        cmp.w   cy,d2
        bls.s   .lim
        moveq   #0,d2
.lim:   cmp.w   d2,d1
        bge.s   .set
        move.w  d2,d1
.set:   move.w  d1,cy
        clr.w   wrap_next
        rts
csi_cud:
        bsr     param1
        move.w  cy,d1
        add.w   d0,d1
        move.w  region_bot,d2
        cmp.w   cy,d2
        bhs.s   .lim
        move.w  rows,d2
        subq.w  #1,d2
.lim:   cmp.w   d2,d1
        ble.s   .set
        move.w  d2,d1
.set:   move.w  d1,cy
        clr.w   wrap_next
        rts
csi_cuf:
        bsr     param1
        add.w   cx,d0
        bra.s   set_col
csi_cub:
        bsr     param1
        move.w  cx,d1
        sub.w   d0,d1
        move.w  d1,d0
        bra.s   set_col
csi_cha:
        bsr     param1
        subq.w  #1,d0
; The column D0, kept on the screen
set_col:
        tst.w   d0
        bpl.s   .pos
        moveq   #0,d0
.pos:   move.w  cols,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        ble.s   .in
        move.w  d1,d0
.in:    move.w  d0,cx
        clr.w   wrap_next
        rts
; The row D0, kept on the screen
set_row:
        tst.w   d0
        bpl.s   .pos
        moveq   #0,d0
.pos:   move.w  rows,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        ble.s   .in
        move.w  d1,d0
.in:    move.w  d0,cy
        clr.w   wrap_next
        rts
csi_cnl:
        bsr     csi_cud
        clr.w   cx
        rts
csi_cpl:
        bsr     csi_cuu
        clr.w   cx
        rts
csi_vpa:
        bsr     param1
        subq.w  #1,d0
        bra.s   set_row
csi_cup:
        bsr     param1
        subq.w  #1,d0
        bsr.s   set_row
        moveq   #1,d1
        moveq   #1,d2
        bsr     param
        subq.w  #1,d0
        bra.s   set_col

; ED: 0 from the cursor on, 1 to it, 2 (and 3) all
csi_ed: moveq   #0,d1
        moveq   #0,d2
        bsr     param
        cmp.w   #1,d0
        beq.s   .before
        cmp.w   #2,d0
        bhs.s   .all
        bsr     el_after
        move.w  cy,d0
.down:  addq.w  #1,d0
        cmp.w   rows,d0
        bhs.s   .done
        bsr     blank_row
        bra.s   .down
.before:
        bsr     el_before
        move.w  cy,d0
.up:    subq.w  #1,d0
        bmi.s   .done
        bsr     blank_row
        bra.s   .up
.all:   moveq   #0,d0
.row:   cmp.w   rows,d0
        bhs.s   .done
        bsr     blank_row
        addq.w  #1,d0
        bra.s   .row
.done:  move.w  #1,dirty
        rts

; EL: 0 from the cursor on, 1 to it, 2 all the row
csi_el: moveq   #0,d1
        moveq   #0,d2
        bsr     param
        cmp.w   #1,d0
        beq.s   el_before
        cmp.w   #2,d0
        beq.s   el_all
el_after:
        move.w  cy,d0
        move.w  cx,d1
        move.w  cols,d2
        bsr     blank_cells
        move.w  #1,dirty
        rts
el_all: move.w  cy,d0
        bsr     blank_row
        move.w  #1,dirty
        rts
el_before:
        move.w  cy,d0
        moveq   #0,d1
        move.w  cx,d2
        addq.w  #1,d2
        bsr     blank_cells
        move.w  #1,dirty
        rts

; ECH: D0 cells blank from the cursor
csi_ech:
        bsr     param1
        move.w  cx,d1
        move.w  d1,d2
        add.w   d0,d2
        cmp.w   cols,d2
        bls.s   .in
        move.w  cols,d2
.in:    move.w  cy,d0
        bsr     blank_cells
        move.w  #1,dirty
        rts

; IL and DL: rows put in or taken out at the cursor (within the region)
csi_il: bsr     param1
        move.w  d0,d2
        move.w  cy,d0
        move.w  region_bot,d1
        cmp.w   d1,d0
        bhi.s   .no
        clr.w   cx
        bra     scroll_down
.no:    rts
csi_dl: bsr     param1
        move.w  d0,d2
        move.w  cy,d0
        move.w  region_bot,d1
        cmp.w   d1,d0
        bhi.s   .no
        clr.w   cx
        move.w  alt_on,-(sp)                    ; (not kept to scroll back to)
        move.w  #1,alt_on
        bsr     scroll_up
        move.w  (sp)+,alt_on
.no:    rts

; ICH and DCH: cells put in or taken out at the cursor, the rest of the row moved
csi_ich:
        bsr     param1
        move.w  d0,d3
        move.w  cy,d0
        bsr     row_at
        move.w  cols,d1
        subq.w  #1,d1                           ; from the last column back
.mv:    move.w  d1,d2
        sub.w   d3,d2
        cmp.w   cx,d2
        blt.s   .fill
        move.l  (a0,d2.w*4),(a0,d1.w*4)
        subq.w  #1,d1
        bra.s   .mv
.fill:  cmp.w   cx,d1
        blt.s   .done
        move.l  blank,(a0,d1.w*4)
        subq.w  #1,d1
        bra.s   .fill
.done:  move.w  #1,dirty
        rts
csi_dch:
        bsr     param1
        move.w  d0,d3
        move.w  cy,d0
        bsr     row_at
        move.w  cx,d1
.mv:    move.w  d1,d2
        add.w   d3,d2
        cmp.w   cols,d2
        bhs.s   .fill
        move.l  (a0,d2.w*4),(a0,d1.w*4)
        addq.w  #1,d1
        bra.s   .mv
.fill:  cmp.w   cols,d1
        bhs.s   .done
        move.l  blank,(a0,d1.w*4)
        addq.w  #1,d1
        bra.s   .fill
.done:  move.w  #1,dirty
        rts

; SU and SD: the region scrolled
csi_su: bsr     param1
        move.w  d0,d2
        move.w  region_top,d0
        move.w  region_bot,d1
        bra     scroll_up
csi_sd: bsr     param1
        move.w  d0,d2
        move.w  region_top,d0
        move.w  region_bot,d1
        bra     scroll_down

; DECSTBM: the scrolling region (none: all the screen); the cursor to the top left
csi_stbm:
        moveq   #0,d1
        moveq   #1,d2
        bsr     param
        subq.w  #1,d0
        move.w  d0,d3
        moveq   #1,d1
        move.w  rows,d2
        bsr     param
        subq.w  #1,d0
        move.w  rows,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        bls.s   .bot
        move.w  d1,d0
.bot:   cmp.w   d0,d3
        bhs.s   .done                           ; (not a region: as it was)
        move.w  d3,region_top
        move.w  d0,region_bot
        clr.w   cx
        clr.w   cy
        clr.w   wrap_next
.done:  rts

; SGR: the colours and the look
csi_sgr:
        tst.w   nparams
        bne.s   .some
        bsr     sgr_reset
        rts
.some:  moveq   #0,d4                           ; the param looked at
.next:  cmp.w   nparams,d4
        bhs     .done
        lea     params,a0
        move.w  (a0,d4.w*2),d0
        addq.w  #1,d4
        tst.w   d0
        bne.s   .n0
        bsr     sgr_reset
        bra.s   .next
.n0:    cmp.w   #1,d0
        bne.s   .n1
        move.w  #1,s_bold
        bra.s   .next
.n1:    cmp.w   #7,d0
        bne.s   .n7
        move.w  #1,s_rev
        bra.s   .next
.n7:    cmp.w   #22,d0
        bne.s   .n22
        clr.w   s_bold
        bra.s   .next
.n22:   cmp.w   #27,d0
        bne.s   .n27
        clr.w   s_rev
        bra.s   .next
.n27:   cmp.w   #30,d0
        blo.s   .next
        cmp.w   #37,d0
        bhi.s   .n37
        sub.w   #30,d0
        move.w  d0,s_fg
        bra.s   .next
.n37:   cmp.w   #38,d0
        bne.s   .n38
        bsr     sgr_extended
        move.w  d0,s_fg
        bra     .next
.n38:   cmp.w   #39,d0
        bne.s   .n39
        move.w  #16,s_fg
        bra     .next
.n39:   cmp.w   #47,d0
        bhi.s   .n47
        sub.w   #40,d0
        move.w  d0,s_bg
        bra     .next
.n47:   cmp.w   #48,d0
        bne.s   .n48
        bsr     sgr_extended
        move.w  d0,s_bg
        bra     .next
.n48:   cmp.w   #49,d0
        bne.s   .n49
        move.w  #16,s_bg
        bra     .next
.n49:   cmp.w   #90,d0
        blo     .next
        cmp.w   #97,d0
        bhi.s   .n97
        sub.w   #90-8,d0
        move.w  d0,s_fg
        bra     .next
.n97:   cmp.w   #100,d0
        blo     .next
        cmp.w   #107,d0
        bhi     .next
        sub.w   #100-8,d0
        move.w  d0,s_bg
        bra     .next
.done:  bra     sgr_colours

; 38 and 48's colour, the params after them at D4 (moved on): 5;n (256) or 2;r;g;b → D0, an ANSI
; colour or 256 + a palette index
sgr_extended:
        lea     params,a0
        cmp.w   nparams,d4
        bhs     .default
        move.w  (a0,d4.w*2),d0
        addq.w  #1,d4
        cmp.w   #5,d0
        beq.s   .indexed
        cmp.w   #2,d0
        bne     .default
        move.w  d4,d1                           ; r;g;b: the cube's nearest
        addq.w  #3,d1
        cmp.w   nparams,d1
        bhi     .default
        moveq   #0,d0
        move.w  (a0,d4.w*2),d0                  ; r
        mulu.w  #5,d0
        add.w   #127,d0
        divu.w  #255,d0
        mulu.w  #30,d0
        move.w  d0,d2
        moveq   #0,d0
        move.w  2(a0,d4.w*2),d0                 ; g
        mulu.w  #5,d0
        add.w   #127,d0
        divu.w  #255,d0
        mulu.w  #5,d0
        add.w   d0,d2
        moveq   #0,d0
        move.w  4(a0,d4.w*2),d0                 ; b
        lsl.w   #2,d0
        add.w   #127,d0
        divu.w  #255,d0
        add.w   d0,d2
        addq.w  #3,d4
        move.w  d2,d0
        add.w   #256+76,d0
        rts
.indexed:
        cmp.w   nparams,d4
        bhs     .default
        move.w  (a0,d4.w*2),d0
        addq.w  #1,d4
        cmp.w   #16,d0
        blo.s   .done                           ; (ANSI's 16)
        cmp.w   #232,d0
        bhs.s   .grey
        sub.w   #16,d0                          ; the 6 × 6 × 6 cube: NovaOS's 6 × 6 × 5
        ext.l   d0
        divu.w  #36,d0
        move.w  d0,d1                           ; r
        swap    d0
        and.l   #$FFFF,d0
        divu.w  #6,d0
        move.w  d0,d2                           ; g
        swap    d0                              ; b 0–5 → 0–4
        mulu.w  #4,d0
        add.w   #2,d0
        and.l   #$FFFF,d0
        divu.w  #5,d0
        mulu.w  #30,d1
        mulu.w  #5,d2
        add.w   d1,d0
        add.w   d2,d0
        add.w   #256+76,d0
        rts
.grey:  sub.w   #232,d0                         ; 24 greys: the cube's greys
        mulu.w  #5,d0
        add.w   #12,d0
        and.l   #$FFFF,d0
        divu.w  #24,d0                          ; → 0–5
        move.w  d0,d1
        mulu.w  #30+5,d0
        mulu.w  #4,d1
        add.w   #2,d1
        and.l   #$FFFF,d1
        divu.w  #5,d1
        add.w   d1,d0
        add.w   #256+76,d0
        rts
.default:
        moveq   #16,d0
.done:  rts

; DSR: 6 the cursor's place (ESC [ row ; col R), 5 all is well
csi_dsr:
        moveq   #0,d1
        moveq   #0,d2
        bsr     param
        cmp.w   #5,d0
        beq.s   .ok
        cmp.w   #6,d0
        bne.s   .done
        lea     tx_buf,a1
        move.b  #27,(a1)+
        move.b  #'[',(a1)+
        moveq   #0,d0
        move.w  cy,d0
        addq.l  #1,d0
        bsr     put_num
        move.b  #';',(a1)+
        moveq   #0,d0
        move.w  cx,d0
        addq.l  #1,d0
        bsr     put_num
        move.b  #'R',(a1)+
        bra     send_buf
.ok:    lea     txt_dsr_ok,a0
        bra     send_str
.done:  rts

; DA: a VT100 with its advanced video
csi_da: lea     txt_da,a0
        bra     send_str

; s and u: the cursor kept and put back
save_cursor:
        move.w  cx,saved_cx
        move.w  cy,saved_cy
        move.w  s_fg,saved_fg
        move.w  s_bg,saved_bg
        move.w  s_bold,saved_bold
        move.w  s_rev,saved_rev
        rts
restore_cursor:
        move.w  saved_cx,d0
        bsr     set_col
        move.w  saved_cy,d0
        bsr     set_row
        move.w  saved_fg,s_fg
        move.w  saved_bg,s_bg
        move.w  saved_bold,s_bold
        move.w  saved_rev,s_rev
        bra     sgr_colours

; CSI ? n h and l: DEC's modes (1 the cursor keys, 25 the cursor shown, 47 1047 1049 the second screen)
csi_private_final:
        cmp.b   #'h',d0
        beq.s   .set
        cmp.b   #'l',d0
        beq.s   .reset
        rts
.set:   moveq   #1,d3
        bra.s   .modes
.reset: moveq   #0,d3
.modes: moveq   #0,d4
.mode:  cmp.w   nparams,d4
        bhs     .done
        lea     params,a0
        move.w  (a0,d4.w*2),d0
        addq.w  #1,d4
        cmp.w   #1,d0
        bne.s   .m1
        move.w  d3,app_cursor
        bra.s   .mode
.m1:    cmp.w   #25,d0
        bne.s   .m25
        move.w  d3,cursor_on
        move.w  #1,dirty
        bra.s   .mode
.m25:   cmp.w   #47,d0
        beq.s   .alt
        cmp.w   #1047,d0
        beq.s   .alt
        cmp.w   #1049,d0
        bne.s   .mode
        tst.w   d3                              ; 1049: the cursor kept too
        beq.s   .alt
        bsr     save_cursor
.alt:   tst.w   d3
        beq.s   .main
        tst.w   alt_on
        bne.s   .mode
        move.w  #1,alt_on
        move.l  scr_alt,scr
        bsr     clear_alt
        bra.s   .mode
.main:  tst.w   alt_on
        beq.s   .mode
        clr.w   alt_on
        move.l  scr_main,scr
        move.w  #1,dirty
        cmp.w   #1049,d0
        bne     .mode
        bsr     restore_cursor
        bra     .mode
.done:  rts

clear_alt:
        movem.l d0,-(sp)
        moveq   #0,d0
.r:     cmp.w   #ROWS_MAX,d0
        bhs.s   .done
        bsr     blank_row
        addq.w  #1,d0
        bra.s   .r
.done:  move.w  #1,dirty
        movem.l (sp)+,d0
        rts

csi_none:
        rts

; ── Telnet ──────────────────────────────────────────────────────────────────

; The byte D0 from the connection: telnet's commands answered, the rest to the screen
tn_byte:
        movem.l d0-d2/a0-a1,-(sp)
        and.l   #$FF,d0
        move.w  tn_state,d1
        cmp.w   #TN_DATA,d1
        bne.s   .iac
        cmp.b   #IAC,d0
        bne.s   .data
        move.w  #TN_IAC,tn_state
        bra     .done
.data:  bsr     term_byte
        bra     .done
.iac:   cmp.w   #TN_IAC,d1
        bne.s   .opt
        cmp.b   #IAC,d0                         ; IAC IAC: a 255
        bne.s   .cmd
        clr.w   tn_state
        bra.s   .data
.cmd:   cmp.b   #T_SB,d0
        bne.s   .wwdd
        move.w  #TN_SB,tn_state
        clr.w   sb_len
        bra     .done
.wwdd:  cmp.b   #T_WILL,d0
        blo.s   .other
        move.b  d0,tn_verb
        move.w  #TN_OPT,tn_state
        bra     .done
.other: clr.w   tn_state                        ; (NOP, GA …: nothing)
        bra     .done
.opt:   cmp.w   #TN_OPT,d1
        bne.s   .sb
        clr.w   tn_state
        bsr     tn_option
        bra.s   .done
.sb:    cmp.w   #TN_SB,d1
        bne.s   .sbiac
        cmp.b   #IAC,d0
        bne.s   .sbbyte
        move.w  #TN_SB_IAC,tn_state
        bra.s   .done
.sbbyte:
        move.w  sb_len,d1
        cmp.w   #30,d1
        bhs.s   .done
        lea     sb_buf,a0
        move.b  d0,(a0,d1.w)
        addq.w  #1,sb_len
        bra.s   .done
.sbiac: cmp.b   #T_SE,d0
        bne.s   .sbagain
        clr.w   tn_state
        bsr     tn_sub
        bra.s   .done
.sbagain:
        move.w  #TN_SB,tn_state
        bra.s   .sbbyte
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; WILL, WONT, DO or DONT (tn_verb) the option D0: answered
tn_option:
        move.b  tn_verb,d1
        cmp.b   #T_DO,d1
        beq.s   .do
        cmp.b   #T_WILL,d1
        beq.s   .will
        rts                                     ; (WONT, DONT: nothing to say)
.do:    cmp.b   #O_TTYPE,d0
        beq.s   .yes
        cmp.b   #O_NAWS,d0
        beq.s   .naws
        cmp.b   #O_SGA,d0
        beq.s   .yes
        cmp.b   #O_BINARY,d0
        beq.s   .yes
        move.l  #T_WONT,d1
        bra     tn_send3
.yes:   move.l  #T_WILL,d1
        bra     tn_send3
.naws:  move.l  #T_WILL,d1
        bsr     tn_send3
        move.w  #1,naws_on
        bra     send_naws
.will:  cmp.b   #O_ECHO,d0
        beq.s   .ok
        cmp.b   #O_SGA,d0
        beq.s   .ok
        cmp.b   #O_BINARY,d0
        beq.s   .ok
        move.l  #T_DONT,d1
        bra     tn_send3
.ok:    move.l  #T_DO,d1
        bra     tn_send3

; IAC D1 D0
tn_send3:
        lea     tx_buf,a1
        move.b  #IAC,(a1)+
        move.b  d1,(a1)+
        move.b  d0,(a1)+
        bra     send_buf

; A subnegotiation (sb_buf): TTYPE SEND answered with ANSI
tn_sub: cmp.w   #2,sb_len
        blo.s   .done
        cmp.b   #O_TTYPE,sb_buf
        bne.s   .done
        cmp.b   #1,sb_buf+1                     ; (SEND)
        bne.s   .done
        lea     txt_ttype,a0
        lea     tx_buf,a1
        moveq   #txt_ttype_end-txt_ttype-1,d0
.cp:    move.b  (a0)+,(a1)+
        dbf     d0,.cp
        bra     send_buf
.done:  rts

; NAWS: the screen's size told
send_naws:
        tst.w   naws_on
        beq.s   .done
        tst.l   link
        beq.s   .done
        lea     tx_buf,a1
        move.b  #IAC,(a1)+
        move.b  #T_SB,(a1)+
        move.b  #O_NAWS,(a1)+
        clr.b   (a1)+
        move.b  cols+1,(a1)+
        clr.b   (a1)+
        move.b  rows+1,(a1)+
        move.b  #IAC,(a1)+
        move.b  #T_SE,(a1)+
        bra     send_buf
.done:  rts

; ── Sending ─────────────────────────────────────────────────────────────────

; tx_buf to A1 sent
send_buf:
        movem.l d0-d2/a0,-(sp)
        tst.l   link
        beq.s   .done
        move.l  a1,d2
        lea     tx_buf,a0
        sub.l   a0,d2
        beq.s   .done
        move.l  link,d1
        rom     ROM_WRITE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The text A0 sent
send_str:
        movem.l a0-a1,-(sp)
        lea     tx_buf,a1
        bsr     copy_str
        bsr     send_buf
        movem.l (sp)+,a0-a1
        rts

; The byte D0 sent (a 255 doubled, for telnet)
send_byte:
        movem.l a1,-(sp)
        lea     tx_buf,a1
        move.b  d0,(a1)+
        tst.w   ssh_mode
        bne.s   .one
        cmp.b   #IAC,d0
        bne.s   .one
        move.b  d0,(a1)+
.one:   bsr     send_buf
        movem.l (sp)+,a1
        rts

; The character D0 (Unicode) typed, sent as UTF-8, or the IBM PC's byte for it (? if it has none)
send_char:
        movem.l d0-d2/a0-a1,-(sp)
        tst.b   keep+K_CP437
        beq.s   .utf8
        cmp.l   #$80,d0
        blo.s   .byte
        lea     cp437,a0                        ; looked for among the IBM PC's
        moveq   #127,d1
.find:  cmp.w   (a0,d1.w*2),d0
        beq.s   .found
        dbf     d1,.find
        moveq   #'?',d0
        bra.s   .byte
.found: move.w  d1,d0
        add.w   #$80,d0
.byte:  bsr     send_byte
        bra.s   .done
.utf8:  lea     tx_buf,a1
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a1)+
        bra.s   .send
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a1)+
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
        bra.s   .send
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
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
.send:  bsr     send_buf
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

tick:   clr.w   dirty
        addq.w  #1,book_clock                   ; the addresses read again every two seconds (edited
        cmp.w   #120,book_clock                 ; in the editor meanwhile)
        blo.s   .book
        clr.w   book_clock
        bsr     read_book
.book:  cmp.w   infront,d1
        beq.s   .same
        move.w  d1,infront
        move.w  #1,dirty
.same:  bsr     poll
        tst.w   dirty
        beq     none
        bra     redraw

; The connection: made yet? What came, through telnet to the screen
poll:   tst.l   link
        beq     .done
        tst.w   connecting
        beq.s   .read
        move.l  link,HOST+HOST_ARG0
        move.l  #HOST_NETSTATE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     lost
        rol.l   #8,d0
        and.l   #$FF,d0
        cmp.l   #NET_CONNECTING,d0
        beq     .done
        clr.w   connecting
        lea     txt_connected,a0
        bsr     local
.read:  moveq   #8,d7
        clr.w   got
.chunk: move.l  link,d1
        lea     rx_chunk,a0
        move.l  #RX_CHUNK,d2
        rom     ROM_READ
        tst.l   d0
        bmi     lost
        beq.s   .done
        move.l  d0,d6
        move.l  d0,d5
        move.w  #1,got
        lea     rx_chunk,a3
.byte:  moveq   #0,d0
        move.b  (a3)+,d0
        tst.w   ssh_mode                        ; (SSH: no telnet in it)
        beq.s   .telnet
        bsr     term_byte
        bra.s   .next
.telnet:
        bsr     tn_byte
.next:
        subq.l  #1,d6
        bne.s   .byte
        cmp.l   #RX_CHUNK,d5
        bne.s   .came
        subq.l  #1,d7
        bne.s   .chunk
.came:  tst.w   got                             ; (something came: asked to log in?)
        beq.s   .done
        bsr     auto_login
.done:  rts

; The connection ended (D0 why): said on the screen, closed, the address field back
lost:   lea     txt_closed,a0
        cmp.l   #ERR_CLOSED,d0
        beq.s   .say
        lea     txt_noanswer,a0
        cmp.l   #ERR_NOT_FOUND,d0
        beq.s   .say
        lea     txt_refused,a0
        cmp.l   #ERR_ACCESS,d0
        beq.s   .say
        lea     txt_broke,a0
.say:   bsr     sgr_reset
        bsr     local
        move.l  link,d1
        rom     ROM_CLOSE
        clr.l   link
        clr.w   connecting
        clr.w   naws_on
        move.w  #1,dirty
        rts

; The text A0 put on the screen as if it came (\n a new line)
local:  movem.l d0-d1/a0,-(sp)
.next:  moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .done
        move.l  a0,-(sp)                        ; (the codes' routines use A0: the text kept)
        cmp.b   #10,d0
        bne.s   .char
        moveq   #13,d0
        bsr     term_char
        moveq   #10,d0
.char:  bsr     term_char
        move.l  (sp)+,a0
        bra.s   .next
.done:  move.w  #1,dirty
        movem.l (sp)+,d0-d1/a0
        rts

; ── Connecting ──────────────────────────────────────────────────────────────

; The address typed: telnet://, tcp:// or tls:// (as it is), host or host:port (telnet's 23 when it
; says none) → the connection asked for, the address kept
connect:
        tst.b   addr
        beq     none
        bsr     find_login
        lea     addr,a0
        lea     keep+K_ADDR,a1
        bsr     copy_str
        lea     url_buf,a1
        lea     addr,a0
        clr.w   ssh_mode
        lea     txt_ssh,a2
        bsr     starts
        beq.s   .ssh
        move.l  a0,a2                           ; user@host: SSH too
.at:    move.b  (a2)+,d0
        beq.s   .notat
        cmp.b   #'@',d0
        bne.s   .at
        bra.s   .ssh
.notat: lea     txt_tls,a2
        bsr     starts
        beq.s   .tls
        lea     txt_tcp,a2
        bsr     starts
        beq.s   .tcp
        lea     txt_telnet,a2
        bsr     starts
        beq.s   .telnet
        bra.s   .host
.tls:   lea     txt_tls,a2                      ; (A0 after it)
        bra.s   .scheme
.telnet:
.tcp:   lea     txt_tcp,a2
.scheme:
        exg     a0,a2
        bsr     copy_str
        exg     a0,a2
        bra.s   .rest
.host:  move.l  a0,-(sp)
        lea     txt_tcp,a0
        bsr     copy_str
        move.l  (sp)+,a0
        bra.s   .rest
.ssh:   move.w  #1,ssh_mode                     ; ssh://user@host[:port]: its port (22) the host's to know
        move.l  a0,-(sp)
        lea     txt_ssh,a0
        bsr     copy_str
        move.l  (sp)+,a0
.rest:  moveq   #0,d1                           ; the host, and a port if it has one
.cp:    move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'/',d0
        beq.s   .end
        cmp.b   #' ',d0
        beq.s   .end
        cmp.b   #':',d0
        bne.s   .put
        moveq   #1,d1
.put:   move.b  d0,(a1)+
        cmp.l   #url_buf+ADDR_MAX+8,a1
        blo.s   .cp
.end:   tst.l   d1
        bne.s   .ported
        tst.w   ssh_mode
        bne.s   .ported
        lea     txt_port23,a0
        bsr     copy_str
.ported:
        clr.b   (a1)
        tst.l   link
        beq.s   .open
        move.l  link,d1
        rom     ROM_CLOSE
        clr.l   link
.open:  lea     url_buf,a0
        moveq   #0,d1
        move.w  cols,d3                         ; (SSH: the terminal's size, columns << 16 | rows)
        swap    d3
        move.w  rows,d3
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,link
        move.w  #1,connecting
        clr.w   tn_state
        clr.w   naws_on
        clr.w   sb_view
        bsr     term_reset
        lea     txt_connecting,a0
        bsr     local
        lea     url_buf+6,a0                    ; (after tcp:// or tls://)
        bsr     local
        lea     txt_dots,a0
        bsr     local
        bra     redraw
.fail:  lea     txt_nonet,a0
        cmp.l   #ERR_NO_NET,d0
        beq.s   .say
        lea     txt_badaddr,a0
.say:   bsr     local
        bra     redraw

; Z set if the text A0 starts with A2 (small and capital letters alike); then A0 after it
starts: movem.l d0-d1/a1-a2,-(sp)
        move.l  a0,a1
.cmp:   move.b  (a2)+,d0
        beq.s   .yes
        move.b  (a1)+,d1
        cmp.b   #'A',d1
        blo.s   .low
        cmp.b   #'Z',d1
        bhi.s   .low
        add.b   #32,d1
.low:   cmp.b   d1,d0
        beq.s   .cmp
        moveq   #1,d0
        bra.s   .done
.yes:   move.l  a1,a0
        moveq   #0,d0
.done:  movem.l (sp)+,d0-d1/a1-a2
        rts

; ── Keys ────────────────────────────────────────────────────────────────────

key:    clr.w   sb_view                         ; (typing: the screen as it is now)
        move.w  #1,dirty
        tst.l   link
        beq     addr_key
        move.w  d3,d4
        tst.l   d1
        beq.s   .keys
        move.l  d1,d0                           ; a character
        btst    #3,d4                           ; with Cmd: not typed
        bne     none
        move.w  d4,d1
        and.w   #MOD_CTRL|MOD_ALT,d1
        cmp.w   #MOD_CTRL,d1                    ; with Ctrl: its control code
        bne.s   .typed
        cmp.l   #'@',d0
        blo     none
        cmp.l   #'z',d0
        bhi     none
        and.b   #$1F,d0
        bsr     send_byte
        bra     redraw
.typed: cmp.l   #9,d0                           ; Tab
        beq.s   .send1
        cmp.l   #32,d0
        blo     none
        cmp.l   #127,d0
        beq     none
        bsr     send_char
        bra     redraw
.send1: bsr     send_byte
        bra     redraw
.keys:  move.l  d2,d0
        and.l   #$FFFF,d0
        btst    #3,d4
        bne     cmd_key
        btst    #1,d4                           ; Ctrl with a letter's key: its control code
        beq.s   .noctrl
        cmp.w   #KEY_A,d0
        blo.s   .noctrl
        cmp.w   #KEY_Z,d0
        bhi.s   .noctrl
        subq.w  #KEY_A-1,d0
        bsr     send_byte
        bra     redraw
.noctrl:
        btst    #0,d4                           ; Shift with the pages: back through what went off the top
        beq.s   .unshifted
        cmp.w   #KEY_PAGEUP,d0
        beq     page_back
        cmp.w   #KEY_PAGEDOWN,d0
        beq     page_on
.unshifted:
        lea     key_table,a0
.find:  move.w  (a0)+,d1
        beq     none
        move.l  (a0)+,a1
        cmp.w   d1,d0
        bne.s   .find
        cmp.w   #KEY_RIGHT,d0                   ; the arrows ($4F–$52): ESC O … in the cursor keys' mode
        blo.s   .send
        cmp.w   #KEY_UP,d0
        bhi.s   .send
        tst.w   app_cursor
        beq.s   .send
        lea     app_seq,a0
        move.b  2(a1),2(a0)
        move.l  a0,a1
.send:  move.l  a1,a0
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .str
        tst.b   keep+K_BS
        beq.s   .str
        lea     txt_ctrl_h,a0
.str:   cmp.w   #KEY_RETURN,d0                  ; Return: CR NUL, as telnet has it
        beq.s   .cr
        cmp.w   #KEY_ENTER,d0
        beq.s   .cr
        bsr     send_str
        bra     redraw
.cr:    moveq   #13,d0
        bsr     send_byte
        tst.w   ssh_mode                        ; (SSH: CR alone)
        bne     redraw
        moveq   #0,d0
        bsr     send_byte
        bra     redraw

cmd_key:
        cmp.w   #KEY_V,d0
        beq.s   paste
        bra     none

; Cmd+V: the clipboard sent, its line ends as CR
paste:  move.l  #rx_chunk,HOST+HOST_ARG0
        move.l  #RX_CHUNK-1,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     none
        cmp.l   #RX_CHUNK-1,d0
        bls.s   .fits
        move.l  #RX_CHUNK-1,d0
.fits:  lea     rx_chunk,a0
        move.l  d0,d1
.byte:  moveq   #0,d0
        move.b  (a0)+,d0
        cmp.b   #10,d0
        bne.s   .send
        cmp.b   #13,-2(a0)                      ; (CR LF: the CR sent already)
        beq.s   .next
        moveq   #13,d0
.send:  bsr     send_byte
.next:  subq.l  #1,d1
        bne.s   .byte
        bra     redraw

; Not connected: the keys edit the address (the ROM's field: letters at the cursor, the arrows,
; Backspace, Delete, Cmd+C, X and V); Return connects, Esc empties it
addr_key:
        tst.l   d1
        bne.s   .field
        cmp.w   #KEY_RETURN,d2
        beq     connect
        cmp.w   #KEY_ENTER,d2
        beq     connect
        cmp.w   #KEY_ESC,d2
        bne.s   .field
        clr.b   addr
        clr.w   addr_len
        bra     redraw
.field: lea     addr,a0
        moveq   #ADDR_MAX-1,d4
        move.l  acur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,acur
        bsr     addr_end
        bra     redraw

; Pressed at D1, D2: on the address (not connected), its cursor there, before the letter nearer
press:  tst.l   link
        bne     none
        cmp.l   #BAR_H,d2
        bge     none
        lea     txt_connect_to,a0               ; (its letters each CW wide, after "Connect to: ")
        bsr     length
        mulu.w  #CW,d0
        addq.l  #PAD,d0
        sub.l   d0,d1
        bpl.s   .in
        moveq   #0,d1
.in:    addq.l  #CW/2,d1
        divu.w  #CW,d1
        and.l   #$FFFF,d1
        move.l  d1,acur                         ; (past its end: at its end)
        bra     redraw

; addr_len from the address
addr_end:
        move.l  a0,-(sp)
        lea     addr,a0
        clr.w   addr_len
.c:     tst.b   (a0)+
        beq.s   .done
        addq.w  #1,addr_len
        bra.s   .c
.done:  move.l  (sp)+,a0
        rts

; The wheel and Shift+Page Up and Down: back through what went off the top, and on
wheel:  muls.w  #3,d1
        neg.w   d1
        add.w   sb_view,d1
        bra.s   view_at
page_back:
        move.w  sb_view,d1
        add.w   rows,d1
        subq.w  #1,d1
        bra.s   view_at
page_on:
        move.w  sb_view,d1
        sub.w   rows,d1
        addq.w  #1,d1
view_at:
        tst.w   alt_on
        bne.s   .none
        tst.w   d1
        bpl.s   .pos
        moveq   #0,d1
.pos:   cmp.w   sb_count,d1
        bls.s   .in
        move.w  sb_count,d1
.in:    move.w  d1,sb_view
        bra     redraw
.none:  clr.w   sb_view
        bra     none

menu_chosen:
        cmp.w   #M_CONNECT,d1
        beq     .connect
        cmp.w   #M_DISCONNECT,d1
        beq     .disconnect
        cmp.w   #M_CP437,d1
        beq     .cp437
        cmp.w   #M_UTF8,d1
        beq     .utf8
        cmp.w   #M_BS,d1
        beq     .bs
        cmp.w   #M_DEL,d1
        beq     .del
        cmp.w   #M_CLEAR,d1
        beq     .clear
        cmp.w   #M_ADD,d1
        beq     add_address
        cmp.w   #M_EDITBOOK,d1
        beq     edit_book
        cmp.w   #M_ADDR0,d1
        blo     none
        cmp.w   #M_ADDR0+BOOK_MAX,d1
        bhs     none
        sub.w   #M_ADDR0,d1                     ; one of the addresses: connected to
        cmp.w   n_book,d1
        bhs     none
        move.w  d1,d0
        bsr     book_at
        lea     B_ADDR(a0),a0
        lea     addr,a1
        bsr     copy_str
        bsr     addr_end
        move.l  #-1,acur
        tst.l   link                            ; (connected: that one closed first)
        beq     connect
        move.l  link,d1
        rom     ROM_CLOSE
        clr.l   link
        clr.w   connecting
        clr.w   naws_on
        bsr     sgr_reset
        bra     connect
.connect:
        tst.l   link
        bne     redraw
        bra     connect
.disconnect:
        tst.l   link
        beq     none
        move.l  link,d1
        rom     ROM_CLOSE
        clr.l   link
        clr.w   connecting
        clr.w   naws_on
        bsr     sgr_reset
        lea     txt_disconnected,a0
        bsr     local
        bra     redraw
.cp437: move.b  #1,keep+K_CP437
        clr.w   utf_left
        bra     redraw
.utf8:  clr.b   keep+K_CP437
        bra     redraw
.bs:    move.b  #1,keep+K_BS
        bra     redraw
.del:   clr.b   keep+K_BS
        bra     redraw
.clear: bsr     term_reset
        clr.w   sb_count
        clr.w   sb_top
        clr.w   sb_view
        bra     redraw

; ── Its addresses ───────────────────────────────────────────────────────────

; Its menu's ticks as things are: the characters (UTF-8 or the IBM PC's), what Backspace sends
ticks:  and.w   #$FFFF-MENU_CHECKED,mi_utf8
        and.w   #$FFFF-MENU_CHECKED,mi_cp437
        and.w   #$FFFF-MENU_CHECKED,mi_del
        and.w   #$FFFF-MENU_CHECKED,mi_bs
        tst.b   keep+K_CP437
        bne.s   .cp437
        or.w    #MENU_CHECKED,mi_utf8
        bra.s   .bs
.cp437: or.w    #MENU_CHECKED,mi_cp437
.bs:    tst.b   keep+K_BS
        bne.s   .ctrlh
        or.w    #MENU_CHECKED,mi_del
        rts
.ctrlh: or.w    #MENU_CHECKED,mi_bs
        rts

; → A0: address D0
book_at:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #BOOK_ENTRY,d0
        lea     book,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; The addresses read (/system/Term Addresses.txt): a line each, its name | the address | a user |
; a password; empty lines and those beginning with # or ; passed over. Its submenu made of them
read_book:
        movem.l d0-d2/a0-a3,-(sp)
        clr.w   n_book
        lea     book_path,a0
        lea     book_file,a1
        move.l  #BOOK_FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .menu
        lea     book_file,a2
        clr.b   (a2,d0.l)
.line:  tst.b   (a2)
        beq     .menu
        move.l  a2,a3                           ; the line's end: a 0 for it
.end:   move.b  (a3),d0
        beq.s   .ended
        cmp.b   #10,d0
        beq.s   .cut
        cmp.b   #13,d0
        beq.s   .cut
        addq.l  #1,a3
        bra.s   .end
.cut:   clr.b   (a3)+
        cmp.b   #10,(a3)                        ; (CR LF)
        bne.s   .ended
        addq.l  #1,a3
.ended: move.l  a2,a0
.lead:  cmp.b   #' ',(a0)
        beq.s   .space
        cmp.b   #9,(a0)
        bne.s   .what
.space: addq.l  #1,a0
        bra.s   .lead
.what:  move.l  a3,a2                           ; (the next line after it)
        move.b  (a0),d0
        beq.s   .line
        cmp.b   #'#',d0
        beq.s   .line
        cmp.b   #';',d0
        beq.s   .line
        cmp.w   #BOOK_MAX,n_book
        bhs.s   .menu
        move.w  n_book,d0
        move.l  a0,-(sp)
        bsr     book_at
        move.l  a0,a1
        move.l  (sp)+,a0
        clr.b   B_ADDR(a1)                      ; (the fields it has not: empty)
        clr.b   B_USER(a1)
        clr.b   B_PASS(a1)
        movem.l a1,-(sp)
        lea     B_NAME(a1),a1
        moveq   #B_ADDR-B_NAME-1,d1
        bsr     field
        move.l  (sp),a1
        lea     B_ADDR(a1),a1
        moveq   #ADDR_MAX-1,d1
        bsr     field
        move.l  (sp),a1
        lea     B_USER(a1),a1
        moveq   #B_PASS-B_USER-1,d1
        bsr     field
        move.l  (sp)+,a1
        lea     B_PASS(a1),a1
        moveq   #BOOK_ENTRY-B_PASS-1,d1
        bsr     field
        tst.b   B_ADDR-B_PASS(a1)               ; (no address: not one)
        beq     .line
        addq.w  #1,n_book
        bra     .line
.menu:  lea     book_menu,a0                    ; its submenu: its title, an item each (or one: none)
        move.l  #txt_m_book,(a0)+
        moveq   #0,d0
.item:  cmp.w   n_book,d0
        bhs.s   .items
        move.w  d0,d1
        add.w   #M_ADDR0,d1
        move.w  d1,(a0)+
        move.l  a0,-(sp)
        bsr     book_at
        move.l  a0,d1                           ; (its name: B_NAME, at its start)
        move.l  (sp)+,a0
        move.l  d1,(a0)+
        addq.w  #1,d0
        bra.s   .item
.items: tst.w   n_book
        bne.s   .last
        move.w  #M_NOBOOK,(a0)+
        move.l  #txt_nobook,(a0)+
.last:  move.w  #-1,(a0)
        movem.l (sp)+,d0-d2/a0-a3
        rts

; A field of the line at A0 (to a | or its end, the spaces round it left out) into A1, D1 bytes at
; most; A0 after its |
field:  movem.l d0-d1/a1-a2,-(sp)
.lead:  cmp.b   #' ',(a0)
        beq.s   .skip
        cmp.b   #9,(a0)
        bne.s   .copy
.skip:  addq.l  #1,a0
        bra.s   .lead
.copy:  move.l  a1,a2                           ; (A2: after its last letter not a space)
.ch:    move.b  (a0),d0
        beq.s   .done
        addq.l  #1,a0
        cmp.b   #'|',d0
        beq.s   .done
        tst.w   d1
        beq.s   .ch
        move.b  d0,(a1)+
        subq.w  #1,d1
        cmp.b   #' ',d0
        beq.s   .ch
        cmp.b   #9,d0
        beq.s   .ch
        move.l  a1,a2
        bra.s   .ch
.done:  clr.b   (a2)
        movem.l (sp)+,d0-d1/a1-a2
        rts

; The user and password for the address field's address, if the addresses have it (its letters'
; case not minded): to be given when asked
find_login:
        movem.l d0-d1/a0-a2,-(sp)
        clr.b   login_user
        clr.b   login_pass
        clr.w   login_given
        moveq   #0,d0
.each:  cmp.w   n_book,d0
        bhs.s   .done
        bsr     book_at
        move.l  a0,a2
        lea     B_ADDR(a2),a0
        lea     addr,a1
.same:  move.b  (a0)+,d1
        move.b  (a1)+,d2
        or.b    #$20,d1
        or.b    #$20,d2
        cmp.b   d1,d2
        bne.s   .next
        tst.b   -1(a0)
        bne.s   .same
        lea     B_USER(a2),a0
        lea     login_user,a1
        bsr     copy_str
        lea     B_PASS(a2),a0
        lea     login_pass,a1
        bsr     copy_str
        bra.s   .done
.next:  addq.w  #1,d0
        bra.s   .each
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; What came, when it asks for a user or a password (the line the cursor is on, to the cursor, ends
; with login:, user:, username:, name: or password:): the address's given, each once, as typed with
; Return after it
auto_login:
        movem.l d0-d2/a0-a2,-(sp)
        tst.b   login_user
        bne.s   .some
        tst.b   login_pass
        beq     .done
.some:  move.w  cy,d0                           ; the line's last letters, small, the spaces after
        bsr     row_at                          ; them left out
        moveq   #0,d1
        move.w  cx,d1
        moveq   #0,d2                           ; (from where: 32 letters before the cursor at most)
        cmp.w   #32,d1
        bls.s   .from
        move.w  d1,d2
        sub.w   #32,d2
.from:  lea     tail,a1
.cell:  cmp.w   d1,d2
        bhs.s   .ends
        move.l  (a0,d2.w*4),d0
        swap    d0
        cmp.w   #'A',d0
        blo.s   .put
        cmp.w   #'Z',d0
        bhi.s   .put
        or.b    #$20,d0
.put:   cmp.w   #127,d0
        bls.s   .ascii
        moveq   #'?',d0
.ascii: move.b  d0,(a1)+
        addq.w  #1,d2
        bra.s   .cell
.ends:  cmp.l   #tail,a1
        beq.s   .cut
        cmp.b   #' ',-1(a1)
        bne.s   .cut
        subq.l  #1,a1
        bra.s   .ends
.cut:   clr.b   (a1)
        move.l  a1,a2                           ; (its end)
        btst    #1,login_given+1                ; the password
        bne.s   .user
        tst.b   login_pass
        beq.s   .user
        lea     txt_ask_pass,a0
        bsr     ends_with
        bne.s   .user
        lea     login_pass,a0
        bset    #1,login_given+1
        bra.s   .give
.user:  btst    #0,login_given+1                ; the user
        bne.s   .done
        tst.b   login_user
        beq.s   .done
        lea     asks_user,a1
.ask:   move.l  (a1)+,d0
        beq.s   .done
        move.l  d0,a0
        bsr     ends_with
        bne.s   .ask
        lea     login_user,a0
        bset    #0,login_given+1
.give:  bsr     send_str                        ; given, and Return: CR NUL (SSH: CR alone)
        moveq   #13,d0
        bsr     send_byte
        tst.w   ssh_mode
        bne.s   .done
        moveq   #0,d0
        bsr     send_byte
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Z set if the text tail (its end A2) ends with the text A0
ends_with:
        movem.l d0/a0-a2,-(sp)
        move.l  a0,a1
.len:   tst.b   (a1)+
        bne.s   .len
        subq.l  #1,a1                           ; (A1 at A0's 0)
.back:  cmp.l   a0,a1
        beq.s   .yes
        cmp.l   #tail,a2
        beq.s   .no
        move.b  -(a1),d0
        cmp.b   -(a2),d0
        beq.s   .back
.no:    movem.l (sp)+,d0/a0-a2
        andi.b  #$FB,ccr                        ; (Z clear)
        rts
.yes:   movem.l (sp)+,d0/a0-a2
        cmp.w   d0,d0
        rts

; Add This Address: the address field's into the addresses' file, named by its host (made with a
; few words at its top if there is none yet)
add_address:
        tst.b   addr
        bne.s   .some
        lea     txt_noaddr,a0
        bsr     local
        bra     redraw
.some:  bsr     book_made
        bne     .cannot
        lea     tx_buf,a1                       ; the line: its name (the host) | the address
        lea     addr,a0
        move.l  a0,a2                           ; (after :// and user@, up to : or /)
.scheme:
        move.b  (a2)+,d0
        beq.s   .noscheme
        cmp.b   #':',d0
        bne.s   .scheme
        cmp.b   #'/',(a2)
        bne.s   .scheme
        cmp.b   #'/',1(a2)
        bne.s   .scheme
        addq.l  #2,a2
        move.l  a2,a0
.noscheme:
        move.l  a0,a2
.at:    move.b  (a2)+,d0
        beq.s   .host
        cmp.b   #'@',d0
        bne.s   .at
        move.l  a2,a0
.host:  move.b  (a0)+,d0
        beq.s   .named
        cmp.b   #':',d0
        beq.s   .named
        cmp.b   #'/',d0
        beq.s   .named
        move.b  d0,(a1)+
        bra.s   .host
.named: lea     txt_bar,a0
        bsr     copy_str
        lea     addr,a0
        bsr     copy_str
        move.b  #10,(a1)+
        move.l  a1,d2
        lea     tx_buf,a0
        sub.l   a0,d2
        lea     book_path,a0
        moveq   #MODE_APPEND,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .cannot
        move.l  d0,d1
        lea     tx_buf,a0
        rom     ROM_WRITE
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .cannot
        bsr     read_book
        lea     txt_added,a0
        bsr     local
        bra     redraw
.cannot:
        lea     txt_nobookfile,a0
        bsr     local
        bra     redraw

; Edit Addresses: the file in the editor (made first if there is none)
edit_book:
        bsr     book_made
        bne     none
        lea     book_path,a0
        move.l  #APP_EDIT|APP_REDRAW,d0
        rts

; The addresses' file there (made with its first words if it was not) → Z set if it is
book_made:
        movem.l d0-d2/a0,-(sp)
        lea     book_path,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .make
        move.l  d0,d1
        rom     ROM_CLOSE
        bra.s   .yes
.make:  lea     book_path,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d1
        lea     txt_bookhead,a0
        moveq   #0,d2
.len:   tst.b   (a0,d2.l)
        beq.s   .write
        addq.l  #1,d2
        bra.s   .len
.write: rom     ROM_WRITE
        rom     ROM_CLOSE
.yes:   movem.l (sp)+,d0-d2/a0
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d2/a0
        andi.b  #$FB,ccr
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   tst.l   scr_main                        ; (not yet opened, as a NovaOS before 0.9 could draw it:
        beq     none                            ; its screens not there yet, nothing)
        move.w  d1,win_w
        move.w  d2,win_h
        bsr     fit                             ; (the screen the window's size: the other end told)
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas_stride
        moveq   #0,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,canvas
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        moveq   #BG_DEFAULT,d5
        rom     ROM_GFXFILL
        bsr     draw_bar
        bsr     draw_screen
        bra     none

; The columns and rows the window has room for: the screen made that size, the other end told
fit:    moveq   #0,d0
        move.w  win_w,d0
        sub.w   #2*PAD,d0
        bpl.s   .ww
        moveq   #0,d0
.ww:    divu.w  #CW,d0
        cmp.w   #COLS_MAX,d0
        bls.s   .wmax
        move.w  #COLS_MAX,d0
.wmax:  cmp.w   #20,d0
        bhs.s   .wmin
        moveq   #20,d0
.wmin:  moveq   #0,d1
        move.w  win_h,d1
        sub.w   #TOP+PAD,d1
        bpl.s   .h
        moveq   #0,d1
.h:     divu.w  #CH,d1
        cmp.w   #ROWS_MAX,d1
        bls.s   .hmax
        move.w  #ROWS_MAX,d1
.hmax:  cmp.w   #4,d1
        bhs.s   .hmin
        moveq   #4,d1
.hmin:  cmp.w   cols,d0
        bne.s   .new
        cmp.w   rows,d1
        beq.s   .same
.new:   move.w  d1,d2                           ; fewer rows: the top ones go, the cursor's kept
        sub.w   rows,d2
        bpl.s   .more
        neg.w   d2
        move.w  cy,d3
        sub.w   d1,d3
        addq.w  #1,d3
        ble.s   .more
        cmp.w   d2,d3
        bls.s   .up
        move.w  d2,d3
.up:    movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.w  rows,d1
        subq.w  #1,d1
        move.w  d3,d2
        bsr     scroll_up
        movem.l (sp)+,d0-d1
        sub.w   d3,cy
.more:  move.w  d0,cols
        move.w  d1,rows
        clr.w   region_top
        subq.w  #1,d1
        move.w  d1,region_bot
        move.w  cx,d0
        bsr     set_col
        move.w  cy,d0
        bsr     set_row
        bsr     send_naws
        bsr     send_size
.same:  rts

; An SSH session told the screen's size (HOST_NETSIZE)
send_size:
        tst.w   ssh_mode
        beq.s   .done
        tst.l   link
        beq.s   .done
        move.l  link,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  cols,d0
        move.l  d0,HOST+HOST_ARG1
        move.w  rows,d0
        move.l  d0,HOST+HOST_ARG2
        move.l  #HOST_NETSIZE,HOST+HOST_CMD
.done:  rts

; The address bar: the field (not connected) or where it is connected
draw_bar:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #BAR_H,d4
        moveq   #C_BAR,d5
        and.l   #$FF,d5
        rom     ROM_GFXFILL
        lea     bar_buf,a1
        tst.l   link
        bne.s   .linked
        lea     txt_connect_to,a0
        bsr     copy_str
        lea     addr,a0
        bsr     copy_str
        bra.s   .draw
.linked:
        lea     url_buf+6,a0
        bsr     copy_str
        lea     txt_sep,a0
        bsr     copy_str
        lea     txt_st_connecting,a0
        tst.w   connecting
        bne.s   .st
        lea     txt_st_on,a0
.st:    bsr     copy_str
        lea     txt_sep,a0
        bsr     copy_str
        lea     txt_utf8,a0
        tst.b   keep+K_CP437
        beq.s   .cs
        lea     txt_cp437,a0
.cs:    bsr     copy_str
.draw:  lea     bar_buf,a0
        moveq   #PAD,d1
        moveq   #2,d2
        moveq   #C_BARTEXT,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        tst.l   link                            ; the field's cursor: after "Connect to: " and the
        bne.s   .done                           ; address's letters before it
        lea     txt_connect_to,a0
        bsr     length
        move.l  d0,d1
        lea     addr,a0
        move.l  acur,d2
.letter:
        tst.b   (a0)
        beq.s   .at
        subq.l  #1,d2
        bmi.s   .at
        addq.l  #1,d1
.cont:  addq.l  #1,a0
        move.b  (a0),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cont
        bra.s   .letter
.at:    moveq   #CW,d3                          ; a block after the last, a line before a letter
        tst.b   (a0)
        beq.s   .block
        moveq   #1,d3
.block: move.l  d1,d0
        mulu.w  #CW,d0
        addq.l  #PAD,d0
        move.l  d0,d1
        moveq   #2,d2
        moveq   #10,d4
        moveq   #C_CURSOR,d5
        tst.w   infront
        beq.s   .frame
        rom     ROM_GFXFILL
        rts
.frame: rom     ROM_GFXFRAME
.done:  rts

; The screen: each row its runs of a colour as text, lines and blocks drawn into the canvas; the
; cursor a block. Scrolled back, the rows kept first
draw_screen:
        moveq   #0,d7                           ; the row drawn
.row:   cmp.w   rows,d7
        bhs     .cursor
        move.w  d7,d0                           ; its cells: from what was kept, or the screen's
        sub.w   sb_view,d0
        bpl.s   .screen
        add.w   sb_count,d0
        bsr     sb_row
        move.l  a1,a2
        bra.s   .cells
.screen:
        bsr     row_at
        move.l  a0,a2
.cells: move.l  d7,d6
        mulu.w  #CH,d6
        add.l   #TOP,d6                         ; its top
        bsr     draw_row
        addq.w  #1,d7
        bra.s   .row
.cursor:
        tst.l   link
        beq.s   .done
        tst.w   sb_view
        bne.s   .done
        tst.w   cursor_on
        beq.s   .done
        moveq   #0,d1
        move.w  cx,d1
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        moveq   #0,d2
        move.w  cy,d2
        mulu.w  #CH,d2
        add.l   #TOP,d2
        moveq   #CW,d3
        moveq   #CH,d4
        moveq   #C_CURSOR,d5
        tst.w   infront
        beq.s   .frame
        rom     ROM_GFXFILL
        bsr     cell_at                         ; the letter under it, dark
        move.l  (a0),d0
        swap    d0
        and.l   #$FFFF,d0
        cmp.w   #' ',d0
        bls.s   .done
        lea     seg_buf,a0
        bsr     utf8_put
        clr.b   (a0)
        lea     seg_buf,a0
        moveq   #BG_DEFAULT,d3
        and.l   #$FF,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
.done:  rts
.frame: rom     ROM_GFXFRAME
        rts

; The cells A2 drawn on the row whose top is D6
draw_row:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d5                           ; the column
.run:   cmp.w   cols,d5
        bhs     .done
        move.l  (a2,d5.w*4),d4                  ; the run's colours, from its first cell
        move.w  d4,d3                           ; (fg << 8 | bg)
        move.l  d5,d7                           ; its first column
        lea     seg_buf,a0
.cell:  cmp.w   cols,d5
        bhs.s   .flush
        move.l  (a2,d5.w*4),d0
        cmp.w   d0,d3
        bne.s   .flush
        swap    d0
        and.l   #$FFFF,d0
        bsr     drawn_apart                     ; a line or a block: drawn by itself
        beq.s   .flush
        bsr     utf8_put
        addq.w  #1,d5
        bra.s   .cell
.flush: clr.b   (a0)
        move.l  d5,d4
        sub.l   d7,d4                           ; its cells
        beq.s   .apart
        move.l  d7,d1                           ; its background, if it is not the window's
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        moveq   #0,d0
        move.b  d3,d0
        cmp.b   #BG_DEFAULT,d0
        beq.s   .text
        movem.l d3-d4,-(sp)
        move.l  d0,d5
        move.l  d4,d3
        mulu.w  #CW,d3
        move.l  d6,d2
        moveq   #CH,d4
        rom     ROM_GFXFILL
        movem.l (sp)+,d3-d4
        move.l  d7,d5
        add.l   d4,d5
.text:  move.l  d7,d1
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        move.l  d6,d2
        addq.l  #1,d2
        movem.l d3-d5,-(sp)
        lsr.w   #8,d3
        and.l   #$FF,d3
        moveq   #STYLE_FIXED,d4
        lea     seg_buf,a0
        tst.b   (a0)
        beq.s   .blank
        rom     ROM_GFXTEXT
.blank: movem.l (sp)+,d3-d5
        bra     .run
.apart: move.l  (a2,d5.w*4),d0                  ; a line or a block, drawn into the canvas
        move.l  d5,d1
        bsr     draw_apart
        addq.w  #1,d5
        bra     .run
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Z set if the character D0 is one drawn apart (a box's line, a block, a shade)
drawn_apart:
        move.l  d1,-(sp)
        moveq   #1,d1                           ; (not)
        cmp.w   #$2500,d0
        blo.s   .done
        cmp.w   #$256C,d0
        bls.s   .yes
        cmp.w   #$2580,d0
        blo.s   .done
        cmp.w   #$2593,d0
        bls.s   .yes
        cmp.w   #$25A0,d0
        bne.s   .done
.yes:   moveq   #0,d1
.done:  tst.l   d1
        movem.l (sp)+,d1                        ; (the flags kept)
        rts

; The cell D0 (its long) in column D1 of the row whose top is D6: its background, then its line or
; block in its foreground, pixel by pixel into the canvas
draw_apart:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  d0,d7
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        move.l  canvas_stride,d2
        move.l  d6,d3
        mulu.l  d2,d3
        move.l  canvas,a0
        add.l   d3,a0
        add.l   d1,a0                           ; its top left in the canvas
        move.b  d7,d4                           ; bg
        move.l  d7,d5
        lsr.l   #8,d5                           ; fg
        moveq   #CH-1,d3
        move.l  a0,a1
.bg:    moveq   #CW-1,d1
.bgx:   move.b  d4,(a1,d1.w)
        dbf     d1,.bgx
        add.l   d2,a1
        dbf     d3,.bg
        swap    d7
        and.l   #$FFFF,d7
        cmp.w   #$2580,d7
        bhs     .block
        sub.w   #$2500,d7                       ; a box's line: its four arms
        lea     box_arms,a1
        moveq   #0,d4
        move.b  (a1,d7.w),d4                    ; up << 6 | down << 4 | left << 2 | right
        move.l  d4,d0                           ; left: row 5 (single) or rows 4 and 6 (double)
        lsr.w   #2,d0
        and.w   #3,d0
        moveq   #0,d1
        moveq   #2,d3
        bsr     .hline
        move.l  d4,d0
        and.w   #3,d0
        moveq   #2,d1
        moveq   #CW-1,d3
        bsr     .hline
        move.l  d4,d0
        lsr.w   #6,d0
        and.w   #3,d0
        moveq   #0,d1
        moveq   #5,d3
        bsr     .vline
        move.l  d4,d0
        lsr.w   #4,d0
        and.w   #3,d0
        moveq   #5,d1
        moveq   #CH-1,d3
        bsr     .vline
        bra     .done
; an arm across, D0 single or double, from column D1 to D3
.hline: tst.w   d0
        beq.s   .hnone
        cmp.w   #1,d0
        bne.s   .hdouble
        move.l  d2,d6                           ; (row 5)
        mulu.w  #5,d6
        lea     (a0,d6.l),a1
        bra.s   .hrow
.hdouble:
        move.l  d2,d6
        lsl.l   #2,d6
        lea     (a0,d6.l),a1
        bsr.s   .hrow
        add.l   d2,a1
        add.l   d2,a1
.hrow:  move.l  d1,d6
.hx:    move.b  d5,(a1,d6.w)
        addq.w  #1,d6
        cmp.w   d3,d6
        bls.s   .hx
.hnone: rts
; an arm up or down, D0 single or double, from row D1 to D3
.vline: tst.w   d0
        beq.s   .vnone
        cmp.w   #1,d0
        bne.s   .vdouble
        moveq   #2,d6
        bra.s   .vcol
.vdouble:
        moveq   #1,d6
        bsr.s   .vcol
        moveq   #3,d6
.vcol:  movem.l d1/a1,-(sp)
        move.l  d2,d0
        mulu.w  d1,d0
        lea     (a0,d0.l),a1
        add.l   d6,a1
.vy:    move.b  d5,(a1)
        add.l   d2,a1
        addq.w  #1,d1
        cmp.w   d3,d1
        bls.s   .vy
        movem.l (sp)+,d1/a1
.vnone: rts
.block: moveq   #0,d0                           ; a block: which pixels of the cell, row by row
.by:    moveq   #0,d1
.bx:    bsr     .lit                            ; → Z clear: in the foreground
        beq.s   .unlit
        move.l  d2,d6
        mulu.w  d0,d6
        add.l   d1,d6
        move.b  d5,(a0,d6.l)
.unlit: addq.w  #1,d1
        cmp.w   #CW,d1
        blo.s   .bx
        addq.w  #1,d0
        cmp.w   #CH,d0
        blo.s   .by
        bra     .done
; Z clear if pixel D1, D0 of the block D7 is lit
.lit:   movem.l d0-d1/d3,-(sp)
        cmp.w   #$2580,d7                       ; ▀
        bne.s   .l1
        cmp.w   #CH/2,d0
        bra.s   .lo
.l1:    cmp.w   #$2584,d7                       ; ▄
        bne.s   .l2
        cmp.w   #CH/2,d0
        bra.s   .hi
.l2:    cmp.w   #$2588,d7                       ; █
        beq.s   .yes
        cmp.w   #$258C,d7                       ; ▌
        bne.s   .l3
        cmp.w   #CW/2,d1
        bra.s   .lo
.l3:    cmp.w   #$2590,d7                       ; ▐
        bne.s   .l4
        cmp.w   #CW/2,d1
        bra.s   .hi
.l4:    cmp.w   #$25A0,d7                       ; ■
        bne.s   .shade
        cmp.w   #1,d1
        blo.s   .no
        cmp.w   #CW-2,d1
        bhi.s   .no
        cmp.w   #3,d0
        blo.s   .no
        cmp.w   #CH-4,d0
        bhi.s   .no
        bra.s   .yes
.shade: move.w  d0,d3                           ; ░ ▒ ▓ (and those between: as ▒)
        add.w   d3,d3
        add.w   d1,d3
        cmp.w   #$2591,d7
        beq.s   .light
        cmp.w   #$2593,d7
        beq.s   .dark
        move.w  d0,d3
        add.w   d1,d3
        and.w   #1,d3
        beq.s   .yes
        bra.s   .no
.light: and.w   #3,d3
        beq.s   .yes
        bra.s   .no
.dark:  and.w   #3,d3
        bne.s   .yes
        bra.s   .no
.lo:    blo.s   .yes
        bra.s   .no
.hi:    bhs.s   .yes
.no:    movem.l (sp)+,d0-d1/d3
        cmp.w   d0,d0                           ; (Z set)
        rts
.yes:   movem.l (sp)+,d0-d1/d3
        moveq   #1,d6                           ; (Z clear)
        rts
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The character D0 (Unicode) written at A0 as UTF-8, A0 after it
utf8_put:
        movem.l d0-d1,-(sp)
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .done
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a0)+
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a0)+
        bra.s   .done
.three: move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        or.b    #$E0,d1
        move.b  d1,(a0)+
        move.l  d0,d1
        lsr.l   #6,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a0)+
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a0)+
.done:  movem.l (sp)+,d0-d1
        rts

; ── Texts ───────────────────────────────────────────────────────────────────

copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

length: move.l  a0,-(sp)
        moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .byte
        move.l  (sp)+,a0
        rts

; The number D0 written at A1, A1 after it
put_num:
        movem.l d0-d1/a0,-(sp)
        lea     num_tmp+12,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        bsr     copy_str
        movem.l (sp)+,d0-d1/a0
        rts

beep:   movem.l d0/a0,-(sp)
        lea     AUD+(31*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  #72<<16,AUD_PITCH(a0)
        move.l  #24<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #120<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

        data

; The CSI's letters and their routines
csi_table:
        dc.w    'A'
        dc.l    csi_cuu
        dc.w    'B'
        dc.l    csi_cud
        dc.w    'C'
        dc.l    csi_cuf
        dc.w    'D'
        dc.l    csi_cub
        dc.w    'E'
        dc.l    csi_cnl
        dc.w    'F'
        dc.l    csi_cpl
        dc.w    'G'
        dc.l    csi_cha
        dc.w    '`'
        dc.l    csi_cha
        dc.w    'H'
        dc.l    csi_cup
        dc.w    'f'
        dc.l    csi_cup
        dc.w    'd'
        dc.l    csi_vpa
        dc.w    'J'
        dc.l    csi_ed
        dc.w    'K'
        dc.l    csi_el
        dc.w    'X'
        dc.l    csi_ech
        dc.w    'L'
        dc.l    csi_il
        dc.w    'M'
        dc.l    csi_dl
        dc.w    '@'
        dc.l    csi_ich
        dc.w    'P'
        dc.l    csi_dch
        dc.w    'S'
        dc.l    csi_su
        dc.w    'T'
        dc.l    csi_sd
        dc.w    'r'
        dc.l    csi_stbm
        dc.w    'm'
        dc.l    csi_sgr
        dc.w    'n'
        dc.l    csi_dsr
        dc.w    'c'
        dc.l    csi_da
        dc.w    's'
        dc.l    save_cursor
        dc.w    'u'
        dc.l    restore_cursor
        dc.w    0

; The keys: what each sends (the arrows' third byte replaced in the cursor keys' mode)
key_table:
        dc.w    KEY_RETURN
        dc.l    txt_cr
        dc.w    KEY_ENTER
        dc.l    txt_cr
        dc.w    KEY_BACKSPACE
        dc.l    txt_del
        dc.w    KEY_ESC
        dc.l    txt_esc
        dc.w    KEY_TAB
        dc.l    txt_tab
        dc.w    KEY_UP
        dc.l    txt_up
        dc.w    KEY_DOWN
        dc.l    txt_down
        dc.w    KEY_RIGHT
        dc.l    txt_right
        dc.w    KEY_LEFT
        dc.l    txt_left
        dc.w    KEY_HOME
        dc.l    txt_home
        dc.w    KEY_END
        dc.l    txt_end
        dc.w    KEY_PAGEUP
        dc.l    txt_pgup
        dc.w    KEY_PAGEDOWN
        dc.l    txt_pgdn
        dc.w    KEY_DELETE
        dc.l    txt_delete
        dc.w    KEY_F1
        dc.l    txt_f1
        dc.w    KEY_F1+1
        dc.l    txt_f2
        dc.w    KEY_F1+2
        dc.l    txt_f3
        dc.w    KEY_F1+3
        dc.l    txt_f4
        dc.w    KEY_F1+4
        dc.l    txt_f5
        dc.w    KEY_F1+5
        dc.l    txt_f6
        dc.w    KEY_F1+6
        dc.l    txt_f7
        dc.w    KEY_F1+7
        dc.l    txt_f8
        dc.w    KEY_F1+8
        dc.l    txt_f9
        dc.w    KEY_F1+9
        dc.l    txt_f10
        dc.w    KEY_F1+10
        dc.l    txt_f11
        dc.w    KEY_F12
        dc.l    txt_f12
        dc.w    0

; ANSI's 16 colours in NovaOS's colour cube: black, red, green, brown, blue, magenta, cyan, white,
; then the bright ones
ansi_colours:
        dc.b    76,166,91,176,79,169,94,184
        dc.b    147,237,162,252,150,240,165,255

; A box's lines (U+2500–U+256C): each one's arms, up << 6 | down << 4 | left << 2 | right, each
; 0 none, 1 single, 2 double (heavy ones as single)
box_arms:
        dc.b    $05,$05,$50,$50,$05,$05,$50,$50,$05,$05,$50,$50   ; ─ ━ │ ┃ ┄ ┅ ┆ ┇ ┈ ┉ ┊ ┋
        dc.b    $11,$11,$11,$11,$14,$14,$14,$14,$41,$41,$41,$41   ; ┌ … ┐ …  └ …
        dc.b    $44,$44,$44,$44                                   ; ┘ …
        dc.b    $51,$51,$51,$51,$51,$51,$51,$51                   ; ├ …
        dc.b    $54,$54,$54,$54,$54,$54,$54,$54                   ; ┤ …
        dc.b    $15,$15,$15,$15,$15,$15,$15,$15                   ; ┬ …
        dc.b    $45,$45,$45,$45,$45,$45,$45,$45                   ; ┴ …
        dc.b    $55,$55,$55,$55,$55,$55,$55,$55                   ; ┼ …
        dc.b    $55,$55,$55,$55,$55,$55,$55,$55
        dc.b    $05,$05,$50,$50                                   ; ╌ ╍ ╎ ╏
        ; $2550 on: ═ ║ ╒ ╓ ╔ ╕ ╖ ╗ ╘ ╙ ╚ ╛ ╜ ╝ ╞ ╟ ╠ ╡ ╢ ╣ ╤ ╥ ╦ ╧ ╨ ╩ ╪ ╫ ╬
        dc.b    $0A,$A0,$12,$21,$22,$18,$24,$28,$42,$81,$82,$48,$84,$88
        dc.b    $52,$A1,$A2,$58,$A4,$A8,$1A,$25,$2A,$4A,$85,$8A,$5A,$A5,$AA
        even

; DEC's line drawing (ESC ( 0), $5F–$7E: as Unicode
dec_gfx:
        dc.w    $0020,$25C6,$2592,$0020,$0020,$0020,$0020,$00B0,$00B1,$0020,$0020,$2518,$2510,$250C,$2514,$253C
        dc.w    $2500,$2500,$2500,$2500,$2500,$251C,$2524,$2534,$252C,$2502,$003C,$003E,$03C0,$2260,$00A3,$00B7

; The IBM PC's characters $80–$FF (CP437), as Unicode
cp437:
        dc.w    $00C7,$00FC,$00E9,$00E2,$00E4,$00E0,$00E5,$00E7,$00EA,$00EB,$00E8,$00EF,$00EE,$00EC,$00C4,$00C5
        dc.w    $00C9,$00E6,$00C6,$00F4,$00F6,$00F2,$00FB,$00F9,$00FF,$00D6,$00DC,$00A2,$00A3,$00A5,$20A7,$0192
        dc.w    $00E1,$00ED,$00F3,$00FA,$00F1,$00D1,$00AA,$00BA,$00BF,$2310,$00AC,$00BD,$00BC,$00A1,$00AB,$00BB
        dc.w    $2591,$2592,$2593,$2502,$2524,$2561,$2562,$2556,$2555,$2563,$2551,$2557,$255D,$255C,$255B,$2510
        dc.w    $2514,$2534,$252C,$251C,$2500,$253C,$255E,$255F,$255A,$2554,$2569,$2566,$2560,$2550,$256C,$2567
        dc.w    $2568,$2564,$2565,$2559,$2558,$2552,$2553,$256B,$256A,$2518,$250C,$2588,$2584,$258C,$2590,$2580
        dc.w    $03B1,$00DF,$0393,$03C0,$03A3,$03C3,$00B5,$03C4,$03A6,$0398,$03A9,$03B4,$221E,$03C6,$03B5,$2229
        dc.w    $2261,$00B1,$2265,$2264,$2320,$2321,$00F7,$2248,$00B0,$2219,$00B7,$221A,$207F,$00B2,$25A0,$00A0

; Its menu
menu:   dc.l    txt_menu
        dc.w    M_CONNECT
        dc.l    txt_m_connect
        dc.w    M_DISCONNECT
        dc.l    txt_m_disconnect
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB                        ; the addresses (read_book makes it)
        dc.l    book_menu
        dc.w    M_ADD
        dc.l    txt_m_add
        dc.w    M_EDITBOOK
        dc.l    txt_m_editbook
        dc.w    0
        dc.l    0
mi_utf8:                                        ; (the one used ticked: ticks)
        dc.w    M_UTF8
        dc.l    txt_m_utf8
mi_cp437:
        dc.w    M_CP437
        dc.l    txt_m_cp437
        dc.w    0
        dc.l    0
mi_del:
        dc.w    M_DEL
        dc.l    txt_m_del
mi_bs:
        dc.w    M_BS
        dc.l    txt_m_bs
        dc.w    0
        dc.l    0
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    -1

title:          dc.b    "Term",0
txt_menu:       dc.b    "Term",0
txt_m_connect:  dc.b    "Connect",0
txt_m_disconnect: dc.b  "Disconnect",0
txt_m_utf8:     dc.b    "Characters: UTF-8",0
txt_m_cp437:    dc.b    "Characters: IBM PC (BBSes)",0
txt_m_del:      dc.b    "Backspace Sends DEL",0
txt_m_bs:       dc.b    "Backspace Sends ^H",0
txt_m_clear:    dc.b    "Clear Screen",0
txt_m_book:     dc.b    "Addresses",0
txt_m_add:      dc.b    "Add This Address",0
txt_m_editbook: dc.b    "Edit Addresses",0
txt_nobook:     dc.b    "None yet: Add This Address",0
book_path:      dc.b    "/system/Term Addresses.txt",0
txt_bar:        dc.b    " | ",0
txt_ask_pass:   dc.b    "password:",0
txt_ask_login:  dc.b    "login:",0
txt_ask_user:   dc.b    "user:",0
txt_ask_username:
                dc.b    "username:",0
txt_ask_name:   dc.b    "name:",0
txt_noaddr:     dc.b    10,"[Type an address above first, then Term > Add This Address.]",10,0
txt_added:      dc.b    10,"[Added to Term > Addresses. Edit Addresses names it, and keeps a user and a password.]",10,0
txt_nobookfile: dc.b    10,"[The addresses' file could not be written: /system/Term Addresses.txt]",10,0
txt_bookhead:   dc.b    "# Term's addresses, a line each: a name | the address (as Term's field takes it) | a user | a password",10
                dc.b    "# The user and the password only if wanted: Term gives them when the other end asks (login:, password:).",10
                dc.b    "# They are kept here as they are typed: keep a password here only on a drive of your own.",10
                dc.b    "Telehack | telehack.com",10
                dc.b    "Synchronet's BBS | vert.synchro.net",10,0
        even
asks_user:      dc.l    txt_ask_login,txt_ask_username,txt_ask_user,txt_ask_name,0

txt_cr:         dc.b    13,0
txt_del:        dc.b    127,0
txt_ctrl_h:     dc.b    8,0
txt_esc:        dc.b    27,0
txt_tab:        dc.b    9,0
txt_up:         dc.b    27,"[A",0
txt_down:       dc.b    27,"[B",0
txt_right:      dc.b    27,"[C",0
txt_left:       dc.b    27,"[D",0
txt_home:       dc.b    27,"[H",0
txt_end:        dc.b    27,"[F",0
txt_pgup:       dc.b    27,"[5~",0
txt_pgdn:       dc.b    27,"[6~",0
txt_delete:     dc.b    27,"[3~",0
txt_f1:         dc.b    27,"OP",0
txt_f2:         dc.b    27,"OQ",0
txt_f3:         dc.b    27,"OR",0
txt_f4:         dc.b    27,"OS",0
txt_f5:         dc.b    27,"[15~",0
txt_f6:         dc.b    27,"[17~",0
txt_f7:         dc.b    27,"[18~",0
txt_f8:         dc.b    27,"[19~",0
txt_f9:         dc.b    27,"[20~",0
txt_f10:        dc.b    27,"[21~",0
txt_f11:        dc.b    27,"[23~",0
txt_f12:        dc.b    27,"[24~",0
txt_dsr_ok:     dc.b    27,"[0n",0
app_seq:        dc.b    27,"O ",0
txt_da:         dc.b    27,"[?1;2c",0
txt_ttype:      dc.b    IAC,T_SB,O_TTYPE,0,"ANSI",IAC,T_SE
txt_ttype_end:

txt_tls:        dc.b    "tls://",0
txt_tcp:        dc.b    "tcp://",0
txt_telnet:     dc.b    "telnet://",0
txt_ssh:        dc.b    "ssh://",0
txt_port23:     dc.b    ":23",0
txt_connect_to: dc.b    "Connect to: ",0
txt_sep:        dc.b    "  -  ",0
txt_st_connecting: dc.b "connecting",0
txt_st_on:      dc.b    "connected",0
txt_utf8:       dc.b    "UTF-8",0
txt_cp437:      dc.b    "IBM PC characters",0
txt_connecting: dc.b    10,"Connecting to ",0
txt_dots:       dc.b    " ...",10,0
txt_connected:  dc.b    "Connected.",10,10,0
txt_closed:     dc.b    10,"[The connection is closed.]",10,0
txt_noanswer:   dc.b    10,"[No computer answers there.]",10,0
txt_refused:    dc.b    10,"[Not let to connect there.]",10,0
txt_broke:      dc.b    10,"[The connection could not be made, or broke.]",10,0
txt_disconnected: dc.b  10,"[Disconnected.]",10,0
txt_nonet:      dc.b    "[There is no net to reach from here.]",10,0
txt_badaddr:    dc.b    "[That is not an address: host, host:port, telnet://host, tls://host:port, user@host.]",10,0
txt_welcome:
        dc.b    27,"[1mTerm",27,"[0m: a terminal for other computers.",10,10
        dc.b    "Type an address at the top and press Return: a telnet BBS,",10
        dc.b    "host or host:port (telnet's 23 if none), or tls://host:port;",10
        dc.b    "user@host or ssh://user@host[:port] logs in with SSH.",10
        dc.b    "Term > Addresses goes where you keep (Add This Address).",10
        dc.b    "Term's menu switches to the IBM PC's characters for BBSes.",10,0
        even

icon_pic:       incbin  "term_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE
scr_main:       ds.l    1
scr_alt:        ds.l    1
scr:            ds.l    1                       ; the screen shown
sback:          ds.l    1                       ; the rows kept that went off its top
link:           ds.l    1
canvas:         ds.l    1
canvas_stride:  ds.l    1
utf_cp:         ds.l    1
blank:          ds.l    1                       ; a cell erased: a space in the colours now
cols:           ds.w    1
rows:           ds.w    1
cx:             ds.w    1
cy:             ds.w    1
wrap_next:      ds.w    1                       ; the last column written: the next character wraps
region_top:     ds.w    1
region_bot:     ds.w    1
s_fg:           ds.w    1                       ; SGR: 0–15, 16 default, 256 + a palette index
s_bg:           ds.w    1
s_bold:         ds.w    1
s_rev:          ds.w    1
saved_cx:       ds.w    1
saved_cy:       ds.w    1
saved_fg:       ds.w    1
saved_bg:       ds.w    1
saved_bold:     ds.w    1
saved_rev:      ds.w    1
alt_on:         ds.w    1
app_cursor:     ds.w    1
cursor_on:      ds.w    1
g0_gfx:         ds.w    1
g1_gfx:         ds.w    1
shifted:        ds.w    1
state:          ds.w    1
utf_left:       ds.w    1
nparams:        ds.w    1
params:         ds.w    PARAMS_MAX
csi_private:    ds.w    1
csi_digits:     ds.w    1
tn_state:       ds.w    1
naws_on:        ds.w    1
sb_len:         ds.w    1
sb_top:         ds.w    1
sb_count:       ds.w    1
sb_view:        ds.w    1                       ; rows scrolled back
win_w:          ds.w    1
win_h:          ds.w    1
infront:        ds.w    1
dirty:          ds.w    1
connecting:     ds.w    1
ssh_mode:       ds.w    1                       ; the connection is SSH's: no telnet, CR alone
addr_len:       ds.w    1
got:            ds.w    1                       ; (something came, this frame)
n_book:         ds.w    1                       ; the addresses read
book_clock:     ds.w    1                       ; (frames until they are read again)
login_given:    ds.w    1                       ; bit 0 the user given, bit 1 the password
        even
book_menu:      ds.b    4+((BOOK_MAX+1)*6)+2    ; the Addresses submenu: its title, its items, −1
book:           ds.b    BOOK_MAX*BOOK_ENTRY
book_file:      ds.b    BOOK_FILE_MAX
login_user:     ds.b    40                      ; what the address in use gives when asked
login_pass:     ds.b    56
tail:           ds.b    40                      ; (the line the cursor is on, its last letters)
        even
acur:           ds.l    1                       ; the address's cursor: before its letter acur (−1 at its end)
cur_fg:         ds.b    1
cur_bg:         ds.b    1
tn_verb:        ds.b    1
        even
sb_buf:         ds.b    32
addr:           ds.b    ADDR_MAX
url_buf:        ds.b    ADDR_MAX+16
bar_buf:        ds.b    ADDR_MAX+64
tx_buf:         ds.b    64
seg_buf:        ds.b    COLS_MAX*3+8
num_tmp:        ds.b    16
rx_chunk:       ds.b    RX_CHUNK
        even
room:           ds.l    1
