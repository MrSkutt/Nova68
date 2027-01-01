; Text TV: SVT Text's pages, Sweden's teletext, an app for NovaOS (see the manual's Apps).
;
; It fetches a page itself, over a connection the host makes (HOST_OPEN of tls://www.svt.se:443:
; the manual's System; the host does the encryption): it writes the HTTP request, reads the
; answer (JSON), takes the page's picture out of it (a GIF, as Base64), reads that GIF itself
; (gif.s) and shows it made to fit its window, each pixel the mean of those it covers, in the
; colours of NovaOS's cube. The places on a page that name another page are in the answer too: a
; press on one goes there.
;
; Three digits typed go to that page (100 to 899). Left and Right: the page before and the next one
; that is there. Up and Down (or the wheel): its sub-pages; Space the next of them, round. R
; fetches it again, Home (the key, or the bar's button) is page 100; in front, it is fetched again
; once a minute. The page is kept with its window (APP_KEEP).
;
; system/texttv.cfg, if there is one, names another place to fetch from (tls://host:port or
; tcp://host:port): one that answers GET /text-tv/api/<page> as SVT's does.
;
; Build:  double-click texttv.s in NovaOS (built and opened), or
;         rmac -p -m68040 -i../../../sdk -o texttv.app texttv.s

        include "nova68.i"

PAGE_W          equ     520                     ; a page's picture, as SVT sends it
PAGE_H          equ     400
BAR_H           equ     24                      ; the bar above it
W               equ     PAGE_W                  ; its contents' size at first: the page as it is
H               equ     PAGE_H+BAR_H
STEP_Y           equ     3                       ; the bar's controls
STEP_H           equ     18
HOME_X          equ     6                       ; Home, the button: to page 100 …
HOME_W          equ     46
PAGE_X          equ     HOME_X+HOME_W+6         ; … the page's number between < and > …
PAGE_SW         equ     76
SUB_X           equ     PAGE_X+PAGE_SW+6        ; … its sub-pages' …
SUB_SW          equ     76
NOTE_X          equ     SUB_X+SUB_SW+8          ; … and what is said
RX_MAX          equ     1048576                 ; an answer, at most
RX_CHUNK        equ     32768                   ; read at a time
GIF_FILE        equ     262144                  ; a page's GIF, at most
GIF_ROOM        equ     800*600                 ; its pixels, at most
VIEW_MAXW       equ     PAGE_W*2                ; shown twice as large, at most
VIEW_MAXH       equ     PAGE_H*2
SUBS_MAX        equ     64                      ; a page's sub-pages, at most
LINKS_MAX       equ     96                      ; the places on one that name a page
LN_SIZE         equ     10                      ; each: left, top, right, bottom (in the picture), the page
URL_MAX         equ     128
NOTE_MAX        equ     80
FIRST_PAGE      equ     100                     ; the pages there are
LAST_PAGE       equ     899
WAIT_MAX        equ     20*60                   ; frames without anything coming before it gives up
AGAIN           equ     60*60                   ; frames, in front, until it is fetched again

ST_IDLE         equ     0
ST_FETCH        equ     1                       ; an answer is being waited for

K_PAGE          equ     4                       ; in the keep block (NovaOS keeps it): no file, then the page

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2                       ; a window's inside, as the look has it
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
CUBE            equ     76                      ; the colour cube: 76 + r·30 + g·5 + b (r, g 0–5, b 0–4)
C_BLACK         equ     76
C_SNOW          equ     255

KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_PAGEDOWN    equ     $4E

; Its menu's items
M_START         equ     1
M_CONTENTS      equ     2
M_NEXT          equ     3
M_PREV          equ     4
M_SUBNEXT       equ     5
M_SUBPREV       equ     6
M_AGAIN         equ     7

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (2*RX_MAX)+GIF_FILE+GIF_ROOM+(VIEW_MAXW*VIEW_MAXH) ; after its BSS: answers, a GIF, its pixels, as shown
        dc.l    0                               ; no files of its own
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep                            ; the page
        dc.l    APPF_SIZE|APPF_FILLS|APPK_INTERNET ; sized and zoomed; its dark contents its own

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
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

; Opened: its memory shared out, page 100 fetched; started again (D1 = 1), the page it showed
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,rx
        add.l   #RX_MAX,a0
        move.l  a0,doc
        add.l   #RX_MAX,a0
        move.l  a0,gif_file
        add.l   #GIF_FILE,a0
        move.l  a0,page_pix
        add.l   #GIF_ROOM,a0
        move.l  a0,view
        move.w  #W,win_w
        move.w  #H,win_h
        clr.l   link
        clr.w   state
        clr.w   have
        clr.w   subs
        move.w  #-1,hover
        bsr     make_levels
        bsr     read_address
        moveq   #FIRST_PAGE,d0
        tst.l   d7
        beq.s   .start
        moveq   #0,d1
        move.w  keep+K_PAGE,d1
        cmp.w   #FIRST_PAGE,d1
        blo.s   .start
        cmp.w   #LAST_PAGE,d1
        bhi.s   .start
        move.l  d1,d0
.start: clr.b   keep                            ; (no file)
        bsr     go
        bra     none

; Closed, or NovaOS makes way: the connection let go
close:  bsr     hang_up
        bra     none

; Each part of a colour (0–255) → its share of a cube colour's number: red's, green's, blue's
make_levels:
        movem.l d0-d2/a0-a2,-(sp)
        lea     lev_r,a0
        lea     lev_g,a1
        lea     lev_b,a2
        moveq   #0,d2
.level: move.l  d2,d0
        mulu.w  #5,d0
        add.l   #127,d0
        divu.w  #255,d0                         ; 0–5
        move.w  d0,d1
        mulu.w  #30,d1
        move.b  d1,(a0)+
        mulu.w  #5,d0
        move.b  d0,(a1)+
        move.l  d2,d0
        lsl.l   #2,d0
        add.l   #127,d0
        divu.w  #255,d0                         ; 0–4
        move.b  d0,(a2)+
        addq.w  #1,d2
        cmp.w   #256,d2
        blo.s   .level
        movem.l (sp)+,d0-d2/a0-a2
        rts

; Where it fetches from: system/texttv.cfg's first line, or SVT's; the host's name in it found
read_address:
        movem.l d0-d1/a0-a1,-(sp)
        lea     txt_cfg,a0
        lea     url,a1
        moveq   #URL_MAX-1,d1
        rom     ROM_LOAD
        lea     url,a0
        tst.l   d0
        ble.s   .ours
        clr.b   (a0,d0.l)
.end:   cmp.b   #' ',(a0)+                      ; as far as its line goes
        bhi.s   .end
        clr.b   -(a0)
        tst.b   url
        bne.s   .named
.ours:  lea     txt_svt,a0
        lea     url,a1
        bsr     copy_str
.named: lea     url,a0                          ; the host: after ://, as far as : or /
.scheme:
        move.b  (a0)+,d0
        beq.s   .whole
        cmp.b   #'/',d0
        bne.s   .scheme
        cmp.b   #'/',(a0)
        bne.s   .scheme
        addq.l  #1,a0
        bra.s   .host
.whole: lea     url,a0
.host:  move.l  a0,host_at
        moveq   #0,d1
.name:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #':',d0
        beq.s   .found
        cmp.b   #'/',d0
        beq.s   .found
        addq.w  #1,d1
        bra.s   .name
.found: move.w  d1,host_len
        movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Fetching ────────────────────────────────────────────────────────────────

; Page D0 shown: fetched, its first sub-page
go:     move.w  d0,page
        move.w  d0,keep+K_PAGE
        clr.w   typed
        clr.w   same
        clr.w   prev_page                       ; (not known until it has answered)
        clr.w   next_page
        bra.s   fetch

; The page fetched again: the sub-page shown kept
again:  move.w  #1,same

; The page asked for: a connection made, the request written. The answer comes in poll
fetch:  movem.l d0-d2/a0-a1,-(sp)
        bsr     hang_up
        clr.l   since
        lea     url,a0
        moveq   #0,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,link
        lea     txbuf,a1                        ; GET /text-tv/api/100 HTTP/1.0, the host, that is all
        lea     txt_get,a0
        bsr     copy_str
        moveq   #0,d0
        move.w  page,d0
        bsr     put_num
        lea     txt_http,a0
        bsr     copy_str
        move.l  host_at,a0
        move.w  host_len,d0
        bra.s   .hnext
.hcopy: move.b  (a0)+,(a1)+
.hnext: dbf     d0,.hcopy
        lea     txt_rest,a0
        bsr     copy_str
        lea     txbuf,a0
        move.l  a1,d2
        sub.l   a0,d2
        move.l  link,d1
        rom     ROM_WRITE
        clr.l   rx_len
        clr.w   waited
        move.w  #ST_FETCH,state
        lea     txt_fetching,a0
        bsr     say
        bra.s   .done
.fail:  lea     txt_nonet,a0
        cmp.l   #ERR_NO_NET,d0
        beq.s   .say
        lea     txt_badaddr,a0
.say:   bsr     say
.done:  move.w  #1,dirty
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The connection let go, if there is one
hang_up:
        movem.l d0-d1,-(sp)
        move.l  link,d1
        beq.s   .none
        rom     ROM_CLOSE
        clr.l   link
.none:  clr.w   state
        movem.l (sp)+,d0-d1
        rts

; What has come of the answer read; all of it (the other end closes): taken apart
poll:   cmp.w   #ST_FETCH,state
        bne     .done
        move.l  link,HOST+HOST_ARG0
        move.l  #HOST_NETSTATE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     .lost
        rol.l   #8,d0
        and.l   #$FF,d0
        cmp.l   #NET_CONNECTING,d0              ; being made (or the person is asked whether it may be):
        beq     .done                           ; the host gives up by itself
        moveq   #8,d7                           ; 256 KB a frame at most
.chunk: move.l  #RX_MAX-1,d2
        sub.l   rx_len,d2
        beq.s   .got                            ; (as much as it keeps)
        cmp.l   #RX_CHUNK,d2
        bls.s   .room
        move.l  #RX_CHUNK,d2
.room:  move.l  rx,a0
        add.l   rx_len,a0
        move.l  link,d1
        rom     ROM_READ
        tst.l   d0
        bmi.s   .ended
        beq.s   .wait
        add.l   d0,rx_len
        clr.w   waited
        subq.l  #1,d7
        bne.s   .chunk
        rts
.wait:  addq.w  #1,waited
        cmp.w   #WAIT_MAX,waited
        blo.s   .done
        moveq   #ERR_NOT_FOUND,d0
        bra.s   .lost
.ended: cmp.l   #ERR_CLOSED,d0
        bne.s   .lost
.got:   bsr     hang_up
        bsr     answer
        move.w  #1,dirty
        rts
.lost:  lea     txt_noanswer,a0                 ; it could not be fetched (D0 why): said; the page shown stays
        cmp.l   #ERR_NOT_FOUND,d0
        beq.s   .say
        lea     txt_refused,a0
        cmp.l   #ERR_ACCESS,d0
        beq.s   .say
        lea     txt_broke,a0
.say:   bsr     say
        bsr     hang_up
        move.w  #1,dirty
.done:  rts

; The answer in rx taken apart: HTTP's status and headers, then the JSON: the pages before and
; after, and each sub-page's picture and map. It becomes the document (rx and doc change places),
; and the sub-page is shown. Not an answer of that kind: said, and the page shown stays
answer: movem.l d0-d7/a0-a6,-(sp)
        move.l  rx,a0
        move.l  rx_len,d0
        clr.b   (a0,d0.l)                       ; (a text: it ends with 0)
        cmp.l   #16,d0
        blo     .strange
        cmp.l   #"HTTP",(a0)
        bne     .strange
        cmp.b   #'2',9(a0)                      ; HTTP/1.0 200 OK
        bne     .strange
        cmp.b   #'0',10(a0)
        bne     .strange
        cmp.b   #'0',11(a0)
        bne     .strange
        lea     txt_blank,a1                    ; the JSON: after the empty line
        bsr     find
        beq     .strange
        move.l  a0,a4
        move.l  rx,d0                           ; the document now
        move.l  doc,rx
        move.l  d0,doc
        clr.w   prev_page
        clr.w   next_page
        move.l  a4,a0
        lea     txt_k_prev,a1
        bsr     find
        beq.s   .noprev
        bsr     number
        move.w  d0,prev_page
.noprev:
        move.l  a4,a0
        lea     txt_k_next,a1
        bsr     find
        beq.s   .nonext
        bsr     number
        move.w  d0,next_page
.nonext:
        moveq   #0,d6                           ; its sub-pages: each one's picture, and its map after it
        move.l  a4,a0
        lea     sub_gif,a2
        lea     sub_map,a3
.sub:   cmp.w   #SUBS_MAX,d6
        bhs.s   .counted
        lea     txt_k_gif,a1
        bsr     find
        beq.s   .counted
        move.l  a0,(a2)+
        move.l  a0,a5
        clr.l   (a3)
        lea     txt_k_map,a1
        bsr     find
        beq.s   .nomap
        move.l  a0,(a3)
.nomap: addq.l  #4,a3
        move.l  a5,a0
        addq.w  #1,d6
        bra.s   .sub
.counted:
        move.w  d6,subs
        bne.s   .page
        clr.w   have                            ; none: there is no such page (the answer says which are near)
        clr.w   nlinks
        move.w  #-1,hover
        lea     txt_missing,a0
        bsr     say
        bra.s   .done
.page:  tst.w   same                            ; the same page again: the sub-page shown, if it is still there
        beq.s   .first
        cmp.w   sub,d6
        bhi.s   .show
.first: clr.w   sub
.show:  bsr     show_sub
        bra.s   .done
.strange:
        lea     txt_strange,a0
        bsr     say
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The sub-page (sub) of the document: its GIF out of its Base64 and read, its map's places. Said,
; if its picture cannot be read
show_sub:
        movem.l d0-d7/a0-a6,-(sp)
        clr.w   have
        clr.w   nlinks
        move.w  #-1,hover
        clr.w   view_w
        moveq   #0,d0
        move.w  sub,d0
        lea     sub_gif,a0
        move.l  (a0,d0.l*4),a0
        move.l  gif_file,a1
        move.l  #GIF_FILE,d1
        bsr     unbase64
        tst.l   d0
        ble.s   .bad
        move.l  gif_file,a0
        move.l  page_pix,a1
        move.l  #GIF_ROOM,d1
        bsr     gif_decode
        tst.l   d0
        bmi.s   .bad
        move.w  d0,pic_h
        swap    d0
        move.w  d0,pic_w
        lea     gif_pal,a0                      ; each of its colours as the cube has it
        lea     pal_cube,a1
        move.w  #255,d2
.colour:
        move.l  (a0)+,d0
        bsr     cube_of
        move.b  d0,(a1)+
        dbf     d2,.colour
        bsr     read_links
        move.w  #1,have
        clr.b   note
        bra.s   .done
.bad:   lea     txt_badpic,a0
        bsr     say
.done:  move.w  #1,dirty
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The colour D0 ($00RRGGBB) → D0 = the cube's nearest
cube_of:
        movem.l d1-d2/a0,-(sp)
        moveq   #0,d2
        move.b  d0,d2                           ; its blue …
        lea     lev_b,a0
        moveq   #0,d1
        move.b  (a0,d2.w),d1
        add.w   #CUBE,d1
        lsr.l   #8,d0
        move.b  d0,d2                           ; … green …
        lea     lev_g,a0
        add.b   (a0,d2.w),d1
        lsr.l   #8,d0
        move.b  d0,d2                           ; … and red
        lea     lev_r,a0
        add.b   (a0,d2.w),d1
        moveq   #0,d0
        move.b  d1,d0
        movem.l (sp)+,d1-d2/a0
        rts

; Base64 at A0 (as far as a ", an = or the text's end; a \ is passed over) → the bytes it is at A1
; (D1 the room there), D0 = how many, or −1 if there is not room
unbase64:
        movem.l d1-d5/a0-a1,-(sp)
        move.l  a1,d5                           ; (where they start)
        add.l   a1,d1                           ; (the room's end)
        moveq   #0,d2                           ; bits gathered, and how many
        moveq   #0,d3
.char:  moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'"',d0
        beq.s   .end
        cmp.b   #'=',d0
        beq.s   .end
        moveq   #62,d4
        cmp.b   #'+',d0
        beq.s   .six
        moveq   #63,d4
        cmp.b   #'/',d0
        beq.s   .six
        move.b  d0,d4
        sub.b   #'0',d4
        cmp.b   #9,d4
        bhi.s   .letter
        add.b   #52,d4
        bra.s   .six
.letter:
        move.b  d0,d4
        sub.b   #'A',d4
        cmp.b   #25,d4
        bls.s   .six
        move.b  d0,d4
        sub.b   #'a',d4
        cmp.b   #25,d4
        bhi.s   .char                           ; (anything else: passed over)
        add.b   #26,d4
.six:   lsl.l   #6,d2
        or.b    d4,d2
        addq.w  #6,d3
        cmp.w   #8,d3
        blo.s   .char
        subq.w  #8,d3
        move.l  d2,d0
        lsr.l   d3,d0
        cmp.l   d1,a1
        bhs.s   .full
        move.b  d0,(a1)+
        bra.s   .char
.end:   move.l  a1,d0
        sub.l   d5,d0
        bra.s   .done
.full:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d5/a0-a1
        rts

; The places on the sub-page that name a page: its map's areas (COORDS="left,top,right,bottom"
; HREF="page", its quotes written \" in the JSON), as far as the text's closing quote
read_links:
        movem.l d0-d5/a0-a3,-(sp)
        clr.w   nlinks
        moveq   #0,d0
        move.w  sub,d0
        lea     sub_map,a0
        move.l  (a0,d0.l*4),d0
        beq     .done
        move.l  d0,a0
        lea     links,a2
.scan:  move.b  (a0),d0
        beq     .done
        cmp.b   #'"',d0
        beq     .done
        cmp.b   #92,d0                          ; a \
        bne.s   .plain
        addq.l  #1,a0                           ; (\" and the like: not its end)
        tst.b   (a0)
        beq     .done
        addq.l  #1,a0
        bra.s   .scan
.plain: lea     txt_coords,a1
        bsr     starts
        beq.s   .area
        addq.l  #1,a0
        bra.s   .scan
.area:  cmp.w   #LINKS_MAX,nlinks               ; (as many as it keeps)
        bhs     .done
        addq.l  #7,a0
        move.l  a2,a3
        moveq   #3,d5
.side:  bsr     to_digit
        beq.s   .scan
        bsr     number
        move.w  d0,(a3)+
        dbf     d5,.side
        moveq   #12,d5                          ; HREF= soon after them
.href:  lea     txt_href,a1
        bsr     starts
        beq.s   .named
        tst.b   (a0)
        beq.s   .done
        addq.l  #1,a0
        dbf     d5,.href
        bra.s   .scan
.named: addq.l  #5,a0
        bsr     to_digit
        beq.s   .scan
        bsr     number
        cmp.w   #FIRST_PAGE,d0
        blo.s   .scan
        cmp.w   #LAST_PAGE,d0
        bhi     .scan
        move.w  d0,(a3)+
        addq.w  #1,nlinks
        lea     LN_SIZE(a2),a2
        bra     .scan
.done:  movem.l (sp)+,d0-d5/a0-a3
        rts

; A0 on to a digit, three characters on at most → Z set if there is none there
to_digit:
        movem.l d0-d1,-(sp)
        moveq   #3,d1
.look:  move.b  (a0),d0
        sub.b   #'0',d0
        cmp.b   #9,d0
        bls.s   .digit
        tst.b   (a0)
        beq.s   .none
        addq.l  #1,a0
        dbf     d1,.look
.none:  moveq   #0,d0
        bra.s   .out
.digit: moveq   #1,d0
.out:   movem.l (sp)+,d0-d1
        rts

; The digits at A0 → D0 their number (0 if there are none), A0 after them
number: move.l  d1,-(sp)
        moveq   #0,d0
.digit: moveq   #0,d1
        move.b  (a0),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .end
        mulu.w  #10,d0
        add.l   d1,d0
        addq.l  #1,a0
        cmp.l   #100000,d0
        blo.s   .digit
.end:   move.l  (sp)+,d1
        rts

; Z set if the text at A0 starts with the text A1 (ended with 0)
starts: movem.l d0/a0-a1,-(sp)
.same:  move.b  (a1)+,d0
        beq.s   .yes
        cmp.b   (a0)+,d0
        beq.s   .same
        moveq   #1,d0
        bra.s   .out
.yes:   moveq   #0,d0
.out:   movem.l (sp)+,d0/a0-a1
        rts

; The text A1 looked for in the text at A0 (each ended with 0) → A0 after where it is, Z clear; Z
; set, A0 as it was: it is not there
find:   movem.l d0-d1/a1-a3,-(sp)
        move.l  a0,a2
        move.b  (a1)+,d1                        ; its first character, then the rest
.at:    move.b  (a0)+,d0
        beq.s   .none
        cmp.b   d1,d0
        bne.s   .at
        bsr     starts
        bne.s   .at
        move.l  a1,a3
.after: tst.b   (a3)+
        beq.s   .found
        addq.l  #1,a0
        bra.s   .after
.found: moveq   #1,d0
        bra.s   .out
.none:  move.l  a2,a0
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d1/a1-a3
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; What has come read; the place under the pointer; in front, fetched again once a minute (D1 = 1:
; its window in front, D2, D3 the pointer)
tick:   clr.w   dirty
        move.w  d1,front
        move.w  d2,ptr_x
        move.w  d3,ptr_y
        bsr     poll
        moveq   #0,d1                           ; the place the pointer is on, framed
        move.w  ptr_x,d1
        moveq   #0,d2
        move.w  ptr_y,d2
        bsr     link_at
        cmp.w   hover,d0
        beq.s   .still
        move.w  d0,hover
        move.w  #1,dirty
.still: tst.w   front
        beq.s   .out
        cmp.w   #ST_FETCH,state
        beq.s   .out
        addq.l  #1,since
        cmp.l   #AGAIN,since
        blo.s   .out
        bsr     again
.out:   tst.w   dirty
        beq     none
        bra     redraw

; The place at D1, D2 (in its contents) that names a page → D0 = which, or −1
link_at:
        movem.l d1-d4/a0,-(sp)
        moveq   #-1,d0
        tst.w   have
        beq.s   .done
        tst.w   view_w
        beq.s   .done
        sub.w   view_x,d1                       ; → in the picture as SVT sent it
        bmi.s   .done
        cmp.w   view_w,d1
        bhs.s   .done
        sub.w   view_y,d2
        bmi.s   .done
        cmp.w   view_h,d2
        bhs.s   .done
        mulu.w  pic_w,d1
        divu.w  view_w,d1
        mulu.w  pic_h,d2
        divu.w  view_h,d2
        lea     links,a0
        moveq   #0,d3
        bra.s   .next
.link:  cmp.w   (a0),d1
        blo.s   .other
        cmp.w   4(a0),d1
        bhs.s   .other
        cmp.w   2(a0),d2
        blo.s   .other
        cmp.w   6(a0),d2
        bhs.s   .other
        move.l  d3,d0
        bra.s   .done
.other: lea     LN_SIZE(a0),a0
        addq.w  #1,d3
.next:  cmp.w   nlinks,d3
        blo.s   .link
.done:  movem.l (sp)+,d1-d4/a0
        rts

; ── Keys, presses, the wheel, its menu ──────────────────────────────────────

; D1 = a character typed, D2 = the key
key:    cmp.w   #KEY_LEFT,d2
        beq     page_before
        cmp.w   #KEY_PAGEUP,d2
        beq     page_before
        cmp.w   #KEY_RIGHT,d2
        beq     page_after
        cmp.w   #KEY_PAGEDOWN,d2
        beq     page_after
        cmp.w   #KEY_UP,d2
        beq     sub_before
        cmp.w   #KEY_DOWN,d2
        beq     sub_after
        cmp.w   #KEY_HOME,d2
        beq     start_page
        cmp.w   #KEY_ESC,d2
        bne.s   .notesc
        clr.w   typed                           ; (what was typed of a number: forgotten)
        bra     redraw
.notesc:
        cmp.w   #KEY_BACKSPACE,d2
        bne.s   .typed
        tst.w   typed
        beq     none
        subq.w  #1,typed
        moveq   #0,d0
        move.w  typed_no,d0
        divu.w  #10,d0
        move.w  d0,typed_no
        bra     redraw
.typed: cmp.w   #' ',d1
        beq     sub_round
        cmp.w   #'r',d1
        beq     fetch_again
        cmp.w   #'R',d1
        beq     fetch_again
        sub.w   #'0',d1                         ; a digit of a page's number: the third goes there
        cmp.w   #9,d1
        bhi     none
        tst.w   typed
        bne.s   .more
        clr.w   typed_no
        tst.w   d1                              ; (the first: 1 to 8)
        beq     none
        cmp.w   #9,d1
        beq     none
.more:  move.w  typed_no,d0
        mulu.w  #10,d0
        add.w   d1,d0
        move.w  d0,typed_no
        addq.w  #1,typed
        cmp.w   #3,typed
        blo     redraw
        bsr     go
        bra     redraw

; Pressed at D1, D2: Home or the steppers' ends in the bar, or a place on the page
press:  cmp.w   #BAR_H,d2
        bhs.s   .page
        cmp.w   #STEP_Y,d2
        blo     none
        cmp.w   #STEP_Y+STEP_H,d2
        bhs     none
        cmp.w   #HOME_X,d1
        blo     none
        cmp.w   #HOME_X+HOME_W,d1               ; Home: page 100
        blo     start_page
        move.w  d1,d0
        sub.w   #PAGE_X,d0                      ; the page's < and >
        bmi     none
        cmp.w   #STEP_H,d0
        blo     page_before
        cmp.w   #PAGE_SW,d0
        bhs.s   .subs
        cmp.w   #PAGE_SW-STEP_H,d0
        bhs     page_after
        bra     none
.subs:  cmp.w   #1,subs                         ; its sub-pages' (when it has more than one)
        bls     none
        move.w  d1,d0
        sub.w   #SUB_X,d0
        bmi     none
        cmp.w   #STEP_H,d0
        blo     sub_before
        cmp.w   #SUB_SW,d0
        bhs     none
        cmp.w   #SUB_SW-STEP_H,d0
        bhs     sub_after
        bra     none
.page:  and.l   #$FFFF,d1
        and.l   #$FFFF,d2
        bsr     link_at
        tst.w   d0
        bmi     none
        mulu.w  #LN_SIZE,d0
        lea     links,a0
        move.w  8(a0,d0.l),d0
        bsr     go
        bra     redraw

; The wheel: D1 steps, down the next sub-page
wheel:  tst.l   d1
        bmi     sub_before
        bne     sub_after
        bra     none

menu_chosen:
        cmp.w   #M_START,d1
        beq.s   start_page
        cmp.w   #M_CONTENTS,d1
        beq.s   contents_page
        cmp.w   #M_NEXT,d1
        beq.s   page_after
        cmp.w   #M_PREV,d1
        beq.s   page_before
        cmp.w   #M_SUBNEXT,d1
        beq     sub_after
        cmp.w   #M_SUBPREV,d1
        beq     sub_before
        cmp.w   #M_AGAIN,d1
        beq.s   fetch_again
        bra     none

start_page:
        moveq   #FIRST_PAGE,d0
        bsr     go
        bra     redraw
contents_page:
        move.w  #700,d0
        bsr     go
        bra     redraw
fetch_again:
        bsr     again
        bra     redraw

; The page after this one that is there (as its answer said), or the next number
page_after:
        move.w  next_page,d0
        bne.s   .go
        move.w  page,d0
        addq.w  #1,d0
.go:    cmp.w   #LAST_PAGE,d0
        bhi     none
        cmp.w   #FIRST_PAGE,d0
        blo     none
        bsr     go
        bra     redraw

; … and the one before
page_before:
        move.w  prev_page,d0
        bne.s   .go
        move.w  page,d0
        subq.w  #1,d0
.go:    cmp.w   #FIRST_PAGE,d0
        blo     none
        cmp.w   #LAST_PAGE,d0
        bhi     none
        bsr     go
        bra     redraw

; The next sub-page, the one before, and the next one round
sub_after:
        move.w  sub,d0
        addq.w  #1,d0
        cmp.w   subs,d0
        bhs     none
        bra.s   sub_to
sub_before:
        move.w  sub,d0
        beq     none
        cmp.w   #1,subs
        bls     none
        subq.w  #1,d0
        bra.s   sub_to
sub_round:
        cmp.w   #1,subs
        bls     none
        move.w  sub,d0
        addq.w  #1,d0
        cmp.w   subs,d0
        blo.s   sub_to
        moveq   #0,d0
sub_to: move.w  d0,sub
        bsr     show_sub
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

; D1, D2 = its contents' size: the bar (Home, the page's number and its sub-pages between < and >,
; what is said), and under it the page, as large as fits, in the middle
draw:   move.w  d1,win_w
        move.w  d2,win_h
        moveq   #0,d1                           ; the bar, a line under it
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #BAR_H-1,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d1                           ; the page's part: black
        moveq   #BAR_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #BAR_H,d4
        ble.s   .bar
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
.bar:   lea     txt_home,a0                     ; Home
        moveq   #HOME_X,d1
        moveq   #STEP_Y,d2
        moveq   #HOME_W,d3
        moveq   #STEP_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     line,a1                         ; the page: its number, or what is typed of one
        moveq   #0,d0
        move.w  page,d0
        tst.w   typed
        beq.s   .whole
        move.w  typed_no,d0
        bsr     put_num
        moveq   #3,d0
        sub.w   typed,d0
        bra.s   .dnext
.dot:   move.b  #'.',(a1)+
.dnext: dbf     d0,.dot
        bra.s   .paged
.whole: bsr     put_num
.paged: clr.b   (a1)
        lea     line,a0
        moveq   #PAGE_X,d1
        moveq   #STEP_Y,d2
        moveq   #PAGE_SW,d3
        moveq   #STEP_H,d4
        rom     ROM_GUISTEPPER
        cmp.w   #1,subs                         ; its sub-pages: which of how many
        bls.s   .nosubs
        lea     line,a1
        moveq   #0,d0
        move.w  sub,d0
        addq.w  #1,d0
        bsr     put_num
        move.b  #'/',(a1)+
        moveq   #0,d0
        move.w  subs,d0
        bsr     put_num
        clr.b   (a1)
        lea     line,a0
        move.l  #SUB_X,d1
        moveq   #STEP_Y,d2
        moveq   #SUB_SW,d3
        moveq   #STEP_H,d4
        rom     ROM_GUISTEPPER
.nosubs:
        lea     note,a0                         ; what is said
        tst.b   (a0)
        beq.s   .nonote
        move.l  #NOTE_X,d1
        cmp.w   #1,subs
        bhi.s   .noteat
        move.l  #SUB_X,d1
.noteat:
        moveq   #STEP_Y+4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.nonote:
        tst.w   have
        beq     none
        cmp.w   #BAR_H,win_h
        bls     none
        bsr     fit                             ; → D3, D4 its size here; view_x, view_y its place
        cmp.w   view_w,d3
        bne.s   .scale
        cmp.w   view_h,d4
        beq.s   .scaled
.scale: bsr     scale
.scaled:
        move.l  view,a0
        moveq   #0,d1
        move.w  view_x,d1
        moveq   #0,d2
        move.w  view_y,d2
        moveq   #0,d3
        move.w  view_w,d3
        moveq   #0,d4
        move.w  view_h,d4
        rom     ROM_GFXPICTURE
        move.w  hover,d0                        ; the place the pointer is on: a frame round it
        bmi     none
        mulu.w  #LN_SIZE,d0
        lea     links,a0
        add.l   d0,a0
        moveq   #0,d1
        move.w  (a0),d1
        mulu.w  view_w,d1
        divu.w  pic_w,d1
        and.l   #$FFFF,d1
        moveq   #0,d3
        move.w  4(a0),d3
        mulu.w  view_w,d3
        divu.w  pic_w,d3
        and.l   #$FFFF,d3
        sub.l   d1,d3
        moveq   #0,d2
        move.w  2(a0),d2
        mulu.w  view_h,d2
        divu.w  pic_h,d2
        and.l   #$FFFF,d2
        moveq   #0,d4
        move.w  6(a0),d4
        mulu.w  view_h,d4
        divu.w  pic_h,d4
        and.l   #$FFFF,d4
        sub.l   d2,d4
        add.w   view_x,d1
        add.w   view_y,d2
        subq.w  #1,d1
        addq.w  #2,d3
        move.l  #C_SNOW,d5
        rom     ROM_GFXFRAME
        bra     none

; The page's size in the window, its shape kept, twice as large at most → D3, D4, and view_x,
; view_y where it goes: the middle of what is under the bar
fit:    movem.l d0-d2/d5-d6,-(sp)
        moveq   #0,d5
        move.w  win_w,d5                        ; the room: D5 × D6
        moveq   #0,d6
        move.w  win_h,d6
        sub.w   #BAR_H,d6
        cmp.w   #VIEW_MAXW,d5
        bls.s   .wide
        move.w  #VIEW_MAXW,d5
.wide:  cmp.w   #VIEW_MAXH,d6
        bls.s   .tall
        move.w  #VIEW_MAXH,d6
.tall:  moveq   #0,d3                           ; as wide as the room: how tall then?
        move.w  d5,d3
        move.l  d5,d4
        mulu.w  pic_h,d4
        moveq   #0,d0
        move.w  pic_w,d0
        divu.l  d0,d4
        cmp.l   d6,d4
        bls.s   .sized
        move.l  d6,d4                           ; too tall: as tall as the room
        move.l  d6,d3
        mulu.w  pic_w,d3
        moveq   #0,d0
        move.w  pic_h,d0
        divu.l  d0,d3
.sized: tst.w   d3
        bne.s   .some
        moveq   #1,d3
.some:  tst.w   d4
        bne.s   .any
        moveq   #1,d4
.any:   moveq   #0,d0
        move.w  win_w,d0
        sub.l   d3,d0
        bpl.s   .left
        moveq   #0,d0
.left:  lsr.l   #1,d0
        move.w  d0,view_x
        moveq   #0,d0
        move.w  win_h,d0
        sub.w   #BAR_H,d0
        sub.l   d4,d0
        bpl.s   .top
        moveq   #0,d0
.top:   lsr.l   #1,d0
        add.w   #BAR_H,d0
        move.w  d0,view_y
        movem.l (sp)+,d0-d2/d5-d6
        rts

; The page's picture made D3 × D4 in view: each pixel the mean of those of the picture it covers
; (one, if it is as large or larger), as the cube's nearest colour
scale:  movem.l d0-d7/a0-a6,-(sp)
        move.w  d3,view_w
        move.w  d4,view_h
        lea     cols,a0                         ; where each column starts in the picture, and the one after the last
        moveq   #0,d0
.col:   move.l  d0,d1
        mulu.w  pic_w,d1
        divu.w  view_w,d1
        move.w  d1,(a0)+
        addq.w  #1,d0
        cmp.w   view_w,d0
        bls.s   .col
        move.l  view,a4
        moveq   #0,d7                           ; the row
.row:   move.l  d7,d0                           ; the picture's rows it covers: D5 the first, D6 how many
        mulu.w  pic_h,d0
        divu.w  view_h,d0
        moveq   #0,d5
        move.w  d0,d5
        move.l  d7,d0
        addq.l  #1,d0
        mulu.w  pic_h,d0
        divu.w  view_h,d0
        moveq   #0,d6
        move.w  d0,d6
        sub.l   d5,d6
        bgt.s   .rows
        moveq   #1,d6
.rows:  move.l  d5,d0
        mulu.w  pic_w,d0
        move.l  page_pix,a3
        add.l   d0,a3                           ; A3 its first row there
        lea     cols,a2
        move.w  view_w,d4
        subq.w  #1,d4
.pixel: moveq   #0,d0                           ; the columns it covers: D0 the first, D3 how many
        move.w  (a2)+,d0
        moveq   #0,d3
        move.w  (a2),d3
        sub.l   d0,d3
        bgt.s   .cols
        moveq   #1,d3
.cols:  lea     (a3,d0.l),a0
        cmp.w   #1,d3
        bne.s   .mean
        cmp.w   #1,d6
        bne.s   .mean
        moveq   #0,d0                           ; one pixel: its colour
        move.b  (a0),d0
        lea     pal_cube,a1
        move.b  (a1,d0.w),(a4)+
        dbf     d4,.pixel
        bra     .rowdone
.mean:  movem.l d4-d7,-(sp)
        moveq   #0,d4                           ; red, green and blue summed
        moveq   #0,d5
        moveq   #0,d7
        lea     gif_pal,a5
        move.w  d6,d2
        subq.w  #1,d2
.srow:  move.l  a0,a1
        move.w  d3,d1
        subq.w  #1,d1
.spix:  moveq   #0,d0
        move.b  (a1)+,d0
        move.l  (a5,d0.w*4),d0
        moveq   #0,d6
        move.b  d0,d6
        add.l   d6,d7
        lsr.l   #8,d0
        move.b  d0,d6
        add.l   d6,d5
        lsr.l   #8,d0
        add.l   d0,d4
        dbf     d1,.spix
        moveq   #0,d0
        move.w  pic_w,d0
        add.l   d0,a0
        dbf     d2,.srow
        move.l  8(sp),d0                        ; (D6 as it was, on the stack: the rows covered)
        mulu.w  d3,d0                           ; how many pixels
        move.l  d0,d1
        lsr.l   #1,d1
        add.l   d1,d4
        divu.l  d0,d4
        add.l   d1,d5
        divu.l  d0,d5
        add.l   d1,d7
        divu.l  d0,d7
        lea     lev_r,a1
        move.b  (a1,d4.w),d0
        lea     lev_g,a1
        add.b   (a1,d5.w),d0
        lea     lev_b,a1
        add.b   (a1,d7.w),d0
        add.b   #CUBE,d0
        move.b  d0,(a4)+
        movem.l (sp)+,d4-d7
        dbf     d4,.pixel
.rowdone:
        addq.w  #1,d7
        cmp.w   view_h,d7
        blo     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; ── Texts ───────────────────────────────────────────────────────────────────

; What is said in the bar: the text A0, a # in it the page's number
say:    movem.l d0-d1/a0-a1,-(sp)
        lea     note,a1
        moveq   #NOTE_MAX-8,d1
.char:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'#',d0
        bne.s   .plain
        moveq   #0,d0
        move.w  page,d0
        bsr     put_num
        bra.s   .next
.plain: move.b  d0,(a1)+
.next:  dbf     d1,.char
.end:   clr.b   (a1)
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The text A0 copied to A1 (A1 at its end afterwards, a 0 there)
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

; The number D0 written at A1, in digits (A1 after them)
put_num:
        movem.l d0-d2,-(sp)
        moveq   #0,d2
.digit: divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,-(sp)
        addq.w  #1,d2
        clr.w   d0
        swap    d0
        bne.s   .digit
.out:   move.b  (sp)+,(a1)+
        subq.w  #1,d2
        bne.s   .out
        movem.l (sp)+,d0-d2
        rts

        include "../gif.s"

        data

title:          dc.b    "Text TV",0
txt_cfg:        dc.b    "/system/texttv.cfg",0
txt_svt:        dc.b    "tls://www.svt.se:443",0
txt_get:        dc.b    "GET /text-tv/api/",0
txt_http:       dc.b    " HTTP/1.0",13,10,"Host: ",0
txt_rest:       dc.b    13,10,"User-Agent: Nova68-TextTV",13,10,"Accept: application/json",13,10
                dc.b    "Connection: close",13,10,13,10,0
txt_blank:      dc.b    13,10,13,10,0
txt_k_prev:     dc.b    34,"prevPage",34,":",34,0     ; "prevPage":" and the like, as the JSON has them
txt_k_next:     dc.b    34,"nextPage",34,":",34,0
txt_k_gif:      dc.b    34,"gifAsBase64",34,":",34,0
txt_k_map:      dc.b    34,"imageMap",34,":",34,0
txt_coords:     dc.b    "COORDS=",0
txt_href:       dc.b    "HREF=",0
txt_fetching:   dc.b    "Fetching #...",0
txt_missing:    dc.b    "Page # is not there",0
txt_nonet:      dc.b    "No net to reach from here",0
txt_badaddr:    dc.b    "texttv.cfg's address is not one",0
txt_noanswer:   dc.b    "No answer from the server",0
txt_refused:    dc.b    "Not allowed to connect",0
txt_broke:      dc.b    "The connection broke",0
txt_strange:    dc.b    "The answer was not a page",0
txt_badpic:     dc.b    "The page's picture could not be read",0
txt_home:       dc.b    "Home",0
txt_menu:       dc.b    "Page",0
txt_m_start:    dc.b    "Start Page (100)",9,"Home",0
txt_m_contents: dc.b    "Contents (700)",0
txt_m_next:     dc.b    "Next Page",9,"Right",0
txt_m_prev:     dc.b    "Previous Page",9,"Left",0
txt_m_subnext:  dc.b    "Next Sub-page",9,"Down",0
txt_m_subprev:  dc.b    "Previous Sub-page",9,"Up",0
txt_m_again:    dc.b    "Fetch Again",9,"R",0
        even

menu:   dc.l    txt_menu
        dc.w    M_START
        dc.l    txt_m_start
        dc.w    M_CONTENTS
        dc.l    txt_m_contents
        dc.w    0
        dc.l    0
        dc.w    M_NEXT
        dc.l    txt_m_next
        dc.w    M_PREV
        dc.l    txt_m_prev
        dc.w    M_SUBNEXT
        dc.l    txt_m_subnext
        dc.w    M_SUBPREV
        dc.l    txt_m_subprev
        dc.w    0
        dc.l    0
        dc.w    M_AGAIN
        dc.l    txt_m_again
        dc.w    -1

icon_pic:       incbin  "texttv_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: no file, the page
rx:             ds.l    1                       ; (in room) the answer as it comes …
doc:            ds.l    1                       ; … the one shown: the document …
gif_file:       ds.l    1                       ; … a sub-page's GIF …
page_pix:       ds.l    1                       ; … its pixels, as SVT sent them …
view:           ds.l    1                       ; … and as shown: the size of the window's
link:           ds.l    1                       ; the connection, while an answer is waited for
rx_len:         ds.l    1                       ; how much of it has come
since:          ds.l    1                       ; frames in front since it was fetched
host_at:        ds.l    1                       ; the host's name in url …
host_len:       ds.w    1                       ; … and its length
state:          ds.w    1                       ; ST_…
waited:         ds.w    1                       ; frames nothing has come
page:           ds.w    1                       ; the page asked for
prev_page:      ds.w    1                       ; the ones before and after that are there (0: not known)
next_page:      ds.w    1
same:           ds.w    1                       ; fetched again: the sub-page shown is kept
typed:          ds.w    1                       ; digits typed of a page's number …
typed_no:       ds.w    1                       ; … and the number so far
have:           ds.w    1                       ; a page's picture is there to show
subs:           ds.w    1                       ; the document's sub-pages …
sub:            ds.w    1                       ; … and the one shown
nlinks:         ds.w    1                       ; the places on it that name a page
hover:          ds.w    1                       ; the one the pointer is on, or −1
pic_w:          ds.w    1                       ; the picture's size
pic_h:          ds.w    1
view_w:         ds.w    1                       ; the size it is made in view (0: not yet) …
view_h:         ds.w    1
view_x:         ds.w    1                       ; … and where it is drawn
view_y:         ds.w    1
win_w:          ds.w    1                       ; its contents' size
win_h:          ds.w    1
front:          ds.w    1
ptr_x:          ds.w    1
ptr_y:          ds.w    1
dirty:          ds.w    1                       ; to be drawn again
sub_gif:        ds.l    SUBS_MAX                ; each sub-page's picture in the document (its Base64) …
sub_map:        ds.l    SUBS_MAX                ; … and its map (0: none)
links:          ds.b    LINKS_MAX*LN_SIZE
cols:           ds.w    VIEW_MAXW+2             ; where each column of the view starts in the picture
lev_r:          ds.b    256                     ; a colour's parts → their share of a cube colour's number
lev_g:          ds.b    256
lev_b:          ds.b    256
pal_cube:       ds.b    256                     ; the picture's colours → the cube's
url:            ds.b    URL_MAX
note:           ds.b    NOTE_MAX
line:           ds.b    32
txbuf:          ds.b    512
                even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
