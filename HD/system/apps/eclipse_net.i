; Eclipse for two, each at a machine of their own (part of eclipse.s).
;
; They meet in a room for two of the link's: link://eclipse-<room>?2 on one computer, link://<server>/eclipse-<room>?2
; over the internet (the manual's System: The link cable). The room says who is there; what one writes the other
; reads. The one with the lower number begins the first game and sends it whole (its board, whose turn, who has the
; suns); then only the moves go between them, each with how many discs were on the board, so that a word lost or a
; board that differs is noticed: then the game is asked for again. One whose link broke can come back to the room and
; is given the game as it stands. After a game both must want another; the suns change sides.

NET             equ     3                       ; mode: over the net
NET_VERSION     equ     1                       ; another: they would not understand each other
NAME_MAX        equ     10                      ; bytes of a name …
ROOM_MAX        equ     16                      ; … a room …
SERVER_MAX      equ     40                      ; … and a server
NET_BUF         equ     600
KEY_TAB         equ     $2B
NET_OTHERS      equ     -100                    ; (for net_why: another version there)
WAVE_TIME       equ     150                     ; frames a wave is told of

; a word: its length, then one of these and what it says
EM_HELLO        equ     1                       ; version, 1 a game goes on here, the name
EM_GAME         equ     2                       ; the game's number, who has the suns, whose turn, the last cell, the 64 cells
EM_MOVE         equ     3                       ; the game's number, how many discs there were, the cell
EM_AGAIN        equ     4                       ; the game's number: another one, please
EM_WAVE         equ     5
EM_GAME_LEN     equ     5+64

ROOM_YOU        equ     1                       ; the room's own news (from number 0)
ROOM_HERE       equ     2
ROOM_GONE       equ     3

SHEET_X          equ     BOARD_X+14              ; the form: over the board
SHEET_Y          equ     BOARD_Y+20
SHEET_W          equ     BOARD_W-28
SHEET_H          equ     200
FORM_FIELD      equ     SHEET_Y+30               ; the first field's name, the field under it …
FORM_STEP       equ     38                      ; … and to the next
FORM_FIELD_H    equ     18
FORM_BUTTON     equ     SHEET_Y+172
FORM_BUTTON_W   equ     80

; ── The form: your name, the room, the server ───────────────────────────────

open_form:
        move.w  #1,form
        clr.w   form_sel
        move.l  #-1,form_cur
        move.w  #1,full
        rts

close_form:
        clr.w   form
        clr.l   net_msg
        move.w  #1,full
        rts

; Field D0 → A0 its text, D4 its room (bytes, the 0 too)
form_field:
        lea     form_texts,a0
        move.l  4(a0,d0.w*8),d4
        move.l  (a0,d0.w*8),a0
        rts

; A key in the form: D1, D2, D3 as EV_KEY has them
form_key:
        moveq   #0,d0
        move.w  form_sel,d0
        bsr     form_field
        move.l  form_cur,d5
        movem.l d1-d3,-(sp)
        rom     ROM_GUIFIELDKEY
        movem.l (sp)+,d1-d3
        tst.l   d0
        bmi.s   .other
        btst    #GFK_CHANGED,d0
        beq.s   .same
        clr.l   net_msg
.same:  and.l   #$FFFF,d0
        move.l  d0,form_cur
        bra.s   .drawn
.other: cmp.w   #KEY_ESC,d2
        bne.s   .notesc
        bsr     close_form
        bra     redraw
.notesc:
        cmp.w   #KEY_RETURN,d2
        beq     connect
        cmp.w   #KEY_ENTER,d2
        beq     connect
        moveq   #1,d0                           ; the next field, or the one before
        cmp.w   #KEY_DOWN,d2
        beq.s   .move
        cmp.w   #KEY_TAB,d2
        bne.s   .nottab
        btst    #0,d3
        beq.s   .move
        bra.s   .back
.nottab:
        cmp.w   #KEY_UP,d2
        bne     none
.back:  moveq   #2,d0
.move:  add.w   form_sel,d0
        cmp.w   #3,d0
        blo.s   .there
        subq.w  #3,d0
.there: move.w  d0,form_sel
        move.l  #-1,form_cur
.drawn: st      changed
        bra     redraw

; A press at D1, D2 with the form open: a field, Connect, Cancel
form_press:
        move.l  d1,d6
        move.l  d2,d7
        sub.w   #FORM_BUTTON,d2
        bmi.s   .fields
        cmp.w   #20,d2
        bhs     none
        cmp.w   #SHEET_X+16,d1
        blt     none
        cmp.w   #SHEET_X+16+FORM_BUTTON_W,d1
        blt     connect
        cmp.w   #SHEET_X+SHEET_W-16-FORM_BUTTON_W,d1
        blt     none
        cmp.w   #SHEET_X+SHEET_W-16,d1
        bge     none
        bsr     close_form
        bra     redraw
.fields:
        cmp.w   #SHEET_X+16,d1
        blt     none
        cmp.w   #SHEET_X+SHEET_W-16,d1
        bge     none
        move.w  d7,d0
        sub.w   #FORM_FIELD,d0
        bmi     none
        ext.l   d0
        divu.w  #FORM_STEP,d0
        cmp.w   #3,d0
        bhs     none
        and.l   #$FFFF,d0
        moveq   #-1,d5                          ; (the cursor as it was drawn there)
        cmp.w   form_sel,d0
        bne.s   .another
        move.l  form_cur,d5
.another:
        move.w  d0,form_sel
        bsr     form_field
        moveq   #0,d2
        move.w  d6,d2
        move.l  #SHEET_X+16,d1
        move.l  #SHEET_W-32,d3
        rom     ROM_GUIFIELDHIT
        move.l  d0,form_cur
        st      changed
        bra     redraw

draw_form:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  #SHEET_X,d1
        move.l  #SHEET_Y,d2
        move.l  #SHEET_W,d3
        move.l  #SHEET_H,d4
        moveq   #C_BAND,d5
        rom     ROM_GFXFILL
        move.l  #SHEET_X,d1
        move.l  #SHEET_Y,d2
        move.l  #SHEET_W,d3
        move.l  #SHEET_H,d4
        moveq   #C_BANDEDGE,d5
        rom     ROM_GFXFRAME
        lea     txt_f_title,a0
        moveq   #SHEET_Y+9,d2
        move.l  #C_GOLD,d3
        moveq   #STYLE_BOLD,d4
        bsr     on_board
        moveq   #0,d7                           ; the fields, their names over them
        move.l  #FORM_FIELD,d6
        lea     form_names,a3
.field: move.l  (a3)+,a0
        move.l  #SHEET_X+17,d1
        move.l  d6,d2
        move.l  #C_DIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  d7,d0
        bsr     form_field
        moveq   #-1,d5
        cmp.w   form_sel,d7
        bne.s   .nocur
        move.l  form_cur,d5
        bpl.s   .nocur
        move.l  a0,a1                           ; (its end: how many letters there are)
        moveq   #0,d5
.count: move.b  (a1)+,d0
        beq.s   .nocur
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .count
        addq.l  #1,d5
        bra.s   .count
.nocur: move.l  #SHEET_X+16,d1
        move.l  d6,d2
        add.l   #12,d2
        move.l  #SHEET_W-32,d3
        moveq   #FORM_FIELD_H,d4
        rom     ROM_GUIFIELD
        add.l   #FORM_STEP,d6
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .field
        move.l  net_msg,d0                      ; what went wrong, or what the field is for
        beq.s   .help
        move.l  d0,a0
        move.l  #FORM_BUTTON-22,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        bsr     on_board
        bra.s   .buttons
.help:  moveq   #0,d0
        move.w  form_sel,d0
        lea     form_help,a3
        move.l  (a3,d0.w*8),a0
        move.l  #FORM_BUTTON-31,d2
        move.l  #C_WHITE,d3
        moveq   #0,d4
        bsr     on_board
        move.l  4(a3,d0.w*8),a0
        move.l  #FORM_BUTTON-20,d2
        bsr     on_board
.buttons:
        lea     txt_f_connect,a0
        move.l  #SHEET_X+16,d1
        move.l  #FORM_BUTTON,d2
        moveq   #FORM_BUTTON_W,d3
        moveq   #20,d4
        moveq   #1,d5
        rom     ROM_GUIBUTTON
        lea     txt_f_cancel,a0
        move.l  #SHEET_X+SHEET_W-16-FORM_BUTTON_W,d1
        move.l  #FORM_BUTTON,d2
        moveq   #FORM_BUTTON_W,d3
        moveq   #20,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        movem.l (sp)+,d0-d7/a0-a3
        rts

; ── Into the room and out of it ─────────────────────────────────────────────

; What the form says: the room opened, the game put away meanwhile; or what went wrong said in the form
connect:
        lea     net_addr,a1                     ; link://[server/]eclipse[-room]?2
        lea     txt_link,a0
        bsr     append
        lea     keep+K_SERVER,a0
        tst.b   (a0)
        beq.s   .here
        move.l  a0,a2                           ; (an address from a browser: what is after its //)
.slashes:
        move.b  (a2)+,d0
        beq.s   .server
        cmp.b   #'/',d0
        bne.s   .slashes
        cmp.b   (a2),d0
        bne.s   .server
        lea     1(a2),a0
.server:
        move.b  (a0)+,d0
        beq.s   .served
        cmp.b   #' ',d0
        beq.s   .server
        cmp.b   #'/',d0
        beq.s   .served
        move.b  d0,(a1)+
        bra.s   .server
.served:
        move.b  #'/',(a1)+
.here:  lea     txt_game,a0
        bsr     append
        lea     keep+K_ROOM,a0
        tst.b   (a0)
        beq.s   .anyone
        move.b  #'-',(a1)+
.room:  move.b  (a0)+,d0                        ; (as small letters, and - for what a link's name cannot have)
        beq.s   .anyone
        cmp.b   #'A',d0
        blo.s   .small
        cmp.b   #'Z',d0
        bhi.s   .small
        or.b    #$20,d0
.small: cmp.b   #'a',d0
        blo.s   .digit
        cmp.b   #'z',d0
        bls.s   .good
.digit: cmp.b   #'0',d0
        blo.s   .bad
        cmp.b   #'9',d0
        bls.s   .good
.bad:   moveq   #'-',d0
.good:  move.b  d0,(a1)+
        bra.s   .room
.anyone:
        lea     txt_places,a0
        bsr     append
        lea     net_vars,a0
        moveq   #(net_vars_end-net_vars)/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        move.w  #-1,net_move
        clr.l   net_msg
        lea     net_addr,a0
        moveq   #0,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,net_h
        move.w  #NET,mode
        clr.w   form
        bsr     new_game                        ; (the board as it begins, till the other is there)
        bra     redraw
.no:    bsr     net_why
        st      changed
        bra     redraw

; Out of the room
net_leave:
        movem.l d0-d1/a0-a1,-(sp)
        cmp.w   #NET,mode
        bne.s   .done
        move.l  net_h,d1
        rom     ROM_CLOSE
        move.w  keep+K_MODE,mode
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The link broke: the game from before it back, and the form with what happened
net_lost:
        move.l  net_err,-(sp)
        bsr     net_leave
        bsr     restore
        bsr     open_form
        move.l  (sp)+,d0
        bra     net_why

; D0 = an error of the link's (or NET_OTHERS) → net_msg: its words
net_why:
        movem.l d1/a0,-(sp)
        lea     net_whys,a0
.why:   move.l  (a0)+,d1
        beq.s   .found                          ; (any other)
        cmp.l   d1,d0
        beq.s   .found
        addq.l  #4,a0
        bra.s   .why
.found: move.l  (a0),net_msg
        movem.l (sp)+,d1/a0
        rts

; ── Each frame in the room ──────────────────────────────────────────────────

net_tick:
        tst.w   net_waved
        beq.s   .waved
        subq.w  #1,net_waved
        bne.s   .waved
        move.w  #1,panel
.waved: bsr     net_poll
        tst.l   net_err
        bne     net_lost
        rts

; The discs are still and the game goes on: the other is given it if they need it; their move is made
net_turn:
        movem.l d0-d1/a0,-(sp)
        tst.w   net_owe
        beq.s   .move
        clr.w   net_owe
        bsr     net_say_game
.move:  move.w  net_move,d0
        bmi.s   .done
        move.w  #-1,net_move
        tst.w   net_ready
        beq.s   .done
        bsr     count_discs                     ; the same board there?
        move.w  suns,d1
        add.w   moons,d1
        cmp.w   net_ply,d1
        bne.s   .differ
        move.w  turn,d1
        cmp.w   net_side,d1
        beq.s   .differ
        lea     legal,a0
        tst.b   (a0,d0.w)
        beq.s   .differ
        bsr     put_disc
        bra.s   .done
.differ:
        clr.w   net_ready                       ; no: theirs, please
        clr.w   net_game
        bsr     net_say_hello
        move.w  #1,full
.done:  movem.l (sp)+,d0-d1/a0
        rts

; What has come read, and each whole word in it heeded; a move of theirs is made first, what is after it waits
net_poll:
        movem.l d0-d3/d6-d7/a0-a2,-(sp)
.words: lea     net_buf,a2
        move.w  net_n,d7
.word:  tst.w   net_move
        bpl.s   .rest
        tst.l   net_err
        bne.s   .rest
        cmp.w   #2,d7
        blo.s   .rest
        moveq   #0,d6
        move.b  1(a2),d6
        addq.w  #2,d6                           ; from whom, its length, so many bytes
        cmp.w   d6,d7
        blo.s   .rest
        bsr     net_word
        add.w   d6,a2
        sub.w   d6,d7
        bra.s   .word
.rest:  move.w  d7,net_n                        ; (the rest to the front)
        beq.s   .kept
        lea     net_buf,a0
        move.w  d7,d0
        subq.w  #1,d0
.keep:  move.b  (a2)+,(a0)+
        dbf     d0,.keep
.kept:  tst.w   net_move
        bpl.s   .done
        tst.l   net_err
        bne.s   .done
        lea     net_buf,a0
        moveq   #0,d3
        move.w  net_n,d3
        add.l   d3,a0
        move.l  #NET_BUF,d2
        sub.l   d3,d2
        move.l  net_h,d1
        rom     ROM_READ
        tst.l   d0
        beq.s   .done
        bmi.s   .lost
        add.w   d0,net_n
        bra     .words
.lost:  move.l  d0,net_err
.done:  movem.l (sp)+,d0-d3/d6-d7/a0-a2
        rts

; A2 = a word: from whom, its length, what it says
net_word:
        movem.l d0-d5/a0-a3,-(sp)
        moveq   #0,d5
        move.b  (a2)+,d5                        ; D5: from whom
        moveq   #0,d4
        move.b  (a2)+,d4                        ; D4: how many bytes
        beq     .done
        moveq   #0,d0
        move.b  (a2)+,d0                        ; D0: which …
        subq.w  #1,d4                           ; … and how many after it
        tst.w   d5
        beq     .news
        cmp.w   net_other,d5
        bne     .done
        cmp.w   #EM_MOVE,d0
        beq     .move
        cmp.w   #EM_HELLO,d0
        beq     .hello
        cmp.w   #EM_GAME,d0
        beq     .game
        cmp.w   #EM_AGAIN,d0
        beq     .again
        cmp.w   #EM_WAVE,d0
        bne     .done
        move.w  #WAVE_TIME,net_waved
        move.w  #1,panel
        bsr     sound_wave
        bra     .done

.move:  cmp.w   #3,d4
        bne     .done
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.w   net_no,d0
        bne     .done
        move.b  (a2)+,d0
        move.w  d0,net_ply
        move.b  (a2)+,d0
        cmp.w   #64,d0
        bhs     .done
        move.w  d0,net_move
        bra     .done

.hello: cmp.w   #2,d4
        blo     .done
        cmp.b   #NET_VERSION,(a2)+
        beq.s   .version
        move.l  #NET_OTHERS,net_err
        bra     .done
.version:
        move.b  (a2)+,d3                        ; D3: they have the game
        subq.w  #2,d4
        cmp.w   #NAME_MAX,d4
        bls.s   .name
        moveq   #NAME_MAX,d4
.name:  lea     net_name,a0
        moveq   #0,d2                           ; (D2: another name than before)
.letter:
        subq.w  #1,d4
        bmi.s   .named
        move.b  (a2)+,d0
        cmp.b   #' ',d0                         ; (nothing that is no letter)
        bhs.s   .put
        moveq   #'?',d0
.put:   cmp.b   (a0),d0
        beq.s   .on
        moveq   #1,d2
.on:    move.b  d0,(a0)+
        bra.s   .letter
.named: tst.b   (a0)
        beq.s   .end
        moveq   #1,d2
.end:   clr.b   (a0)
        tst.w   d2
        beq.s   .who
        clr.l   net_won                         ; (somebody else: nothing won or lost yet)
        clr.w   net_won+4
.who:   move.w  #1,full
        tst.b   d3
        bne     .done                           ; (it comes)
        tst.w   net_game
        beq.s   .none
        move.w  #1,net_owe
        bra     .done
.none:  bsr     net_begin
        bra     .done

.game:  cmp.w   #EM_GAME_LEN-1,d4
        bne     .done
        bsr     clear_game
        moveq   #0,d0
        move.b  (a2)+,d0
        move.w  d0,net_no
        moveq   #SUN,d1
        move.b  (a2)+,d0
        cmp.w   net_me,d0
        beq.s   .side
        moveq   #MOON,d1
.side:  move.w  d1,net_side
        moveq   #MOON,d1
        cmp.b   #SUN,(a2)+
        bne.s   .turn
        moveq   #SUN,d1
.turn:  move.w  d1,turn
        move.b  (a2)+,d0
        ext.w   d0
        cmp.w   #64,d0
        blt.s   .last
        moveq   #-1,d0
.last:  move.w  d0,last
        moveq   #0,d2
.cell:  move.w  d2,d0
        bsr     place_of
        lea     bd,a0
        move.b  (a2)+,d0
        cmp.b   #MOON,d0
        bls.s   .disc
        moveq   #0,d0
.disc:  move.b  d0,(a0,d1.w)
        addq.w  #1,d2
        cmp.w   #64,d2
        blo.s   .cell
        bsr     show_board
        bsr     find_legal
        bsr     net_playing
        bra     .done

.again: cmp.w   #1,d4
        bne     .done
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.w   net_no,d0
        bne     .done
        move.w  #1,net_wants
        move.w  #1,full
        tst.w   net_want
        beq.s   .done
        bsr     net_next
        bra.s   .done

.news:  cmp.w   #1,d4
        bne.s   .done
        moveq   #0,d1
        move.b  (a2)+,d1
        cmp.w   #ROOM_YOU,d0
        bne.s   .notyou
        move.w  d1,net_me
        move.w  #1,full
        bra.s   .done
.notyou:
        cmp.w   #ROOM_HERE,d0
        bne.s   .gone
        cmp.w   net_me,d1
        beq.s   .done
        move.w  d1,net_other
        bsr     net_say_hello
        bsr     sound_hint
        bra.s   .done
.gone:  cmp.w   #ROOM_GONE,d0
        bne.s   .done
        cmp.w   net_other,d1
        bne.s   .done
        clr.w   net_other
        clr.w   net_ready
        clr.w   net_want
        clr.w   net_wants
        clr.w   net_owe
        move.w  #1,full
        bsr     sound_pass
.done:  movem.l (sp)+,d0-d5/a0-a3
        rts

; Neither has a game: the one with the lower number begins one, chance says who has the suns
net_begin:
        movem.l d0,-(sp)
        move.w  net_me,d0
        cmp.w   net_other,d0
        bhs.s   .done
        bsr     random
        and.w   #1,d0
        addq.w  #1,d0
        move.w  d0,net_side
        bsr     net_new
        bsr     net_say_game
.done:  movem.l (sp)+,d0
        rts

; Both want another: the suns change sides
net_next:
        eor.w   #3,net_side
net_new:
        move.l  d0,-(sp)
        bsr     new_game
        move.w  net_no,d0
        addq.b  #1,d0
        move.w  d0,net_no
        move.l  (sp)+,d0
; A game goes on, both there
net_playing:
        clr.w   net_want
        clr.w   net_wants
        move.w  #-1,net_move
        move.w  #1,net_game
        move.w  #1,net_ready
        move.w  #1,full
        rts

; The game is over: whoever came meanwhile, and waits for it, gets another
net_over:
        clr.w   net_game
        tst.w   net_owe
        beq.s   .done
        clr.w   net_owe
        bsr     net_say_hello
        bsr     net_begin
.done:  rts

; ── What is said ────────────────────────────────────────────────────────────

net_say_hello:
        movem.l d0/a0-a1,-(sp)
        lea     net_out+1,a1
        move.b  #EM_HELLO,(a1)+
        move.b  #NET_VERSION,(a1)+
        move.b  net_game+1,(a1)+
        lea     keep+K_NAME,a0
        tst.b   (a0)
        bne.s   .name
        lea     txt_player,a0
.name:  bsr     append
        bra     net_out_a1

net_say_game:
        movem.l d0/a0-a1,-(sp)
        movem.l d1-d2,-(sp)
        lea     net_out+1,a1
        move.b  #EM_GAME,(a1)+
        move.b  net_no+1,(a1)+
        move.b  net_me+1,d0
        cmp.w   #SUN,net_side
        beq.s   .suns
        move.b  net_other+1,d0
.suns:  move.b  d0,(a1)+
        move.b  turn+1,(a1)+
        move.b  last+1,(a1)+
        moveq   #0,d2
        lea     bd,a0
.cell:  move.w  d2,d0
        bsr     place_of
        move.b  (a0,d1.w),(a1)+
        addq.w  #1,d2
        cmp.w   #64,d2
        blo.s   .cell
        movem.l (sp)+,d1-d2
        move.w  #1,net_ready
        move.w  #1,full
        bra.s   net_out_a1

; Your disc in cell D0
net_say_move:
        movem.l d0/a0-a1,-(sp)
        lea     net_out+1,a1
        move.b  #EM_MOVE,(a1)+
        move.b  net_no+1,(a1)+
        bsr     count_discs
        move.w  suns,d0
        add.w   moons,d0
        move.b  d0,(a1)+
        move.b  3(sp),(a1)+                     ; (D0 as it came)
        bra.s   net_out_a1

net_say_again:
        movem.l d0/a0-a1,-(sp)
        lea     net_out+1,a1
        move.b  #EM_AGAIN,(a1)+
        move.b  net_no+1,(a1)+
        bra.s   net_out_a1

net_say_wave:
        movem.l d0/a0-a1,-(sp)
        lea     net_out+1,a1
        move.b  #EM_WAVE,(a1)+

; The word from net_out + 1 to A1, its length put before it, to the other; then D0, A0 and A1 from the stack
net_out_a1:
        movem.l d1-d3,-(sp)
        lea     net_out,a0
        move.l  a1,d2
        sub.l   a0,d2                           ; (with its length)
        move.b  d2,d0
        subq.b  #1,d0
        move.b  d0,(a0)
        move.l  d2,d3
        move.l  net_h,d1
        rom     ROM_WRITE
        cmp.l   d3,d0
        beq.s   .done
        tst.l   d0
        bmi.s   .error
        moveq   #ERR_IO,d0                      ; (not all of it: nothing goes out any more)
.error: move.l  d0,net_err
.done:  movem.l (sp)+,d1-d3
        movem.l (sp)+,d0/a0-a1
        rts

; ── Its words ───────────────────────────────────────────────────────────────

; → A0, A1: what the band over the board says while there is nobody to play with
net_band:
        lea     txt_n_connecting,a0
        lea     txt_blank,a1
        tst.w   net_me
        beq.s   .done
        tst.w   net_other
        bne.s   .done
        tst.w   net_game
        beq.s   .nobody
        lea     line_buf,a1                     ; "Bo has gone"
        lea     net_name,a0
        bsr     append
        lea     txt_n_gone,a0
        bsr     append
        lea     line_buf,a0
        lea     txt_n_back,a1
        rts
.nobody:
        lea     txt_n_noroom,a1
        tst.b   keep+K_ROOM
        beq.s   .waiting
        lea     line_buf,a1                     ; "Room: stars"
        lea     txt_n_room,a0
        bsr     append
        lea     keep+K_ROOM,a0
        bsr     append
        lea     line_buf,a1
.waiting:
        lea     txt_n_waiting,a0
.done:  rts

; → A1: what it says under who has won
net_again:
        lea     txt_again,a1
        tst.w   net_want
        beq.s   .theirs
        lea     line_buf+40,a1                  ; "Waiting for Bo"
        lea     txt_n_waitfor,a0
        bsr     append
        lea     net_name,a0
        bsr     append
        lea     line_buf+40,a1
        rts
.theirs:
        tst.w   net_wants
        beq.s   .done
        lea     line_buf+40,a1                  ; "Bo wants to play again"
        lea     net_name,a0
        bsr     append
        lea     txt_n_wants,a0
        bsr     append
        lea     line_buf+40,a1
.done:  rts

        data

form_texts:
        dc.l    keep+K_NAME,NAME_MAX+1,keep+K_ROOM,ROOM_MAX+1,keep+K_SERVER,SERVER_MAX+1
form_names:
        dc.l    txt_f_name,txt_f_room,txt_f_server
form_help:
        dc.l    txt_h_name,txt_blank,txt_h_room1,txt_h_room2,txt_h_server1,txt_h_server2
net_whys:
        dc.l    ERR_NOT_FOUND,txt_w_none,ERR_ACCESS,txt_w_access,ERR_TOO_MANY,txt_w_many,ERR_NO_NET,txt_w_nonet
        dc.l    ERR_BAD_ARG,txt_w_bad,ERR_CLOSED,txt_w_closed,NET_OTHERS,txt_w_version,0,txt_w_broke

txt_f_title:    dc.b    "Over the Net",0
txt_f_name:     dc.b    "Your name",0
txt_f_room:     dc.b    "Room",0
txt_f_server:   dc.b    "Server",0
txt_f_connect:  dc.b    "Connect",0
txt_f_cancel:   dc.b    "Cancel",0
txt_h_name:     dc.b    "What the other calls you",0
txt_h_room1:    dc.b    "Both give the same room and meet",0
txt_h_room2:    dc.b    "Blank: whoever else gives none",0
txt_h_server1:  dc.b    "Blank: another window on this",0
txt_h_server2:  dc.b    "computer; on the web, its server",0
txt_link:       dc.b    "link://",0
txt_game:       dc.b    "eclipse",0
txt_places:     dc.b    "?2",0
txt_player:     dc.b    "Player",0
txt_n_connecting:
                dc.b    "Connecting...",0
txt_n_waiting:  dc.b    "Waiting for the other",0
txt_n_room:     dc.b    "Room: ",0
txt_n_noroom:   dc.b    "No room: whoever comes",0
txt_n_gone:     dc.b    " has gone",0
txt_n_back:     dc.b    "The game waits for them",0
txt_n_waitfor:  dc.b    "Waiting for ",0
txt_n_wants:    dc.b    " wants to play again",0
txt_n_waves:    dc.b    " waves",0
txt_w_none:     dc.b    "No answer from that server",0
txt_w_access:   dc.b    "It was not allowed",0
txt_w_many:     dc.b    "Too many there now",0
txt_w_nonet:    dc.b    "No links there (WebSockets?)",0
txt_w_bad:      dc.b    "That is not a server",0
txt_w_closed:   dc.b    "The link was closed",0
txt_w_version:  dc.b    "Another Eclipse there: update",0
txt_w_broke:    dc.b    "The link broke",0
                even

        bss
form:           ds.w    1                       ; the form is open …
form_sel:       ds.w    1                       ; … its field …
form_cur:       ds.l    1                       ; … and the cursor in it (letters; −1 its end)
net_msg:        ds.l    1                       ; what went wrong, 0 nothing
net_h:          ds.l    1                       ; the link's handle
net_vars:                                       ; cleared when a room is entered:
net_err:        ds.l    1                       ; the link's error
net_me:         ds.w    1                       ; your number, 0 not told yet …
net_other:      ds.w    1                       ; … and the other's, 0 nobody
net_side:       ds.w    1                       ; what you have: SUN, MOON
net_no:         ds.w    1                       ; the game's number (0–255)
net_game:       ds.w    1                       ; a game goes on …
net_ready:      ds.w    1                       ; … and both are there with it
net_owe:        ds.w    1                       ; the other needs it sent
net_move:       ds.w    1                       ; their disc's cell, not put yet, −1 none …
net_ply:        ds.w    1                       ; … and how many discs there were
net_want:       ds.w    1                       ; you want another game …
net_wants:      ds.w    1                       ; … they do
net_waved:      ds.w    1                       ; frames they wave yet
net_won:        ds.w    3                       ; won, lost, even against them
net_n:          ds.w    1                       ; bytes in net_buf
net_name:       ds.b    NAME_MAX+2              ; what they are called
net_vars_end:
net_addr:       ds.b    80
net_out:        ds.b    80                      ; a word on its way out
net_buf:        ds.b    NET_BUF                 ; what has come
                even
        text
