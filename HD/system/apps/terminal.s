; Terminal: a shell for NovaOS, an app (see the manual's Apps).
;
; Commands typed as in a Unix shell, on the drive's files: ls, cd, pwd, mkdir, rmdir, rm, cp, mv,
; touch, cat, head, tail, grep, wc, echo, say, open, edit, run, date, history, clear, help and exit
; (help lists them); archives unpacked, listed and made by the host: unpack (unzip, unlha,
; gunzip), pack (zip), gzip and tar. A path starts in the folder the prompt shows, or at the drive's top with /
; (~ is the top too); . and .. are the folder and the one above it. * and ? in a name stand for
; any letters and for one; "...", '...' or a \ keep a space in a name; > file writes what a
; command writes into a file, >> after its end. A program's name runs it: name.app, .n68, .bas or
; .s in the folder, or an app in /system/apps (editor, calculator ...).
;
; Tab completes a name (or shows the names it could be), Up and Down bring back the lines typed
; before, Ctrl+C drops the line, Ctrl+L (or Cmd+K) clears the window, Ctrl+U and Ctrl+K take out
; what is before and after the cursor, Ctrl+A and Ctrl+E go to its start and end, Cmd+V pastes,
; and the wheel, Page Up and Page Down scroll back. A file dropped on its window is typed as its
; path. The right button (or Ctrl+click) has a menu: Paste, Clear and Commands.
;
; The folder it is in is kept with its window (APP_KEEP), and what it shows is saved in
; /system/.terminal when NovaOS makes way for a program, to be there again when NovaOS comes back.
;
; Build:  double-click terminal.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../sdk -o terminal.app terminal.s

        include "nova68.i"

W               equ     488                     ; its contents' size at first: 80 columns, 23 rows
H               equ     268
PAD             equ     4                       ; round the text
CW              equ     6                       ; a letter's width (STYLE_FIXED)
LINE_H          equ     11
COLS_MAX        equ     200
PATH            equ     200                     ; a path's bytes, at most, with its 0
LINE_BYTES      equ     256                     ; a line kept: its letters, and their colours' codes
LINES_MAX       equ     1000                    ; lines kept, to scroll back to
INPUT_MAX       equ     240                     ; a line typed, its bytes at most
HIST_N          equ     32                      ; lines typed, kept
HIST_SIZE       equ     256
ARGS_MAX        equ     128                     ; words in a line typed …
AV_MAX          equ     1024                    ; … and names, once * and ? are looked up
GARG_SIZE       equ     65536
SAY_ROOM        equ     512*1024                ; the speech's samples: some 12 seconds
SAY_TEXT        equ     INPUT_MAX               ; its words
SAY_VOICE       equ     30
ENT             equ     64                      ; a folder's entry (HOST_DIRINFO): size, time, name
ENTS_MAX        equ     2048
FILE_MAX        equ     $100000                 ; a file read (cat, grep …)
REDIR_MAX       equ     $40000                  ; what a command writes into a file (>)

; The codes of the colours, in the lines kept
K_NORMAL        equ     1
K_BRIGHT        equ     2
K_GREEN         equ     3
K_BLUE          equ     4
K_RED           equ     5
K_YELLOW        equ     6
K_DIM           equ     7
K_CYAN          equ     8

; NovaOS's palette (system/assets.i), and its colour cube
C_BACK          equ     13                      ; ink: the background, dark in every look
C_CURSOR        equ     67                      ; silver: a light grey, in every look

; The keys it uses beyond nova68.i's
KEY_E           equ     $08
KEY_K           equ     $0E
KEY_L           equ     $0F
KEY_U           equ     $18
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E

K_CWD           equ     4                       ; in the keep block: the folder it is in (no file before)

; Its menu's items
M_CLEAR         equ     1
M_HELP          equ     2
M_PASTE         equ     3                       ; (its menu at the pointer)

; The options' bits: a letter's place in the alphabet
OPT_C           equ     2
OPT_F           equ     5
OPT_I           equ     8
OPT_L           equ     11
OPT_N           equ     13
OPT_P           equ     15
OPT_R           equ     17
OPT_V           equ     21
OPT_W           equ     22
OPT_T           equ     19
OPT_O           equ     14
OPT_X           equ     23

; A word's flags, as it is read
ARG_GLOB        equ     0                       ; it has * or ? to be looked up
ARG_OP          equ     1                       ; it is > or >>

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (LINES_MAX*LINE_BYTES)+(ENTS_MAX*ENT)+FILE_MAX+REDIR_MAX   ; memory after its BSS
        dc.l    0                               ; no files of its own
        dc.l    icon_pic                        ; its icon
        dc.l    menu                            ; its menu
        dc.l    keep                            ; what NovaOS keeps for it: the folder it is in
        dc.l    APPF_SIZE|APPF_FILLS|APPF_RIGHT|APPK_SYSTEM ; sized and zoomed; its dark contents its own

; D0 = what happened, D1, D2, D3 its values → D0 = the answer (A0 the path it names)
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, left ────────────────────────────────────────────────────────────

; Opened: its memory shared out; started again (D1 = 1), the folder it was in, and what it showed
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,lines_mem
        add.l   #LINES_MAX*LINE_BYTES,a0
        move.l  a0,ents
        add.l   #ENTS_MAX*ENT,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,rbuf
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     sizes
        bsr     clear_screen
        clr.b   keep                            ; (no file)
        tst.l   d7
        beq.s   .fresh
        cmp.b   #'/',keep+K_CWD
        bne.s   .fresh
        bsr     check_cwd
        bsr     restore
        beq     none
        bra.s   .banner
.fresh: move.b  #'/',keep+K_CWD
        clr.b   keep+K_CWD+1
.banner:
        lea     txt_banner,a0
        bsr     out_str
        bsr     prompt
        bra     none

; NovaOS makes way for a program, or starts again: what it shows saved, a line at a time
leave:  lea     txt_session,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     none
        move.l  d0,d3
        moveq   #0,d4
.line:  move.l  d4,d0
        bsr     line_at                         ; → A0
        move.l  a0,a1
        moveq   #0,d2
.len:   tst.b   (a1)+
        beq.s   .measured
        addq.l  #1,d2
        bra.s   .len
.measured:
        move.l  d3,d1
        rom     ROM_WRITE
        addq.w  #1,d4
        cmp.w   rcount,d4
        bhs.s   .end
        lea     txt_newline,a0
        moveq   #1,d2
        move.l  d3,d1
        rom     ROM_WRITE
        bra.s   .line
.end:   move.l  d3,d1
        rom     ROM_CLOSE
        bra     none

; What it showed before, read back → Z set if it was
restore:
        movem.l d0-d1/a0-a1,-(sp)
        lea     txt_session,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .no
        move.l  d0,d1
        move.l  fbuf,a0
.byte:  move.b  (a0)+,d0
        bsr     out_char
        subq.l  #1,d1
        bne.s   .byte
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     sizes
        bsr     clamp_scroll
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        moveq   #C_BACK,d5
        rom     ROM_GFXFILL
        bsr     make_tail
        bsr     total_rows                      ; → D7
        move.l  d7,total
        moveq   #0,d0
        move.w  rows,d0
        sub.l   d0,d7
        sub.l   scroll,d7                       ; the first row shown
        bpl.s   .first
        moveq   #0,d7
.first: move.l  d7,first
        moveq   #PAD,d6                         ; its top
        moveq   #0,d3
        move.w  rows,d3                         ; rows left
.row:   cmp.l   total,d7
        bhs.s   .rows
        tst.l   d3
        beq.s   .rows
        moveq   #0,d0
        move.w  rcount,d0
        subq.l  #1,d0                           ; the line typed on, and what is typed: the tail
        cmp.l   d0,d7
        bhs.s   .tail
        move.l  d7,d0
        bsr     line_at
        moveq   #K_NORMAL,d1
        bra.s   .draw
.tail:  move.l  d7,d1
        sub.l   d0,d1                           ; its row in the tail
        moveq   #0,d0
        move.w  cols,d0
        mulu.w  d1,d0
        lea     tail_buf,a0
        moveq   #K_NORMAL,d1
        bsr     skip_cols
.draw:  bsr     draw_row
        add.l   #LINE_H,d6
        addq.l  #1,d7
        subq.l  #1,d3
        bra.s   .row
.rows:  bsr     draw_cursor
        bra     none

; cols and rows: as many as the window has room for
sizes:  movem.l d0,-(sp)
        moveq   #0,d0
        move.w  win_w,d0
        sub.w   #2*PAD,d0
        bpl.s   .wide
        moveq   #0,d0
.wide:  divu.w  #CW,d0
        cmp.w   #COLS_MAX,d0
        bls.s   .most
        move.w  #COLS_MAX,d0
.most:  cmp.w   #8,d0
        bhs.s   .least
        moveq   #8,d0
.least: move.w  d0,cols
        moveq   #0,d0
        move.w  win_h,d0
        sub.w   #2*PAD,d0
        bpl.s   .high
        moveq   #0,d0
.high:  divu.w  #LINE_H,d0
        tst.w   d0
        bne.s   .some
        moveq   #1,d0
.some:  move.w  d0,rows
        movem.l (sp)+,d0
        rts

; The line typed on and what is typed after it, into tail_buf
make_tail:
        movem.l a0-a1,-(sp)
        move.l  oline,a0
        lea     tail_buf,a1
.line:  move.b  (a0)+,(a1)+
        bne.s   .line
        move.b  #K_NORMAL,-1(a1)
        lea     inbuf,a0
.typed: move.b  (a0)+,(a1)+
        bne.s   .typed
        movem.l (sp)+,a0-a1
        rts

; → D7: the rows there are, the lines kept and the one typed on, with what is typed after it
total_rows:
        movem.l d0/a0-a1,-(sp)
        lea     inbuf,a0
        lea     inbuf,a1
        moveq   #0,d0
        move.w  inlen,d0
        add.l   d0,a1
        bsr     count_letters                   ; → D0
        add.w   ocol,d0
        and.l   #$FFFF,d0
        divu.w  cols,d0
        and.l   #$FFFF,d0
        addq.l  #1,d0
        moveq   #0,d7
        move.w  rcount,d7
        subq.l  #1,d7
        add.l   d0,d7
        movem.l (sp)+,d0/a0-a1
        rts

; The scroll (rows back from the last) kept within what there is
clamp_scroll:
        movem.l d0/d7,-(sp)
        bsr     total_rows
        moveq   #0,d0
        move.w  rows,d0
        sub.l   d0,d7                           ; the most it goes back
        bpl.s   .most
        moveq   #0,d7
.most:  cmp.l   scroll,d7
        bge.s   .least
        move.l  d7,scroll
.least: tst.l   scroll
        bpl.s   .done
        clr.l   scroll
.done:  movem.l (sp)+,d0/d7
        rts

; Bytes A0 drawn on the row whose top is D6, D1 the colour's code they start in: up to cols
; letters, each colour's code changing it
draw_row:
        movem.l d0-d5/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d4                           ; the letters so far
        moveq   #0,d5
        move.b  d1,d5                           ; the colour's code
.seg:   lea     seg_buf,a1
        move.l  d4,d2                           ; where the part in one colour starts
.byte:  move.b  (a2),d0
        beq.s   .flush
        cmp.b   #K_CYAN,d0
        bls.s   .flush
        move.b  d0,d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .take                           ; (a letter's later byte)
        cmp.w   cols,d4
        bhs.s   .flush
        addq.w  #1,d4
.take:  move.b  (a2)+,(a1)+
        bra.s   .byte
.flush: clr.b   (a1)
        cmp.l   #seg_buf,a1
        beq.s   .drawn
        move.l  d4,-(sp)
        lea     seg_buf,a0
        move.l  d2,d1
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        move.l  d6,d2
        lea     colours,a1
        moveq   #0,d3
        move.b  (a1,d5.w),d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d4
.drawn: move.b  (a2),d0
        beq.s   .done
        cmp.b   #K_CYAN,d0
        bhi.s   .done                           ; (the row full)
        moveq   #0,d5
        move.b  d0,d5
        addq.l  #1,a2
        bra.s   .seg
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts

; A0 moved on past D0 letters of its bytes, D1 the colour's code there (from D1's)
skip_cols:
        movem.l d0/d2,-(sp)
.next:  move.b  (a0),d2
        beq.s   .done
        cmp.b   #K_CYAN,d2
        bhi.s   .letter
        moveq   #0,d1
        move.b  d2,d1
        addq.l  #1,a0
        bra.s   .next
.letter:
        and.b   #$C0,d2
        cmp.b   #$80,d2
        beq.s   .later
        tst.l   d0
        beq.s   .done
        subq.l  #1,d0
.later: addq.l  #1,a0
        bra.s   .next
.done:  movem.l (sp)+,d0/d2
        rts

; The cursor, where it is in what is typed: a block that blinks in the window in front, a frame
; in one behind
draw_cursor:
        lea     inbuf,a0
        moveq   #0,d0
        move.w  incur,d0
        lea     (a0,d0.l),a1
        bsr     count_letters                   ; the letters before it
        add.w   ocol,d0
        and.l   #$FFFF,d0
        divu.w  cols,d0
        moveq   #0,d1
        move.w  d0,d1                           ; its row in the tail
        swap    d0
        and.l   #$FFFF,d0                       ; its column
        moveq   #0,d2
        move.w  rcount,d2
        subq.l  #1,d2
        add.l   d1,d2
        sub.l   first,d2                        ; its row shown
        bmi     .done
        moveq   #0,d1
        move.w  rows,d1
        cmp.l   d1,d2
        bhs     .done
        mulu.w  #LINE_H,d2
        add.l   #PAD-1,d2
        move.l  d0,d1
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        moveq   #CW,d3
        moveq   #LINE_H,d4
        moveq   #C_CURSOR,d5
        tst.w   infront
        bne.s   .front
        rom     ROM_GFXFRAME
        bra.s   .done
.front: tst.w   blink
        bne.s   .done
        rom     ROM_GFXFILL
        lea     inbuf,a0                        ; the letter under it, dark
        moveq   #0,d0
        move.w  incur,d0
        add.l   d0,a0
        tst.b   (a0)
        beq.s   .done
        lea     seg_buf,a1
        move.b  (a0)+,(a1)+
.later: move.b  (a0),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .one
        move.b  (a0)+,(a1)+
        bra.s   .later
.one:   clr.b   (a1)
        lea     seg_buf,a0
        addq.l  #1,d2
        moveq   #C_BACK,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
.done:  rts

; → D0: the letters (not the bytes) from A0 to A1
count_letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.byte:  cmp.l   a1,a0
        bhs.s   .done
        move.b  (a0)+,d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; Each frame: the cursor blinks in the window in front (D1 = 1)
tick:   addq.l  #1,frames
        move.w  d1,d2
        cmp.w   infront,d2
        beq.s   .same
        move.w  d2,infront
        move.l  frames,t0
        clr.w   blink
        bra     redraw
.same:  tst.w   d2
        beq     none
        move.l  frames,d0
        sub.l   t0,d0
        divul.l #30,d1:d0
        and.w   #1,d0
        cmp.w   blink,d0
        beq     none
        move.w  d0,blink
        bra     redraw

; The wheel: D1 steps, > 0 down
wheel:  muls.w  #3,d1
        sub.l   d1,scroll
        bsr     clamp_scroll
        bra     redraw

page_up:
        moveq   #0,d0
        move.w  rows,d0
        subq.l  #1,d0
        add.l   d0,scroll
        bsr     clamp_scroll
        bra     redraw

page_down:
        moveq   #0,d0
        move.w  rows,d0
        subq.l  #1,d0
        sub.l   d0,scroll
        bsr     clamp_scroll
        bra     redraw

; ── Lines kept ──────────────────────────────────────────────────────────────

; Line D0 (from the oldest kept, 0 on) → A0, its bytes
line_at:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        add.w   rtop,d0
        cmp.w   #LINES_MAX,d0
        blo.s   .in
        sub.w   #LINES_MAX,d0
.in:    mulu.w  #LINE_BYTES,d0
        move.l  lines_mem,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; No lines: one empty line, the one written on
clear_screen:
        clr.w   rtop
        move.w  #1,rcount
        clr.l   scroll
        move.b  #K_NORMAL,ocolour               ; (on into start_line)

; The line written on (the last) emptied
start_line:
        movem.l d0/a0,-(sp)
        moveq   #0,d0
        move.w  rcount,d0
        subq.l  #1,d0
        bsr     line_at
        move.l  a0,oline
        clr.b   (a0)
        clr.w   olen
        clr.w   ocol
        movem.l (sp)+,d0/a0
        rts

; A new line to write on: the oldest forgotten when there are LINES_MAX
new_line:
        cmp.w   #LINES_MAX,rcount
        blo.s   .more
        addq.w  #1,rtop
        cmp.w   #LINES_MAX,rtop
        blo.s   .start
        clr.w   rtop
        bra.s   .start
.more:  addq.w  #1,rcount
.start: bsr     start_line
        move.b  #K_NORMAL,ocolour
        rts

; The line full: the letters go on on the next, in the same colour
wrap_line:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.b  ocolour,d0
        bsr     new_line
        cmp.b   #K_NORMAL,d0
        beq.s   .done
        bsr     out_char
.done:  move.l  (sp)+,d0
        rts

; ── Writing ─────────────────────────────────────────────────────────────────

; The byte D0 written: into the file a command writes into (>), or in the window: a colour's code
; (K_…), a new line (10), a tab (to the next eighth column), letters (UTF-8) on the next line when
; this one is full
out_char:
        movem.l d0-d1/a0,-(sp)
        and.w   #$FF,d0
        tst.w   redir
        bne     .file
        cmp.b   #10,d0
        beq     .nl
        cmp.b   #9,d0
        beq.s   .tab
        cmp.b   #K_CYAN,d0
        bls.s   .code
        cmp.b   #32,d0
        blo     .done
        cmp.b   #127,d0
        beq     .done
        move.b  d0,d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .store                          ; (a letter's later byte: with it)
        move.w  ocol,d1
        cmp.w   cols,d1
        bhs.s   .wrap
        cmp.w   #LINE_BYTES-8,olen
        blo.s   .count
.wrap:  bsr     wrap_line
.count: addq.w  #1,ocol
.store: cmp.w   #LINE_BYTES-2,olen
        bhs.s   .done
        move.l  oline,a0
        moveq   #0,d1
        move.w  olen,d1
        add.l   d1,a0
        move.b  d0,(a0)+
        clr.b   (a0)
        addq.w  #1,olen
        bra.s   .done
.code:  tst.b   d0
        beq.s   .done
        move.b  d0,ocolour
        bra.s   .store
.tab:   moveq   #' ',d0
        bsr     out_char
        move.w  ocol,d1
        and.w   #7,d1
        bne.s   .tab
        bra.s   .done
.nl:    bsr     new_line
        bra.s   .done
.file:  cmp.b   #K_CYAN,d0                      ; (no colours in a file)
        bls.s   .done
        move.l  rlen,d1
        cmp.l   #REDIR_MAX,d1
        bhs.s   .done
        move.l  rbuf,a0
        move.b  d0,(a0,d1.l)
        addq.l  #1,rlen
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The text A0 written
out_str:
        movem.l d0/a0,-(sp)
.next:  move.b  (a0)+,d0
        beq.s   .done
        bsr     out_char
        bra.s   .next
.done:  movem.l (sp)+,d0/a0
        rts

out_nl: move.l  d0,-(sp)
        moveq   #10,d0
        bsr     out_char
        move.l  (sp)+,d0
        rts

; The bytes from A0 to A1 written, as a text: colours' codes and CRs left out
out_bytes:
        movem.l d0/a0,-(sp)
.byte:  cmp.l   a1,a0
        bhs.s   .done
        move.b  (a0)+,d0
        cmp.b   #K_CYAN,d0
        bls.s   .byte
        cmp.b   #13,d0
        beq.s   .byte
        bsr     out_char
        bra.s   .byte
.done:  movem.l (sp)+,d0/a0
        rts

; D0 spaces (none if D0 ≤ 0)
out_spaces:
        movem.l d0-d1,-(sp)
        move.l  d0,d1
        ble.s   .done
        moveq   #' ',d0
.sp:    bsr     out_char
        subq.l  #1,d1
        bne.s   .sp
.done:  movem.l (sp)+,d0-d1
        rts

; The number D0 (unsigned), at the right of D1 columns (0: as long as it is)
out_num:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
        move.l  #num_buf+12,d0
        sub.l   a0,d0                           ; its digits
        sub.l   d0,d1
        move.l  d1,d0
        bsr     out_spaces
        bsr     out_str
        movem.l (sp)+,d0-d2/a0
        rts

; The number D0 as D1 digits, zeros before it
out_digits:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
        subq.l  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        dbf     d1,.digit
        bsr     out_str
        movem.l (sp)+,d0-d2/a0
        rts

; The three letters at A0
out3:   movem.l d0-d1/a0,-(sp)
        moveq   #2,d1
.letter:
        move.b  (a0)+,d0
        bsr     out_char
        dbf     d1,.letter
        movem.l (sp)+,d0-d1/a0
        rts

; The prompt, on a line of its own: nova:/folder$
prompt: movem.l d0/a0,-(sp)
        tst.w   ocol
        beq.s   .start
        bsr     out_nl
.start: moveq   #K_GREEN,d0
        bsr     out_char
        lea     txt_shell,a0
        bsr     out_str
        moveq   #K_NORMAL,d0
        bsr     out_char
        moveq   #':',d0
        bsr     out_char
        moveq   #K_BLUE,d0
        bsr     out_char
        lea     keep+K_CWD,a0
        bsr     out_str
        moveq   #K_NORMAL,d0
        bsr     out_char
        lea     txt_dollar,a0
        bsr     out_str
        movem.l (sp)+,d0/a0
        rts

; Something that went wrong, in red on a line of its own (in the window, even while a command
; writes into a file): the command's name, the name A1 (or 0) and the words A2
fail:   movem.l d0/a0,-(sp)
        move.w  redir,-(sp)
        clr.w   redir
        tst.w   ocol
        beq.s   .start
        bsr     out_nl
.start: moveq   #K_RED,d0
        bsr     out_char
        move.l  cmd_name,a0
        bsr     out_str
        lea     txt_colon,a0
        bsr     out_str
        move.l  a1,d0
        beq.s   .noname
        move.l  a1,a0
        bsr     out_str
        lea     txt_colon,a0
        bsr     out_str
.noname:
        move.l  a2,a0
        bsr     out_str
        bsr     out_nl
        move.w  (sp)+,redir
        movem.l (sp)+,d0/a0
        rts

; The same, for a host's error D0
fail_err:
        move.l  a2,-(sp)
        lea     txt_e_io,a2
        cmp.l   #ERR_NOT_FOUND,d0
        bne.s   .found
        lea     txt_e_nofile,a2
.found: cmp.l   #ERR_EXISTS,d0
        bne.s   .new
        lea     txt_e_exists,a2
.new:   cmp.l   #ERR_ACCESS,d0
        bne.s   .say
        lea     txt_e_access,a2
.say:   bsr     fail
        move.l  (sp)+,a2
        rts

missing:
        sub.l   a1,a1
        lea     txt_e_operand,a2
        bra     fail

too_many:
        sub.l   a1,a1
        lea     txt_e_toomany,a2
        bra     fail

nofile_a4:
        move.l  a4,a1
        lea     txt_e_nofile,a2
        bra     fail

isdir_a4:
        move.l  a4,a1
        lea     txt_e_isdir,a2
        bra     fail

; Files changed: NovaOS's folders read again
changed:
        or.l    #APP_RELOAD,answer
        rts

; ── Typed ───────────────────────────────────────────────────────────────────

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    move.l  frames,t0
        clr.w   blink
        move.w  d3,d4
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
        beq     complete
        cmp.l   #32,d0
        blo     none
        cmp.l   #127,d0
        beq     none
        cmp.l   #128,d0
        blo.s   .type
        cmp.w   #MOD_ALT,d1                     ; Alt alone, a letter beyond ASCII: a command's
        beq     none
.type:  bsr     type_char
        bra     typed

; After typing: the last lines shown again, the cursor too
typed:  clr.l   scroll
        bra     redraw

; The keys: moving, Return, Backspace, Delete, Up and Down, pages; with Ctrl or Cmd others
keys:   move.l  d2,d0
        and.l   #$FFFF,d0
        move.w  d4,d1
        and.w   #MOD_CTRL|MOD_ALT,d1
        cmp.w   #MOD_CTRL|MOD_ALT,d1            ; AltGr: a letter, typed
        beq     none
        btst    #1,d4
        bne     ctrl_key
        btst    #3,d4
        bne     cmd_key
        cmp.w   #KEY_RETURN,d0
        beq     enter
        cmp.w   #KEY_ENTER,d0
        beq     enter
        cmp.w   #KEY_BACKSPACE,d0
        beq     back
        cmp.w   #KEY_DELETE,d0
        beq     del
        cmp.w   #KEY_LEFT,d0
        beq     left
        cmp.w   #KEY_RIGHT,d0
        beq     right
        cmp.w   #KEY_HOME,d0
        beq     home
        cmp.w   #KEY_END,d0
        beq     end_key
        cmp.w   #KEY_UP,d0
        beq     hist_up
        cmp.w   #KEY_DOWN,d0
        beq     hist_down
        cmp.w   #KEY_PAGEUP,d0
        beq     page_up
        cmp.w   #KEY_PAGEDOWN,d0
        beq     page_down
        cmp.w   #KEY_ESC,d0
        beq     esc_key
        bra     none

; Ctrl: C drops the line, L clears the window, U and K take out what is before and after the
; cursor, A and E go to the line's start and end, V pastes
ctrl_key:
        cmp.w   #KEY_C,d0
        beq     cancel
        cmp.w   #KEY_L,d0
        beq     clear_key
        cmp.w   #KEY_U,d0
        beq     kill_start
        cmp.w   #KEY_K,d0
        beq     kill_end
        cmp.w   #KEY_A,d0
        beq     home
        cmp.w   #KEY_E,d0
        beq     end_key
        cmp.w   #KEY_V,d0
        beq     paste
        bra     none

; Cmd: V pastes, K clears the window
cmd_key:
        cmp.w   #KEY_V,d0
        beq     paste
        cmp.w   #KEY_K,d0
        beq     clear_key
        bra     none

back:   tst.w   incur
        beq     beep_none
        bsr     prev_letter                     ; → D0
        moveq   #0,d1
        move.w  incur,d1
        sub.l   d0,d1
        bsr     delete_bytes
        move.w  d0,incur
        bra     typed

del:    move.w  incur,d0
        cmp.w   inlen,d0
        bhs     beep_none
        bsr     next_letter                     ; → D0, its end
        move.l  d0,d1
        moveq   #0,d0
        move.w  incur,d0
        sub.l   d0,d1
        bsr     delete_bytes
        bra     typed

left:   tst.w   incur
        beq     none
        bsr     prev_letter
        move.w  d0,incur
        bra     typed

right:  move.w  incur,d0
        cmp.w   inlen,d0
        bhs     none
        bsr     next_letter
        move.w  d0,incur
        bra     typed

home:   clr.w   incur
        bra     typed

end_key:
        move.w  inlen,incur
        bra     typed

esc_key:
        bsr     clear_input
        bra     typed

kill_start:
        moveq   #0,d0
        moveq   #0,d1
        move.w  incur,d1
        bsr     delete_bytes
        clr.w   incur
        bra     typed

kill_end:
        moveq   #0,d0
        move.w  incur,d0
        moveq   #0,d1
        move.w  inlen,d1
        sub.l   d0,d1
        bsr     delete_bytes
        bra     typed

; Ctrl+C: the line typed shown, ^C after it, and dropped
cancel: lea     inbuf,a0
        bsr     out_str
        lea     txt_ctrlc,a0
        bsr     out_str
        bsr     out_nl
        bsr     clear_input
        bsr     prompt
        bra     typed

clear_key:
        bsr     clear_screen
        bsr     prompt
        bra     typed

; Cmd+V: the clipboard's first line typed
paste:  move.l  fbuf,HOST+HOST_ARG0
        move.l  #FILE_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     beep_none
        cmp.l   #INPUT_MAX-1,d0
        bls.s   .fits
        move.l  #INPUT_MAX-1,d0
.fits:  move.l  fbuf,a0
        clr.b   (a0,d0.l)
.line:  move.b  (a0)+,d0                        ; to its first line's end, tabs as spaces
        beq.s   .cut
        cmp.b   #10,d0
        beq.s   .cut
        cmp.b   #13,d0
        beq.s   .cut
        cmp.b   #32,d0
        bhs.s   .line
        move.b  #' ',-1(a0)
        bra.s   .line
.cut:   clr.b   -1(a0)
        move.l  fbuf,a0
        bsr     insert_text
        bra     typed

; A file dropped on its window (D1 its path): typed, as a name
file:   move.l  d1,a0
        bsr     insert_escaped
        lea     txt_space,a0
        bsr     insert_text
        bra     typed

; Pressed (D3 the keys held): the right button (or Ctrl+click) has a menu, Paste, Clear, Commands
press:  btst    #5,d3
        beq     none
        lea     popup,a0
        move.l  #APP_POPUP,d0
        rts

menu_chosen:
        cmp.w   #M_PASTE,d1
        beq     paste
        cmp.w   #M_CLEAR,d1
        beq     clear_key
        cmp.w   #M_HELP,d1
        bne     none
        lea     txt_c_help,a0                   ; as if help were typed
        bsr     load_input
        bra     enter

beep_none:
        bsr     beep
        bra     redraw

; The character D0 (Unicode) typed at the cursor, as UTF-8
type_char:
        movem.l d0-d1/a0,-(sp)
        lea     utf_buf,a0
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .put
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a0)+
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a0)+
        bra.s   .put
.three: cmp.l   #$10000,d0
        bhs.s   .done
        move.l  d0,d1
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
.put:   clr.b   (a0)
        lea     utf_buf,a0
        bsr     insert_text
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The text A0 put in at the cursor (a beep if there is no room)
insert_text:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d0
.len:   tst.b   (a0)+
        beq.s   .counted
        addq.l  #1,d0
        bra.s   .len
.counted:
        tst.l   d0
        beq.s   .done
        moveq   #0,d1
        move.w  inlen,d1
        add.l   d0,d1
        cmp.l   #INPUT_MAX-1,d1
        bhi.s   .full
        lea     inbuf,a0                        ; what is after the cursor moved on, its 0 too
        moveq   #0,d1
        move.w  inlen,d1
        add.l   d1,a0
        lea     (a0,d0.l),a1
        sub.w   incur,d1
.up:    move.b  (a0),(a1)
        subq.l  #1,a0
        subq.l  #1,a1
        dbf     d1,.up
        lea     inbuf,a0
        moveq   #0,d1
        move.w  incur,d1
        add.l   d1,a0
        move.l  d0,d2
        subq.l  #1,d2
.cp:    move.b  (a2)+,(a0)+
        dbf     d2,.cp
        add.w   d0,inlen
        add.w   d0,incur
        bra.s   .done
.full:  bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The text A0 put in at the cursor, a \ before each letter the shell would read (a space …)
insert_escaped:
        movem.l d0/a0-a1,-(sp)
        lea     esc_buf,a1
.byte:  move.b  (a0)+,d0
        beq.s   .done
        bsr     special
        bne.s   .plain
        move.b  #92,(a1)+
.plain: move.b  d0,(a1)+
        cmp.l   #esc_buf+INPUT_MAX,a1
        blo.s   .byte
.done:  clr.b   (a1)
        lea     esc_buf,a0
        bsr     insert_text
        movem.l (sp)+,d0/a0-a1
        rts

; Z set if the letter D0 is one the shell reads: a space, \, ", ', *, ? or >
special:
        cmp.b   #' ',d0
        beq.s   .yes
        cmp.b   #92,d0
        beq.s   .yes
        cmp.b   #34,d0
        beq.s   .yes
        cmp.b   #39,d0
        beq.s   .yes
        cmp.b   #'*',d0
        beq.s   .yes
        cmp.b   #'?',d0
        beq.s   .yes
        cmp.b   #'>',d0
.yes:   rts

; D1 bytes of what is typed taken out, from its byte D0
delete_bytes:
        movem.l d0/a0-a1,-(sp)
        tst.l   d1
        beq.s   .done
        lea     inbuf,a0
        add.l   d0,a0
        lea     (a0,d1.l),a1
.down:  move.b  (a1)+,(a0)+
        bne.s   .down
        sub.w   d1,inlen
.done:  movem.l (sp)+,d0/a0-a1
        rts

; → D0: where the letter before the cursor starts
prev_letter:
        movem.l d1/a0,-(sp)
        lea     inbuf,a0
        moveq   #0,d0
        move.w  incur,d0
.back:  tst.l   d0
        beq.s   .done
        subq.l  #1,d0
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.done:  movem.l (sp)+,d1/a0
        rts

; → D0: where the letter after the cursor ends
next_letter:
        movem.l d1/a0,-(sp)
        lea     inbuf,a0
        moveq   #0,d0
        move.w  incur,d0
        addq.l  #1,d0
.on:    move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .done
        addq.l  #1,d0
        bra.s   .on
.done:  movem.l (sp)+,d1/a0
        rts

clear_input:
        clr.b   inbuf
        clr.w   inlen
        clr.w   incur
        move.w  hist_count,hist_at
        rts

; The text A0 as what is typed, the cursor at its end
load_input:
        movem.l d0/a0-a1,-(sp)
        lea     inbuf,a1
        moveq   #0,d0
.cp:    move.b  (a0)+,(a1)+
        beq.s   .end
        addq.w  #1,d0
        cmp.w   #INPUT_MAX-1,d0
        blo.s   .cp
        clr.b   (a1)
.end:   move.w  d0,inlen
        move.w  d0,incur
        movem.l (sp)+,d0/a0-a1
        rts

; ── What was typed before ───────────────────────────────────────────────────

; The line typed kept (not an empty one, nor the last again); the oldest forgotten
hist_add:
        movem.l d0-d1/a0-a1,-(sp)
        lea     inbuf,a0
.blank: move.b  (a0)+,d0
        beq.s   .done
        cmp.b   #' ',d0
        beq.s   .blank
        move.w  hist_count,d0
        beq.s   .add
        subq.w  #1,d0
        bsr     hist_entry                      ; → A1
        lea     inbuf,a0
        bsr     same_text
        beq.s   .done
        cmp.w   #HIST_N,hist_count
        blo.s   .add
        lea     hist,a1
        lea     HIST_SIZE(a1),a0
        move.w  #((HIST_N-1)*HIST_SIZE)/4-1,d1
.down:  move.l  (a0)+,(a1)+
        dbf     d1,.down
        subq.w  #1,hist_count
.add:   move.w  hist_count,d0
        bsr     hist_entry
        lea     inbuf,a0
        bsr     copy_str
        addq.w  #1,hist_count
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Line D0 typed before → A1
hist_entry:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #HIST_SIZE,d0
        lea     hist,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

hist_up:
        move.w  hist_at,d0
        beq     beep_none
        cmp.w   hist_count,d0
        bne.s   .older
        lea     inbuf,a0                        ; (what was being typed: kept)
        lea     hist_new,a1
        bsr     copy_str
.older: subq.w  #1,d0
        move.w  d0,hist_at
        bsr     hist_entry
        move.l  a1,a0
        bsr     load_input
        bra     typed

hist_down:
        move.w  hist_at,d0
        cmp.w   hist_count,d0
        bhs     none
        addq.w  #1,d0
        move.w  d0,hist_at
        lea     hist_new,a0
        cmp.w   hist_count,d0
        beq.s   .load
        bsr     hist_entry
        move.l  a1,a0
.load:  bsr     load_input
        bra     typed

; ── Tab: a name completed ───────────────────────────────────────────────────

; The word before the cursor completed: the command's or a file's name that starts so; the part
; they all have, when there are several, or else they are shown
complete:
        lea     inbuf,a0                        ; the word: after the last space (not after a \)
        moveq   #0,d0
        moveq   #0,d1                           ; where it starts
        moveq   #0,d2                           ; where its last part starts (after its last /)
        move.w  incur,d5
.scan:  cmp.w   d5,d0
        bhs.s   .scanned
        move.b  (a0,d0.w),d6
        addq.w  #1,d0
        cmp.b   #92,d6
        bne.s   .notesc
        addq.w  #1,d0
        bra.s   .scan
.notesc:
        cmp.b   #' ',d6
        bne.s   .notspace
        move.w  d0,d1
        move.w  d0,d2
        bra.s   .scan
.notspace:
        cmp.b   #'/',d6
        bne.s   .scan
        move.w  d0,d2
        bra.s   .scan
.scanned:
        move.w  d2,part_at
        moveq   #1,d7                           ; the command's word: only spaces before it
        moveq   #0,d0
.before:
        cmp.w   d1,d0
        bhs.s   .unescape
        cmp.b   #' ',(a0,d0.w)
        bne.s   .notfirst
        addq.w  #1,d0
        bra.s   .before
.notfirst:
        moveq   #0,d7
.unescape:
        lea     word_buf,a1                     ; the word without its \s
        moveq   #0,d0
        move.w  d1,d0
.un:    cmp.w   d5,d0
        bhs.s   .unescaped
        move.b  (a0,d0.w),d6
        cmp.b   #92,d6
        bne.s   .plain
        addq.w  #1,d0
        cmp.w   d5,d0
        bhs.s   .unescaped
        move.b  (a0,d0.w),d6
.plain: move.b  d6,(a1)+
        addq.w  #1,d0
        bra.s   .un
.unescaped:
        clr.b   (a1)
        lea     word_buf,a0                     ; its last part: the start of the names
        move.l  a0,a2
.slash: move.b  (a0)+,d0
        beq.s   .split
        cmp.b   #'/',d0
        bne.s   .slash
        move.l  a0,a2
        bra.s   .slash
.split: move.l  a2,prefix
        lea     word_buf,a0                     ; the folder: the part before it, or this one
        lea     tmp_path,a1
        move.l  a2,d0
        sub.l   a0,d0
        beq.s   .here
        subq.l  #1,d0
.cpdir: move.b  (a0)+,(a1)+
        dbf     d0,.cpdir
        clr.b   (a1)
        moveq   #0,d7                           ; (a path: not a command)
        bra.s   .folder
.here:  move.b  #'.',(a1)+
        clr.b   (a1)
.folder:
        lea     tmp_path,a0
        lea     glob_dir,a1
        bsr     resolve
        bne     beep_none
        moveq   #0,d6                           ; the names it could be, into ptrs
        lea     ptrs,a3
        tst.l   d7
        beq.s   .files
        lea     commands,a2
.cmds:  move.l  (a2),d0
        beq.s   .files
        addq.l  #8,a2
        move.l  d0,a0
        move.l  prefix,a1
        bsr     starts_with
        bne.s   .cmds
        move.l  a0,(a3)+
        addq.l  #1,d6
        bra.s   .cmds
.files: lea     glob_dir,a0
        bsr     read_dir                        ; → D0 entries
        ble.s   .listed
        move.l  ents,a2
        move.l  d0,d5
        subq.l  #1,d5
.ent:   lea     8(a2),a0
        move.l  prefix,a1
        bsr     starts_with
        bne.s   .notit
        move.l  a0,(a3)+
        addq.l  #1,d6
.notit: lea     ENT(a2),a2
        dbf     d5,.ent
.listed:
        tst.l   d6
        beq     beep_none
        lea     ptrs,a3                         ; what they all start with: its bytes D4
        move.l  (a3),a0
        bsr     length
        move.l  d0,d4
        moveq   #1,d5
.common:
        cmp.l   d6,d5
        bhs.s   .commoned
        move.l  d5,d0
        lsl.l   #2,d0
        move.l  (a3,d0.l),a1
        move.l  (a3),a0
        moveq   #0,d1
.same:  cmp.l   d4,d1
        bhs.s   .nextname
        move.b  (a0,d1.l),d0
        bsr     lower
        move.b  d0,d2
        move.b  (a1,d1.l),d0
        bsr     lower
        cmp.b   d0,d2
        bne.s   .shorter
        addq.l  #1,d1
        bra.s   .same
.shorter:
        move.l  d1,d4
.nextname:
        addq.l  #1,d5
        bra.s   .common
.commoned:
        move.l  (a3),a0                         ; (not in the middle of a letter)
.whole: tst.l   d4
        beq.s   .cut
        move.b  (a0,d4.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .cut
        subq.l  #1,d4
        bra.s   .whole
.cut:   move.l  prefix,a0
        bsr     length                          ; → D0, what was typed of it
        cmp.l   #1,d6
        beq.s   .put
        cmp.l   d0,d4
        bhi.s   .put
        bsr     show_names                      ; no further: the names shown
        bra     typed
.put:   move.l  (a3),a0                         ; the part typed replaced by the part found
        lea     word_tmp,a1
        move.l  d4,d0
        bra.s   .cpin
.cp:    move.b  (a0)+,(a1)+
.cpin:  dbf     d0,.cp
        clr.b   (a1)
        moveq   #0,d0
        move.w  part_at,d0
        moveq   #0,d1
        move.w  incur,d1
        sub.l   d0,d1
        bsr     delete_bytes
        move.w  part_at,incur
        lea     word_tmp,a0
        bsr     insert_escaped
        cmp.l   #1,d6                           ; one name, whole: a space after it (not a folder's)
        bne     typed
        move.l  (a3),a0
        bsr     length
        cmp.b   #'/',-1(a0,d0.l)
        beq     typed
        lea     txt_space,a0
        bsr     insert_text
        bra     typed

; The D6 names in ptrs shown under the line typed, which is typed again after them
show_names:
        movem.l d0/a0,-(sp)
        lea     inbuf,a0
        bsr     out_str
        bsr     out_nl
        lea     ptrs,a0
        move.l  d6,d0
        bsr     columns
        bsr     prompt
        movem.l (sp)+,d0/a0
        rts

; Z set if the text A0 starts with A1 (small and capital letters the same)
starts_with:
        movem.l d0-d1/a0-a1,-(sp)
.cmp:   move.b  (a1)+,d0
        beq.s   .done
        bsr     lower
        move.b  d0,d1
        move.b  (a0)+,d0
        bsr     lower
        cmp.b   d0,d1
        beq.s   .cmp
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ── A line run ──────────────────────────────────────────────────────────────

; Return: the line typed shown after the prompt, kept, and run
enter:  clr.l   scroll
        lea     inbuf,a0
        bsr     out_str
        bsr     out_nl
        bsr     hist_add
        lea     inbuf,a0
        lea     cmd_line,a1
        bsr     copy_str
        bsr     clear_input
        clr.l   answer
        bsr     run_line
        bsr     check_cwd
        bsr     prompt
        move.l  answer,d0
        or.l    #APP_REDRAW,d0
        lea     run_path,a0
        rts

; cmd_line run: read as words, > and >> taken out, * and ? looked up, the command found
run_line:
        move.l  #txt_shell,cmd_name
        bsr     parse
        bne.s   .done
        tst.w   argc
        beq.s   .done
        bsr     redirection
        bne.s   .done
        bsr     expand
        bne.s   .done
        tst.w   redir_mode
        beq.s   .run
        move.w  #1,redir
        clr.l   rlen
.run:   tst.w   ac
        beq.s   .flush
        move.l  av,a0
        move.l  a0,cmd_name
        lea     commands,a2
.find:  move.l  (a2)+,d0
        beq.s   .program
        move.l  d0,a1
        bsr     same_text
        beq.s   .found
        addq.l  #4,a2
        bra.s   .find
.found: move.l  (a2),a1
        jsr     (a1)
        bra.s   .flush
.program:
        bsr     run_program
.flush: bsr     flush_redir
.done:  rts

; cmd_line into words (argv, argc, in argbuf): quotes ("…", '…') and \ keep spaces and the letters
; the shell reads; > and >> are words of their own (ARG_OP); * or ? not quoted make a word a
; pattern (ARG_GLOB) → Z clear if a quote is not closed (said)
parse:  movem.l d0-d2/a0-a3,-(sp)
        lea     cmd_line,a0
        lea     argbuf,a1
        clr.w   argc
.skip:  move.b  (a0),d0
        beq     .end
        cmp.b   #' ',d0
        beq.s   .space
        cmp.b   #9,d0
        bne.s   .word
.space: addq.l  #1,a0
        bra.s   .skip
.word:  move.w  argc,d1
        cmp.w   #ARGS_MAX,d1
        bhs     .many
        lea     argflags,a3
        lea     (a3,d1.w),a3
        clr.b   (a3)
        lsl.w   #2,d1
        lea     argv,a2
        move.l  a1,(a2,d1.w)
        addq.w  #1,argc
        cmp.b   #'>',d0
        bne.s   .letters
        bset    #ARG_OP,(a3)
        move.b  (a0)+,(a1)+
        cmp.b   #'>',(a0)
        bne.s   .op
        move.b  (a0)+,(a1)+
.op:    clr.b   (a1)+
        bra.s   .skip
.letters:
        moveq   #0,d2                           ; the quote it is in, 0 none
.letter:
        move.b  (a0),d0
        beq.s   .ended
        tst.b   d2
        bne.s   .quoted
        cmp.b   #' ',d0
        beq.s   .ended
        cmp.b   #9,d0
        beq.s   .ended
        cmp.b   #'>',d0
        beq.s   .ended
        cmp.b   #34,d0
        beq.s   .quote
        cmp.b   #39,d0
        beq.s   .quote
        cmp.b   #92,d0
        beq.s   .escape
        cmp.b   #'*',d0
        beq.s   .glob
        cmp.b   #'?',d0
        bne.s   .take
.glob:  bset    #ARG_GLOB,(a3)
        bra.s   .take
.quote: move.b  d0,d2
        addq.l  #1,a0
        bra.s   .letter
.quoted:
        cmp.b   d2,d0
        bne.s   .take
        moveq   #0,d2
        addq.l  #1,a0
        bra.s   .letter
.escape:
        addq.l  #1,a0
        move.b  (a0),d0
        beq.s   .ended
.take:  move.b  d0,(a1)+
        addq.l  #1,a0
        bra.s   .letter
.ended: clr.b   (a1)+
        tst.b   d2
        beq     .skip
        lea     txt_e_quote,a2
        bra.s   .fail
.many:  lea     txt_e_many,a2
.fail:  sub.l   a1,a1
        bsr     fail
        moveq   #1,d0
        bra.s   .out
.end:   moveq   #0,d0
.out:   movem.l (sp)+,d0-d2/a0-a3
        rts

; > file and >> file taken out of the words: redir_mode 1 (written) or 2 (after its end), its path
; in redir_path → Z clear if the name is missing (said)
redirection:
        movem.l d0-d3/a0-a3,-(sp)
        clr.w   redir_mode
        lea     argv,a0
        lea     argflags,a1
        moveq   #0,d2                           ; the words kept
        moveq   #0,d1                           ; the word
.word:  cmp.w   argc,d1
        bhs.s   .done
        move.w  d1,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),a2
        btst    #ARG_OP,(a1,d1.w)
        bne.s   .op
        move.w  d2,d3
        lsl.w   #2,d3
        move.l  a2,(a0,d3.w)
        move.b  (a1,d1.w),(a1,d2.w)
        addq.w  #1,d2
        addq.w  #1,d1
        bra.s   .word
.op:    move.w  #1,redir_mode
        tst.b   1(a2)
        beq.s   .one
        move.w  #2,redir_mode
.one:   addq.w  #1,d1
        cmp.w   argc,d1
        bhs.s   .missing
        btst    #ARG_OP,(a1,d1.w)
        bne.s   .missing
        move.w  d1,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),a3
        move.l  a3,redir_arg
        movem.l a0-a1,-(sp)
        move.l  a3,a0
        lea     redir_path,a1
        bsr     resolve
        movem.l (sp)+,a0-a1
        bne.s   .long
        addq.w  #1,d1
        bra.s   .word
.done:  move.w  d2,argc
        moveq   #0,d0
        bra.s   .out
.missing:
        sub.l   a1,a1
        lea     txt_e_redirect,a2
        bra.s   .fail
.long:  move.l  a3,a1
        lea     txt_e_long,a2
.fail:  bsr     fail
        clr.w   redir_mode
        moveq   #1,d0
.out:   movem.l (sp)+,d0-d3/a0-a3
        rts

; What a command wrote into a file (>) put there
flush_redir:
        tst.w   redir_mode
        beq.s   .done
        clr.w   redir
        lea     redir_path,a0
        moveq   #MODE_WRITE,d1
        cmp.w   #2,redir_mode
        bne.s   .open
        moveq   #MODE_APPEND,d1
.open:  rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  rbuf,a0
        move.l  rlen,d2
        beq.s   .close
        rom     ROM_WRITE
.close: move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        bsr     changed
        bra.s   .cleared
.fail:  move.l  redir_arg,a1
        bsr     fail_err
.cleared:
        clr.w   redir_mode
.done:  rts

; The words (argv) into the arguments (av, ac): a pattern (* or ?) as the names it matches, or as
; it is if none does → Z clear if there are too many (said)
expand: movem.l d0-d2/a0-a2,-(sp)
        clr.w   ac
        clr.w   overflow
        move.l  #gargbuf,gp
        moveq   #0,d2
.word:  cmp.w   argc,d2
        bhs.s   .done
        move.w  d2,d0
        lsl.w   #2,d0
        lea     argv,a0
        move.l  (a0,d0.w),a0
        lea     argflags,a1
        btst    #ARG_GLOB,(a1,d2.w)
        beq.s   .plain
        bsr     glob
        tst.l   d0
        bne.s   .next
.plain: bsr     add_arg
.next:  addq.w  #1,d2
        bra.s   .word
.done:  tst.w   overflow
        beq.s   .ok
        sub.l   a1,a1
        lea     txt_e_many,a2
        bsr     fail
        moveq   #1,d0
        bra.s   .out
.ok:    moveq   #0,d0
.out:   movem.l (sp)+,d0-d2/a0-a2
        rts

; A0 one more argument
add_arg:
        movem.l d0/a1,-(sp)
        move.w  ac,d0
        cmp.w   #AV_MAX,d0
        bhs.s   .full
        lsl.w   #2,d0
        lea     av,a1
        move.l  a0,(a1,d0.w)
        addq.w  #1,ac
        bra.s   .done
.full:  move.w  #1,overflow
.done:  movem.l (sp)+,d0/a1
        rts

; The pattern A0 (* or ? in its last part) → its folder's names that match it added to the
; arguments, each its folder's part as typed and the name → D0 = how many
glob:   movem.l d1-d4/a0-a4,-(sp)
        move.l  a0,a4
        move.l  a0,a3                           ; after its last /: the pattern
.find:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a0,a3
        bra.s   .find
.found: move.l  a3,d3
        sub.l   a4,d3                           ; the folder's part, as typed (its / too)
        lea     tmp_path,a1
        move.l  a4,a0
        move.l  d3,d0
        bra.s   .cpin
.cp:    move.b  (a0)+,(a1)+
.cpin:  dbf     d0,.cp
        clr.b   (a1)
        tst.l   d3
        bne.s   .dir
        move.b  #'.',tmp_path
        clr.b   tmp_path+1
.dir:   moveq   #0,d4                           ; the names found
        lea     tmp_path,a0
        lea     glob_dir,a1
        bsr     resolve
        bne.s   .done
        moveq   #0,d1
.entry: lea     glob_dir,a0
        bsr     dir_entry                       ; → D0, ent_buf
        tst.l   d0
        ble.s   .done
        move.l  a3,a0
        lea     ent_buf+8,a1
        bsr     match
        bne.s   .next
        move.l  gp,a2
        cmp.l   #gargbuf+GARG_SIZE-PATH-64,a2
        bhs.s   .over
        move.l  a2,a0
        bsr     add_arg
        move.l  a4,a0
        move.l  d3,d0
        bra.s   .cpin2
.cp2:   move.b  (a0)+,(a2)+
.cpin2: dbf     d0,.cp2
        lea     ent_buf+8,a0
.name:  move.b  (a0)+,d0
        beq.s   .named
        cmp.b   #'/',d0
        beq.s   .named
        move.b  d0,(a2)+
        bra.s   .name
.named: clr.b   (a2)+
        move.l  a2,gp
        addq.l  #1,d4
.next:  addq.l  #1,d1
        bra.s   .entry
.over:  move.w  #1,overflow
.done:  move.l  d4,d0
        movem.l (sp)+,d1-d4/a0-a4
        rts

; Z set if the name A1 (to its 0 or its /) matches the pattern A0: * any letters, ? one; small and
; capital letters the same
match:  movem.l d0-d1/a0-a3,-(sp)
        sub.l   a2,a2                           ; after the last *: the pattern …
        sub.l   a3,a3                           ; … and the name
.loop:  move.b  (a1),d1
        beq.s   .end
        cmp.b   #'/',d1
        beq.s   .end
        move.b  (a0),d0
        cmp.b   #'*',d0
        bne.s   .notstar
        addq.l  #1,a0
        move.l  a0,a2
        move.l  a1,a3
        bra.s   .loop
.notstar:
        cmp.b   #'?',d0
        beq.s   .one
        bsr     lower
        exg     d0,d1
        bsr     lower
        cmp.b   d0,d1
        bne.s   .back
.one:   addq.l  #1,a0
        addq.l  #1,a1
        bra.s   .loop
.back:  move.l  a2,d0
        beq.s   .no
        move.l  a2,a0
        addq.l  #1,a3
        move.l  a3,a1
        bra.s   .loop
.end:   move.b  (a0)+,d0
        cmp.b   #'*',d0
        beq.s   .end
        tst.b   d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a3
        rts

; The options among the arguments (-l, -rf …) into opts, a bit for each letter (OPT_…), the rest
; into ops (opc of them); "-" alone is a name, and after "--" all are. A letter not in A0 is said
; → Z clear
options:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a0,a3
        clr.l   opts
        clr.w   opc
        moveq   #0,d3                           ; (after --: names only)
        moveq   #1,d2
.arg:   cmp.w   ac,d2
        bhs.s   .ok
        move.w  d2,d0
        lsl.w   #2,d0
        lea     av,a0
        move.l  (a0,d0.w),a1
        tst.w   d3
        bne.s   .name
        cmp.b   #'-',(a1)
        bne.s   .name
        tst.b   1(a1)
        beq.s   .name
        cmp.b   #'-',1(a1)
        bne.s   .letters
        tst.b   2(a1)
        bne.s   .name
        moveq   #1,d3
        bra.s   .next
.letters:
        addq.l  #1,a1
.letter:
        move.b  (a1)+,d0
        beq.s   .next
        move.l  a3,a0
.allowed:
        move.b  (a0)+,d1
        beq.s   .bad
        cmp.b   d0,d1
        bne.s   .allowed
        bsr     lower
        sub.b   #'a',d0
        and.l   #31,d0
        move.l  opts,d1
        bset    d0,d1
        move.l  d1,opts
        bra.s   .letter
.name:  move.w  opc,d0
        lsl.w   #2,d0
        lea     ops,a0
        move.l  a1,(a0,d0.w)
        addq.w  #1,opc
.next:  addq.w  #1,d2
        bra     .arg
.ok:    moveq   #0,d0
        bra.s   .out
.bad:   lea     opt_buf,a1
        move.b  #'-',(a1)
        move.b  d0,1(a1)
        clr.b   2(a1)
        lea     txt_e_option,a2
        bsr     fail
        moveq   #1,d0
.out:   movem.l (sp)+,d0-d3/a0-a3
        rts

; The name ops[D6] → A4, and as a whole path in path1 → Z set (Z clear: too long, said)
op_path:
        move.w  d6,d0
        lsl.w   #2,d0
        lea     ops,a0
        move.l  (a0,d0.w),a4
        move.l  a4,a0
        lea     path1,a1
        bsr     resolve
        beq.s   .done
        move.l  a4,a1
        lea     txt_e_long,a2
        bsr     fail
        moveq   #1,d0
.done:  rts

; ── Paths, files and folders ────────────────────────────────────────────────

; The path A0 as typed (from the folder it is in, or from the top with /; ~ the top) made a whole
; one into A1: "/" or "/a/b", its . and .. gone → Z clear if it is too long
resolve:
        movem.l d0-d1/a0-a3,-(sp)
        move.l  a1,a2                           ; its start (empty: the top)
        cmp.b   #'~',(a0)
        bne.s   .nottilde
        move.b  1(a0),d0
        beq.s   .tilde
        cmp.b   #'/',d0
        bne.s   .nottilde
.tilde: addq.l  #1,a0
        bra.s   .parts
.nottilde:
        cmp.b   #'/',(a0)
        beq.s   .parts
        lea     keep+K_CWD,a3                   ; from the folder it is in
        tst.b   1(a3)
        beq.s   .parts                          ; (the top)
.cwd:   move.b  (a3)+,(a1)+
        bne.s   .cwd
        subq.l  #1,a1
.parts: cmp.b   #'/',(a0)
        bne.s   .part
        addq.l  #1,a0
        bra.s   .parts
.part:  tst.b   (a0)
        beq.s   .whole
        moveq   #0,d0                           ; its length
.len:   move.b  (a0,d0.l),d1
        beq.s   .measured
        cmp.b   #'/',d1
        beq.s   .measured
        addq.l  #1,d0
        bra.s   .len
.measured:
        cmp.l   #1,d0
        bne.s   .notdot
        cmp.b   #'.',(a0)
        beq.s   .skip                           ; .: this one
.notdot:
        cmp.l   #2,d0
        bne.s   .name
        cmp.b   #'.',(a0)
        bne.s   .name
        cmp.b   #'.',1(a0)
        bne.s   .name
.up:    cmp.l   a2,a1                           ; ..: the last part off
        beq.s   .skip
        subq.l  #1,a1
        cmp.b   #'/',(a1)
        bne.s   .up
        bra.s   .skip
.name:  move.l  a1,d1                           ; room for / and it
        sub.l   a2,d1
        add.l   d0,d1
        addq.l  #2,d1
        cmp.l   #PATH,d1
        bhi.s   .long
        move.b  #'/',(a1)+
        subq.l  #1,d0
.cp:    move.b  (a0)+,(a1)+
        dbf     d0,.cp
        bra.s   .parts
.skip:  add.l   d0,a0
        bra.s   .parts
.whole: cmp.l   a2,a1
        bne.s   .end
        move.b  #'/',(a1)+
.end:   clr.b   (a1)
        moveq   #0,d0
        bra.s   .out
.long:  clr.b   (a1)
        moveq   #1,d0
.out:   movem.l (sp)+,d0-d1/a0-a3
        rts

; The name A0 after the path A1 (a whole one): A1/A0 → Z clear if too long
join:   movem.l d0/a0-a2,-(sp)
        move.l  a1,a2
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        cmp.b   #'/',-1(a1)
        beq.s   .name
        move.b  #'/',(a1)+
.name:  move.l  a1,d0
        sub.l   a2,d0
        cmp.l   #PATH-1,d0
        bhs.s   .long
        move.b  (a0)+,(a1)+
        bne.s   .name
        moveq   #0,d0
        bra.s   .done
.long:  clr.b   (a1)
        moveq   #1,d0
.done:  movem.l (sp)+,d0/a0-a2
        rts

; → A0 after the last / of the path A0: its name
base_name:
        movem.l d0/a1,-(sp)
        move.l  a0,a1
.find:  move.b  (a1)+,d0
        beq.s   .done
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a1,a0
        bra.s   .find
.done:  movem.l (sp)+,d0/a1
        rts

; Z set if the path A0 is a folder (probe_result: > 0 if it has something in it)
is_dir: movem.l d0,-(sp)
        move.l  a0,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #probe_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        move.l  d0,probe_result
        bmi.s   .no
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0                        ; (the flags kept)
        rts

; The path A0 → D0 = 1 a folder, 0 a file, −1 neither (N and Z set by it)
kind:   bsr     is_dir
        beq.s   .folder
        move.l  d1,-(sp)
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .none
        move.l  d0,d1
        rom     ROM_CLOSE
        moveq   #0,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  move.l  (sp)+,d1
        tst.l   d0
        rts
.folder:
        moveq   #1,d0
        rts

; Entry D1 of the folder A0 into ent_buf → D0 = its name's length, 0 no more, < 0 an error
dir_entry:
        move.l  a0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #ent_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        rts

; The folder A0's entries into ents → D0 = how many (< 0 an error), N and Z set by it
read_dir:
        movem.l d1/a1,-(sp)
        moveq   #0,d1
        move.l  ents,a1
.next:  cmp.l   #ENTS_MAX,d1
        bhs.s   .all
        move.l  a0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  a1,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .error
        beq.s   .all
        addq.l  #1,d1
        lea     ENT(a1),a1
        bra.s   .next
.error: tst.l   d1
        beq.s   .done
.all:   move.l  d1,d0
.done:  movem.l (sp)+,d1/a1
        tst.l   d0
        rts

; The entry of the path A0 (a whole one, not the top) in its folder, into ent_buf → Z set if it is
; there
find_entry:
        movem.l d0-d1/a0-a2,-(sp)
        lea     tmp_path,a1
        bsr     copy_str
        lea     tmp_path,a0                     ; its last /: its folder before it, its name after
        move.l  a0,a2
.find:  tst.b   (a0)
        beq.s   .found
        cmp.b   #'/',(a0)+
        bne.s   .find
        move.l  a0,a2
        bra.s   .find
.found: move.l  a2,a0
        lea     name_tmp,a1
        bsr     copy_str
        clr.b   -1(a2)
        tst.b   tmp_path
        bne.s   .dir
        move.b  #'/',tmp_path
        clr.b   tmp_path+1
.dir:   moveq   #0,d1
.entry: lea     tmp_path,a0
        bsr     dir_entry
        tst.l   d0
        ble.s   .no
        lea     ent_buf+8,a0
        lea     name_tmp,a1
        bsr     same_name
        beq.s   .done
        addq.l  #1,d1
        bra.s   .entry
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; Z set if path1 is the drive's top or its system folder: not to be removed or moved
protected:
        movem.l d0/a0-a1,-(sp)
        lea     path1,a0
        cmp.b   #'/',(a0)
        bne.s   .done
        tst.b   1(a0)
        beq.s   .done
        lea     txt_system,a1
        bsr     same_name
.done:  movem.l (sp)+,d0/a0-a1
        rts

; path1 removed for good (a folder with all in it) → Z set (Z clear: said, for A4)
remove: move.l  #path1,HOST+HOST_ARG0
        move.l  #HOST_DELETE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bne.s   .fail
        bsr     changed
        moveq   #0,d0
        rts
.fail:  move.l  a4,a1
        bsr     fail_err
        moveq   #1,d0
        rts

; path1 made, an empty file → Z set (Z clear: said, for A4)
make_file:
        lea     path1,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d1
        rom     ROM_CLOSE
        bsr     changed
        moveq   #0,d0
        rts
.fail:  move.l  a4,a1
        bsr     fail_err
        moveq   #1,d0
        rts

; The file ops[D6] (A4) read into fbuf → D0 its length, Z set (Z clear: it could not be, said)
load_op:
        bsr     op_path
        bne.s   .done
        lea     path1,a0
        bsr     is_dir
        beq.s   .folder
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .fail
        cmp.l   d0,d0
        rts
.folder:
        bsr     isdir_a4
        moveq   #1,d0
        rts
.fail:  move.l  a4,a1
        bsr     fail_err
        moveq   #1,d0
.done:  rts

; Z set if the D0 bytes at A0 are not a text: a 0 in their first 4 KB
is_binary:
        movem.l d0/a0,-(sp)
        cmp.l   #4096,d0
        bls.s   .most
        move.l  #4096,d0
.most:  subq.l  #1,d0
        bmi.s   .text
.byte:  tst.b   (a0)+
        beq.s   .done
        dbf     d0,.byte
.text:  moveq   #1,d0
.done:  movem.l (sp)+,d0/a0
        rts

; The D1 bytes at A0 written as a text, a new line after them if they have none (A4 a binary
; file's name)
out_text:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  d1,d0
        bsr     is_binary
        beq.s   .binary
        tst.l   d1
        beq.s   .done
        lea     (a0,d1.l),a1
        bsr     out_bytes
        cmp.b   #10,-1(a1)
        beq.s   .done
        bsr     out_nl
        bra.s   .done
.binary:
        move.l  a4,a1
        lea     txt_e_binary,a2
        bsr     fail
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; The folder that it is in made one that is there: the one above it, if it is gone
check_cwd:
        movem.l d0/a0-a1,-(sp)
.again: lea     keep+K_CWD,a0
        tst.b   1(a0)
        beq.s   .done
        bsr     is_dir
        beq.s   .done
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
.back:  subq.l  #1,a1
        cmp.b   #'/',(a1)
        bne.s   .back
        clr.b   (a1)
        tst.b   (a0)
        bne.s   .again
        move.b  #'/',(a0)
        clr.b   1(a0)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Names shown ─────────────────────────────────────────────────────────────

; The name A0 written in its colour: a folder's (ends with /) blue, a program's green, a source's
; yellow, a picture's or a form's cyan
out_name:
        movem.l d0/a0,-(sp)
        bsr     name_colour
        bsr     out_char
        bsr     out_str
        moveq   #K_NORMAL,d0
        bsr     out_char
        movem.l (sp)+,d0/a0
        rts

; → D0, the colour's code for the name A0
name_colour:
        movem.l d1/a0-a2,-(sp)
        sub.l   a1,a1                           ; after its last .
.end:   move.b  (a0)+,d1
        beq.s   .ended
        cmp.b   #'.',d1
        bne.s   .end
        move.l  a0,a1
        bra.s   .end
.ended: moveq   #K_BLUE,d0
        cmp.b   #'/',-2(a0)
        beq.s   .done
        moveq   #K_NORMAL,d0
        move.l  a1,d1
        beq.s   .done
        lea     ext_colours,a2                  ; "ext",0,code … 0
.ext:   tst.b   (a2)
        beq.s   .done
        move.l  a1,a0
.cmp:   move.b  (a0)+,d0
        bsr     lower
        cmp.b   (a2)+,d0
        bne.s   .skip
        tst.b   d0
        bne.s   .cmp
        moveq   #0,d0
        move.b  (a2),d0
        bra.s   .done
.skip:  tst.b   -1(a2)
        beq.s   .code
.past:  tst.b   (a2)+
        bne.s   .past
.code:  addq.l  #1,a2
        moveq   #K_NORMAL,d0
        bra.s   .ext
.done:  movem.l (sp)+,d1/a0-a2
        rts

; The D0 names whose addresses are at A0 written in columns, down then across, as many as the
; window has room for
columns:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,a4
        move.l  d0,d7
        beq     .done
        moveq   #0,d6                           ; the widest
        move.l  a4,a2
        move.l  d7,d5
        subq.l  #1,d5
.wide:  move.l  (a2)+,a0
        bsr     letters
        cmp.l   d6,d0
        bls.s   .narrow
        move.l  d0,d6
.narrow:
        dbf     d5,.wide
        addq.l  #2,d6                           ; a column's width
        moveq   #0,d5
        move.w  cols,d5
        divu.w  d6,d5
        and.l   #$FFFF,d5                       ; the columns
        bne.s   .some
        moveq   #1,d5
.some:  move.l  d7,d4
        add.l   d5,d4
        subq.l  #1,d4
        divu.w  d5,d4
        and.l   #$FFFF,d4                       ; the rows
        moveq   #0,d3
.row:   cmp.l   d4,d3
        bhs.s   .done
        move.l  d3,d1                           ; the name: the row's in the first column
.col:   cmp.l   d7,d1
        bhs.s   .rowend
        move.l  d1,d0
        lsl.l   #2,d0
        move.l  (a4,d0.l),a0
        bsr     letters
        move.l  d0,d2
        bsr     out_name
        add.l   d4,d1                           ; the next in the row
        cmp.l   d7,d1
        bhs.s   .rowend
        move.l  d6,d0
        sub.l   d2,d0
        bsr     out_spaces
        bra.s   .col
.rowend:
        bsr     out_nl
        addq.l  #1,d3
        bra.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; → D0: the letters (not bytes) of the text A0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; The entry A0 (HOST_DIRINFO's) as a long line: its size (or <dir>), its date and time, and the
; name A1
long_line:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  a0,a2
        move.l  (a2),d0
        bmi.s   .folder
        moveq   #10,d1
        bsr     out_num
        bra.s   .time
.folder:
        lea     txt_dir,a0
        bsr     out_str
.time:  lea     txt_two,a0
        bsr     out_str
        moveq   #K_DIM,d0
        bsr     out_char
        move.l  4(a2),d0
        bsr     out_date
        moveq   #K_NORMAL,d0
        bsr     out_char
        lea     txt_two,a0
        bsr     out_str
        move.l  a1,a0
        bsr     out_name
        bsr     out_nl
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The time D0 (seconds since 1970, the clock's) as 2026-12-13 15:29
out_date:
        movem.l d0-d7,-(sp)
        move.l  d0,d7
        divul.l #86400,d6:d7                    ; the days, and the seconds in the last
        add.l   #719468,d7                      ; the date from the days (H. Hinnant's way):
        move.l  d7,d5                           ; days since 1 March of the year 0
        divu.l  #146097,d5                      ; 400 years
        move.l  d5,d4
        mulu.l  #146097,d4
        sub.l   d4,d7                           ; the day of the 400 years
        move.l  d7,d4                           ; its year: (d − d/1460 + d/36524 − d/146096) / 365
        move.l  d7,d3
        divu.l  #1460,d3
        sub.l   d3,d4
        move.l  d7,d3
        divu.l  #36524,d3
        add.l   d3,d4
        move.l  d7,d3
        divu.l  #146096,d3
        sub.l   d3,d4
        divu.l  #365,d4
        move.l  d4,d3                           ; the day of its year (from 1 March)
        mulu.l  #365,d3
        move.l  d4,d2
        lsr.l   #2,d2
        add.l   d2,d3
        move.l  d4,d2
        divu.l  #100,d2
        sub.l   d2,d3
        sub.l   d3,d7
        move.l  d7,d3                           ; its month from March: (5d + 2) / 153
        mulu.l  #5,d3
        addq.l  #2,d3
        divu.l  #153,d3
        move.l  d3,d2                           ; the day: d − (153m + 2) / 5 + 1
        mulu.l  #153,d2
        addq.l  #2,d2
        divu.l  #5,d2
        sub.l   d2,d7
        addq.l  #1,d7
        cmp.l   #10,d3                          ; the month from January
        bhs.s   .late
        addq.l  #3,d3
        bra.s   .month
.late:  sub.l   #9,d3
.month: mulu.l  #400,d5                         ; the year: January and February in the next
        add.l   d4,d5
        cmp.l   #2,d3
        bhi.s   .year
        addq.l  #1,d5
.year:  move.l  d5,d0
        moveq   #4,d1
        bsr     out_digits
        moveq   #'-',d0
        bsr     out_char
        move.l  d3,d0
        moveq   #2,d1
        bsr     out_digits
        moveq   #'-',d0
        bsr     out_char
        move.l  d7,d0
        bsr     out_digits
        moveq   #' ',d0
        bsr     out_char
        move.l  d6,d0
        divul.l #3600,d2:d0                     ; hours, and the seconds after
        bsr     out_digits
        moveq   #':',d0
        bsr     out_char
        move.l  d2,d0
        divu.l  #60,d0
        bsr     out_digits
        movem.l (sp)+,d0-d7
        rts

; ── The commands ────────────────────────────────────────────────────────────
; Each has its arguments in av (ac of them, av[0] its name) and may write, change files
; (changed) and answer NovaOS (answer); it may change any register.

cmd_done:
        rts

cmd_help:
        lea     txt_help,a0
        bra     out_str

cmd_pwd:
        lea     keep+K_CWD,a0
        bsr     out_str
        bra     out_nl

cmd_clear:
        bra     clear_screen

cmd_exit:
        or.l    #APP_CLOSE,answer
        rts

; ── Archives ────────────────────────────────────────────────────────────────
; The host reads them (HOST_ARCLIST, ARCEXTRACT) and makes them (ARCCREATE): zip, lha, tar, tgz,
; gz, 7z, rar, bz2, xz, arc, arj …

; unpack [-l] [-f] archive [folder] (unzip, unlha, gunzip): its files written into the folder;
; none given: here, in a folder of its own unless all in it is in one; -f replaces files there;
; -l lists it instead
cmd_unpack:
        lea     txt_o_unpack,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        cmp.w   #2,opc
        bhi     too_many
        moveq   #2,d7                           ; a folder of its own, here …
        lea     keep+K_CWD,a0
        cmp.w   #2,opc
        blo.s   .dest
        moveq   #1,d6                           ; … or the folder given
        bsr     op_path
        bne     cmd_done
        moveq   #0,d7
        lea     path1,a0
.dest:  lea     arc_dest,a1
        bsr     copy_str
        moveq   #0,d6
        bsr     op_path                         ; path1: the archive (A4 as typed)
        bne     cmd_done
        move.l  opts,d0
        btst    #OPT_L,d0
        bne     arc_list
        btst    #OPT_F,d0                       ; (-f, -o: files there replaced)
        bne.s   .over
        btst    #OPT_O,d0
        beq     arc_extract
.over:  or.l    #1,d7
        bra     arc_extract

; path1 (A4 as typed) unpacked into arc_dest, D7 HOST_ARCEXTRACT's flags: how many, and where
arc_extract:
        move.l  #path1,HOST+HOST_ARG0
        move.l  #arc_dest,HOST+HOST_ARG1
        clr.l   HOST+HOST_ARG2
        move.l  d7,HOST+HOST_ARG3
        move.l  #HOST_ARCEXTRACT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     arc_fail
        bsr     changed
        moveq   #0,d1
        bsr     out_num
        lea     txt_a_unpacked,a0
        bsr     out_str
        lea     arc_dest,a0
        bsr     out_str
        bra     out_nl

; What went wrong with the archive A4: D0 the host's error
arc_fail:
        move.l  a4,a1
        lea     txt_e_notarc,a2
        cmp.l   #ERR_NOT_ARCHIVE,d0
        beq     fail
        lea     txt_e_damaged,a2
        cmp.l   #ERR_DAMAGED,d0
        beq     fail
        lea     txt_e_kind,a2
        cmp.l   #ERR_BAD_ARG,d0
        beq     fail
        bra     fail_err

; path1 (A4 as typed) listed: each entry's size, date and path, then how many and how large
arc_list:
        move.l  #path1,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #FILE_MAX,HOST+HOST_ARG2
        move.l  #HOST_ARCLIST,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   arc_fail
        move.l  d0,d5
        cmp.l   #FILE_MAX/ARC_ENTRY,d5
        bls.s   .counted
        move.l  #FILE_MAX/ARC_ENTRY,d5
.counted:
        move.l  fbuf,a3
        moveq   #0,d6                           ; its files …
        moveq   #0,d7                           ; … and their bytes
        bra.s   .test
.entry: move.l  ARC_SIZE(a3),d0
        bpl.s   .size
        lea     txt_a_folder,a0
        bsr     out_str
        bra.s   .date
.size:  addq.l  #1,d6
        add.l   d0,d7
        moveq   #10,d1
        bsr     out_num
.date:  lea     txt_two,a0
        bsr     out_str
        move.l  ARC_TIME(a3),d0
        bsr     out_date
        lea     txt_two,a0
        bsr     out_str
        lea     ARC_NAME(a3),a0
        bsr     out_str
        tst.l   ARC_SIZE(a3)
        bpl.s   .line
        moveq   #'/',d0
        bsr     out_char
.line:  bsr     out_nl
        lea     ARC_ENTRY(a3),a3
.test:  dbf     d5,.entry
        move.l  d6,d0
        moveq   #0,d1
        bsr     out_num
        lea     txt_a_files,a0
        bsr     out_str
        move.l  d7,d0
        bsr     out_num
        lea     txt_a_bytes,a0
        bsr     out_str
        bra     out_nl

; pack archive path... (zip): a new archive of the files and folders (.zip, .tar, .tar.gz, .tgz, .gz)
cmd_pack:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
pack_ops:
        cmp.w   #2,opc
        blo     missing
        moveq   #0,d6
        bsr     op_path
        bne     cmd_done
        move.l  a4,a5                           ; (the archive as typed)
        lea     path1,a0
        lea     arc_dest,a1
        bsr     copy_str
        move.l  fbuf,a3                         ; the paths, one after the other
        moveq   #1,d6
.each:  cmp.w   opc,d6
        bhs.s   .listed
        bsr     op_path
        bne     cmd_done
        lea     path1,a0
        move.l  a3,a1
        bsr     copy_str
        lea     1(a1),a3
        addq.w  #1,d6
        bra.s   .each
.listed:
        clr.b   (a3)
        move.l  a5,a4
; arc_dest made an archive of the paths in fbuf (A4 its name as typed)
arc_create:
        move.l  #arc_dest,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #HOST_ARCCREATE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     arc_fail
        bsr     changed
        moveq   #0,d1
        bsr     out_num
        lea     txt_a_packed,a0
        bsr     out_str
        lea     arc_dest,a0
        bsr     out_str
        bra     out_nl

; gzip file...: each packed beside it, as file.gz (kept as it was)
cmd_gzip:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     op_path
        bne.s   .next
        lea     path1,a0
        move.l  fbuf,a1
        bsr     copy_str
        clr.b   1(a1)
        lea     path1,a0
        lea     arc_dest,a1
        bsr     copy_str
        lea     txt_a_gz,a0
        bsr     copy_str
        move.w  d6,-(sp)
        bsr     arc_create
        move.w  (sp)+,d6
.next:  addq.w  #1,d6
        bra.s   .each

; tar -t|-x|-c [-zvf] archive [path...]: listed, unpacked here (files there replaced), or made
cmd_tar:
        lea     txt_o_tar,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        move.l  opts,d0
        btst    #OPT_C,d0
        bne     pack_ops
        moveq   #0,d6
        bsr     op_path
        bne     cmd_done
        move.l  opts,d0
        btst    #OPT_T,d0
        bne     arc_list
        btst    #OPT_X,d0
        beq.s   .what
        cmp.w   #1,opc
        bhi     too_many
        lea     keep+K_CWD,a0
        lea     arc_dest,a1
        bsr     copy_str
        moveq   #1,d7
        bra     arc_extract
.what:  sub.l   a1,a1
        lea     txt_e_tar,a2
        bra     fail

; cd [folder]: into it (none: the top, -: the one before)
cmd_cd: lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        lea     path1,a1
        tst.w   opc
        bne.s   .arg
        move.b  #'/',(a1)
        clr.b   1(a1)
        bra.s   .go
.arg:   cmp.w   #1,opc
        bhi     too_many
        move.l  ops,a4
        move.l  a4,a0
        cmp.b   #'-',(a0)
        bne.s   .path
        tst.b   1(a0)
        bne.s   .path
        tst.b   oldpwd
        beq.s   .noold
        lea     oldpwd,a0
        bsr     copy_str
        lea     path1,a0
        bsr     out_str
        bsr     out_nl
        bra.s   .go
.path:  bsr     resolve
        bne.s   .long
.go:    lea     path1,a0
        bsr     is_dir
        bne.s   .not
        lea     keep+K_CWD,a0
        lea     oldpwd,a1
        bsr     copy_str
        lea     path1,a0
        lea     keep+K_CWD,a1
        bra     copy_str
.not:   lea     path1,a0
        bsr     kind
        lea     txt_e_nofile,a2
        bmi.s   .say
        lea     txt_e_notdir,a2
.say:   move.l  a4,a1
        bra     fail
.long:  move.l  a4,a1
        lea     txt_e_long,a2
        bra     fail
.noold: sub.l   a1,a1
        lea     txt_e_noold,a2
        bra     fail

; ls [-l] [path …]: a folder's names in columns, or each with its size and date
cmd_ls: lea     txt_o_ls,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        bne.s   .names
        lea     keep+K_CWD,a0
        bra     list_folder
.names: moveq   #0,d6
.name:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     op_path
        bne.s   .next
        lea     path1,a0
        bsr     kind
        bmi.s   .none
        bne.s   .folder
        bsr     ls_file
        bra.s   .next
.folder:
        cmp.w   #1,opc
        beq.s   .list
        tst.w   d6
        beq.s   .head
        bsr     out_nl
.head:  moveq   #K_BRIGHT,d0
        bsr     out_char
        move.l  a4,a0
        bsr     out_str
        moveq   #':',d0
        bsr     out_char
        moveq   #K_NORMAL,d0
        bsr     out_char
        bsr     out_nl
.list:  lea     path1,a0
        bsr     list_folder
        bra.s   .next
.none:  bsr     nofile_a4
.next:  addq.w  #1,d6
        bra.s   .name

; A file named to ls (A4 as typed, path1): its name, or its long line
ls_file:
        move.l  opts,d0
        btst    #OPT_L,d0
        beq.s   .name
        lea     path1,a0
        bsr     find_entry
        bne.s   .name
        lea     ent_buf,a0
        move.l  a4,a1
        bra     long_line
.name:  move.l  a4,a0
        bsr     out_name
        bra     out_nl

; The folder A0 listed: its names in columns (one a line into a file), or with -l long lines
list_folder:
        movem.l d0-d7/a0-a6,-(sp)
        bsr     read_dir                        ; → D0
        bmi     .fail
        beq     .done
        move.l  d0,d7
        move.l  opts,d1
        btst    #OPT_L,d1
        bne.s   .long
        tst.w   redir
        bne.s   .lines
        move.l  ents,a0                         ; their names' addresses, in columns
        lea     ptrs,a1
        move.l  d7,d0
        subq.l  #1,d0
.ptr:   lea     8(a0),a2
        move.l  a2,(a1)+
        lea     ENT(a0),a0
        dbf     d0,.ptr
        lea     ptrs,a0
        move.l  d7,d0
        bsr     columns
        bra.s   .done
.lines: move.l  ents,a2
        move.l  d7,d6
        subq.l  #1,d6
.line:  lea     8(a2),a0
        bsr     out_name
        bsr     out_nl
        lea     ENT(a2),a2
        dbf     d6,.line
        bra.s   .done
.long:  move.l  ents,a2
        move.l  d7,d6
        subq.l  #1,d6
.longs: move.l  a2,a0
        lea     8(a2),a1
        bsr     long_line
        lea     ENT(a2),a2
        dbf     d6,.longs
        bra.s   .done
.fail:  move.l  a0,a1
        lea     txt_e_nofile,a2
        bsr     fail
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; mkdir [-p] folder …: new folders (-p: the folders above them too, and no word if it is there)
cmd_mkdir:
        lea     txt_o_mkdir,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     op_path
        bne.s   .next
        move.l  opts,d0
        btst    #OPT_P,d0
        beq.s   .one
        bsr     make_parents
.one:   move.l  #path1,HOST+HOST_ARG0
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        beq.s   .made
        move.l  opts,d1
        btst    #OPT_P,d1
        beq.s   .fail
        cmp.l   #ERR_EXISTS,d0
        bne.s   .fail
        lea     path1,a0
        bsr     is_dir
        beq.s   .next
.fail:  move.l  a4,a1
        bsr     fail_err
        bra.s   .next
.made:  bsr     changed
.next:  addq.w  #1,d6
        bra.s   .each

; The folders above path1 made, those that are not there
make_parents:
        movem.l d0/a0,-(sp)
        lea     path1+1,a0
.find:  move.b  (a0),d0
        beq.s   .done
        cmp.b   #'/',d0
        bne.s   .on
        clr.b   (a0)
        move.l  #path1,HOST+HOST_ARG0
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        move.b  #'/',(a0)
        bsr     changed
.on:    addq.l  #1,a0
        bra.s   .find
.done:  movem.l (sp)+,d0/a0
        rts

; rmdir folder …: empty folders removed
cmd_rmdir:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     op_path
        bne.s   .next
        bsr     protected
        beq.s   .keep
        lea     path1,a0
        bsr     kind
        bmi.s   .none
        beq.s   .file
        tst.l   probe_result
        bne.s   .full
        bsr     remove
        bra.s   .next
.none:  lea     txt_e_nofile,a2
        bra.s   .say
.file:  lea     txt_e_notdir,a2
        bra.s   .say
.full:  lea     txt_e_notempty,a2
        bra.s   .say
.keep:  lea     txt_e_protect,a2
.say:   move.l  a4,a1
        bsr     fail
.next:  addq.w  #1,d6
        bra.s   .each

; rm [-r] [-f] path …: files removed for good (-r: folders and all in them; -f: no word if one is
; not there)
cmd_rm: lea     txt_o_rm,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        bne.s   .some
        move.l  opts,d0
        btst    #OPT_F,d0
        bne     cmd_done
        bra     missing
.some:  moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     op_path
        bne.s   .next
        bsr     protected
        beq.s   .keep
        lea     path1,a0
        bsr     kind
        bmi.s   .none
        beq.s   .remove
        move.l  opts,d0
        btst    #OPT_R,d0
        beq.s   .folder
.remove:
        bsr     remove
        bra.s   .next
.none:  move.l  opts,d0
        btst    #OPT_F,d0
        bne.s   .next
        lea     txt_e_nofile,a2
        bra.s   .say
.folder:
        lea     txt_e_isdir_rm,a2
        bra.s   .say
.keep:  lea     txt_e_protect,a2
.say:   move.l  a4,a1
        bsr     fail
.next:  addq.w  #1,d6
        bra.s   .each

; cp [-r] path … to: copied (-r: folders and all in them); mv path … to: moved or renamed. Into
; the last if it is a folder, or as that name; a file of that name is replaced
cmd_cp: lea     txt_o_cp,a0
        bsr     options
        bne     cmd_done
        moveq   #0,d7
        bra.s   copy_move

cmd_mv: lea     txt_o_mv,a0
        bsr     options
        bne     cmd_done
        moveq   #1,d7

; D7 = 0 copied, 1 moved
copy_move:
        cmp.w   #2,opc
        blo     missing
        move.w  opc,d6                          ; the last: where they go
        subq.w  #1,d6
        bsr     op_path
        bne     cmd_done
        lea     path1,a0
        lea     path2,a1
        bsr     copy_str
        lea     path2,a0
        bsr     is_dir
        seq     d5                              ; ($FF: into that folder)
        cmp.w   #2,opc
        beq.s   .one
        tst.b   d5
        bne.s   .one
        move.l  a4,a1
        lea     txt_e_notdir,a2
        bra     fail
.one:   moveq   #0,d6
.each:  move.w  opc,d0
        subq.w  #1,d0
        cmp.w   d0,d6
        bhs     cmd_done
        bsr     op_path                         ; the one copied or moved: path1
        bne     .next
        lea     path1,a0
        bsr     kind
        bmi     .none
        move.l  d0,d4                           ; (1: a folder)
        beq.s   .ok
        tst.l   d7
        bne.s   .ok
        move.l  opts,d0
        btst    #OPT_R,d0
        beq     .folder
.ok:    tst.l   d7
        beq.s   .target
        bsr     protected
        beq     .keep
.target:
        lea     path2,a0                        ; where it goes: into the folder, or as the name
        lea     path3,a1
        bsr     copy_str
        tst.b   d5
        beq.s   .named
        lea     path1,a0
        bsr     base_name
        lea     path3,a1
        bsr     join
        bne     .long
.named: lea     path1,a0
        lea     path3,a1
        bsr     same_name                       ; itself (perhaps but for capitals)?
        bne.s   .other
        tst.l   d7
        beq     .same
        bsr     same_text
        beq     .next                           ; (moved to where it is: nothing)
        bra.s   .go                             ; (renamed: capitals changed)
.other: lea     path3,a0
        bsr     kind
        bmi.s   .go
        bne     .exists                         ; a folder there
        tst.l   d4
        bne     .exists                         ; a folder onto a file
        move.l  #path3,HOST+HOST_ARG0           ; a file there: replaced
        move.l  #HOST_DELETE,HOST+HOST_CMD
.go:    move.l  #path1,HOST+HOST_ARG0
        move.l  #path3,HOST+HOST_ARG1
        move.l  #HOST_COPY,d0
        tst.l   d7
        beq.s   .host
        move.l  #HOST_RENAME,d0
.host:  move.l  d0,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bne.s   .failed
        bsr     changed
        bra.s   .next
.failed:
        move.l  a4,a1
        cmp.l   #ERR_BAD_ARG,d0
        bne.s   .err
        lea     txt_e_itself,a2
        bsr     fail
        bra.s   .next
.err:   bsr     fail_err
        bra.s   .next
.none:  lea     txt_e_nofile,a2
        bra.s   .say
.folder:
        lea     txt_e_isdir_cp,a2
        bra.s   .say
.keep:  lea     txt_e_protect,a2
        bra.s   .say
.same:  lea     txt_e_same,a2
        bra.s   .say
.long:  lea     txt_e_long,a2
        bra.s   .say
.exists:
        lea     txt_e_exists,a2
.say:   move.l  a4,a1
        bsr     fail
.next:  addq.w  #1,d6
        bra     .each

; touch file …: empty files made, those that are not there
cmd_touch:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     op_path
        bne.s   .next
        lea     path1,a0
        bsr     kind
        bpl.s   .next
        bsr     make_file
.next:  addq.w  #1,d6
        bra.s   .each

; cat file …: shown
cmd_cat:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     load_op
        bne.s   .next
        move.l  fbuf,a0
        move.l  d0,d1
        bsr     out_text
.next:  addq.w  #1,d6
        bra.s   .each

; head [-n N] file …, tail [-n N] file …: their first or last N lines (10)
cmd_head:
        moveq   #0,d7
        bra.s   head_tail

cmd_tail:
        moveq   #1,d7

head_tail:
        bsr     count_option
        bne     cmd_done
        tst.w   opc
        beq     missing
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        cmp.w   #1,opc                          ; several: each its name first
        beq.s   .load
        tst.w   d6
        beq.s   .title
        bsr     out_nl
.title: moveq   #K_BRIGHT,d0
        bsr     out_char
        lea     txt_head1,a0
        bsr     out_str
        move.w  d6,d0
        lsl.w   #2,d0
        lea     ops,a0
        move.l  (a0,d0.w),a0
        bsr     out_str
        lea     txt_head2,a0
        bsr     out_str
        moveq   #K_NORMAL,d0
        bsr     out_char
        bsr     out_nl
.load:  bsr     load_op
        bne.s   .next
        move.l  fbuf,a0
        move.l  d0,d1
        bsr     is_binary
        bne.s   .part
        bsr     out_text                        ; (says it is not a text)
        bra.s   .next
.part:  tst.l   d7
        bne.s   .tail
        bsr     head_part
        bra.s   .show
.tail:  bsr     tail_part
.show:  tst.l   d1
        beq.s   .next
        bsr     out_text
.next:  addq.w  #1,d6
        bra     .each

; head and tail's arguments: -n N or -N the lines (line_count, 10), the rest into ops → Z clear if
; one is wrong (said)
count_option:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  #10,line_count
        clr.w   opc
        moveq   #1,d2
.arg:   cmp.w   ac,d2
        bhs.s   .ok
        move.w  d2,d0
        lsl.w   #2,d0
        lea     av,a0
        move.l  (a0,d0.w),a1
        cmp.b   #'-',(a1)
        bne.s   .name
        cmp.b   #'n',1(a1)
        bne.s   .digits
        lea     2(a1),a0                        ; -n20
        tst.b   (a0)
        bne.s   .number
        addq.w  #1,d2                           ; -n 20
        cmp.w   ac,d2
        bhs.s   .bad
        move.w  d2,d0
        lsl.w   #2,d0
        lea     av,a0
        move.l  (a0,d0.w),a0
        bra.s   .number
.digits:
        lea     1(a1),a0                        ; -20
.number:
        bsr     number
        bne.s   .bad
        move.l  d0,line_count
        bra.s   .next
.name:  move.w  opc,d0
        lsl.w   #2,d0
        lea     ops,a0
        move.l  a1,(a0,d0.w)
        addq.w  #1,opc
.next:  addq.w  #1,d2
        bra.s   .arg
.ok:    moveq   #0,d0
        bra.s   .done
.bad:   lea     txt_e_number,a2
        bsr     fail
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts

; The text A0 as a number → D0, Z set if it is one (digits only)
number: movem.l d1/a0,-(sp)
        moveq   #0,d0
        tst.b   (a0)
        beq.s   .bad
.digit: moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .ok
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .bad
        mulu.l  #10,d0
        add.l   d1,d0
        bra.s   .digit
.ok:    cmp.l   d0,d0
        bra.s   .done
.bad:   moveq   #1,d1
.done:  movem.l (sp)+,d1/a0
        rts

; Of the D1 bytes at A0, its first line_count lines → D1 their bytes
head_part:
        movem.l d0/d2,-(sp)
        move.l  line_count,d2
        moveq   #0,d0
.byte:  cmp.l   d1,d0
        bhs.s   .done
        tst.l   d2
        beq.s   .done
        cmp.b   #10,(a0,d0.l)
        bne.s   .on
        subq.l  #1,d2
.on:    addq.l  #1,d0
        bra.s   .byte
.done:  move.l  d0,d1
        movem.l (sp)+,d0/d2
        rts

; Of the D1 bytes at A0, its last line_count lines → A0 where they start, D1 their bytes
tail_part:
        movem.l d0/d2,-(sp)
        move.l  line_count,d2
        move.l  d1,d0                           ; from its end
        beq.s   .done
        tst.l   d2
        beq.s   .start
        cmp.b   #10,-1(a0,d0.l)                 ; (its last line's end not counted)
        bne.s   .back
        subq.l  #1,d0
.back:  tst.l   d0
        beq.s   .start
        cmp.b   #10,-1(a0,d0.l)
        bne.s   .prev
        subq.l  #1,d2
        beq.s   .start
.prev:  subq.l  #1,d0
        bra.s   .back
.start: add.l   d0,a0
        sub.l   d0,d1
.done:  movem.l (sp)+,d0/d2
        rts

; wc [-l] [-w] [-c] file …: their lines, words and bytes
cmd_wc: lea     txt_o_wc,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        move.l  opts,d0
        and.l   #(1<<OPT_L)|(1<<OPT_W)|(1<<OPT_C),d0
        bne.s   .chosen
        or.l    #(1<<OPT_L)|(1<<OPT_W)|(1<<OPT_C),opts
.chosen:
        clr.l   wc_total
        clr.l   wc_total+4
        clr.l   wc_total+8
        moveq   #0,d6
.each:  cmp.w   opc,d6
        bhs.s   .all
        bsr     load_op
        bne.s   .next
        move.l  fbuf,a0
        bsr     count_text                      ; → D1, D2, D3
        add.l   d1,wc_total
        add.l   d2,wc_total+4
        add.l   d3,wc_total+8
        move.l  a4,a0
        bsr     wc_line
.next:  addq.w  #1,d6
        bra.s   .each
.all:   cmp.w   #1,opc
        bls     cmd_done
        move.l  wc_total,d1
        move.l  wc_total+4,d2
        move.l  wc_total+8,d3
        lea     txt_total,a0
        bra     wc_line

; The D0 bytes at A0 → D1 lines, D2 words, D3 bytes
count_text:
        movem.l d0/d4-d5/a0,-(sp)
        move.l  d0,d3
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d5                           ; in a word
        tst.l   d0
        beq.s   .done
.byte:  move.b  (a0)+,d4
        cmp.b   #10,d4
        bne.s   .notnl
        addq.l  #1,d1
.notnl: cmp.b   #' ',d4
        bls.s   .space
        tst.b   d5
        bne.s   .next
        moveq   #1,d5
        addq.l  #1,d2
        bra.s   .next
.space: moveq   #0,d5
.next:  subq.l  #1,d0
        bne.s   .byte
.done:  movem.l (sp)+,d0/d4-d5/a0
        rts

; wc's line: D1 lines, D2 words, D3 bytes (as the options choose), the name A0
wc_line:
        movem.l d0-d4/a0,-(sp)
        move.l  opts,d4
        btst    #OPT_L,d4
        beq.s   .words
        move.l  d1,d0
        moveq   #8,d1
        bsr     out_num
.words: btst    #OPT_W,d4
        beq.s   .bytes
        move.l  d2,d0
        moveq   #8,d1
        bsr     out_num
.bytes: btst    #OPT_C,d4
        beq.s   .name
        move.l  d3,d0
        moveq   #8,d1
        bsr     out_num
.name:  moveq   #' ',d0
        bsr     out_char
        bsr     out_str
        bsr     out_nl
        movem.l (sp)+,d0-d4/a0
        rts

; grep [-i] [-n] [-v] text file …: the lines the text is in, it in red (-i: small and capital
; letters the same, -n: their numbers, -v: the lines it is not in)
cmd_grep:
        lea     txt_o_grep,a0
        bsr     options
        bne     cmd_done
        cmp.w   #2,opc
        blo     missing
        move.l  ops,a0
        move.l  a0,grep_text
        bsr     length
        move.l  d0,grep_len
        moveq   #1,d6
.each:  cmp.w   opc,d6
        bhs     cmd_done
        bsr     load_op
        bne.s   .next
        move.l  d0,d5
        move.l  fbuf,a0
        bsr     is_binary
        beq.s   .next                           ; (not a text: passed over)
        bsr     grep_file
.next:  addq.w  #1,d6
        bra.s   .each

; The D5 bytes at A0 (the file A4) looked through, line by line
grep_file:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a2                           ; the line's start
        lea     (a0,d5.l),a6                    ; the file's end
        moveq   #1,d7                           ; its number
.line:  cmp.l   a6,a2
        bhs     .done
        move.l  a2,a3                           ; its end
.end:   cmp.l   a6,a3
        bhs.s   .ended
        cmp.b   #10,(a3)
        beq.s   .ended
        addq.l  #1,a3
        bra.s   .end
.ended: move.l  a2,a0
        move.l  a3,a1
        bsr     find_in
        seq     d4                              ; ($FF: it is in it)
        move.l  opts,d0
        btst    #OPT_V,d0
        beq.s   .want
        not.b   d4
.want:  tst.b   d4
        beq.s   .skip
        cmp.w   #2,opc                          ; several files: its name
        bls.s   .noname
        moveq   #K_CYAN,d0
        bsr     out_char
        move.l  a4,a0
        bsr     out_str
        moveq   #K_NORMAL,d0
        bsr     out_char
        moveq   #':',d0
        bsr     out_char
.noname:
        move.l  opts,d0
        btst    #OPT_N,d0
        beq.s   .nonumber
        moveq   #K_GREEN,d0
        bsr     out_char
        move.l  d7,d0
        moveq   #0,d1
        bsr     out_num
        moveq   #K_NORMAL,d0
        bsr     out_char
        moveq   #':',d0
        bsr     out_char
.nonumber:
        bsr     grep_line
        bsr     out_nl
.skip:  lea     1(a3),a2
        addq.l  #1,d7
        bra     .line
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The line from A2 to A3 written, the text looked for in red where it is
grep_line:
        movem.l d0/a0-a2,-(sp)
.part:  move.l  opts,d0
        btst    #OPT_V,d0
        bne.s   .rest
        tst.l   grep_len
        beq.s   .rest
        move.l  a2,a0
        move.l  a3,a1
        bsr     find_in                         ; → A0
        bne.s   .rest
        move.l  a0,a1                           ; what is before it
        move.l  a2,a0
        bsr     out_bytes
        moveq   #K_RED,d0
        bsr     out_char
        move.l  a1,a0                           ; it
        move.l  a1,a2
        move.l  grep_len,d0
        add.l   d0,a2
        move.l  a2,a1
        bsr     out_bytes
        moveq   #K_NORMAL,d0
        bsr     out_char
        bra.s   .part
.rest:  move.l  a2,a0
        move.l  a3,a1
        bsr     out_bytes
        movem.l (sp)+,d0/a0-a2
        rts

; The text looked for (grep_text) between A0 and A1 → A0 where it is first, Z set (Z clear: not
; there)
find_in:
        movem.l d0-d4/a1-a3,-(sp)
        move.l  grep_len,d3
        beq.s   .found
        move.l  a1,d2
        sub.l   d3,d2                           ; the last place it can start
.at:    cmp.l   d2,a0
        bhi.s   .none
        move.l  a0,a2
        move.l  grep_text,a3
        move.l  d3,d1
        subq.l  #1,d1
.cmp:   move.b  (a2)+,d0
        bsr     fold
        move.b  d0,d4
        move.b  (a3)+,d0
        bsr     fold
        cmp.b   d0,d4
        bne.s   .next
        dbf     d1,.cmp
.found: moveq   #0,d0
        bra.s   .out
.next:  addq.l  #1,a0
        bra.s   .at
.none:  moveq   #1,d0
.out:   movem.l (sp)+,d0-d4/a1-a3
        rts

; D0 a small letter if grep has -i
fold:   move.l  d1,-(sp)
        move.l  opts,d1
        btst    #OPT_I,d1
        beq.s   .done
        bsr     lower
.done:  move.l  (sp)+,d1
        rts

; echo [-n] text …: the words, a space between them (-n: no new line after them)
cmd_echo:
        moveq   #1,d6                           ; the first word written
        moveq   #1,d7                           ; a new line after them
        cmp.w   #2,ac
        blo.s   .words
        move.l  av+4,a0
        lea     txt_dash_n,a1
        bsr     same_text
        bne.s   .words
        moveq   #0,d7
        moveq   #2,d6
.words: move.w  d6,d5
.word:  cmp.w   ac,d6
        bhs.s   .end
        cmp.w   d5,d6
        beq.s   .first
        moveq   #' ',d0
        bsr     out_char
.first: move.w  d6,d0
        lsl.w   #2,d0
        lea     av,a0
        move.l  (a0,d0.w),a0
        bsr     out_str
        addq.w  #1,d6
        bra.s   .word
.end:   tst.l   d7
        beq     cmd_done
        bra     out_nl

; say text...: the words read aloud, as the old speech synthesizers did (HOST_SAY), on voice SAY_VOICE
cmd_say:
        cmp.w   #2,ac
        blo     cmd_done
        tst.l   say_buf                         ; (its room asked for the first time)
        bne.s   .room
        move.l  #SAY_ROOM,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,say_buf
        beq     cmd_done
.room:  lea     say_text,a1                     ; the words, a space between them
        lea     say_text+SAY_TEXT,a2
        moveq   #1,d6
.word:  cmp.w   ac,d6
        bhs.s   .said
        cmp.w   #1,d6
        beq.s   .first
        cmp.l   a2,a1
        bhs.s   .said
        move.b  #' ',(a1)+
.first: move.w  d6,d0
        lsl.w   #2,d0
        lea     av,a0
        move.l  (a0,d0.w),a0
.copy:  move.b  (a0)+,d0
        beq.s   .next
        cmp.l   a2,a1
        bhs.s   .said
        move.b  d0,(a1)+
        bra.s   .copy
.next:  addq.w  #1,d6
        bra.s   .word
.said:  lea     say_text,a0
        sub.l   a0,a1
        lea     say_block,a2
        move.l  a0,SPK_TEXT(a2)
        move.l  a1,SPK_LENGTH(a2)
        lea     AUD+(SAY_VOICE*AUD_VOICE),a1
        move.l  #CMD_CUT,AUD_CMD(a1)
        move.l  a2,HOST+HOST_ARG0
        move.l  say_buf,HOST+HOST_ARG1
        move.l  #SAY_ROOM,HOST+HOST_ARG2
        move.l  #HOST_SAY,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble     cmd_done
        move.l  say_buf,a0
        clr.l   AUD_WAVE(a1)
        clr.l   AUD_OSC2(a1)
        clr.l   AUD_FILTER(a1)
        clr.l   AUD_PAN(a1)
        move.l  #100<<16,AUD_VOLUME(a1)
        clr.l   AUD_ATTACK(a1)
        clr.l   AUD_DECAY(a1)
        move.l  #100<<16,AUD_SUSTAIN(a1)
        move.l  #5<<16,AUD_RELEASE(a1)
        move.l  #60<<16,AUD_PITCH(a1)
        move.l  #60<<16,AUD_SMP_NOTE(a1)
        move.l  #2,AUD_SMP_FORMAT(a1)
        move.l  4(a0),AUD_SMP_RATE(a1)
        move.l  (a0),AUD_SMP_LENGTH(a1)
        clr.l   AUD_LOOP_START(a1)
        clr.l   AUD_LOOP_END(a1)
        addq.l  #8,a0
        move.l  a0,AUD_SMP_ADDR(a1)
        move.l  #CMD_KEYON,AUD_CMD(a1)
        bra     cmd_done

; date: the day, the date and the time, the computer's
cmd_date:
        move.l  #date_buf,HOST+HOST_ARG0
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d7             ; hours << 16 | minutes << 8 | seconds
        moveq   #0,d0
        move.b  date_buf+4,d0                   ; the weekday, 0 Sunday
        mulu.w  #3,d0
        lea     txt_days,a0
        add.l   d0,a0
        bsr     out3
        moveq   #' ',d0
        bsr     out_char
        moveq   #0,d0
        move.b  date_buf+3,d0
        moveq   #0,d1
        bsr     out_num
        moveq   #' ',d0
        bsr     out_char
        moveq   #0,d0
        move.b  date_buf+2,d0                   ; the month, 1–12
        subq.l  #1,d0
        mulu.w  #3,d0
        lea     txt_months,a0
        add.l   d0,a0
        bsr     out3
        moveq   #' ',d0
        bsr     out_char
        moveq   #0,d0
        move.w  date_buf,d0
        bsr     out_num
        moveq   #' ',d0
        bsr     out_char
        move.l  d7,d0
        swap    d0
        and.l   #$FF,d0
        moveq   #2,d1
        bsr     out_digits
        moveq   #':',d0
        bsr     out_char
        move.l  d7,d0
        lsr.l   #8,d0
        and.l   #$FF,d0
        bsr     out_digits
        moveq   #':',d0
        bsr     out_char
        move.l  d7,d0
        and.l   #$FF,d0
        bsr     out_digits
        bra     out_nl

; history: the lines typed, numbered
cmd_history:
        moveq   #0,d6
.each:  cmp.w   hist_count,d6
        bhs     cmd_done
        moveq   #0,d0
        move.w  d6,d0
        addq.l  #1,d0
        moveq   #5,d1
        bsr     out_num
        lea     txt_two,a0
        bsr     out_str
        move.l  d6,d0
        bsr     hist_entry
        move.l  a1,a0
        bsr     out_str
        bsr     out_nl
        addq.w  #1,d6
        bra.s   .each

; open [path]: opened as a double-click opens it (a folder in a window; none: the folder it is in)
cmd_open:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq.s   .here
        cmp.w   #1,opc
        bhi     too_many
        moveq   #0,d6
        bsr     op_path
        bne     cmd_done
        bra.s   .path
.here:  lea     keep+K_CWD,a0
        lea     path1,a1
        bsr     copy_str
        lea     txt_dot,a4
.path:  lea     path1,a0
        bsr     kind
        bmi     nofile_a4
        move.l  d0,d7
        lea     path1,a0
        lea     run_path,a1
        bsr     copy_str
        tst.l   d7
        beq.s   .ask
        cmp.b   #'/',-1(a1)                     ; a folder: a / after it (not the top's)
        beq.s   .ask
        move.b  #'/',(a1)+
        clr.b   (a1)
.ask:   or.l    #APP_OPEN,answer
        rts

; lpr file...: each printed on the machine's printer (/Printouts/file.pdf); the last opened in the
; Printer, to be watched as it prints
cmd_lpr:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        tst.w   opc
        beq     missing
        movem.l d0-d2/a1,-(sp)                  ; Print's sheet first (ROM_PRINTASK: the printer, the pages, the copies)
        moveq   #0,d1
        moveq   #0,d2
        sub.l   a1,a1
        rom     ROM_PRINTASK
        tst.l   d0
        movem.l (sp)+,d0-d2/a1                  ; (the flags as they are)
        bne.s   .pask
        jmp     cmd_done                            ; (Cancel)
.pask:
        moveq   #0,d6
        clr.w   lpr_done
.each:  cmp.w   opc,d6
        bhs     .shown
        bsr     load_op                         ; → D0 its length (in fbuf)
        bne     .next
        move.l  fbuf,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        move.l  #txt_ff,HOST+HOST_ARG0          ; (the page fed out)
        moveq   #1,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        move.l  #path1,HOST+HOST_ARG0           ; printed under its name
        move.l  #arc_dest,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .fail
        bsr     changed
        moveq   #0,d1                           ; "1 sheet: /Printouts/x.pdf"
        bsr     out_num
        lea     txt_l_sheets,a0
        bsr     out_str
        lea     arc_dest,a0
        bsr     out_str
        bsr     out_nl
        lea     arc_dest,a0                     ; (kept for the Printer)
        lea     run_path,a1
        bsr     copy_str
        move.w  #1,lpr_done
        bra.s   .next
.fail:  move.l  a4,a1
        lea     txt_e_noprinter,a2
        bsr     fail
.next:  addq.w  #1,d6
        bra     .each
.shown: tst.w   lpr_done                        ; the last: its .prn in the Printer
        beq     cmd_done
        lea     run_path,a0
.end:   tst.b   (a0)+
        bne.s   .end
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        or.l    #APP_OPEN,answer
        rts

; edit file: opened in the editor (an empty one made if it is not there)
cmd_edit:
        lea     txt_o_none,a0
        bsr     options
        bne     cmd_done
        cmp.w   #1,opc
        blo     missing
        bhi     too_many
        moveq   #0,d6
        bsr     op_path
        bne     cmd_done
        lea     path1,a0
        bsr     kind
        bmi.s   .new
        bne     isdir_a4
        bra.s   .open
.new:   bsr     make_file
        bne     cmd_done
.open:  lea     path1,a0
        lea     run_path,a1
        bsr     copy_str
        or.l    #APP_EDIT,answer
        rts

; run program: the program run
cmd_run:
        cmp.w   #2,ac
        blo     missing
        move.l  av+4,cmd_name                   ; (on into run_program)

; Not a command: the program cmd_name names run (a source built first, an app opened): a path to
; it, or its name in the folder (name.app, .n68, .bas, .s), or an app in /system/apps
run_program:
        move.l  cmd_name,a4
        move.l  a4,a0
.look:  move.b  (a0)+,d0
        beq.s   .bare
        cmp.b   #'/',d0
        beq.s   .path
        cmp.b   #'.',d0
        bne.s   .look
.path:  move.l  a4,a0                           ; a path: as it is
        lea     path1,a1
        bsr     resolve
        bne     not_found
        lea     path1,a0
        bsr     kind
        bmi     not_found
        bne     .folder
        lea     path1,a0
        bsr     runnable
        bne     .notprogram
        bra.s   .run
.bare:  lea     run_exts,a3                     ; a name: with each kind, in the folder
.try:   tst.b   (a3)
        beq.s   .apps
        move.l  a4,a0
        lea     path1,a1
        bsr     resolve
        bne     not_found
        lea     path1,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        move.l  a3,a0
        bsr     copy_str
.skip:  tst.b   (a3)+
        bne.s   .skip
        lea     path1,a0
        bsr     kind
        bne.s   .try
        bra.s   .run
.apps:  move.l  a4,a0                           ; or an app of NovaOS's
        bsr     length
        cmp.l   #64,d0
        bhs     not_found
        lea     txt_appdir,a0
        lea     path1,a1
        bsr     copy_str
        move.l  a4,a0
        bsr     copy_str
        lea     txt_dotapp,a0
        bsr     copy_str
        lea     path1,a0
        bsr     kind
        bne     not_found
.run:   lea     path1,a0
        lea     run_path,a1
        bsr     copy_str
        or.l    #APP_RUN,answer
        rts
.folder:
        sub.l   a1,a1
        lea     txt_e_isdir,a2
        bra     fail
.notprogram:
        sub.l   a1,a1
        lea     txt_e_notprog,a2
        bra     fail

not_found:
        sub.l   a1,a1
        lea     txt_e_command,a2
        bra     fail

; Z set if the path A0 is a program: .n68, .app, .bas or .s
runnable:
        movem.l d0/a0-a2,-(sp)
        sub.l   a1,a1
.end:   move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a0,a1
        bra.s   .end
.ended: move.l  a1,d0
        beq.s   .no
        lea     prog_exts,a2
.ext:   tst.b   (a2)
        beq.s   .no
        move.l  a1,a0
.cmp:   move.b  (a0)+,d0
        bsr     lower
        cmp.b   (a2)+,d0
        bne.s   .skip
        tst.b   d0
        bne.s   .cmp
        bra.s   .done
.skip:  tst.b   -1(a2)
        beq.s   .ext
.past:  tst.b   (a2)+
        bne.s   .past
        bra.s   .ext
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0/a0-a2
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

; → D0: the bytes of the text A0
length: move.l  a0,-(sp)
        moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .byte
        move.l  (sp)+,a0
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

; Z set if the names A0 and A1 are the same, small and capital letters alike, a / at A0's end left
; out (a folder's)
same_name:
        movem.l d0-d1/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d0
        cmp.b   #'/',d0
        bne.s   .letter
        tst.b   (a0)
        bne.s   .letter
        moveq   #0,d0
.letter:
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

; D0 (a byte) as a small letter, if it is a capital one
lower:  cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #32,d0
.done:  rts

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

; The commands: each one's name and routine
commands:
        dc.l    txt_c_cat,cmd_cat
        dc.l    txt_c_cd,cmd_cd
        dc.l    txt_c_clear,cmd_clear
        dc.l    txt_c_cp,cmd_cp
        dc.l    txt_c_date,cmd_date
        dc.l    txt_c_echo,cmd_echo
        dc.l    txt_c_edit,cmd_edit
        dc.l    txt_c_exit,cmd_exit
        dc.l    txt_c_grep,cmd_grep
        dc.l    txt_c_gunzip,cmd_unpack
        dc.l    txt_c_gzip,cmd_gzip
        dc.l    txt_c_head,cmd_head
        dc.l    txt_c_help,cmd_help
        dc.l    txt_c_history,cmd_history
        dc.l    txt_c_lpr,cmd_lpr
        dc.l    txt_c_ls,cmd_ls
        dc.l    txt_c_mkdir,cmd_mkdir
        dc.l    txt_c_mv,cmd_mv
        dc.l    txt_c_open,cmd_open
        dc.l    txt_c_pack,cmd_pack
        dc.l    txt_c_pwd,cmd_pwd
        dc.l    txt_c_rm,cmd_rm
        dc.l    txt_c_rmdir,cmd_rmdir
        dc.l    txt_c_run,cmd_run
        dc.l    txt_c_say,cmd_say
        dc.l    txt_c_tail,cmd_tail
        dc.l    txt_c_tar,cmd_tar
        dc.l    txt_c_touch,cmd_touch
        dc.l    txt_c_unlha,cmd_unpack
        dc.l    txt_c_unpack,cmd_unpack
        dc.l    txt_c_unzip,cmd_unpack
        dc.l    txt_c_wc,cmd_wc
        dc.l    txt_c_zip,cmd_pack
        dc.l    0

; Its menu at the pointer (APP_POPUP)
popup:  dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    0
        dc.l    0
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    M_HELP
        dc.l    txt_m_help
        dc.w    -1

; Its menu, in the menu bar while its window is in front
menu:   dc.l    txt_menu
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    M_HELP
        dc.l    txt_m_help
        dc.w    -1

; The colours' codes (K_…) → NovaOS's palette: silver, white (as they are in every look), green, a
; blue and a cyan from its colour cube (76 + r·30 + g·5 + b), red, yellow, its dim text
colours:
        dc.b    67,67,255,24,155,19,36,8,130

ext_colours:
        dc.b    "n68",0,K_GREEN,"app",0,K_GREEN,"bas",0,K_YELLOW,"s",0,K_YELLOW
        dc.b    "png",0,K_CYAN,"n68i",0,K_CYAN,"form",0,K_CYAN,0
prog_exts:
        dc.b    "n68",0,"app",0,"bas",0,"s",0,0
run_exts:
        dc.b    ".app",0,".n68",0,".bas",0,".s",0,0

title:          dc.b    "Terminal",0
txt_menu:       dc.b    "Shell",0
txt_m_clear:    dc.b    "Clear",9,"Ctrl+L",0
txt_m_help:     dc.b    "Commands",0
txt_m_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_shell:      dc.b    "nova",0
txt_dollar:     dc.b    "$ ",0
txt_colon:      dc.b    ": ",0
txt_two:        dc.b    "  ",0
txt_space:      dc.b    " ",0
txt_dot:        dc.b    ".",0
txt_newline:    dc.b    10,0
txt_ctrlc:      dc.b    "^C",0
txt_dash_n:     dc.b    "-n",0
txt_dir:        dc.b    "     <dir>",0
txt_total:      dc.b    "total",0
txt_head1:      dc.b    "==> ",0
txt_head2:      dc.b    " <==",0
txt_system:     dc.b    "/system",0
txt_appdir:     dc.b    "/system/apps/",0
txt_dotapp:     dc.b    ".app",0
txt_session:    dc.b    "/system/.terminal",0
txt_days:       dc.b    "SunMonTueWedThuFriSat"
txt_months:     dc.b    "JanFebMarAprMayJunJulAugSepOctNovDec"

txt_o_none:     dc.b    0
txt_o_ls:       dc.b    "la",0
txt_o_mkdir:    dc.b    "p",0
txt_o_rm:       dc.b    "rRf",0
txt_o_cp:       dc.b    "rRf",0
txt_o_mv:       dc.b    "f",0
txt_o_wc:       dc.b    "lwc",0
txt_o_grep:     dc.b    "inv",0
txt_o_unpack:   dc.b    "lfo",0
txt_o_tar:      dc.b    "txczvfj",0

txt_c_cat:      dc.b    "cat",0
txt_c_cd:       dc.b    "cd",0
txt_c_clear:    dc.b    "clear",0
txt_c_cp:       dc.b    "cp",0
txt_c_date:     dc.b    "date",0
txt_c_echo:     dc.b    "echo",0
txt_c_say:      dc.b    "say",0
txt_c_edit:     dc.b    "edit",0
txt_c_exit:     dc.b    "exit",0
txt_c_grep:     dc.b    "grep",0
txt_c_gunzip:   dc.b    "gunzip",0
txt_c_gzip:     dc.b    "gzip",0
txt_c_head:     dc.b    "head",0
txt_c_help:     dc.b    "help",0
txt_c_history:  dc.b    "history",0
txt_c_lpr:      dc.b    "lpr",0
txt_c_ls:       dc.b    "ls",0
txt_c_mkdir:    dc.b    "mkdir",0
txt_c_mv:       dc.b    "mv",0
txt_c_open:     dc.b    "open",0
txt_c_pack:     dc.b    "pack",0
txt_c_pwd:      dc.b    "pwd",0
txt_c_rm:       dc.b    "rm",0
txt_c_rmdir:    dc.b    "rmdir",0
txt_c_run:      dc.b    "run",0
txt_c_tail:     dc.b    "tail",0
txt_c_tar:      dc.b    "tar",0
txt_c_touch:    dc.b    "touch",0
txt_c_unlha:    dc.b    "unlha",0
txt_c_unpack:   dc.b    "unpack",0
txt_c_unzip:    dc.b    "unzip",0
txt_c_wc:       dc.b    "wc",0
txt_c_zip:      dc.b    "zip",0

txt_e_nofile:   dc.b    "No such file or folder",0
txt_e_isdir:    dc.b    "Is a folder",0
txt_e_isdir_rm: dc.b    "Is a folder (rm -r removes it)",0
txt_e_isdir_cp: dc.b    "Is a folder (cp -r copies it)",0
txt_e_notdir:   dc.b    "Not a folder",0
txt_e_notempty: dc.b    "The folder is not empty",0
txt_e_exists:   dc.b    "There is one already",0
txt_e_access:   dc.b    "Outside the drive",0
txt_e_io:       dc.b    "Could not be done",0
txt_e_operand:  dc.b    "A name is missing (help shows how)",0
txt_e_toomany:  dc.b    "Too many names",0
txt_e_many:     dc.b    "Too many names",0
txt_e_itself:   dc.b    "A folder cannot go into itself",0
txt_e_same:     dc.b    "The same file",0
txt_e_protect:  dc.b    "Not to be removed or moved: NovaOS needs it",0
txt_e_option:   dc.b    "Not an option here",0
txt_e_quote:    dc.b    "A quote is not closed",0
txt_e_long:     dc.b    "Too long a path",0
txt_e_command:  dc.b    "Not a command or a program (help lists them)",0
txt_e_notprog:  dc.b    "Not a program (open or edit opens it)",0
txt_e_binary:   dc.b    "Not a text",0
txt_e_redirect: dc.b    "A file's name is missing after >",0
txt_e_noold:    dc.b    "No folder before this one",0
txt_e_number:   dc.b    "Not a number of lines",0
txt_e_notarc:   dc.b    "Not an archive that can be read",0
txt_e_damaged:  dc.b    "Damaged, or packed in a way that cannot be read",0
txt_e_kind:     dc.b    "Packed as .zip, .tar, .tar.gz, .tgz or .gz (one file)",0
txt_e_tar:      dc.b    "-t lists, -x unpacks, -c makes",0
txt_e_noprinter: dc.b   "No printer here",0
txt_l_sheets:   dc.b    " sheet(s): ",0
txt_ff:         dc.b    12,0
txt_a_unpacked: dc.b    " files unpacked into ",0
txt_a_packed:   dc.b    " files packed into ",0
txt_a_files:    dc.b    " files, ",0
txt_a_bytes:    dc.b    " bytes",0
txt_a_folder:   dc.b    "         -",0
txt_a_gz:       dc.b    ".gz",0

txt_banner:     dc.b    K_DIM,"NovaOS terminal. Type help for the commands.",K_NORMAL,10,0

txt_help:
        dc.b    K_BRIGHT,"Files and folders",K_NORMAL," (a path starts in this folder, or at the top with /)",10
        dc.b    K_GREEN,"  ls [-l] [path...]     ",K_NORMAL,"a folder's names; -l with their sizes and dates",10
        dc.b    K_GREEN,"  cd [folder]           ",K_NORMAL,"into a folder: .. the one above, - the last one",10
        dc.b    K_GREEN,"  pwd                   ",K_NORMAL,"the folder you are in",10
        dc.b    K_GREEN,"  mkdir [-p] folder...  ",K_NORMAL,"new folders; -p the folders above them too",10
        dc.b    K_GREEN,"  rmdir folder...       ",K_NORMAL,"empty folders removed",10
        dc.b    K_GREEN,"  rm [-r] [-f] path...  ",K_NORMAL,"removed for good; -r folders and all in them",10
        dc.b    K_GREEN,"  cp [-r] path... to    ",K_NORMAL,"copied; -r folders too",10
        dc.b    K_GREEN,"  mv path... to         ",K_NORMAL,"moved, or renamed",10
        dc.b    K_GREEN,"  touch file...         ",K_NORMAL,"new empty files",10
        dc.b    K_BRIGHT,"Texts",K_NORMAL,10
        dc.b    K_GREEN,"  cat file...           ",K_NORMAL,"shown",10
        dc.b    K_GREEN,"  head [-n N] file...   ",K_NORMAL,"the first N lines (10)",10
        dc.b    K_GREEN,"  tail [-n N] file...   ",K_NORMAL,"the last N lines (10)",10
        dc.b    K_GREEN,"  grep [-inv] text file...",K_NORMAL," the lines with the text: -i any capitals,",10
        dc.b    "                        -n their numbers, -v the lines without it",10
        dc.b    K_GREEN,"  wc [-lwc] file...     ",K_NORMAL,"their lines, words and bytes",10
        dc.b    K_GREEN,"  echo text...          ",K_NORMAL,"the text written",10
        dc.b    K_GREEN,"  say text...           ",K_NORMAL,"the text read aloud (in English)",10
        dc.b    "  ...",K_GREEN," > file",K_NORMAL," writes into a file what a command writes,",K_GREEN," >> file",K_NORMAL," after its end",10
        dc.b    K_BRIGHT,"Archives",K_NORMAL," (zip, lha, tar, tgz, gz, 7z, rar, bz2, xz, arc, arj ...)",10
        dc.b    K_GREEN,"  unpack [-lf] archive [folder]",K_NORMAL," unpacked: here, in a folder of its own",10
        dc.b    "                        unless all is in one; -f replaces files, -l lists",10
        dc.b    "                        (unzip, unlha, gunzip the same)",10
        dc.b    K_GREEN,"  pack archive path...  ",K_NORMAL,"a new .zip, .tar, .tar.gz or .tgz (zip the same)",10
        dc.b    K_GREEN,"  gzip file...          ",K_NORMAL,"each packed beside it as file.gz",10
        dc.b    K_GREEN,"  tar -t|-x|-c archive [path...]",K_NORMAL," listed, unpacked here, or made",10
        dc.b    K_BRIGHT,"Printing",K_NORMAL,10
        dc.b    K_GREEN,"  lpr file...           ",K_NORMAL,"printed: /Printouts/file.pdf; the last watched",10
        dc.b    K_BRIGHT,"NovaOS",K_NORMAL,10
        dc.b    K_GREEN,"  open [path]           ",K_NORMAL,"opened as a double-click opens it",10
        dc.b    K_GREEN,"  edit file             ",K_NORMAL,"opened in the editor (made if it is not there)",10
        dc.b    K_GREEN,"  name                  ",K_NORMAL,"a program run: name.app, .n68, .bas or .s here,",10
        dc.b    "                        or an app in /system/apps (editor, calculator...)",10
        dc.b    K_GREEN,"  date  history  clear  exit",K_NORMAL,10
        dc.b    K_BRIGHT,"Typing",K_NORMAL,10
        dc.b    "  * and ? stand for any letters and for one; ",34,"...",34," or ",92," keeps a space",10
        dc.b    "  Tab completes a name, Up and Down bring back lines, Ctrl+C drops one,",10
        dc.b    "  Ctrl+L clears, Cmd+V pastes, the wheel and Page Up scroll back",10
        dc.b    0

        even
icon_pic:       incbin  "terminal_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: no file, then the folder it is in
lines_mem:      ds.l    1                       ; the lines kept (in room) …
ents:           ds.l    1                       ; … a folder's entries …
fbuf:           ds.l    1                       ; … a file read …
rbuf:           ds.l    1                       ; … and what a command writes into a file
rlen:           ds.l    1
oline:          ds.l    1                       ; the line written on
scroll:         ds.l    1                       ; rows scrolled back
first:          ds.l    1                       ; the first row shown
total:          ds.l    1                       ; the rows there are
frames:         ds.l    1
t0:             ds.l    1                       ; the cursor shows from then
answer:         ds.l    1                       ; to NovaOS, after a command
opts:           ds.l    1                       ; the options given (OPT_…)
line_count:     ds.l    1                       ; head and tail's
grep_text:      ds.l    1
grep_len:       ds.l    1
cmd_name:       ds.l    1                       ; the command's name, for what went wrong
redir_arg:      ds.l    1                       ; the name after >, as typed
prefix:         ds.l    1                       ; Tab: the start of the name typed
gp:             ds.l    1                       ; the names * and ? found: the next one's place
probe_result:   ds.l    1
wc_total:       ds.l    3
argv:           ds.l    ARGS_MAX                ; the words …
av:             ds.l    AV_MAX                  ; … the arguments …
ops:            ds.l    AV_MAX                  ; … those not options
ptrs:           ds.l    ENTS_MAX+32             ; names to show in columns
ent_buf:        ds.b    ENT
probe_buf:      ds.b    ENT
date_buf:       ds.w    4
say_buf:        ds.l    1                       ; the speech's room (ROM_MEMALLOC), 0 until it is asked for
say_block:      ds.b    SPK_SIZE                ; what HOST_SAY is told
say_text:       ds.b    SAY_TEXT
rtop:           ds.w    1                       ; the oldest line kept
rcount:         ds.w    1                       ; the lines kept, the one written on too
olen:           ds.w    1                       ; the line written on: its bytes …
ocol:           ds.w    1                       ; … and its letters
cols:           ds.w    1
rows:           ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
infront:        ds.w    1
blink:          ds.w    1
inlen:          ds.w    1                       ; what is typed: its bytes …
incur:          ds.w    1                       ; … and the cursor's byte
hist_count:     ds.w    1
hist_at:        ds.w    1                       ; the line typed before shown (hist_count: none)
argc:           ds.w    1
ac:             ds.w    1
opc:            ds.w    1
redir:          ds.w    1                       ; 1: writing into a file
redir_mode:     ds.w    1                       ; 1 >, 2 >>
overflow:       ds.w    1
part_at:        ds.w    1                       ; Tab: where the last part of the word starts
ocolour:        ds.b    1                       ; the colour written in
        even
argflags:       ds.b    ARGS_MAX
inbuf:          ds.b    INPUT_MAX+8
cmd_line:       ds.b    INPUT_MAX+8
hist_new:       ds.b    HIST_SIZE
hist:           ds.b    HIST_N*HIST_SIZE
argbuf:         ds.b    1024
gargbuf:        ds.b    GARG_SIZE
path1:          ds.b    PATH+16
path2:          ds.b    PATH+16
path3:          ds.b    PATH+16
arc_dest:       ds.b    264                     ; an archive's folder (HOST_ARCEXTRACT writes back 256)
lpr_done:       ds.w    1                       ; lpr printed something
tmp_path:       ds.b    PATH+16
glob_dir:       ds.b    PATH+16
redir_path:     ds.b    PATH+16
run_path:       ds.b    PATH+16
oldpwd:         ds.b    PATH+16
name_tmp:       ds.b    PATH+16
word_buf:       ds.b    INPUT_MAX+8
word_tmp:       ds.b    INPUT_MAX+8
esc_buf:        ds.b    INPUT_MAX+16
utf_buf:        ds.b    8
num_buf:        ds.b    16
opt_buf:        ds.b    4
seg_buf:        ds.b    LINE_BYTES+INPUT_MAX+16
tail_buf:       ds.b    LINE_BYTES+INPUT_MAX+16
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
