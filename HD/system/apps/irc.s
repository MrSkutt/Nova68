; IRC: chat on the IRC networks, an app for NovaOS (see the manual's Apps). It speaks IRC itself,
; over a connection the host makes (HOST_OPEN of tls://host:port or tcp://host:port, HOST_NETSTATE:
; the manual's System); the host does the encryption.
;
; A tab for the server, one for each channel joined and one for each person talked with; the topic
; under them; the lines below, each with its time and its nick in a colour of its own, broken where
; the window ends; what is typed at the foot. Lines that start with / are commands (/help lists
; them): /server, /nick, /join, /part, /msg, /query, /me, /topic, /names, /away, /kick, /close,
; /clear, /quit, /quote; any other is sent to the server as it is (/whois, /list, /mode …).
;
; Ctrl+N and Ctrl+P (or a click) change tabs; Tab completes a name of those in the channel; Up and
; Down bring back what was typed; Page Up, Page Down and the wheel scroll back; Cmd+V pastes. A tab
; with something new is white, yellow when it is to you (and a beep). The server, the nick and the
; channels joined are kept with its window (APP_KEEP): when NovaOS starts again with it, it
; connects again and joins them.
;
; Build:  double-click irc.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../sdk -o irc.app irc.s

        include "nova68.i"

W               equ     488                     ; its contents' size at first: 80 columns
H               equ     300
PAD             equ     4                       ; round the text
CW              equ     6                       ; a letter's width (STYLE_FIXED)
LINE_H          equ     11
TAB_H           equ     15                      ; the tabs' bar at the top …
TOPIC_H         equ     13                      ; … the topic under it …
IN_H            equ     16                      ; … and what is typed, at the foot
COLS_MAX        equ     250
BUFS            equ     12                      ; tabs: the server's, channels, people
LINES_MAX       equ     400                     ; lines kept in each
LINE_BYTES      equ     640                     ; a line: its time, its nick, colours' codes, its text
NICKS_BYTES     equ     16384                   ; a channel's people: names, each ending with 0, "" after
NAME_MAX        equ     64
TOPIC_MAX       equ     320
INPUT_MAX       equ     400                     ; what is typed, its bytes at most
HIST_N          equ     32                      ; lines typed, kept
HIST_SIZE       equ     INPUT_MAX+8
RX_MAX          equ     1024                    ; a line from the server (512 at most, as IRC has it)
RX_CHUNK        equ     4096                    ; read at a time
TX_MAX          equ     1024
PARAMS_MAX      equ     16

; A tab's record
BF_KIND         equ     0                       ; byte: 0 none, B_SERVER, B_CHANNEL, B_PERSON
BF_ACT          equ     1                       ; byte: something new in it: 1 talk, 2 to you
BF_JOINED       equ     2                       ; byte: in the channel
BF_TOP          equ     4                       ; word: the oldest line kept
BF_COUNT        equ     6                       ; word: the lines kept
BF_SCROLL       equ     8                       ; long: rows scrolled back
BF_LINES        equ     12                      ; long: its lines
BF_NICKS        equ     16                      ; long: its people
BF_NNICKS       equ     20                      ; word: how many
BF_NAME         equ     22
BF_TOPIC        equ     BF_NAME+NAME_MAX
BF_SIZE         equ     BF_TOPIC+TOPIC_MAX

B_SERVER        equ     1
B_CHANNEL       equ     2
B_PERSON        equ     3

; In the keep block (NovaOS keeps it with its window): no file, then
K_NICK          equ     4                       ; the nick (32 bytes)
K_HOST          equ     36                      ; the server (96)
K_PORT          equ     132                     ; its port (word)
K_TLS           equ     134                     ; 1: encrypted
K_ON            equ     135                     ; 1: connected, to connect again when NovaOS starts again
K_CHANS         equ     136                     ; the channels joined, "#a,#b" (120)
NICK_MAX        equ     31
HOST_MAX        equ     95
CHANS_MAX       equ     119

; The colours' codes, in the lines kept (bytes below 32: what comes has none)
K_NORMAL        equ     1
K_BRIGHT        equ     2
K_DIM           equ     3
K_GREEN         equ     4
K_RED           equ     5
K_YELLOW        equ     6
K_CYAN          equ     7
K_NICK0         equ     8                       ; 8 colours for nicks, from here

; NovaOS's palette (system/assets.i): colours that stay as they are, whatever the look
C_BACK          equ     13                      ; ink: the background, dark
C_CURSOR        equ     67                      ; silver: a light grey
C_SNOW          equ     255                     ; white
C_BAR           equ     112                     ; the tabs' bar: a dark grey of the cube (76 + 30 + 5 + 1)
C_TAB           equ     9                       ; the tab shown: the accent
C_TABTEXT       equ     67

; The keys it uses beyond nova68.i's
KEY_E           equ     $08
KEY_L           equ     $0F
KEY_P           equ     $13
KEY_U           equ     $18
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E

; Its menu's items
M_IRCNET        equ     1
M_LIBERA        equ     8
M_QUIT          equ     2
M_CLOSE         equ     3
M_CLEAR         equ     4
M_HELP          equ     5
M_NEXT          equ     6
M_PREV          equ     7

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    BUFS*(LINES_MAX*LINE_BYTES+NICKS_BYTES) ; memory after its BSS: the tabs' lines and people
        dc.l    0                               ; no files of its own
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep                            ; the server, the nick, the channels
        dc.l    APPF_SIZE|APPF_FILLS|APPK_INTERNET ; sized and zoomed; its dark contents its own

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── Opened, closed ──────────────────────────────────────────────────────────

; Opened: its memory shared out among the tabs; started again (D1 = 1) with what it kept, connected
; again if it was
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        lea     bufs,a1
        moveq   #BUFS-1,d1
.lines: move.l  a0,BF_LINES(a1)
        add.l   #LINES_MAX*LINE_BYTES,a0
        lea     BF_SIZE(a1),a1
        dbf     d1,.lines
        lea     bufs,a1
        moveq   #BUFS-1,d1
.nicks: move.l  a0,BF_NICKS(a1)
        clr.b   (a0)
        add.l   #NICKS_BYTES,a0
        lea     BF_SIZE(a1),a1
        dbf     d1,.nicks
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     sizes
        lea     txt_server_tab,a1               ; the server's tab, the first
        moveq   #B_SERVER,d1
        bsr     buf_make
        bsr     switch_to
        clr.b   keep                            ; (no file)
        tst.l   d7
        beq.s   .fresh
        tst.b   keep+K_NICK
        beq.s   .fresh
        tst.b   keep+K_HOST
        beq.s   .fresh
        bsr     welcome
        tst.b   keep+K_ON
        beq     none
        bsr     connect
        bra     none
.fresh: lea     txt_nova,a0                     ; a nick of its own: Nova and three digits
        lea     keep+K_NICK,a1
        bsr     copy_str
        clr.l   HOST+HOST_ARG0
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        moveq   #0,d1
        move.b  d0,d1                           ; its seconds …
        lsr.l   #8,d0
        and.l   #$FF,d0
        mulu.w  #60,d0                          ; … and minutes
        add.l   d1,d0
        mulu.w  #7,d0
        divu.w  #1000,d0
        swap    d0
        and.l   #$FFFF,d0
        add.l   #1000,d0                        ; (its three digits after a 1)
        bsr     put_num
        lea     keep+K_NICK+4,a0                ; the 1 out
        move.l  a0,a1
        addq.l  #1,a0
        bsr     copy_str
        lea     txt_ircnet,a0                   ; (IRCnet at first, as it has always been: 6667, not encrypted)
        lea     keep+K_HOST,a1
        bsr     copy_str
        move.w  #6667,keep+K_PORT
        clr.b   keep+K_TLS
        clr.b   keep+K_ON
        clr.b   keep+K_CHANS
        bsr     welcome
        bra     none

; Its window closes, or NovaOS makes way for a program: QUIT sent, the connection closed (what it
; kept says to connect again, after a program)
close:  lea     txt_q_bye,a0
        bra.s   leaving
leave:  lea     txt_q_leave,a0
leaving:
        tst.l   link
        beq     none
        bsr     quit_link
        bra     none

; The first lines in the server's tab
welcome:
        lea     bufs,a5
        lea     txt_welcome,a0
        bsr     note_lines
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     sizes
        move.l  curbuf,a5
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
        bsr     draw_tabs
        bsr     draw_topic
        bsr     draw_lines
        bsr     draw_input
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
.most:  cmp.w   #16,d0
        bhs.s   .least
        moveq   #16,d0
.least: move.w  d0,cols
        moveq   #0,d0
        move.w  win_h,d0
        sub.w   #TAB_H+TOPIC_H+IN_H+4,d0
        bpl.s   .high
        moveq   #0,d0
.high:  divu.w  #LINE_H,d0
        tst.w   d0
        bne.s   .some
        moveq   #1,d0
.some:  move.w  d0,rows
        movem.l (sp)+,d0
        rts

; The tabs, along the top: the one shown in the accent, one with something new white (yellow: to you)
draw_tabs:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #TAB_H,d4
        moveq   #C_BAR,d5
        rom     ROM_GFXFILL
        lea     tab_w,a0
        moveq   #BUFS-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        moveq   #PAD,d6                         ; the next tab's left
        lea     bufs,a4
        moveq   #0,d7
.tab:   tst.b   BF_KIND(a4)
        beq     .next
        bsr     tab_label                       ; → A0
        bsr     letters                         ; → D0
        mulu.w  #CW,d0
        add.l   #10,d0
        move.l  d0,d3                           ; its width
        moveq   #0,d0
        move.w  win_w,d0
        sub.l   d6,d0
        cmp.l   d3,d0
        blt     .done                           ; (no room for more)
        lea     tab_x,a1
        move.w  d6,(a1,d7.w*2)
        lea     tab_w,a1
        move.w  d3,(a1,d7.w*2)
        move.w  #C_TABTEXT,d5
        cmp.b   #2,BF_ACT(a4)
        bne.s   .new
        moveq   #36,d5                          ; (C_YELLOW)
.new:   cmp.b   #1,BF_ACT(a4)
        bne.s   .shown
        move.l  #C_SNOW,d5
.shown: cmp.w   cur,d7
        bne.s   .text
        move.l  d5,-(sp)
        move.l  d6,d1
        moveq   #2,d2
        moveq   #TAB_H-2,d4
        moveq   #C_TAB,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        move.l  #C_SNOW,d5
.text:  move.l  d3,-(sp)
        move.l  d6,d1
        addq.l  #5,d1
        moveq   #3,d2
        move.l  d5,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,d3
        add.l   d3,d6
        addq.l  #2,d6
.next:  lea     BF_SIZE(a4),a4
        addq.w  #1,d7
        cmp.w   #BUFS,d7
        blo     .tab
.done:  rts

; A4 = a tab → A0 = its label
tab_label:
        lea     BF_NAME(a4),a0
        cmp.b   #B_SERVER,BF_KIND(a4)
        bne.s   .named
        lea     txt_server_tab,a0
.named: rts

; Under the tabs: a channel's topic, the server and the nick, or who is talked with
draw_topic:
        lea     sbuf,a1
        move.b  BF_KIND(a5),d0
        cmp.b   #B_CHANNEL,d0
        beq.s   .channel
        cmp.b   #B_PERSON,d0
        beq.s   .person
        lea     keep+K_HOST,a0                  ; the server's tab: where, who, and how it goes
        bsr     copy_str
        lea     txt_dash,a0
        bsr     copy_str
        lea     keep+K_NICK,a0
        bsr     copy_str
        lea     txt_dash,a0
        bsr     copy_str
        lea     txt_st_off,a0
        tst.l   link
        beq.s   .state
        lea     txt_st_connecting,a0
        tst.w   registered
        beq.s   .state
        lea     txt_st_on,a0
.state: bsr     copy_str
        bra.s   .draw
.person:
        lea     txt_talking,a0
        bsr     copy_str
        lea     BF_NAME(a5),a0
        bsr     copy_str
        bra.s   .draw
.channel:
        lea     BF_TOPIC(a5),a0
        tst.b   (a0)
        bne.s   .topic
        lea     txt_no_topic,a0
.topic: bsr     copy_str
.draw:  lea     sbuf,a0
        moveq   #PAD,d1
        moveq   #TAB_H+1,d2
        moveq   #C_TABTEXT,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #TAB_H+TOPIC_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_BAR,d5
        rom     ROM_GFXFILL
        rts

; The lines of the tab shown (A5), from the foot up, each broken where the row ends
draw_lines:
        move.l  BF_SCROLL(a5),d5                ; rows still to skip (scrolled back)
        moveq   #0,d6
        move.w  rows,d6
        subq.l  #1,d6
        mulu.w  #LINE_H,d6
        add.l   #TAB_H+TOPIC_H+2,d6             ; the last row's top
        moveq   #0,d4
        move.w  rows,d4                         ; rows left to draw
        moveq   #0,d7
        move.w  BF_COUNT(a5),d7                 ; the line after the one looked at
.line:  tst.l   d4
        beq.s   .done
        subq.l  #1,d7
        bmi.s   .done
        move.l  d7,d0
        bsr     line_at                         ; → A0
        move.l  a0,a3
        bsr     letters
        bsr     rows_of                         ; → D0
        cmp.l   d0,d5
        blo.s   .shown
        sub.l   d0,d5                           ; all of it scrolled away below
        bra.s   .line
.shown: move.l  d0,d3
        subq.l  #1,d3
        sub.l   d5,d3                           ; its last row shown
        moveq   #0,d5
.row:   move.l  a3,a0
        moveq   #0,d0
        move.w  cols,d0
        mulu.w  d3,d0
        moveq   #K_NORMAL,d1
        bsr     skip_cols
        moveq   #PAD,d2
        movem.l d4-d5,-(sp)
        moveq   #0,d5
        move.w  cols,d5
        bsr     draw_row
        movem.l (sp)+,d4-d5
        sub.l   #LINE_H,d6
        subq.l  #1,d4
        beq.s   .done
        subq.l  #1,d3
        bpl.s   .row
        bra.s   .line
.done:  rts

; What is typed, at the foot after the tab's name: as much as fits, the cursor in it
draw_input:
        moveq   #0,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #IN_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_BAR,d5
        rom     ROM_GFXFILL
        lea     sbuf,a1                         ; its prompt: [#channel] or >
        move.b  #K_DIM,(a1)+
        cmp.b   #B_SERVER,BF_KIND(a5)
        beq.s   .plain
        move.b  #'[',(a1)+
        lea     BF_NAME(a5),a0
        bsr     copy_str
        move.b  #']',(a1)+
        move.b  #' ',(a1)+
        clr.b   (a1)
        bra.s   .prompt
.plain: move.b  #'>',(a1)+
        move.b  #' ',(a1)+
        clr.b   (a1)
.prompt:
        moveq   #0,d6
        move.w  win_h,d6
        sub.l   #IN_H-3,d6                      ; its top
        lea     sbuf,a0
        bsr     letters
        cmp.w   #24,d0                          ; (a long name: cut)
        bls.s   .short
        moveq   #24,d0
.short: move.l  d0,d7                           ; the prompt's letters
        moveq   #K_DIM,d1
        moveq   #PAD,d2
        move.l  d7,d5
        bsr     draw_row
        moveq   #0,d5
        move.w  cols,d5
        sub.l   d7,d5
        subq.l  #1,d5                           ; room for what is typed
        cmp.l   #4,d5
        bge.s   .room
        moveq   #4,d5
.room:  lea     inbuf,a0                        ; the cursor's letter
        moveq   #0,d0
        move.w  incur,d0
        lea     (a0,d0.l),a1
        bsr     count_letters                   ; → D0
        moveq   #0,d4                           ; the first shown
        cmp.l   d5,d0
        blo.s   .from
        move.l  d0,d4
        sub.l   d5,d4
        addq.l  #1,d4
.from:  move.l  d0,d3
        sub.l   d4,d3                           ; the cursor's column after the prompt
        lea     inbuf,a0
        move.l  d4,d0
        moveq   #K_NORMAL,d1
        bsr     skip_cols
        move.l  a0,a2                           ; (the first letter shown)
        move.l  d7,d2
        mulu.w  #CW,d2
        addq.l  #PAD,d2
        bsr     draw_row
        ; the cursor: a block in the window in front, a frame in one behind
        move.l  d7,d1
        add.l   d3,d1
        mulu.w  #CW,d1
        addq.l  #PAD,d1
        move.l  d6,d2
        subq.l  #1,d2
        moveq   #CW,d3
        moveq   #LINE_H,d4
        moveq   #C_CURSOR,d5
        tst.w   infront
        bne.s   .front
        rom     ROM_GFXFRAME
        rts
.front: rom     ROM_GFXFILL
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

; The text A0 drawn from x D2 on the row whose top is D6, D1 the colour's code it starts in: D5
; letters at most, each code (a byte below 32) changing the colour
draw_row:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  a0,a2
        move.l  d2,d7                           ; its left
        moveq   #0,d4                           ; the letters so far
        moveq   #0,d3
        move.b  d1,d3                           ; the colour's code
.seg:   lea     seg_buf,a1
        move.l  d4,d2                           ; where the part in one colour starts
.byte:  move.b  (a2),d0
        beq.s   .flush
        cmp.b   #31,d0
        bls.s   .flush
        move.b  d0,d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .take                           ; (a letter's later byte)
        cmp.l   d5,d4
        bhs.s   .flush
        addq.l  #1,d4
.take:  move.b  (a2)+,(a1)+
        bra.s   .byte
.flush: clr.b   (a1)
        cmp.l   #seg_buf,a1
        beq.s   .drawn
        movem.l d3-d4,-(sp)
        lea     seg_buf,a0
        move.l  d2,d1
        mulu.w  #CW,d1
        add.l   d7,d1
        move.l  d6,d2
        lea     colours,a1
        moveq   #0,d0
        move.b  (a1,d3.w),d0
        move.l  d0,d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d3-d4
.drawn: move.b  (a2),d0
        beq.s   .done
        cmp.b   #31,d0
        bhi.s   .done                           ; (the row full)
        moveq   #0,d3
        move.b  d0,d3
        addq.l  #1,a2
        bra.s   .seg
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; A0 moved on past D0 letters of its bytes, D1 the colour's code there (from D1's)
skip_cols:
        movem.l d0/d2,-(sp)
.next:  move.b  (a0),d2
        beq.s   .done
        cmp.b   #31,d2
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

; → D0: the letters of the text A0 (its colours' codes and a letter's later bytes not counted)
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        cmp.b   #31,d1
        bls.s   .byte
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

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

; D0 letters → D0: the rows they take (one at least)
rows_of:
        move.l  d1,-(sp)
        moveq   #0,d1
        move.w  cols,d1
        add.l   d1,d0
        subq.l  #1,d0
        divu.w  d1,d0
        and.l   #$FFFF,d0
        bne.s   .some
        moveq   #1,d0
.some:  move.l  (sp)+,d1
        rts

; The tab A5's scroll kept within its rows
clamp_scroll:
        movem.l d0-d2/a0,-(sp)
        tst.l   BF_SCROLL(a5)
        beq.s   .done
        bpl.s   .count
        clr.l   BF_SCROLL(a5)
        bra.s   .done
.count: moveq   #0,d2                           ; all its rows
        moveq   #0,d1
.line:  cmp.w   BF_COUNT(a5),d1
        bhs.s   .counted
        move.l  d1,d0
        bsr     line_at
        bsr     letters
        bsr     rows_of
        add.l   d0,d2
        addq.l  #1,d1
        bra.s   .line
.counted:
        moveq   #0,d0
        move.w  rows,d0
        sub.l   d0,d2                           ; the most it goes back
        bpl.s   .most
        moveq   #0,d2
.most:  cmp.l   BF_SCROLL(a5),d2
        bge.s   .done
        move.l  d2,BF_SCROLL(a5)
.done:  movem.l (sp)+,d0-d2/a0
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; What has come read, and drawn again if anything changed (D1 = 1: its window in front)
tick:   clr.w   dirty
        cmp.w   infront,d1
        beq.s   .same
        move.w  d1,infront
        move.w  #1,dirty
        tst.w   d1
        beq.s   .same
        move.l  curbuf,a0                       ; seen now
        clr.b   BF_ACT(a0)
.same:  bsr     poll
        tst.w   dirty
        beq     none
        bra     redraw

; The connection: made yet? What came, a line at a time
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
        lea     bufs,a5
        lea     txt_connected,a0
        bsr     note
.read:  moveq   #8,d7                           ; 32 KB a frame at most
.chunk: move.l  link,d1
        lea     rx_chunk,a0
        move.l  #RX_CHUNK,d2
        rom     ROM_READ
        tst.l   d0
        bmi     lost
        beq.s   .done
        move.l  d0,d6
        move.l  d0,d5                           ; (all it asked for: more may be waiting)
        lea     rx_chunk,a3
.byte:  move.b  (a3)+,d0
        cmp.b   #10,d0
        beq.s   .line
        cmp.b   #13,d0
        beq.s   .skip
        move.w  rx_len,d1
        cmp.w   #RX_MAX-2,d1
        bhs.s   .skip
        lea     rx_line,a0
        move.b  d0,(a0,d1.w)
        addq.w  #1,rx_len
.skip:  subq.l  #1,d6
        bne.s   .byte
        cmp.l   #RX_CHUNK,d5
        bne.s   .done
        subq.l  #1,d7
        bne.s   .chunk
.done:  rts
.line:  lea     rx_line,a0
        move.w  rx_len,d1
        clr.b   (a0,d1.w)
        clr.w   rx_len
        movem.l d5-d7/a3,-(sp)
        tst.w   d1
        beq.s   .empty
        bsr     handle_line
.empty: movem.l (sp)+,d5-d7/a3
        tst.l   link                            ; (closed by it)
        beq.s   .done
        bra.s   .skip

; The connection ended (D0 why): said in the server's tab, and closed
lost:   lea     txt_closed,a0
        cmp.l   #ERR_CLOSED,d0
        beq.s   .say
        lea     txt_noanswer,a0
        cmp.l   #ERR_NOT_FOUND,d0
        beq.s   .say
        lea     txt_cert,a0
        cmp.l   #ERR_ACCESS,d0
        beq.s   .say
        lea     txt_broke,a0
.say:   lea     bufs,a5
        bsr     note_red
        move.l  link,d1
        rom     ROM_CLOSE
        bra     unlinked

; ── The server's lines ──────────────────────────────────────────────────────

; The line A0 from the server: taken apart, and done as its command says
handle_line:
        bsr     parse
        move.l  m_cmd,a0
        bsr     numeric                         ; → D0, −1 if not
        bpl     on_numeric
        lea     handlers,a2
.find:  move.l  (a2)+,d0
        beq.s   .other
        move.l  d0,a1
        move.l  (a2)+,a3
        move.l  m_cmd,a0
        bsr     same_ci
        bne.s   .find
        jmp     (a3)
.other: lea     bufs,a5                         ; another: shown as it is, in the server's tab
        bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_code
        move.l  m_cmd,a0
        bsr     w_str
        moveq   #' ',d0
        bsr     w_char
        moveq   #0,d0
        bsr     w_params
        moveq   #0,d0
        bra     emit

; The line A0 (changed) taken apart: m_nick (who sent it), m_cmd, m_params (m_count)
parse:  movem.l d0-d1/a0-a1,-(sp)
        clr.l   m_prefix
        clr.b   m_nick
        clr.w   m_count
        cmp.b   #'@',(a0)                       ; IRCv3's tags: left out
        bne.s   .prefix
        bsr     cut_word
.prefix:
        cmp.b   #':',(a0)
        bne.s   .cmd
        addq.l  #1,a0
        move.l  a0,m_prefix
        lea     m_nick,a1
        moveq   #NAME_MAX-2,d1
.nick:  move.b  (a0)+,d0
        beq.s   .nicked
        cmp.b   #' ',d0
        beq.s   .nicked
        cmp.b   #'!',d0
        beq.s   .nicked
        move.b  d0,(a1)+
        subq.l  #1,d1
        bne.s   .nick
.nicked:
        clr.b   (a1)
        move.l  m_prefix,a0
        bsr     cut_word
.cmd:   move.l  a0,m_cmd
        bsr     cut_word
.param: tst.b   (a0)
        beq.s   .done
        cmp.w   #PARAMS_MAX,m_count
        bhs.s   .done
        moveq   #0,d0
        move.w  m_count,d0
        lea     m_params,a1
        addq.w  #1,m_count
        cmp.b   #':',(a0)
        bne.s   .middle
        addq.l  #1,a0                           ; the last: the rest of the line
        move.l  a0,(a1,d0.l*4)
        bra.s   .done
.middle:
        move.l  a0,(a1,d0.l*4)
        bsr     cut_word
        bra.s   .param
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Param D0 → A0 ("" if there is none)
param:  cmp.w   m_count,d0
        bhs.s   .none
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lea     m_params,a0
        move.l  (a0,d0.l*4),a0
        move.l  (sp)+,d0
        rts
.none:  lea     txt_empty,a0
        rts

; The word at A0 ended (a 0 over the space after it) → A0: the next one, past the spaces
cut_word:
.word:  move.b  (a0),d0
        beq.s   .done
        cmp.b   #' ',d0
        beq.s   .end
        addq.l  #1,a0
        bra.s   .word
.end:   clr.b   (a0)+
.space: cmp.b   #' ',(a0)
        bne.s   .done
        addq.l  #1,a0
        bra.s   .space
.done:  rts

; The command A0 → D0: its number if it is three digits, else −1
numeric:
        movem.l d1-d2/a0,-(sp)
        moveq   #0,d0
        moveq   #2,d1
.digit: cmp.b   #'0',(a0)
        blo.s   .not
        cmp.b   #'9',(a0)
        bhi.s   .not
        mulu.w  #10,d0
        moveq   #0,d2
        move.b  (a0)+,d2
        sub.b   #'0',d2
        add.l   d2,d0
        dbf     d1,.digit
        tst.b   (a0)
        beq.s   .done
.not:   moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/a0
        tst.l   d0
        rts

; PING: PONG with what it sent
on_ping:
        lea     txt_pong,a0
        bsr     tx_start
        moveq   #0,d0
        bsr     param
        bsr     tx_str
        bra     tx_send

; PRIVMSG: in the channel's tab, or the person's (a CTCP's ACTION as * nick, VERSION and PING answered)
on_privmsg:
        moveq   #1,d0
        bsr     param
        move.l  a0,a3                           ; the text
        moveq   #0,d0
        bsr     param
        move.l  a0,a4                           ; to whom
        cmp.b   #1,(a3)
        beq.s   .ctcp
        bsr     talk_tab                        ; → A5, D3
        bsr     mentions                        ; → D4: the line's colour, D3 raised
        bsr     w_start
        moveq   #'<',d0
        bsr     w_char
        lea     m_nick,a0
        bsr     w_nick
        moveq   #'>',d0
        bsr     w_char
        moveq   #' ',d0
        bsr     w_char
        move.l  d4,d0
        bsr     w_code
        move.l  a3,a0
        bsr     w_text
        move.l  d3,d0
        bra     emit
.ctcp:  addq.l  #1,a3
        move.l  a3,a0                           ; its closing ^A out
.end:   tst.b   (a0)+
        bne.s   .end
        cmp.b   #1,-2(a0)
        bne.s   .open
        clr.b   -2(a0)
.open:  move.l  a3,a0
        lea     txt_action,a1
        bsr     starts_ci
        beq.s   .action
        lea     txt_version,a1
        bsr     starts_ci
        beq.s   .version
        lea     txt_ping,a1
        bsr     starts_ci
        bne     .done
        lea     txt_notice,a0                   ; PING: what it sent back, as a NOTICE
        bsr     tx_start
        lea     m_nick,a0
        bsr     tx_str
        lea     txt_ctcp_open,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
        moveq   #1,d0
        bsr     tx_char
        bra     tx_send
.version:
        lea     txt_notice,a0
        bsr     tx_start
        lea     m_nick,a0
        bsr     tx_str
        lea     txt_ctcp_version,a0
        bsr     tx_str
        bra     tx_send
.action:
        addq.l  #7,a3                           ; ("ACTION ")
        bsr     talk_tab
        bsr     mentions
        bsr     w_start
        moveq   #'*',d0
        bsr     w_char
        moveq   #' ',d0
        bsr     w_char
        lea     m_nick,a0
        bsr     w_nick
        moveq   #' ',d0
        bsr     w_char
        move.l  d4,d0
        bsr     w_code
        move.l  a3,a0
        bsr     w_text
        move.l  d3,d0
        bra     emit
.done:  rts

; A4 = to whom a message is → A5: its tab (the channel's, or else the person's who sent it), D3:
; how new (1 talk, 2 to you)
talk_tab:
        move.l  a4,a0
        bsr     is_channel
        bne.s   .person
        move.l  a4,a1
        moveq   #B_CHANNEL,d1
        bsr     buf_get
        moveq   #1,d3
        rts
.person:
        lea     m_nick,a1
        moveq   #B_PERSON,d1
        bsr     buf_get
        moveq   #2,d3
        rts

; The text A3 names you? → D4 = the colour for it (K_YELLOW if it does, and D3 = 2), else K_NORMAL
mentions:
        moveq   #K_NORMAL,d4
        move.l  a3,a0
        lea     keep+K_NICK,a1
        bsr     contains_ci
        beq.s   .no
        moveq   #K_YELLOW,d4
        moveq   #2,d3
.no:    rts

; NOTICE: the server's in its tab, a channel's in the channel's, a person's in the tab shown
on_notice:
        moveq   #1,d0
        bsr     param
        move.l  a0,a3
        moveq   #0,d0
        bsr     param
        move.l  a0,a4
        lea     bufs,a5
        moveq   #0,d3
        bsr     from_person
        beq.s   .line
        move.l  a4,a0
        bsr     is_channel
        bne.s   .shown
        move.l  a4,a1
        bsr     buf_find
        bmi.s   .shown
        moveq   #1,d3
        bra.s   .line
.shown: move.l  curbuf,a5
.line:  bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_code
        moveq   #'-',d0
        bsr     w_char
        lea     m_nick,a0
        bsr     w_str
        moveq   #'-',d0
        bsr     w_char
        moveq   #' ',d0
        bsr     w_char
        move.l  a3,a0
        cmp.b   #1,(a0)
        bne.s   .text
        addq.l  #1,a0                           ; (a CTCP's answer)
.text:  bsr     w_text
        move.l  d3,d0
        bra     emit

; → Z clear if the line came from a person (nick!user@host), set if from a server
from_person:
        movem.l d0/a0,-(sp)
        move.l  m_prefix,a0
        cmp.l   #0,a0
        beq.s   .server
.byte:  move.b  (a0)+,d0
        beq.s   .server
        cmp.b   #'!',d0
        bne.s   .byte
        moveq   #1,d0                           ; (Z clear)
        bra.s   .done
.server:
        moveq   #0,d0
.done:  movem.l (sp)+,d0/a0
        rts

; JOIN: you, in a new tab shown now; someone else, among the channel's people
on_join:
        moveq   #0,d0
        bsr     param
        move.l  a0,a4
        lea     m_nick,a0
        bsr     is_me
        bne.s   .other
        move.l  a4,a1
        moveq   #B_CHANNEL,d1
        bsr     buf_get
        move.b  #1,BF_JOINED(a5)
        bsr     nl_clear
        clr.b   BF_TOPIC(a5)
        bsr     switch_to
        bsr     w_start
        moveq   #K_GREEN,d0
        bsr     w_code
        lea     txt_you_joined,a0
        bsr     w_str
        move.l  a4,a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
        bra     keep_chans
.other: move.l  a4,a1
        bsr     buf_find
        bmi.s   .none
        lea     m_nick,a1
        bsr     nl_add
        bsr     w_start
        moveq   #K_GREEN,d0
        bsr     w_code
        lea     txt_arrow_in,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        lea     txt_joined,a0
        bsr     w_str
        moveq   #0,d0
        bra     emit
.none:  rts

; PART: you left the channel (its tab stays), or someone did
on_part:
        moveq   #0,d0
        bsr     param
        move.l  a0,a1
        bsr     buf_find
        bmi.s   .none
        moveq   #1,d0
        bsr     param
        move.l  a0,a3                           ; why
        bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_code
        lea     txt_arrow_out,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     is_me
        bne.s   .other
        clr.b   BF_JOINED(a5)
        bsr     nl_clear
        lea     txt_you_left,a0
        bsr     w_str
        lea     BF_NAME(a5),a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
        bra     keep_chans
.other: lea     m_nick,a1
        bsr     nl_remove
        lea     m_nick,a0
        bsr     w_str
        lea     txt_left,a0
        bsr     w_str
        bsr     w_why
        moveq   #0,d0
        bra     emit
.none:  rts

; QUIT: in each tab of a channel they were in, and theirs
on_quit:
        moveq   #0,d0
        bsr     param
        move.l  a0,a3
        lea     bufs,a5
        moveq   #BUFS-1,d7
.tab:   lea     m_nick,a1
        cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne.s   .person
        bsr     nl_find
        beq.s   .next
        bsr     nl_remove
        bra.s   .say
.person:
        cmp.b   #B_PERSON,BF_KIND(a5)
        bne.s   .next
        lea     BF_NAME(a5),a0
        bsr     same_ci
        bne.s   .next
.say:   bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_code
        lea     txt_arrow_out,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        lea     txt_quit,a0
        bsr     w_str
        bsr     w_why
        moveq   #0,d0
        bsr     emit
.next:  lea     BF_SIZE(a5),a5
        dbf     d7,.tab
        rts

; NICK: a new name, among the people of each channel and on the person's tab; yours kept
on_nick:
        moveq   #0,d0
        bsr     param
        move.l  a0,a3                           ; the new name
        lea     m_nick,a0
        bsr     is_me
        bne.s   .others
        move.l  a3,a0
        lea     keep+K_NICK,a1
        moveq   #NICK_MAX,d1
        bsr     copy_n
        lea     bufs,a5
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_code
        lea     txt_now_you,a0
        bsr     w_str
        move.l  a3,a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
.others:
        lea     bufs,a5
        moveq   #BUFS-1,d7
.tab:   lea     m_nick,a1
        cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne.s   .person
        bsr     nl_find
        beq.s   .next
        bsr     nl_remove
        move.l  a3,a1
        bsr     nl_add
        bra.s   .say
.person:
        cmp.b   #B_PERSON,BF_KIND(a5)
        bne.s   .next
        lea     BF_NAME(a5),a0
        bsr     same_ci
        bne.s   .next
        move.l  a3,a0
        lea     BF_NAME(a5),a1
        moveq   #NAME_MAX-1,d1
        bsr     copy_n
.say:   bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_code
        lea     txt_dashes,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        lea     txt_known_as,a0
        bsr     w_str
        move.l  a3,a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
.next:  lea     BF_SIZE(a5),a5
        dbf     d7,.tab
        rts

; KICK: someone put out of a channel, you perhaps
on_kick:
        moveq   #0,d0
        bsr     param
        move.l  a0,a1
        bsr     buf_find
        bmi     .none
        moveq   #1,d0
        bsr     param
        move.l  a0,a4                           ; who
        moveq   #2,d0
        bsr     param
        move.l  a0,a3                           ; why
        bsr     w_start
        moveq   #K_RED,d0
        bsr     w_code
        lea     txt_arrow_out,a0
        bsr     w_str
        move.l  a4,a0
        bsr     is_me
        bne.s   .other
        clr.b   BF_JOINED(a5)
        bsr     nl_clear
        lea     txt_you_were,a0
        bsr     w_str
        bsr     .by
        moveq   #2,d0
        bsr     emit
        bra     keep_chans
.other: move.l  a4,a1
        bsr     nl_remove
        move.l  a4,a0
        bsr     w_str
        lea     txt_was,a0
        bsr     w_str
        bsr     .by
        moveq   #0,d0
        bra     emit
.by:    lea     txt_kicked,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        bra     w_why
.none:  rts

; TOPIC: a channel's new topic
on_topic:
        moveq   #0,d0
        bsr     param
        move.l  a0,a1
        bsr     buf_find
        bmi.s   .none
        moveq   #1,d0
        bsr     param
        move.l  a0,a3
        bsr     set_topic
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_code
        lea     txt_dashes,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        lea     txt_set_topic,a0
        bsr     w_str
        move.l  a3,a0
        bsr     w_text
        moveq   #0,d0
        bra     emit
.none:  rts

; MODE: in the channel's tab (or the server's, for yours)
on_mode:
        moveq   #0,d0
        bsr     param
        lea     bufs,a5
        move.l  a0,a1
        bsr     is_channel
        bne.s   .line
        bsr     buf_find
        bpl.s   .line
        lea     bufs,a5
.line:  bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_code
        lea     txt_dashes,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        lea     txt_sets_mode,a0
        bsr     w_str
        moveq   #1,d0
        bsr     w_params
        moveq   #0,d0
        bra     emit

; ERROR: the server's last word, before it closes the connection
on_error:
        lea     bufs,a5
        bsr     w_start
        moveq   #K_RED,d0
        bsr     w_code
        lea     txt_dashes,a0
        bsr     w_str
        moveq   #0,d0
        bsr     w_params
        moveq   #0,d0
        bra     emit

; INVITE: in the tab shown
on_invite:
        move.l  curbuf,a5
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_code
        lea     txt_dashes,a0
        bsr     w_str
        lea     m_nick,a0
        bsr     w_str
        lea     txt_invites,a0
        bsr     w_str
        moveq   #1,d0
        bsr     param
        bsr     w_str
        moveq   #2,d0
        bra     emit

; A number (D0): logged in, a channel's topic and people, a name taken, what went wrong; the rest
; shown in the server's tab
on_numeric:
        cmp.w   #1,d0
        beq     .welcome
        cmp.w   #332,d0
        beq     .topic
        cmp.w   #333,d0
        beq     .none
        cmp.w   #353,d0
        beq     .names
        cmp.w   #366,d0
        beq     .counted
        cmp.w   #433,d0
        beq     .taken
        cmp.w   #400,d0
        blo.s   .show
        cmp.w   #600,d0
        bhs.s   .show
.error: move.l  curbuf,a5                       ; what went wrong: red, in the tab shown
        bsr     w_start
        moveq   #K_RED,d0
        bsr     w_code
        moveq   #1,d0
        bsr     w_params
        moveq   #0,d0
        bra     emit
.show:  lea     bufs,a5
        bsr     w_start
        moveq   #1,d0
        bsr     w_params
        moveq   #0,d0
        bra     emit
.welcome:
        move.w  #1,registered                   ; logged in, under the name the server says
        moveq   #0,d0
        bsr     param
        lea     keep+K_NICK,a1
        moveq   #NICK_MAX,d1
        bsr     copy_n
        lea     bufs,a5
        bsr     w_start
        moveq   #K_BRIGHT,d0
        bsr     w_code
        moveq   #1,d0
        bsr     w_params
        moveq   #0,d0
        bsr     emit
        tst.b   keep+K_CHANS                    ; the channels it was in, joined again
        beq.s   .none
        lea     txt_join,a0
        bsr     tx_start
        lea     keep+K_CHANS,a0
        bsr     tx_str
        bra     tx_send
.topic: moveq   #1,d0
        bsr     param
        move.l  a0,a1
        bsr     buf_find
        bmi.s   .none
        moveq   #2,d0
        bsr     param
        move.l  a0,a3
        bsr     set_topic
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_code
        lea     txt_topic_is,a0
        bsr     w_str
        move.l  a3,a0
        bsr     w_text
        moveq   #0,d0
        bra     emit
.none:  rts
.names: moveq   #2,d0                           ; = #channel :@ada +bo cy …
        bsr     param
        move.l  a0,a1
        bsr     buf_find
        bmi.s   .none
        moveq   #3,d0
        bsr     param
        lea     word_buf,a1
        bsr     copy_str
        lea     word_buf,a0
.name:  tst.b   (a0)
        beq.s   .none
        move.l  a0,a1
        bsr     cut_word
        bsr     nl_add
        bra.s   .name
.counted:
        moveq   #1,d0
        bsr     param
        move.l  a0,a1
        bsr     buf_find
        bmi.s   .none
        bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_code
        lea     txt_dashes,a0
        bsr     w_str
        moveq   #0,d0
        move.w  BF_NNICKS(a5),d0
        bsr     w_num
        lea     txt_people_here,a0
        bsr     w_str
        moveq   #0,d0
        bra     emit
.taken: tst.w   registered                      ; the name taken: another tried, a _ after it
        bne     .error
        lea     keep+K_NICK,a0
        bsr     length
        cmp.l   #NICK_MAX-1,d0
        bhs     .error
        move.b  #'_',(a0,d0.l)
        clr.b   1(a0,d0.l)
        lea     bufs,a5
        lea     txt_taken,a0
        bsr     note
        lea     txt_nick,a0
        bsr     tx_start
        lea     keep+K_NICK,a0
        bsr     tx_str
        bra     tx_send

; The text A3 the topic of the tab A5 (its codes left out, cut to fit)
set_topic:
        movem.l d0/a0-a1,-(sp)
        bsr     w_start
        move.l  lbuf_text,a0                    ; (without its time)
        clr.b   (a0)
        move.l  a0,wptr
        move.l  a3,a0
        bsr     w_text
        move.l  lbuf_text,a0
        lea     BF_TOPIC(a5),a1
        move.l  #TOPIC_MAX-1,d1
        bsr     copy_n
        movem.l (sp)+,d0/a0-a1
        rts

; ── Lines written into a tab ────────────────────────────────────────────────

; A line begun in lbuf: its time (dim), then K_NORMAL
w_start:
        movem.l d0-d1/a0,-(sp)
        lea     lbuf,a0
        move.l  a0,wptr
        clr.b   (a0)
        moveq   #K_DIM,d0
        bsr     w_char
        clr.l   HOST+HOST_ARG0
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d1
        move.l  d1,d0
        swap    d0
        and.l   #$FF,d0
        bsr     w_two
        moveq   #':',d0
        bsr     w_char
        move.l  d1,d0
        lsr.l   #8,d0
        and.l   #$FF,d0
        bsr     w_two
        moveq   #' ',d0
        bsr     w_char
        move.l  wptr,lbuf_text                  ; (where its text starts)
        moveq   #K_NORMAL,d0
        bsr     w_char
        movem.l (sp)+,d0-d1/a0
        rts

; The byte D0 written (a colour's code, or a letter's byte), if there is room
w_code:
w_char: move.l  a0,-(sp)
        move.l  wptr,a0
        cmp.l   #lbuf+LINE_BYTES-2,a0
        bhs.s   .full
        move.b  d0,(a0)+
        clr.b   (a0)
        move.l  a0,wptr
.full:  move.l  (sp)+,a0
        rts

; The text A0 written as it is
w_str:  movem.l d0/a0,-(sp)
.next:  move.b  (a0)+,d0
        beq.s   .done
        bsr     w_char
        bra.s   .next
.done:  movem.l (sp)+,d0/a0
        rts

; Text from the net written: IRC's codes for colours and bold left out (mIRC's ^C and its digits
; too), a tab a space
w_text: movem.l d0-d1/a0,-(sp)
.next:  move.b  (a0)+,d0
        beq.s   .done
        cmp.b   #3,d0
        beq.s   .colour
        cmp.b   #9,d0
        bne.s   .letter
        moveq   #' ',d0
.letter:
        cmp.b   #32,d0
        blo.s   .next
        cmp.b   #127,d0
        beq.s   .next
        bsr     w_char
        bra.s   .next
.colour:
        bsr.s   .digits
        cmp.b   #',',(a0)
        bne.s   .next
        cmp.b   #'0',1(a0)
        blo.s   .next
        cmp.b   #'9',1(a0)
        bhi.s   .next
        addq.l  #1,a0
        bsr.s   .digits
        bra.s   .next
.digits:
        moveq   #1,d1
.dig:   cmp.b   #'0',(a0)
        blo.s   .dd
        cmp.b   #'9',(a0)
        bhi.s   .dd
        addq.l  #1,a0
        dbf     d1,.dig
.dd:    rts
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The nick A0 written in its colour (yours bright), then K_NORMAL
w_nick: movem.l d0/a0,-(sp)
        bsr     nick_colour
        bsr     w_char
        bsr     w_str
        moveq   #K_NORMAL,d0
        bsr     w_char
        movem.l (sp)+,d0/a0
        rts

; The nick A0 → D0: its colour's code, the same each time for the same name
nick_colour:
        movem.l d1/a0-a1,-(sp)
        lea     keep+K_NICK,a1
        bsr     same_ci
        bne.s   .other
        moveq   #K_BRIGHT,d0
        bra.s   .done
.other: moveq   #0,d0
.byte:  move.b  (a0)+,d1
        beq.s   .sum
        bsr     lower
        add.b   d1,d0
        add.b   d0,d0
        add.b   d1,d0
        bra.s   .byte
.sum:   and.l   #7,d0
        addq.l  #K_NICK0,d0
.done:  movem.l (sp)+,d1/a0-a1
        rts

; D0 (0–99) written as two digits
w_two:  movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        divu.w  #10,d0
        move.l  d0,d1
        add.b   #'0',d0
        bsr     w_char
        swap    d1
        move.b  d1,d0
        add.b   #'0',d0
        bsr     w_char
        movem.l (sp)+,d0-d1
        rts

; The number D0 written
w_num:  movem.l d0/a0-a1,-(sp)
        lea     num_buf,a1
        bsr     put_num
        lea     num_buf,a0
        bsr     w_str
        movem.l (sp)+,d0/a0-a1
        rts

; The params from D0 on written, a space between them
w_params:
        movem.l d0/a0,-(sp)
.next:  cmp.w   m_count,d0
        bhs.s   .done
        bsr     param
        bsr     w_text
        addq.w  #1,d0
        cmp.w   m_count,d0
        bhs.s   .done
        move.l  d0,-(sp)
        moveq   #' ',d0
        bsr     w_char
        move.l  (sp)+,d0
        bra.s   .next
.done:  movem.l (sp)+,d0/a0
        rts

; " (why)" written, if A3 has a text
w_why:  tst.b   (a3)
        beq.s   .none
        move.l  d0,-(sp)
        moveq   #' ',d0
        bsr     w_char
        moveq   #'(',d0
        bsr     w_char
        move.l  a3,a0
        bsr     w_text
        moveq   #')',d0
        bsr     w_char
        move.l  (sp)+,d0
.none:  rts

; lbuf's line kept in the tab A5, the oldest forgotten when there are LINES_MAX; D0 how new it is
; (0 nothing to mark, 1 talk, 2 to you: its tab marked if it is not the one seen, and a beep)
emit:   movem.l d0-d3/a0-a1,-(sp)
        move.l  d0,d3
        cmp.w   #LINES_MAX,BF_COUNT(a5)
        blo.s   .more
        addq.w  #1,BF_TOP(a5)
        cmp.w   #LINES_MAX,BF_TOP(a5)
        blo.s   .slot
        clr.w   BF_TOP(a5)
        bra.s   .slot
.more:  addq.w  #1,BF_COUNT(a5)
.slot:  moveq   #0,d0
        move.w  BF_COUNT(a5),d0
        subq.l  #1,d0
        bsr     line_at
        move.l  a0,a1
        lea     lbuf,a0
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        tst.l   BF_SCROLL(a5)                   ; scrolled back: what is shown stays
        beq.s   .seen
        lea     lbuf,a0
        bsr     letters
        bsr     rows_of
        add.l   d0,BF_SCROLL(a5)
.seen:  move.w  #1,dirty
        tst.l   d3
        beq.s   .done
        cmp.l   curbuf,a5
        bne.s   .mark
        tst.w   infront
        bne.s   .done
.mark:  cmp.b   BF_ACT(a5),d3
        bls.s   .same
        move.b  d3,BF_ACT(a5)
.same:  cmp.l   #2,d3
        bne.s   .done
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; Line D0 of the tab A5 (from its oldest, 0 on) → A0, its bytes
line_at:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        add.w   BF_TOP(a5),d0
        cmp.w   #LINES_MAX,d0
        blo.s   .in
        sub.w   #LINES_MAX,d0
.in:    mulu.w  #LINE_BYTES,d0
        move.l  BF_LINES(a5),a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; A line of its own in the tab A5: "-- " and the text A0, cyan (note_red: red)
note:   move.l  d0,-(sp)
        moveq   #K_CYAN,d0
        bra.s   noted
note_red:
        move.l  d0,-(sp)
        moveq   #K_RED,d0
noted:  bsr     w_start
        bsr     w_char
        move.l  a0,-(sp)
        lea     txt_dashes,a0
        bsr     w_str
        move.l  (sp)+,a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
        move.l  (sp)+,d0
        rts

; The lines A0 (each ending with 10, a 0 after the last) as notes in the tab A5
note_lines:
        movem.l d0/a0-a1,-(sp)
.line:  tst.b   (a0)
        beq.s   .done
        lea     word_buf,a1
.byte:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #10,d0
        beq.s   .end
        move.b  d0,(a1)+
        bra.s   .byte
.end:   clr.b   (a1)
        move.l  a0,-(sp)
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_char
        lea     word_buf,a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
        move.l  (sp)+,a0
        tst.b   -1(a0)
        bne.s   .line
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Tabs ────────────────────────────────────────────────────────────────────

; The tab named A1 → A5 and D0 (its number), or D0 = −1 (flags as D0)
buf_find:
        movem.l d1/a0,-(sp)
        lea     bufs,a5
        moveq   #0,d0
.tab:   cmp.b   #B_SERVER,BF_KIND(a5)
        bls.s   .next
        lea     BF_NAME(a5),a0
        bsr     same_ci
        beq.s   .done
.next:  lea     BF_SIZE(a5),a5
        addq.l  #1,d0
        cmp.l   #BUFS,d0
        blo.s   .tab
        moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0
        tst.l   d0
        rts

; The tab named A1, made of kind D1 if there is none → A5 (the server's, when there is no room)
buf_get:
        bsr     buf_find
        bpl.s   .done
        bsr     buf_make
        bpl.s   .done
        lea     bufs,a5
.done:  rts

; A new tab named A1, of kind D1 → A5, D0 its number (−1: no room)
buf_make:
        movem.l d1/a0-a1,-(sp)
        lea     bufs,a5
        moveq   #0,d0
.free:  tst.b   BF_KIND(a5)
        beq.s   .found
        lea     BF_SIZE(a5),a5
        addq.l  #1,d0
        cmp.l   #BUFS,d0
        blo.s   .free
        moveq   #-1,d0
        bra.s   .done
.found: move.b  d1,BF_KIND(a5)
        clr.b   BF_ACT(a5)
        clr.b   BF_JOINED(a5)
        clr.w   BF_TOP(a5)
        clr.w   BF_COUNT(a5)
        clr.l   BF_SCROLL(a5)
        clr.b   BF_TOPIC(a5)
        bsr     nl_clear
        move.l  a1,a0
        lea     BF_NAME(a5),a1
        moveq   #NAME_MAX-1,d1
        bsr     copy_n
.done:  movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The tab A5 shown
switch_to:
        move.l  d0,-(sp)
        move.l  a5,curbuf
        move.l  a5,d0
        sub.l   #bufs,d0
        divu.w  #BF_SIZE,d0
        move.w  d0,cur
        clr.b   BF_ACT(a5)
        move.w  #1,dirty
        move.l  (sp)+,d0
        rts

; The next tab (D0 = 1) or the one before (−1) shown
step_tab:
        moveq   #0,d1
        move.w  cur,d1
        moveq   #BUFS,d2
.try:   add.l   d0,d1
        bpl.s   .pos
        moveq   #BUFS-1,d1
.pos:   cmp.l   #BUFS,d1
        blo.s   .in
        moveq   #0,d1
.in:    move.l  d1,d3
        mulu.w  #BF_SIZE,d3
        lea     bufs,a5
        add.l   d3,a5
        tst.b   BF_KIND(a5)
        bne     switch_to
        subq.l  #1,d2
        bne.s   .try
        rts

; The channels joined kept (APP_KEEP), "#a,#b", to be joined again
keep_chans:
        movem.l d0-d1/a0-a2,-(sp)
        lea     keep+K_CHANS,a1
        lea     bufs,a2
        moveq   #BUFS-1,d1
.tab:   cmp.b   #B_CHANNEL,BF_KIND(a2)
        bne.s   .next
        tst.b   BF_JOINED(a2)
        beq.s   .next
        lea     BF_NAME(a2),a0
        bsr     length
        move.l  a1,d2
        sub.l   #keep+K_CHANS,d2
        add.l   d0,d2
        cmp.l   #CHANS_MAX-2,d2
        bhs.s   .next
        cmp.l   #keep+K_CHANS,a1
        beq.s   .first
        move.b  #',',(a1)+
.first: bsr     copy_str
.next:  lea     BF_SIZE(a2),a2
        dbf     d1,.tab
        clr.b   (a1)
        movem.l (sp)+,d0-d1/a0-a2
        rts

; ── A channel's people ──────────────────────────────────────────────────────
; Names one after the other, each ending with 0, an empty one after the last.

nl_clear:
        move.l  a0,-(sp)
        move.l  BF_NICKS(a5),a0
        clr.b   (a0)
        clr.w   BF_NNICKS(a5)
        move.l  (sp)+,a0
        rts

; The name A1 (a @, + … before it left out) among those of the tab A5? → A0 its entry, D0 = 1;
; else D0 = 0 (and flags as D0)
nl_find:
        movem.l d1/a1,-(sp)
        bsr     bare_name
        move.l  BF_NICKS(a5),a0
.entry: tst.b   (a0)
        beq.s   .no
        bsr     same_ci
        beq.s   .yes
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .entry
.no:    moveq   #0,d0
        bra.s   .done
.yes:   moveq   #1,d0
.done:  movem.l (sp)+,d1/a1
        tst.l   d0
        rts

; A1 past the marks a name has before it in NAMES (@ + % ~ & !)
bare_name:
.mark:  move.b  (a1),d0
        cmp.b   #'@',d0
        beq.s   .skip
        cmp.b   #'+',d0
        beq.s   .skip
        cmp.b   #'%',d0
        beq.s   .skip
        cmp.b   #'~',d0
        beq.s   .skip
        cmp.b   #'&',d0
        beq.s   .skip
        cmp.b   #'!',d0
        bne.s   .done
.skip:  addq.l  #1,a1
        bra.s   .mark
.done:  rts

; The name A1 among the tab A5's people (if it is not, and there is room)
nl_add: movem.l d0-d1/a0-a1,-(sp)
        bsr     nl_find
        bne.s   .done
        bsr     bare_name
        tst.b   (a1)
        beq.s   .done
        move.l  a0,d1                           ; (A0: the end, its empty entry)
        sub.l   BF_NICKS(a5),d1
        add.l   #NAME_MAX+2,d1
        cmp.l   #NICKS_BYTES,d1
        bhs.s   .done
        move.l  a1,-(sp)
        move.l  a0,a1
        move.l  (sp)+,a0
        moveq   #NAME_MAX-1,d1
        bsr     copy_n                          ; → A1 at its 0
        clr.b   1(a1)
        addq.w  #1,BF_NNICKS(a5)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The name A1 taken out of the tab A5's people
nl_remove:
        movem.l d0/a0-a1,-(sp)
        bsr     nl_find
        beq.s   .done
        move.l  a0,a1
.end:   tst.b   (a1)+                           ; A1: the entry after it
        bne.s   .end
.down:  tst.b   (a1)                            ; those after it moved down, to the empty one
        beq.s   .last
.copy:  move.b  (a1)+,(a0)+
        bne.s   .copy
        bra.s   .down
.last:  clr.b   (a0)
        subq.w  #1,BF_NNICKS(a5)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Connecting ──────────────────────────────────────────────────────────────

; A connection to the server kept (the one there was closed first); NICK and USER sent at once (the
; host sends them as soon as it is made)
connect:
        movem.l d0-d2/a0-a1/a5,-(sp)
        tst.l   link
        beq.s   .new
        lea     txt_q_change,a0
        bsr     quit_link
.new:   lea     url_buf,a1
        lea     txt_tls_url,a0
        tst.b   keep+K_TLS
        bne.s   .scheme
        lea     txt_tcp_url,a0
.scheme:
        bsr     copy_str
        lea     keep+K_HOST,a0
        bsr     copy_str
        move.b  #':',(a1)+
        moveq   #0,d0
        move.w  keep+K_PORT,d0
        bsr     put_num
        lea     url_buf,a0
        moveq   #0,d1
        rom     ROM_OPEN
        lea     bufs,a5
        tst.l   d0
        bmi     .fail
        move.l  d0,link
        move.w  #1,connecting
        clr.w   registered
        clr.w   rx_len
        move.b  #1,keep+K_ON
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_char
        lea     txt_connecting,a0
        bsr     w_str
        lea     keep+K_HOST,a0
        bsr     w_str
        lea     txt_port,a0
        bsr     w_str
        moveq   #0,d0
        move.w  keep+K_PORT,d0
        bsr     w_num
        lea     txt_plain,a0
        tst.b   keep+K_TLS
        beq.s   .how
        lea     txt_encrypted,a0
.how:   bsr     w_str
        moveq   #0,d0
        bsr     emit
        lea     txt_nick,a0
        bsr     tx_start
        lea     keep+K_NICK,a0
        bsr     tx_str
        bsr     tx_send
        lea     txt_user,a0
        bsr     tx_start
        lea     keep+K_NICK,a0
        bsr     tx_str
        lea     txt_user_rest,a0
        bsr     tx_str
        bsr     tx_send
        bra.s   .done
.fail:  lea     txt_nonet,a0
        cmp.l   #ERR_NO_NET,d0
        beq.s   .say
        lea     txt_badaddr,a0
.say:   bsr     note_red
        move.w  #1,dirty
.done:  movem.l (sp)+,d0-d2/a0-a1/a5
        rts

; QUIT sent with the reason A0, and the connection closed (CLOSE sends it first)
quit_link:
        move.l  a0,-(sp)
        lea     txt_quit_cmd,a0
        bsr     tx_start
        move.l  (sp)+,a0
        bsr     tx_str
        bsr     tx_send
        move.l  link,d1
        rom     ROM_CLOSE
unlinked:
        clr.l   link
        clr.w   connecting
        clr.w   registered
        move.w  #1,dirty
        lea     bufs,a0                         ; in no channel now
        moveq   #BUFS-1,d0
.tab:   clr.b   BF_JOINED(a0)
        lea     BF_SIZE(a0),a0
        dbf     d0,.tab
        rts

; ── Sending ─────────────────────────────────────────────────────────────────

; A line to send begun with the text A0
tx_start:
        move.l  #txbuf,txptr
; The text A0 after it
tx_str: movem.l d0/a0,-(sp)
.next:  move.b  (a0)+,d0
        beq.s   .done
        bsr     tx_char
        bra.s   .next
.done:  movem.l (sp)+,d0/a0
        rts

; The byte D0 after it (CR and LF as spaces: one line is one command)
tx_char:
        move.l  a0,-(sp)
        move.l  txptr,a0
        cmp.l   #txbuf+TX_MAX-3,a0
        bhs.s   .full
        cmp.b   #13,d0
        beq.s   .space
        cmp.b   #10,d0
        bne.s   .put
.space: moveq   #' ',d0
.put:   move.b  d0,(a0)+
        move.l  a0,txptr
.full:  move.l  (sp)+,a0
        rts

; The line sent, with its CR LF
tx_send:
        movem.l d0-d2/a0,-(sp)
        tst.l   link
        beq.s   .done
        move.l  txptr,a0
        move.b  #13,(a0)+
        move.b  #10,(a0)+
        move.l  a0,d2
        lea     txbuf,a0
        sub.l   a0,d2
        move.l  link,d1
        rom     ROM_WRITE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; ── Keys ────────────────────────────────────────────────────────────────────

key:    move.w  d3,d4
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

; Ctrl: N and P the next tab and the one before, U takes out what is before the cursor, A and E
; go to the line's start and end, L clears the tab, V pastes
ctrl_key:
        cmp.w   #KEY_N,d0
        beq     next_tab
        cmp.w   #KEY_P,d0
        beq     prev_tab
        cmp.w   #KEY_U,d0
        beq     kill_start
        cmp.w   #KEY_A,d0
        beq     home
        cmp.w   #KEY_E,d0
        beq     end_key
        cmp.w   #KEY_L,d0
        beq     clear_tab
        cmp.w   #KEY_V,d0
        beq     paste
        bra     none

cmd_key:
        cmp.w   #KEY_V,d0
        beq     paste
        bra     none

next_tab:
        moveq   #1,d0
        bsr     step_tab
        bra     redraw
prev_tab:
        moveq   #-1,d0
        bsr     step_tab
        bra     redraw

back:   tst.w   incur
        beq     none
        bsr     prev_letter                     ; → D0
        moveq   #0,d1
        move.w  incur,d1
        sub.l   d0,d1
        bsr     delete_bytes
        move.w  d0,incur
        bra     redraw

del:    move.w  incur,d0
        cmp.w   inlen,d0
        bhs     none
        bsr     next_letter                     ; → D0, its end
        move.l  d0,d1
        moveq   #0,d0
        move.w  incur,d0
        sub.l   d0,d1
        bsr     delete_bytes
        bra     redraw

left:   tst.w   incur
        beq     none
        bsr     prev_letter
        move.w  d0,incur
        bra     redraw

right:  move.w  incur,d0
        cmp.w   inlen,d0
        bhs     none
        bsr     next_letter
        move.w  d0,incur
        bra     redraw

home:   clr.w   incur
        bra     redraw

end_key:
        move.w  inlen,incur
        bra     redraw

esc_key:
        bsr     clear_input
        bra     redraw

kill_start:
        moveq   #0,d0
        moveq   #0,d1
        move.w  incur,d1
        bsr     delete_bytes
        clr.w   incur
        bra     redraw

; The wheel (D1 steps, > 0 down) and the pages: the tab shown scrolled back or on
wheel:  move.l  curbuf,a5
        muls.w  #3,d1
        sub.l   d1,BF_SCROLL(a5)
        bsr     clamp_scroll
        bra     redraw

page_up:
        move.l  curbuf,a5
        moveq   #0,d0
        move.w  rows,d0
        subq.l  #1,d0
        add.l   d0,BF_SCROLL(a5)
        bsr     clamp_scroll
        bra     redraw

page_down:
        move.l  curbuf,a5
        moveq   #0,d0
        move.w  rows,d0
        subq.l  #1,d0
        sub.l   d0,BF_SCROLL(a5)
        bsr     clamp_scroll
        bra     redraw

; Cmd+V: the clipboard's first line typed
paste:  move.l  #clip_buf,HOST+HOST_ARG0
        move.l  #INPUT_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     none
        cmp.l   #INPUT_MAX-1,d0
        bls.s   .fits
        move.l  #INPUT_MAX-1,d0
.fits:  lea     clip_buf,a0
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
        lea     clip_buf,a0
        bsr     insert_text
        bra     redraw

; Tab: the name being typed completed, from the people in the channel shown (": " after it at the
; line's start)
complete:
        move.l  curbuf,a5
        moveq   #0,d0
        move.w  incur,d0
        lea     inbuf,a0
        lea     (a0,d0.l),a1                    ; the cursor
        move.l  a1,a2
.back:  cmp.l   a0,a2                           ; the word's start
        bls.s   .start
        cmp.b   #' ',-1(a2)
        beq.s   .start
        subq.l  #1,a2
        bra.s   .back
.start: move.l  a1,d1
        sub.l   a2,d1                           ; its bytes
        beq     none
        move.l  BF_NICKS(a5),a0
.entry: tst.b   (a0)
        beq     none
        bsr     starts_with_n                   ; A0 starts with D1 bytes of A2?
        beq.s   .found
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .entry
.found: move.l  a0,a3
        move.l  a2,d0
        lea     inbuf,a1
        sub.l   a1,d0                           ; the word's start, as a byte
        move.w  d0,incur
        bsr     delete_bytes                    ; (D1 bytes from D0)
        move.l  a3,a0
        bsr     insert_text
        lea     txt_colon,a0
        tst.w   incur
        beq.s   .first
        move.l  a3,a0
        bsr     length
        cmp.w   incur,d0
        beq.s   .first
        lea     txt_space,a0
        bra.s   .after
.first: lea     txt_colon,a0
.after: bsr     insert_text
        bra     redraw

; Pressed: a tab clicked is shown
press:  cmp.l   #TAB_H,d2
        bhs     none
        lea     tab_x,a0
        lea     tab_w,a1
        moveq   #0,d0
.tab:   moveq   #0,d3
        move.w  (a1,d0.w*2),d3
        beq.s   .next
        moveq   #0,d4
        move.w  (a0,d0.w*2),d4
        cmp.l   d4,d1
        blo.s   .next
        add.l   d3,d4
        cmp.l   d4,d1
        bhs.s   .next
        move.l  d0,d1
        mulu.w  #BF_SIZE,d1
        lea     bufs,a5
        add.l   d1,a5
        bsr     switch_to
        bra     redraw
.next:  addq.w  #1,d0
        cmp.w   #BUFS,d0
        blo.s   .tab
        bra     none

menu_chosen:
        move.l  curbuf,a5
        cmp.w   #M_IRCNET,d1
        beq.s   .ircnet
        cmp.w   #M_LIBERA,d1
        beq.s   .libera
        cmp.w   #M_QUIT,d1
        beq.s   .quit
        cmp.w   #M_CLOSE,d1
        beq.s   .close
        cmp.w   #M_CLEAR,d1
        beq     clear_tab
        cmp.w   #M_HELP,d1
        beq.s   .help
        cmp.w   #M_NEXT,d1
        beq     next_tab
        cmp.w   #M_PREV,d1
        beq     prev_tab
        bra     none
.ircnet:
        lea     txt_ircnet,a0
        lea     keep+K_HOST,a1
        bsr     copy_str
        move.w  #6667,keep+K_PORT
        clr.b   keep+K_TLS
        bsr     connect
        bra     redraw
.libera:
        lea     txt_libera,a0
        lea     keep+K_HOST,a1
        bsr     copy_str
        move.w  #6697,keep+K_PORT
        move.b  #1,keep+K_TLS
        bsr     connect
        bra     redraw
.quit:  lea     txt_empty,a0
        bsr     cmd_quit
        bra     redraw
.close: lea     txt_empty,a0
        bsr     cmd_close
        bra     redraw
.help:  bsr     cmd_help
        bra     redraw

clear_tab:
        move.l  curbuf,a5
        clr.w   BF_COUNT(a5)
        clr.w   BF_TOP(a5)
        clr.l   BF_SCROLL(a5)
        bra     redraw

; ── What is typed ───────────────────────────────────────────────────────────

; Return: a command (a / first), or else said in the tab shown
enter:  tst.w   inlen
        beq     none
        bsr     hist_add
        lea     inbuf,a0
        lea     cmd_line,a1
        bsr     copy_str
        bsr     clear_input
        move.l  curbuf,a5
        clr.l   BF_SCROLL(a5)
        lea     cmd_line,a0
        cmp.b   #'/',(a0)
        bne.s   .say
        cmp.b   #'/',1(a0)
        beq.s   .slash                          ; (// a line that starts with /)
        bsr     command
        bra     redraw
.slash: addq.l  #1,a0
.say:   bsr     say
        bra     redraw

; The text A0 said in the tab shown (A5)
say:    cmp.b   #B_SERVER,BF_KIND(a5)
        beq.s   .server
        tst.l   link
        beq     not_connected
        move.l  a0,a3
        lea     BF_NAME(a5),a4
        bra     send_msg
.server:
        lea     txt_join_first,a0
        bra     note

; PRIVMSG to A4 of the text A3, and shown as yours in the tab A5
send_msg:
        lea     txt_privmsg,a0
        bsr     tx_start
        move.l  a4,a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
        bsr     tx_send
        bsr     w_start
        moveq   #'<',d0
        bsr     w_char
        lea     keep+K_NICK,a0
        bsr     w_nick
        moveq   #'>',d0
        bsr     w_char
        moveq   #' ',d0
        bsr     w_char
        move.l  a3,a0
        bsr     w_text
        moveq   #0,d0
        bra     emit

not_connected:
        lea     txt_not_connected,a0
        bra     note_red

; "/word rest": its routine, with A0 = the rest; another word is sent to the server as it is
command:
        addq.l  #1,a0
        move.l  a0,a2                           ; the word
        bsr     cut_word
        move.l  a0,a3                           ; the rest
        lea     commands,a4
.find:  move.l  (a4)+,d0
        beq.s   .raw
        move.l  d0,a1
        move.l  (a4)+,a6
        move.l  a2,a0
        bsr     same_ci
        bne.s   .find
        move.l  curbuf,a5
        move.l  a3,a0
        jmp     (a6)
.raw:   move.l  curbuf,a5
        tst.l   link
        beq     not_connected
        move.l  a2,a0
        bsr     upper
        bsr     tx_start
        tst.b   (a3)
        beq.s   .send
        moveq   #' ',d0
        bsr     tx_char
        move.l  a3,a0
        bsr     tx_str
.send:  bra     tx_send

; /server host [port]: a port with + before it encrypted, without it not; none, 6697 encrypted.
; host:port as well. No host: the last again
cmd_server:
        tst.b   (a0)
        beq     connect
        lea     keep+K_HOST,a1
        moveq   #HOST_MAX-1,d1
.host:  move.b  (a0),d0
        beq.s   .hosted
        cmp.b   #' ',d0
        beq.s   .hosted
        cmp.b   #':',d0
        beq.s   .hosted
        move.b  d0,(a1)+
        addq.l  #1,a0
        subq.l  #1,d1
        bne.s   .host
.hosted:
        clr.b   (a1)
.gap:   move.b  (a0),d0
        cmp.b   #' ',d0
        beq.s   .next
        cmp.b   #':',d0
        bne.s   .port
.next:  addq.l  #1,a0
        bra.s   .gap
.port:  move.w  #6697,keep+K_PORT
        move.b  #1,keep+K_TLS
        tst.b   (a0)
        beq     connect
        clr.b   keep+K_TLS
        cmp.b   #'+',(a0)
        bne.s   .number
        move.b  #1,keep+K_TLS
        addq.l  #1,a0
.number:
        bsr     get_num
        tst.l   d0
        beq     connect
        move.w  d0,keep+K_PORT
        cmp.w   #6697,d0                        ; (6697 is encrypted, + or not)
        bne     connect
        move.b  #1,keep+K_TLS
        bra     connect

; /nick name
cmd_nick:
        tst.b   (a0)
        bne.s   .name
        lea     txt_you_are,a0
        bsr     w_start_note
        lea     keep+K_NICK,a0
        bsr     w_str
        moveq   #0,d0
        bra     emit
.name:  move.l  a0,a3
        bsr     cut_word
        tst.l   link
        beq.s   .now
        lea     txt_nick,a0
        bsr     tx_start
        move.l  a3,a0
        bsr     tx_str
        bsr     tx_send
        tst.w   registered                      ; logged in: the server's NICK says when
        bne.s   .done
.now:   move.l  a3,a0
        lea     keep+K_NICK,a1
        moveq   #NICK_MAX,d1
        bsr     copy_n
        lea     txt_known_now,a0
        bsr     w_start_note
        lea     keep+K_NICK,a0
        bsr     w_str
        moveq   #0,d0
        bsr     emit
.done:  rts

; A note begun: "-- " and the text A0, cyan
w_start_note:
        move.l  a0,-(sp)
        bsr     w_start
        moveq   #K_CYAN,d0
        bsr     w_char
        lea     txt_dashes,a0
        bsr     w_str
        move.l  (sp)+,a0
        bra     w_str

; /join #channel[,#other] [key]: a # before a name without one; before logging in, kept to be
; joined then
cmd_join:
        tst.b   (a0)
        beq     .none
        tst.l   link
        beq     not_connected
        move.l  a0,a3
        lea     word_buf,a1
        bsr     is_channel
        beq.s   .named
        move.b  #'#',(a1)+
.named: bsr     copy_str
        tst.w   registered
        bne.s   .send
        lea     word_buf,a0                     ; (its key left out)
        bsr     cut_word
        lea     word_buf,a0
        bsr     length
        move.l  d0,d1
        lea     keep+K_CHANS,a0
        bsr     length
        add.l   d0,d1
        cmp.l   #CHANS_MAX-1,d1
        bhs.s   .none
        lea     keep+K_CHANS,a1
        tst.b   (a1)
        beq.s   .first
        add.l   d0,a1
        move.b  #',',(a1)+
.first: lea     word_buf,a0
        bsr     copy_str
        lea     txt_join_later,a0
        bra     note
.send:  lea     txt_join,a0
        bsr     tx_start
        lea     word_buf,a0
        bsr     tx_str
        bra     tx_send
.none:  rts

; /part [#channel] [why]: the channel shown, if none is named
cmd_part:
        tst.l   link
        beq     not_connected
        move.l  a0,a3
        bsr     is_channel
        bne.s   .shown
        move.l  a0,a4
        bsr     cut_word
        move.l  a0,a3
        bra.s   .send
.shown: cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne     not_channel
        lea     BF_NAME(a5),a4
.send:  lea     txt_part,a0
        bsr     tx_start
        move.l  a4,a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        tst.b   (a0)
        bne.s   .why
        lea     txt_q_part,a0
.why:   bsr     tx_str
        bra     tx_send

not_channel:
        lea     txt_not_channel,a0
        bra     note_red

; /msg nick text: in their tab if there is one, else shown in this one as -> nick
cmd_msg:
        tst.l   link
        beq     not_connected
        move.l  a0,a4
        bsr     cut_word
        move.l  a0,a3
        tst.b   (a4)
        beq.s   .none
        tst.b   (a3)
        beq.s   .none
        move.l  a4,a1
        bsr     buf_find
        bpl     send_msg
        move.l  curbuf,a5
        lea     txt_privmsg,a0
        bsr     tx_start
        move.l  a4,a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
        bsr     tx_send
        bsr     w_start
        moveq   #K_DIM,d0
        bsr     w_char
        lea     txt_to,a0
        bsr     w_str
        move.l  a4,a0
        bsr     w_nick
        moveq   #' ',d0
        bsr     w_char
        move.l  a3,a0
        bsr     w_text
        moveq   #0,d0
        bra     emit
.none:  rts

; /query nick [text]: a tab for them, shown
cmd_query:
        move.l  a0,a4
        bsr     cut_word
        move.l  a0,a3
        tst.b   (a4)
        beq.s   .none
        move.l  a4,a0
        bsr     is_channel
        beq.s   .none
        move.l  a4,a1
        moveq   #B_PERSON,d1
        bsr     buf_get
        bsr     switch_to
        tst.b   (a3)
        beq.s   .none
        tst.l   link
        beq     not_connected
        lea     BF_NAME(a5),a4
        bra     send_msg
.none:  rts

; /me does something
cmd_me: cmp.b   #B_SERVER,BF_KIND(a5)
        beq     not_channel
        tst.l   link
        beq     not_connected
        move.l  a0,a3
        lea     txt_privmsg,a0
        bsr     tx_start
        lea     BF_NAME(a5),a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        lea     txt_ctcp_action,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
        moveq   #1,d0
        bsr     tx_char
        bsr     tx_send
        bsr     w_start
        moveq   #'*',d0
        bsr     w_char
        moveq   #' ',d0
        bsr     w_char
        lea     keep+K_NICK,a0
        bsr     w_nick
        moveq   #' ',d0
        bsr     w_char
        move.l  a3,a0
        bsr     w_text
        moveq   #0,d0
        bra     emit

; /notice nick text
cmd_notice:
        tst.l   link
        beq     not_connected
        move.l  a0,a4
        bsr     cut_word
        move.l  a0,a3
        lea     txt_notice,a0
        bsr     tx_start
        move.l  a4,a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
        bra     tx_send

; /topic [text]: the channel's topic shown, or a new one set
cmd_topic:
        cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne     not_channel
        tst.b   (a0)
        bne.s   .set
        lea     txt_topic_is,a0
        bsr     w_start_note
        lea     BF_TOPIC(a5),a0
        bsr     w_str
        moveq   #0,d0
        bra     emit
.set:   tst.l   link
        beq     not_connected
        move.l  a0,a3
        lea     txt_topic,a0
        bsr     tx_start
        lea     BF_NAME(a5),a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
        bra     tx_send

; /names: the channel's people
cmd_names:
        cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne     not_channel
        lea     txt_people,a0
        bsr     w_start_note
        moveq   #0,d0
        move.w  BF_NNICKS(a5),d0
        bsr     w_num
        lea     txt_colon,a0
        bsr     w_str
        move.l  BF_NICKS(a5),a0
.name:  tst.b   (a0)
        beq.s   .done
        bsr     w_nick
        moveq   #' ',d0
        bsr     w_char
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .name
.done:  moveq   #0,d0
        bra     emit

; /away [text]: away with it, or back without
cmd_away:
        tst.l   link
        beq     not_connected
        move.l  a0,a3
        lea     txt_away,a0
        bsr     tx_start
        tst.b   (a3)
        beq.s   .send
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
.send:  bra     tx_send

; /kick nick [why]: out of the channel shown
cmd_kick:
        cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne     not_channel
        tst.l   link
        beq     not_connected
        move.l  a0,a4
        bsr     cut_word
        move.l  a0,a3
        lea     txt_kick,a0
        bsr     tx_start
        lea     BF_NAME(a5),a0
        bsr     tx_str
        moveq   #' ',d0
        bsr     tx_char
        move.l  a4,a0
        bsr     tx_str
        tst.b   (a3)
        beq.s   .send
        lea     txt_space_colon,a0
        bsr     tx_str
        move.l  a3,a0
        bsr     tx_str
.send:  bra     tx_send

; /quit [why]: QUIT, and not connected again when NovaOS starts again
cmd_quit:
        clr.b   keep+K_ON
        tst.l   link
        beq     not_connected
        tst.b   (a0)
        bne.s   .why
        lea     txt_q_bye,a0
.why:   bsr     quit_link
        lea     bufs,a5
        lea     txt_disconnected,a0
        bra     note

; /close: the tab shown closed (a channel's left); the server's stays
cmd_close:
        move.l  curbuf,a5
        cmp.b   #B_SERVER,BF_KIND(a5)
        beq.s   .stays
        cmp.b   #B_CHANNEL,BF_KIND(a5)
        bne.s   .shut
        tst.b   BF_JOINED(a5)
        beq.s   .shut
        lea     txt_part,a0
        bsr     tx_start
        lea     BF_NAME(a5),a0
        bsr     tx_str
        lea     txt_space_colon,a0
        bsr     tx_str
        lea     txt_q_part,a0
        bsr     tx_str
        bsr     tx_send
        clr.b   BF_JOINED(a5)
        bsr     keep_chans
.shut:  clr.b   BF_KIND(a5)
        moveq   #-1,d0
        bra     step_tab
.stays: lea     txt_server_stays,a0
        bra     note

; /clear
cmd_clear:
        clr.w   BF_COUNT(a5)
        clr.w   BF_TOP(a5)
        clr.l   BF_SCROLL(a5)
        rts

; /quote line: sent as it is
cmd_quote:
        tst.l   link
        beq     not_connected
        bsr     tx_start
        bra     tx_send

; /help
cmd_help:
        move.l  curbuf,a5
        lea     txt_help,a0
        bra     note_lines

; ── Lines typed before ──────────────────────────────────────────────────────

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

; The text A0 put in at the cursor (nothing if there is no room)
insert_text:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        bsr     length
        tst.l   d0
        beq.s   .done
        moveq   #0,d1
        move.w  inlen,d1
        add.l   d0,d1
        cmp.l   #INPUT_MAX-1,d1
        bhi.s   .done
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
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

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

; The line typed kept (not the last again); the oldest forgotten
hist_add:
        movem.l d0-d1/a0-a1,-(sp)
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
        beq     none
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
        bra     redraw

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
        bra     redraw

; ── Texts ───────────────────────────────────────────────────────────────────

; Z set if the texts A0 and A1 are the same, small and capital letters alike
same_ci:
        movem.l d0-d1/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d1
        bsr     lower
        move.b  d1,d0
        move.b  (a1)+,d1
        bsr     lower
        cmp.b   d1,d0
        bne.s   .done
        tst.b   d0
        bne.s   .cmp
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Z set if the text A0 starts with A1, small and capital letters alike
starts_ci:
        movem.l d0-d1/a0-a1,-(sp)
.cmp:   move.b  (a1)+,d1
        beq.s   .done                           ; (Z set)
        bsr     lower
        move.b  d1,d0
        move.b  (a0)+,d1
        bsr     lower
        cmp.b   d1,d0
        beq.s   .cmp
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Z set if the name A0 starts with the D1 bytes at A2, small and capital letters alike
starts_with_n:
        movem.l d0-d2/a0/a2,-(sp)
        move.l  d1,d2
.cmp:   subq.l  #1,d2
        bmi.s   .yes
        move.b  (a2)+,d1
        bsr     lower
        move.b  d1,d0
        move.b  (a0)+,d1
        beq.s   .no
        bsr     lower
        cmp.b   d1,d0
        beq.s   .cmp
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d2/a0/a2
        rts

; → D0 = 1 if the text A0 has the word A1 in it (small and capital letters alike), else 0
contains_ci:
        movem.l a0,-(sp)
.at:    tst.b   (a0)
        beq.s   .no
        bsr     starts_ci
        beq.s   .yes
        addq.l  #1,a0
        bra.s   .at
.no:    moveq   #0,d0
        bra.s   .done
.yes:   moveq   #1,d0
.done:  movem.l (sp)+,a0
        tst.l   d0
        rts

; Z set if the name A0 is yours
is_me:  move.l  a1,-(sp)
        lea     keep+K_NICK,a1
        bsr     same_ci
        movem.l (sp)+,a1                        ; (Z kept)
        rts

; Z set if the name A0 is a channel's (# & + !)
is_channel:
        cmp.b   #'#',(a0)
        beq.s   .yes
        cmp.b   #'&',(a0)
        beq.s   .yes
        cmp.b   #'+',(a0)
        beq.s   .yes
        cmp.b   #'!',(a0)
.yes:   rts

; D1 made a small letter (A–Z, and [ ] \ ~ as IRC has them)
lower:  cmp.b   #'A',d1
        blo.s   .done
        cmp.b   #'^',d1
        bhi.s   .done
        add.b   #32,d1
.done:  rts

; The text A0 made capitals, in place
upper:  movem.l d0/a0,-(sp)
.next:  move.b  (a0),d0
        beq.s   .done
        cmp.b   #'a',d0
        blo.s   .on
        cmp.b   #'z',d0
        bhi.s   .on
        sub.b   #32,(a0)
.on:    addq.l  #1,a0
        bra.s   .next
.done:  movem.l (sp)+,d0/a0
        rts

; The text A0 copied to A1, A1 at its 0 after
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

; As much of A0 as fits D1 bytes copied to A1 (its 0 after), A1 at its 0
copy_n: movem.l d1/a0,-(sp)
.byte:  subq.l  #1,d1
        bmi.s   .end
        move.b  (a0)+,(a1)+
        bne.s   .byte
        subq.l  #1,a1
        bra.s   .done
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d1/a0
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

; The number D0 written at A1 (its 0 after), A1 at its 0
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

; The digits at A0 → D0, A0 after them
get_num:
        move.l  d1,-(sp)
        moveq   #0,d0
.digit: moveq   #0,d1
        move.b  (a0),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .done
        mulu.w  #10,d0
        add.l   d1,d0
        addq.l  #1,a0
        bra.s   .digit
.done:  move.l  (sp)+,d1
        rts

; A short sound: something said to you
beep:   movem.l d0/a0,-(sp)
        lea     AUD+(31*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  #76<<16,AUD_PITCH(a0)
        move.l  #24<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #140<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #60<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

        data

; The server's commands and their routines
handlers:
        dc.l    txt_h_ping,on_ping
        dc.l    txt_h_privmsg,on_privmsg
        dc.l    txt_h_notice,on_notice
        dc.l    txt_h_join,on_join
        dc.l    txt_h_part,on_part
        dc.l    txt_h_quit,on_quit
        dc.l    txt_h_nick,on_nick
        dc.l    txt_h_kick,on_kick
        dc.l    txt_h_topic,on_topic
        dc.l    txt_h_mode,on_mode
        dc.l    txt_h_error,on_error
        dc.l    txt_h_invite,on_invite
        dc.l    0

; The commands typed and their routines
commands:
        dc.l    txt_c_server,cmd_server
        dc.l    txt_c_connect,cmd_server
        dc.l    txt_c_nick,cmd_nick
        dc.l    txt_c_join,cmd_join
        dc.l    txt_c_j,cmd_join
        dc.l    txt_c_part,cmd_part
        dc.l    txt_c_leave,cmd_part
        dc.l    txt_c_msg,cmd_msg
        dc.l    txt_c_query,cmd_query
        dc.l    txt_c_me,cmd_me
        dc.l    txt_c_notice,cmd_notice
        dc.l    txt_c_topic,cmd_topic
        dc.l    txt_c_names,cmd_names
        dc.l    txt_c_away,cmd_away
        dc.l    txt_c_kick,cmd_kick
        dc.l    txt_c_quit,cmd_quit
        dc.l    txt_c_disconnect,cmd_quit
        dc.l    txt_c_close,cmd_close
        dc.l    txt_c_clear,cmd_clear
        dc.l    txt_c_quote,cmd_quote
        dc.l    txt_c_raw,cmd_quote
        dc.l    txt_c_help,cmd_help
        dc.l    0

; Its menu, in the menu bar while its window is in front
menu:   dc.l    txt_menu
        dc.w    M_IRCNET
        dc.l    txt_m_ircnet
        dc.w    M_LIBERA
        dc.l    txt_m_libera
        dc.w    M_QUIT
        dc.l    txt_m_quit
        dc.w    0
        dc.l    0
        dc.w    M_NEXT
        dc.l    txt_m_next
        dc.w    M_PREV
        dc.l    txt_m_prev
        dc.w    M_CLOSE
        dc.l    txt_m_close
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    0
        dc.l    0
        dc.w    M_HELP
        dc.l    txt_m_help
        dc.w    -1

; The colours' codes (K_…) → NovaOS's palette: silver, white (as they are in every look), its dim
; text, green, red, yellow, a cyan; the nicks' from its colour cube (76 + r·30 + g·5 + b): orange,
; pink, a blue, lime, violet, teal, gold, salmon
colours:
        dc.b    67,67,255,8,24,19,36,130
        dc.b    241,240,155,192,210,129,247,243
        even

title:          dc.b    "IRC",0
txt_menu:       dc.b    "IRC",0
txt_m_ircnet:   dc.b    "Connect to IRCnet",0
txt_m_libera:   dc.b    "Connect to Libera.Chat",0
txt_m_quit:     dc.b    "Disconnect",0
txt_m_next:     dc.b    "Next Tab",9,"Ctrl+N",0
txt_m_prev:     dc.b    "Previous Tab",9,"Ctrl+P",0
txt_m_close:    dc.b    "Close Tab",0
txt_m_clear:    dc.b    "Clear Tab",9,"Ctrl+L",0
txt_m_help:     dc.b    "Commands",0

txt_h_ping:     dc.b    "PING",0
txt_h_privmsg:  dc.b    "PRIVMSG",0
txt_h_notice:   dc.b    "NOTICE",0
txt_h_join:     dc.b    "JOIN",0
txt_h_part:     dc.b    "PART",0
txt_h_quit:     dc.b    "QUIT",0
txt_h_nick:     dc.b    "NICK",0
txt_h_kick:     dc.b    "KICK",0
txt_h_topic:    dc.b    "TOPIC",0
txt_h_mode:     dc.b    "MODE",0
txt_h_error:    dc.b    "ERROR",0
txt_h_invite:   dc.b    "INVITE",0

txt_c_server:   dc.b    "server",0
txt_c_connect:  dc.b    "connect",0
txt_c_nick:     dc.b    "nick",0
txt_c_join:     dc.b    "join",0
txt_c_j:        dc.b    "j",0
txt_c_part:     dc.b    "part",0
txt_c_leave:    dc.b    "leave",0
txt_c_msg:      dc.b    "msg",0
txt_c_query:    dc.b    "query",0
txt_c_me:       dc.b    "me",0
txt_c_notice:   dc.b    "notice",0
txt_c_topic:    dc.b    "topic",0
txt_c_names:    dc.b    "names",0
txt_c_away:     dc.b    "away",0
txt_c_kick:     dc.b    "kick",0
txt_c_quit:     dc.b    "quit",0
txt_c_disconnect: dc.b  "disconnect",0
txt_c_close:    dc.b    "close",0
txt_c_clear:    dc.b    "clear",0
txt_c_quote:    dc.b    "quote",0
txt_c_raw:      dc.b    "raw",0
txt_c_help:     dc.b    "help",0

; Sent to the server
txt_nick:       dc.b    "NICK ",0
txt_user:       dc.b    "USER ",0
txt_user_rest:  dc.b    " 0 * :Nova 68 IRC",0
txt_join:       dc.b    "JOIN ",0
txt_part:       dc.b    "PART ",0
txt_privmsg:    dc.b    "PRIVMSG ",0
txt_notice:     dc.b    "NOTICE ",0
txt_topic:      dc.b    "TOPIC ",0
txt_away:       dc.b    "AWAY",0
txt_kick:       dc.b    "KICK ",0
txt_pong:       dc.b    "PONG :",0
txt_quit_cmd:   dc.b    "QUIT :",0
txt_space_colon: dc.b   " :",0
txt_ctcp_action: dc.b   1,"ACTION ",0
txt_ctcp_open:  dc.b    " :",1,0
txt_ctcp_version: dc.b  " :",1,"VERSION Nova 68 IRC, on NovaOS",1,0
txt_q_bye:      dc.b    "Nova 68 IRC",0
txt_q_leave:    dc.b    "NovaOS makes way for a program",0
txt_q_change:   dc.b    "Changing servers",0
txt_q_part:     dc.b    "Leaving",0
txt_tls_url:    dc.b    "tls://",0
txt_tcp_url:    dc.b    "tcp://",0
txt_ircnet:     dc.b    "irc.ircnet.com",0
txt_libera:     dc.b    "irc.libera.chat",0
txt_nova:       dc.b    "Nova",0

; From the server, looked for
txt_action:     dc.b    "ACTION ",0
txt_version:    dc.b    "VERSION",0
txt_ping:       dc.b    "PING",0

; Shown
txt_server_tab: dc.b    "Server",0
txt_dash:       dc.b    " - ",0
txt_dashes:     dc.b    "-- ",0
txt_st_off:     dc.b    "not connected",0
txt_st_connecting: dc.b "logging in",0
txt_st_on:      dc.b    "connected",0
txt_talking:    dc.b    "Talking with ",0
txt_no_topic:   dc.b    "(no topic)",0
txt_connecting: dc.b    "Connecting to ",0
txt_port:       dc.b    ", port ",0
txt_encrypted:  dc.b    ", encrypted ...",0
txt_plain:      dc.b    " ...",0
txt_connected:  dc.b    "Connected. Logging in ...",0
txt_closed:     dc.b    "The server closed the connection.",0
txt_noanswer:   dc.b    "No server answers there.",0
txt_cert:       dc.b    "The server's certificate is not one to trust.",0
txt_broke:      dc.b    "The connection could not be made, or broke.",0
txt_nonet:      dc.b    "There is no net to reach from here (in a web browser).",0
txt_badaddr:    dc.b    "That is not a server's address.",0
txt_not_connected: dc.b "Not connected: IRC > Connect to IRCnet, or /server irc.ircnet.com 6667",0
txt_not_channel: dc.b   "That is for a channel's tab.",0
txt_join_first: dc.b    "To talk, join a channel first (/join #name), or /msg someone.",0
txt_join_later: dc.b    "Joined once logged in.",0
txt_disconnected: dc.b  "Disconnected.",0
txt_server_stays: dc.b  "The server's tab stays.",0
txt_taken:      dc.b    "That nick is taken: trying another.",0
txt_you_are:    dc.b    "You are ",0
txt_known_now:  dc.b    "You are now known as ",0
txt_now_you:    dc.b    "-- You are now known as ",0
txt_known_as:   dc.b    " is now known as ",0
txt_you_joined: dc.b    "--> You joined ",0
txt_arrow_in:   dc.b    "--> ",0
txt_arrow_out:  dc.b    "<-- ",0
txt_joined:     dc.b    " joined",0
txt_left:       dc.b    " left",0
txt_you_left:   dc.b    "You left ",0
txt_you_were:   dc.b    "You were",0
txt_was:        dc.b    " was",0
txt_quit:       dc.b    " quit",0
txt_kicked:     dc.b    " put out by ",0
txt_set_topic:  dc.b    " set the topic: ",0
txt_topic_is:   dc.b    "Topic: ",0
txt_sets_mode:  dc.b    " sets mode ",0
txt_invites:    dc.b    " invites you to ",0
txt_people_here: dc.b   " people here",0
txt_people:     dc.b    "People here, ",0
txt_to:         dc.b    "-> ",0
txt_colon:      dc.b    ": ",0
txt_space:      dc.b    " ",0
txt_empty:      dc.b    0

txt_welcome:
        dc.b    "Nova 68 IRC: chat on the IRC networks, over the host's connections.",10
        dc.b    "IRC > Connect to IRCnet (or Libera.Chat), or /server host port, connects.",10
        dc.b    "Then /join #channel to talk there. /help lists the commands.",10,0

txt_help:
        dc.b    "/server host [port]  connect (6697 encrypted if none; +port encrypted)",10
        dc.b    "/nick name           your name",10
        dc.b    "/join #channel       join a channel; /part [why] leaves it",10
        dc.b    "/msg nick text       a message to one; /query nick, a tab for them",10
        dc.b    "/me does something   an action; /topic [text] shows or sets it",10
        dc.b    "/names               who is here; /away [text], away or back",10
        dc.b    "/kick nick [why]     put out of the channel",10
        dc.b    "/close, /clear       close the tab, empty it",10
        dc.b    "/quit [why]          disconnect; /quote line, sent as it is",10
        dc.b    "Other /commands go to the server as they are: /whois nick, /list ...",10
        dc.b    "Ctrl+N, Ctrl+P or a click change tabs; Tab completes a name.",10,0
        even

icon_pic:       incbin  "irc_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: no file, the nick, the server …
bufs:           ds.b    BUFS*BF_SIZE
curbuf:         ds.l    1                       ; the tab shown
link:           ds.l    1                       ; the connection's handle, 0 none
wptr:           ds.l    1                       ; where a line is being written in lbuf
lbuf_text:      ds.l    1                       ; … and where its text starts, after its time
txptr:          ds.l    1
m_prefix:       ds.l    1                       ; the line from the server: who sent it …
m_cmd:          ds.l    1                       ; … its command …
m_params:       ds.l    PARAMS_MAX              ; … its params
m_count:        ds.w    1
cur:            ds.w    1                       ; the tab shown's number
cols:           ds.w    1
rows:           ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
infront:        ds.w    1
dirty:          ds.w    1                       ; to be drawn again
connecting:     ds.w    1                       ; the connection not made yet
registered:     ds.w    1                       ; logged in (001)
rx_len:         ds.w    1
inlen:          ds.w    1                       ; what is typed: its bytes …
incur:          ds.w    1                       ; … and the cursor's byte
hist_count:     ds.w    1
hist_at:        ds.w    1                       ; the line typed before shown (hist_count: none)
tab_x:          ds.w    BUFS                    ; the tabs drawn: their left …
tab_w:          ds.w    BUFS                    ; … and width (0: not drawn)
m_nick:         ds.b    NAME_MAX
url_buf:        ds.b    HOST_MAX+32
lbuf:           ds.b    LINE_BYTES+8
sbuf:           ds.b    TOPIC_MAX+NAME_MAX+16
word_buf:       ds.b    RX_MAX
rx_line:        ds.b    RX_MAX
rx_chunk:       ds.b    RX_CHUNK
txbuf:          ds.b    TX_MAX
inbuf:          ds.b    INPUT_MAX+8
cmd_line:       ds.b    INPUT_MAX+8
clip_buf:       ds.b    INPUT_MAX+8
hist_new:       ds.b    HIST_SIZE
hist:           ds.b    HIST_N*HIST_SIZE
seg_buf:        ds.b    LINE_BYTES+16
utf_buf:        ds.b    8
num_buf:        ds.b    16
num_tmp:        ds.b    16
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
