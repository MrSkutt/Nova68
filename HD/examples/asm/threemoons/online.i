; Three Moons online: two or three, each on a machine of their own.
;
; They meet in a room of the link's (link://threemoons?3, on one computer, or
; link://<server>/threemoons-<room>?3 over the internet), where what one writes all the others read, in the same
; order everyone. The first in is White, then Red and Blue; a place nobody has the computer fights for. Nothing of
; the fight itself is sent, only what each player holds down: every machine works out the whole fight, and since
; each does the same with the same, the fights are the same fight.
;
; What a player does in a frame is for a frame a little later (net_delay, from how long a word takes there and
; back), so that it has come to the others by the time it is fought. A frame is fought when everyone's is there; if
; one is late, all wait. Now and then each tells the others a sum of how things stand: if they differ the match is
; stopped.
;
; The one with the lowest number in the room is its host, who says how many rounds win the match, and starts. All
; fight by the host's operator settings. Who comes last is not out, but fights on: the first with so many rounds has
; won. A player who goes leaves the fighter to the computer, from the first frame there is nothing of theirs for,
; which is the same everywhere.

        text
NET_PLACES      equ     N_FIGHT
NET_VERSION     equ     2                       ; another: they would not fight the same fight
NET_NAME        equ     8                       ; a player's name, at most …
NET_ROOM        equ     12                      ; … a room's …
NET_SERVER      equ     34                      ; … and a server's
NET_KEPT        equ     64                      ; frames of each player's keys kept
NET_BUF         equ     1024
NET_BETWEEN     equ     240                     ; frames from a round to the next
NET_MAGIC       equ     $544D4E31               ; "TMN1"
NET_APART       equ     -100                    ; (for net_why: the machines no longer agree)

; a word in the room: its length, then one of these and what it says
NM_HELLO        equ     1                       ; version, name
NM_STATUS       equ     2                       ; where they are (0 the room, 1 a match, 2 its end), frames there
                                                ; and back, the last match's number
NM_PING         equ     3                       ; a stamp
NM_PONG         equ     4                       ; whose, their stamp
NM_ROUNDS       equ     5                       ; the host's: rounds that win
NM_START        equ     6                       ; the host's: who fights (bits), delay, match, seed.l, opts
NM_INPUT        equ     7                       ; frame.b, what is held (bits IN_…)
NM_CHECK        equ     8                       ; which.b, sum.l
NM_START_LEN    equ     3+4+OPTS

; the room's own news (from number 0)
ROOM_YOU        equ     1
ROOM_HERE       equ     2
ROOM_GONE       equ     3

; ════════════════════════════════════════════════════════════════════════
; Before the room: what the others call you, which room, through which server
; ════════════════════════════════════════════════════════════════════════

; From the title; from a room that is no more by form_again, net_msg saying why
form_open:
        clr.l   net_msg
form_again:
        and.w   #$FFFF-INP_KEYPAD,INP+INP_CTRL  ; (letters are letters now: Z is not a kick)
        st      form_prev                       ; (keys held from before are not presses)
        move.w  #ST_FORM,state
.flush: tst.l   INP+INP_CHAR
        bne.s   .flush
        rts

run_form:
        bsr     fight_on
.char:  move.l  INP+INP_CHAR,d0
        beq.s   .typed
        bsr     form_type
        bra.s   .char
.typed: bsr     form_keys
        move.l  d0,d4
        btst    #4,d4                           ; Backspace
        beq.s   .noback
        bsr     form_field
        subq.w  #1,d1
        bmi.s   .noback
        clr.b   (a0,d1.w)
.noback:
        btst    #0,d4
        beq.s   .noup
        subq.w  #1,form_sel
        bpl.s   .noup
        move.w  #2,form_sel
.noup:  btst    #1,d4
        beq.s   .nodown
        addq.w  #1,form_sel
        cmp.w   #3,form_sel
        blo.s   .nodown
        clr.w   form_sel
.nodown:
        btst    #3,d4                           ; Esc
        bne.s   .back
        btst    #2,d4                           ; Return
        beq.s   .done
        bsr     net_save
        bsr     net_join
        bmi.s   .done                           ; (no: said in the form)
        or.w    #INP_KEYPAD,INP+INP_CTRL
        bra     room_open
.back:  bsr     net_save
        clr.l   net_msg
        or.w    #INP_KEYPAD,INP+INP_CTRL
        move.w  #ST_TITLE,state
        clr.w   state_t
.done:  rts

; → D0: the form's keys pressed this frame (or a controller's): 0 up, 1 down, 2 Return, 3 Esc, 4 Backspace (again
; and again while it is held), 5 left, 6 right
form_keys:
        movem.l d1-d2/a0,-(sp)
        lea     INP,a0
        moveq   #0,d0
        move.w  INP_PAD+PAD_BUTTONS(a0),d1
        cmp.w   #ST_NAME,state                  ; (a name among the best: the other controller writes it, too)
        bne.s   .one
        or.w    INP_PAD+INP_PAD_SIZE+PAD_BUTTONS(a0),d1
.one:   btst    #2,INP_KEYS+10(a0)              ; Up ($52)
        bne.s   .up
        btst    #10,d1
        beq.s   .noup
.up:    bset    #0,d0
.noup:  btst    #1,INP_KEYS+10(a0)              ; Down ($51)
        bne.s   .down
        btst    #11,d1
        beq.s   .nodown
.down:  bset    #1,d0
.nodown:
        btst    #0,INP_KEYS+10(a0)              ; Left ($50)
        bne.s   .left
        btst    #12,d1
        beq.s   .noleft
.left:  bset    #5,d0
.noleft:
        btst    #7,INP_KEYS+9(a0)               ; Right ($4F)
        bne.s   .right
        btst    #13,d1
        beq.s   .noright
.right: bset    #6,d0
.noright:
        btst    #0,INP_KEYS+5(a0)               ; Return ($28)
        bne.s   .go
        move.w  d1,d2
        and.w   #PAD_A|PAD_START,d2
        beq.s   .nogo
.go:    bset    #2,d0
.nogo:  btst    #1,INP_KEYS+5(a0)               ; Esc ($29)
        bne.s   .esc
        and.w   #PAD_B|PAD_BACK,d1
        beq.s   .noesc
.esc:   bset    #3,d0
.noesc: btst    #2,INP_KEYS+5(a0)               ; Backspace ($2A)
        bne.s   .back
        clr.w   form_held
        bra.s   .new
.back:  addq.w  #1,form_held
        cmp.w   #24,form_held
        blo.s   .first
        subq.w  #3,form_held                    ; (held: again)
        bra.s   .new
.first: bset    #4,d0
.new:   move.b  form_prev,d1
        move.b  d0,form_prev
        not.b   d1
        and.b   d1,d0
        movem.l (sp)+,d1-d2/a0
        rts

; → A0 = the field chosen, D1 = its letters, D2 = how many it can have
form_field:
        move.w  form_sel,d1
        lea     form_fields(pc),a0
        move.l  4(a0,d1.w*8),d2
        move.l  (a0,d1.w*8),a0
        moveq   #-1,d1
.len:   addq.w  #1,d1
        tst.b   (a0,d1.w)
        bne.s   .len
        rts
form_fields:
        dc.l    net_name,NET_NAME,net_room,NET_ROOM,net_server,NET_SERVER

; D0 = a letter typed: into the field chosen, if it can be there (A–Z, 0–9, - and ., in a server's : too)
form_type:
        movem.l d0-d2/a0,-(sp)
        cmp.l   #'z',d0
        bhi.s   .done
        cmp.w   #'a',d0
        blo.s   .upper
        sub.w   #32,d0
.upper: cmp.w   #'A',d0
        blo.s   .digit
        cmp.w   #'Z',d0
        bls.s   .ok
        bra.s   .done
.digit: cmp.w   #':',d0
        beq.s   .colon
        bhi.s   .done
        cmp.w   #'0',d0
        bhs.s   .ok
        cmp.w   #'-',d0
        beq.s   .ok
        cmp.w   #'.',d0
        beq.s   .ok
        bra.s   .done
.colon: cmp.w   #2,form_sel
        bne.s   .done
.ok:    bsr     form_field
        cmp.w   d2,d1
        bhs.s   .done
        move.b  d0,(a0,d1.w)
        clr.b   1(a0,d1.w)
.done:  movem.l (sp)+,d0-d2/a0
        rts

draw_form:
        lea     txt_onl(pc),a0
        moveq   #40,d2
        moveq   #1,d3
        bsr     text_c
        moveq   #0,d6                           ; each field: its word, what is in it (or what that means)
.field: move.w  d6,d2
        mulu.w  #30,d2
        add.w   #90,d2
        lea     form_words(pc),a3
        lea     (a3,d6.w*8),a3
        moveq   #0,d3
        cmp.w   form_sel,d6
        bne.s   .word
        moveq   #1,d3
.word:  move.l  (a3)+,a0
        moveq   #40,d1
        bsr     text
        lea     form_fields(pc),a0
        move.l  (a0,d6.w*8),a0
        lea     line_buf,a1
        clr.b   (a1)
        tst.b   (a0)
        bne.s   .some
        cmp.w   form_sel,d6                     ; (empty, and chosen: only the cursor)
        beq.s   .cursor
        move.l  (a3),a0
.some:  bsr     copy
        cmp.w   form_sel,d6
        bne.s   .show
.cursor:
        btst    #4,clock+1
        bne.s   .show
        move.b  #'_',(a1)+
        clr.b   (a1)
.show:  lea     line_buf,a0
        move.w  #140,d1
        bsr     text
        addq.w  #1,d6
        cmp.w   #3,d6
        blo.s   .field
        move.w  form_sel,d0                     ; what the one chosen is
        lea     form_help(pc),a0
        move.l  (a0,d0.w*4),a0
        move.w  #196,d2
        moveq   #0,d3
        bsr     text_c
        move.l  net_msg,d0                      ; what went wrong
        beq.s   .well
        move.l  d0,a0
        move.w  #236,d2
        moveq   #2,d3
        bsr     text_c
.well:  lea     txt_formkeys(pc),a0
        move.w  #334,d2
        moveq   #0,d3
        bra     text_c

; The name, the room and the server, kept in threemoons.net beside the game
net_load:
        movem.l d0-d1/a0-a1,-(sp)
        lea     net_file(pc),a0
        lea     net_kept,a1
        moveq   #NET_KEEP,d1
        rom     ROM_LOAD
        cmp.l   #NET_KEEP,d0
        bne.s   .new
        cmp.l   #NET_MAGIC,net_kept
        beq.s   .done
.new:   lea     net_kept,a0
        moveq   #NET_KEEP/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        move.l  #NET_MAGIC,net_kept
.done:  clr.b   net_name+NET_NAME               ; (whatever was in the file, they end)
        clr.b   net_room+NET_ROOM
        clr.b   net_server+NET_SERVER
        movem.l (sp)+,d0-d1/a0-a1
        rts

net_save:
        movem.l d0-d2/a0,-(sp)
        lea     net_file(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     net_kept,a0
        moveq   #NET_KEEP,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Into the room and out of it
; ════════════════════════════════════════════════════════════════════════

; → N set: it could not be opened (net_msg says why)
net_join:
        movem.l d0-d1/a0-a1,-(sp)
        clr.l   net_msg
        lea     net_addr,a1                     ; link://[server/]threemoons[-room]?3
        lea     txt_link(pc),a0
        bsr     copy
        tst.b   net_server
        beq.s   .here
        lea     net_server,a0
        bsr     copy
        move.b  #'/',(a1)+
.here:  lea     txt_game(pc),a0
        bsr     copy
        tst.b   net_room
        beq.s   .anyone
        move.b  #'-',(a1)+
        lea     net_room,a0
        bsr     copy
.anyone:
        lea     txt_places(pc),a0
        bsr     copy
        lea     net_vars,a0                     ; nobody there yet
        move.w  #(net_vars_end-net_vars)/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        lea     net_addr,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,net_h
        move.w  #1,net_on
        movem.l (sp)+,d0-d1/a0-a1
        move.w  #0,ccr
        rts
.no:    bsr     net_why
        movem.l (sp)+,d0-d1/a0-a1
        move.w  #8,ccr
        rts

; Out of the room: the link closed
net_leave:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     net_rest
        clr.w   net_done
        tst.w   net_on
        beq.s   .done
        clr.w   net_on
        clr.w   net_run
        clr.w   net_go
        move.l  net_h,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Your own settings again, after a match by the host's
net_rest:
        tst.w   net_lent
        beq.s   .done
        clr.w   net_lent
        movem.l d0/a0-a1,-(sp)
        lea     net_ownopts,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.opts:  move.b  (a0)+,(a1)+
        dbf     d0,.opts
        bsr     use_options
        movem.l (sp)+,d0/a0-a1
.done:  rts

; D0 = an error of the link's (or NET_APART) → net_msg: its words
net_why:
        movem.l d1/a0,-(sp)
        lea     net_whys(pc),a0
.why:   move.l  (a0)+,d1
        beq.s   .found                          ; (any other)
        cmp.l   d1,d0
        beq.s   .found
        addq.l  #4,a0
        bra.s   .why
.found: move.l  (a0),net_msg
        movem.l (sp)+,d1/a0
        rts

; The link is no more: the form again, with the reason
net_lost:
        move.l  net_err,d0
        bsr     net_why
        bsr     net_leave
        bsr     demo
        bra     form_again

; ════════════════════════════════════════════════════════════════════════
; The room: who is there, how long the match is, and the host starts
; ════════════════════════════════════════════════════════════════════════

room_open:
        bsr     net_rest
        clr.w   net_run
        clr.w   net_off
        bsr     demo
        move.w  #ST_ROOM,state
        moveq   #0,d0
        bsr     net_state
        bsr     net_host
        cmp.w   net_me,d0
        beq     net_say_rounds                  ; (the host's: told at once)
        rts

run_room:
        bsr     fight_on
        bsr     net_tick
        tst.l   net_err
        bne     net_lost
        tst.w   net_go
        bne     net_setup
        tst.w   esc_new
        bne.s   .leave
        bsr     net_host                        ; the host's keys
        tst.w   d0
        beq.s   .done
        cmp.w   net_me,d0
        bne.s   .done
        moveq   #0,d0
        move.b  opts+OPT_ROUNDS,d0
        btst    #IN_LEFT,new1+1
        beq.s   .noleft
        subq.w  #1,d0
.noleft:
        btst    #IN_RIGHT,new1+1
        beq.s   .noright
        addq.w  #1,d0
.noright:
        cmp.b   opts+OPT_ROUNDS,d0
        beq.s   .start
        cmp.w   #5,d0                           ; (−1 is too large as well)
        bhs.s   .start
        move.b  d0,opts+OPT_ROUNDS
        clr.l   net_msg
        bsr     net_say_rounds
        moveq   #0,d0
        bsr     sfx
.start: tst.w   start_new
        beq.s   .done
        bsr     net_ready
        bne.s   .not
        bsr     net_start
        bra     net_setup
.not:   moveq   #4,d0                           ; (alone, or one still fighting: a thud)
        bra     sfx_on
.leave: clr.l   net_msg
        bsr     net_leave
        bra     form_again
.done:  rts

; → Z set: a match can start: two or more, all with the same game, none in a match
net_ready:
        movem.l d0-d2/a0-a1,-(sp)
        lea     net_ver,a0
        lea     net_where,a1
        moveq   #0,d1
        moveq   #NET_PLACES-1,d0
.each:  btst    d0,net_there
        beq.s   .next
        addq.w  #1,d1
        cmp.b   #NET_VERSION,(a0,d0.w)
        bne.s   .no
        cmp.b   #1,(a1,d0.w)
        beq.s   .no
.next:  dbf     d0,.each
        cmp.w   #2,d1
        blo.s   .no
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  tst.l   d0
        movem.l (sp)+,d0-d2/a0-a1               ; (movem leaves the flags)
        rts

draw_room:
        lea     line_buf,a1                     ; ROOM: ANYONE
        lea     txt_room(pc),a0
        bsr     copy
        lea     net_room,a0
        tst.b   (a0)
        bne.s   .room
        lea     txt_anyone(pc),a0
.room:  bsr     copy
        lea     line_buf,a0
        moveq   #34,d2
        moveq   #1,d3
        bsr     text_c
        lea     net_server,a0
        moveq   #56,d2
        moveq   #0,d3
        bsr     text_c
        bsr     net_host
        move.w  d0,d7                           ; D7: the host
        moveq   #0,d6                           ; each place: its fighter, who
.place: move.w  d6,d2
        mulu.w  #28,d2
        add.w   #96,d2                          ; D2: its line
        lea     name_sets(pc),a1
        move.w  (a1,d6.w*2),d3
        lea     names(pc),a0
        lea     (a0,d6.w*8),a0
        moveq   #50,d1
        bsr     text
        moveq   #0,d3
        btst    d6,net_there
        bne.s   .there
        lea     txt_computer(pc),a0             ; (nobody: the computer fights)
        move.w  #150,d1
        bsr     text
        bra     .next
.there: move.w  d6,d0
        bsr     net_name_of
        move.w  #150,d1
        bsr     text
        move.w  d6,d0
        addq.w  #1,d0
        lea     txt_you(pc),a0
        cmp.w   net_me,d0
        beq.s   .what
        lea     net_ver,a0
        move.b  (a0,d6.w),d1
        beq.s   .host                           ; (not said yet)
        lea     txt_version(pc),a0
        cmp.b   #NET_VERSION,d1
        bne.s   .what
        lea     net_rtt,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        beq.s   .host
        mulu.w  #50,d0                          ; there and back: frames, in milliseconds
        divu.w  #3,d0
        ext.l   d0
        bsr     number
        lea     line_buf,a1
        bsr     copy
        lea     txt_ms(pc),a0
        bsr     copy
        lea     line_buf,a0
.what:  move.w  #290,d1
        bsr     text
.host:  move.w  #512,d1
        lea     net_where,a0
        cmp.b   #1,(a0,d6.w)
        beq.s   .fights
        move.w  d6,d0
        addq.w  #1,d0
        cmp.w   d7,d0
        bne.s   .next
        lea     txt_host(pc),a0
        bra.s   .role
.fights:
        lea     txt_fights(pc),a0
        moveq   #2,d3
.role:  bsr     text
.next:  addq.w  #1,d6
        cmp.w   #NET_PLACES,d6
        blo     .place
        lea     line_buf,a1                     ; < FIRST TO 3 ROUNDS > (the arrows the host's)
        moveq   #0,d0
        move.w  net_rounds,d0
        cmp.w   net_me,d7
        bne.s   .theirs
        lea     txt_left(pc),a0
        bsr     copy
        moveq   #1,d0
        add.b   opts+OPT_ROUNDS,d0
.theirs:
        tst.w   d0
        beq.s   .unknown                        ; (not said yet)
        move.l  d0,d4
        lea     txt_firstto(pc),a0
        bsr     copy
        move.l  d4,d0
        bsr     number
        bsr     copy
        lea     txt_rounds(pc),a0
        cmp.w   #1,d4
        bne.s   .many
        lea     txt_around(pc),a0
.many:  bsr     copy
        cmp.w   net_me,d7
        bne.s   .length
        lea     txt_right(pc),a0
        bsr     copy
.length:
        lea     line_buf,a0
        move.w  #206,d2
        moveq   #1,d3
        bsr     text_c
.unknown:
        move.l  net_msg,d0                      ; what went wrong, or what is waited for
        beq.s   .well
        move.l  d0,a0
        moveq   #2,d3
        bra.s   .say
.well:  moveq   #0,d3
        lea     txt_joining(pc),a0
        tst.w   net_me
        beq.s   .say
        cmp.w   net_me,d7
        beq.s   .ours
        lea     line_buf,a1
        lea     txt_waitfor(pc),a0              ; WAITING FOR … TO START
        bsr     copy
        move.w  d7,d0
        subq.w  #1,d0
        bsr     net_name_of
        bsr     copy
        lea     txt_tostart(pc),a0
        bsr     copy
        lea     line_buf,a0
        bra.s   .say
.ours:  lea     txt_waiting(pc),a0
        bsr     net_ready
        bne.s   .say
        lea     txt_start(pc),a0
        btst    #5,clock+1                      ; (it asks for it)
        beq.s   .say
        moveq   #1,d3
.say:   move.w  #252,d2
        bsr     text_c
        lea     txt_hostkeys(pc),a0
        cmp.w   net_me,d7
        beq.s   .keys
        lea     txt_roomkeys(pc),a0
.keys:  move.w  #334,d2
        moveq   #0,d3
        bra     text_c

; D0 = a place (0–2) → A0 = the name of the one there, in a match who it was when it began (PLAYER 2 of one who
; gave none)
net_name_of:
        movem.l d0/a1,-(sp)
        and.w   #3,d0
        move.w  d0,-(sp)
        mulu.w  #NET_NAME+2,d0
        lea     net_names,a0
        tst.w   net_run
        beq.s   .room
        lea     net_who,a0
.room:  add.w   d0,a0
        move.w  (sp)+,d0
        tst.b   (a0)
        bne.s   .done
        lea     txt_players(pc),a0
        mulu.w  #10,d0
        add.w   d0,a0
.done:  movem.l (sp)+,d0/a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Words to the room and from it
; ════════════════════════════════════════════════════════════════════════

; → D0 = the host's number (the lowest there), 0 = nobody yet
net_host:
        move.l  d1,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        move.b  net_there,d1
        beq.s   .done
.next:  addq.w  #1,d0
        lsr.w   #1,d1
        bcc.s   .next
.done:  move.l  (sp)+,d1
        rts

; A0 = a word: its length and so many bytes, to all the others
net_send:
        movem.l d0-d3/a0,-(sp)
        moveq   #0,d2
        move.b  (a0),d2
        addq.l  #1,d2
        move.l  d2,d3
        move.l  net_h,d1
        rom     ROM_WRITE
        cmp.l   d3,d0
        beq.s   .done
        tst.l   net_err
        bne.s   .done
        tst.l   d0
        bmi.s   .error
        moveq   #ERR_IO,d0                      ; (not all of it: nothing goes out any more)
.error: move.l  d0,net_err
.done:  movem.l (sp)+,d0-d3/a0
        rts

net_say_hello:
        movem.l d0/a0-a1,-(sp)
        lea     net_out+1,a1
        move.b  #NM_HELLO,(a1)+
        move.b  #NET_VERSION,(a1)+
        lea     net_name,a0
        bsr     copy
        move.l  a1,d0
        sub.l   #net_out+1,d0
        lea     net_out,a0
        move.b  d0,(a0)
        bsr     net_send
        movem.l (sp)+,d0/a0-a1
        rts

; D0 = where you are now (0 the room, 1 a match, 2 its end): told
net_state:
        move.b  d0,net_mine
net_say_status:
        movem.l d0-d2/a0,-(sp)
        move.w  net_me,d1
        beq.s   .done
        lea     net_where-1,a0
        move.b  net_mine,(a0,d1.w)
        lea     net_rtt,a0                      ; the longest way to another and back
        moveq   #0,d0
        moveq   #NET_PLACES-1,d1
.far:   btst    d1,net_there
        beq.s   .next
        cmp.b   (a0,d1.w),d0
        bhs.s   .next
        move.b  (a0,d1.w),d0
.next:  dbf     d1,.far
        move.w  net_me,d1
        lea     net_far-1,a0
        move.b  d0,(a0,d1.w)
        lea     net_out,a0
        move.b  #4,(a0)
        move.b  #NM_STATUS,1(a0)
        move.b  net_mine,2(a0)
        move.b  d0,3(a0)
        move.b  net_matchno,4(a0)
        bsr     net_send
.done:  movem.l (sp)+,d0-d2/a0
        rts

net_say_rounds:
        movem.l d0/a0,-(sp)
        tst.w   net_me
        beq.s   .done
        lea     net_out,a0
        move.b  #2,(a0)
        move.b  #NM_ROUNDS,1(a0)
        move.b  opts+OPT_ROUNDS,d0
        addq.b  #1,d0
        move.b  d0,2(a0)
        bsr     net_send
.done:  movem.l (sp)+,d0/a0
        rts

; A frame in the room or at a match's end: what has come, and each half second how it is
net_tick:
        movem.l d0/a0,-(sp)
        addq.w  #1,net_clock
        bsr     net_poll
        tst.w   net_me
        beq.s   .done
        tst.l   net_err
        bne.s   .done
        move.w  net_clock,d0
        and.w   #31,d0
        bne.s   .done
        lea     net_out,a0
        move.b  #2,(a0)
        move.b  #NM_PING,1(a0)
        move.b  net_clock+1,2(a0)
        bsr     net_send
        bsr     net_say_status
        tst.b   net_mine                        ; (the host's rounds, from the room)
        bne.s   .done
        bsr     net_host
        cmp.w   net_me,d0
        bne.s   .done
        bsr     net_say_rounds
.done:  movem.l (sp)+,d0/a0
        rts

; What has come read, and every whole word in it heeded
net_poll:
        movem.l d0-d7/a0-a3,-(sp)
.more:  tst.l   net_err
        bne     .done
        moveq   #0,d3
        move.w  net_n,d3
        lea     net_buf,a0
        add.l   d3,a0
        move.l  #NET_BUF,d2
        sub.l   d3,d2
        move.l  net_h,d1
        rom     ROM_READ
        tst.l   d0
        bmi.s   .lost
        beq.s   .done
        move.w  net_n,d7
        add.w   d0,d7
        lea     net_buf,a2
.word:  cmp.w   #2,d7
        blo.s   .rest
        moveq   #0,d6
        move.b  1(a2),d6
        addq.w  #2,d6                           ; from whom, its length, so many bytes
        cmp.w   d6,d7
        blo.s   .rest
        bsr.s   net_word
        add.w   d6,a2
        sub.w   d6,d7
        bra.s   .word
.rest:  move.w  d7,net_n                        ; (the start of one not all here yet: kept)
        beq.s   .more
        lea     net_buf,a0
        subq.w  #1,d7
.keep:  move.b  (a2)+,(a0)+
        dbf     d7,.keep
        bra.s   .more
.lost:  move.l  d0,net_err
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; A2 = a word: from whom, its length, what it says
net_word:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d5
        move.b  (a2)+,d5                        ; D5: from whom
        moveq   #0,d4
        move.b  (a2)+,d4                        ; D4: how long
        beq     .done
        tst.w   d5
        beq     .news
        cmp.w   #NET_PLACES,d5
        bhi     .done
        subq.w  #1,d5                           ; (0–2)
        moveq   #0,d0
        move.b  (a2)+,d0
        subq.w  #1,d4                           ; (what is left of it)
        cmp.w   #NM_INPUT,d0
        beq     .input
        cmp.w   #NM_CHECK,d0
        beq     .check
        cmp.w   #NM_HELLO,d0
        beq     .hello
        cmp.w   #NM_STATUS,d0
        beq     .status
        cmp.w   #NM_PING,d0
        beq     .ping
        cmp.w   #NM_PONG,d0
        beq     .pong
        cmp.w   #NM_ROUNDS,d0
        beq     .rounds
        cmp.w   #NM_START,d0
        bne     .done
        cmp.w   #NM_START_LEN,d4                ; (whoever says it was the host as they did)
        bne     .done
        lea     net_ver,a0
        cmp.b   #NET_VERSION,(a0,d5.w)
        bne     .done
        move.w  net_me,d0                       ; (a match without you: you came too late for it)
        beq     .done
        subq.w  #1,d0
        btst    d0,(a2)
        beq     .done
        bsr     net_begin
        bra     .done

; what a player holds, for the next frame there is nothing of theirs for
.input: cmp.w   #2,d4
        bne     .done
        btst    d5,net_match
        beq     .done
        btst    d5,net_gone
        bne     .done
        lea     net_have,a0
        move.l  (a0,d5.w*4),d0
        addq.l  #1,(a0,d5.w*4)
        bsr     net_slot                        ; A1: its place
        move.b  1(a2),(a1)
        bra     .done

; a player's sum of how things stand: against ours, if we have come as far
.check: cmp.w   #5,d4
        bne     .done
        btst    d5,net_match
        beq     .done
        moveq   #0,d0
        move.b  (a2),d0
        move.b  1(a2),d1
        lsl.l   #8,d1
        move.b  2(a2),d1
        lsl.l   #8,d1
        move.b  3(a2),d1
        lsl.l   #8,d1
        move.b  4(a2),d1
        move.w  d0,d2
        and.w   #7,d2
        or.w    #$100,d0
        lea     net_sumat,a0
        cmp.w   (a0,d2.w*2),d0
        bne.s   .later
        lea     net_sums,a0
        cmp.l   (a0,d2.w*4),d1
        beq     .done
        move.w  #1,net_off
        bra     .done
.later: lea     net_theirat,a0
        move.w  d0,(a0,d5.w*2)
        lea     net_theirs,a0
        move.l  d1,(a0,d5.w*4)
        bra     .done

.hello: subq.w  #1,d4
        bmi     .done
        lea     net_ver,a0
        move.b  (a2)+,(a0,d5.w)
        cmp.w   #NET_NAME,d4
        bls.s   .short
        moveq   #NET_NAME,d4
.short: move.w  d5,d0
        mulu.w  #NET_NAME+2,d0
        lea     net_names,a0
        add.w   d0,a0
        bra.s   .nextchar
.char:  move.b  (a2)+,d0
        lea     chars,a1                        ; (only letters there are)
.known: tst.b   (a1)
        beq.s   .dot
        cmp.b   (a1)+,d0
        bne.s   .known
        bra.s   .letter
.dot:   moveq   #'.',d0
.letter:
        move.b  d0,(a0)+
.nextchar:
        dbf     d4,.char
        clr.b   (a0)
        bra     .done

.status:
        cmp.w   #3,d4
        bne     .done
        lea     net_where,a0
        move.b  (a2),(a0,d5.w)
        lea     net_far,a0
        move.b  1(a2),(a0,d5.w)
        move.b  2(a2),d0
        cmp.b   #1,net_mine
        beq.s   .fighting
        cmp.b   net_matchno,d0                  ; the last match's number, known to one who came since
        bls     .done
        move.b  d0,net_matchno
        bra     .done
.fighting:
        cmp.b   net_matchno,d0                  ; one of this match, in the room again: they have left it (word for
        bne     .done                           ; word all hear the same, so from the same frame everywhere)
        tst.b   (a2)
        bne     .done
        bset    d5,net_gone
        bra     .done

.ping:  cmp.w   #1,d4
        bne     .done
        lea     net_out,a0
        move.b  #3,(a0)
        move.b  #NM_PONG,1(a0)
        addq.w  #1,d5
        move.b  d5,2(a0)
        move.b  (a2),3(a0)
        bsr     net_send
        bra     .done

.pong:  cmp.w   #2,d4
        bne     .done
        move.b  (a2),d0
        cmp.b   net_me+1,d0
        bne     .done
        move.b  net_clock+1,d0
        sub.b   1(a2),d0                        ; there and back, frames (at least one)
        bne.s   .some
        moveq   #1,d0
.some:  lea     net_rtt,a0
        move.b  (a0,d5.w),d1                    ; the longest lately
        beq.s   .set
        subq.b  #1,d1
        cmp.b   d1,d0
        bhs.s   .set
        move.b  d1,d0
.set:   move.b  d0,(a0,d5.w)
        bra     .done

.rounds:
        cmp.w   #1,d4
        bne     .done
        bsr     net_host                        ; (only the host's)
        subq.w  #1,d0
        cmp.w   d0,d5
        bne     .done
        moveq   #0,d0
        move.b  (a2),d0
        move.w  d0,net_rounds
        bra     .done

; the room's own news
.news:  cmp.w   #2,d4
        bne     .done
        moveq   #0,d0
        move.b  1(a2),d0                        ; D0: whose
        beq     .done
        cmp.w   #NET_PLACES,d0
        bhi     .done
        move.b  (a2),d1
        subq.w  #1,d0
        cmp.b   #ROOM_YOU,d1
        beq.s   .you
        cmp.b   #ROOM_HERE,d1
        beq.s   .here
        cmp.b   #ROOM_GONE,d1
        bne     .done
        bclr    d0,net_there
        bset    d0,net_gone
        bra.s   .done
.you:   bset    d0,net_there
        lea     net_ver,a0
        move.b  #NET_VERSION,(a0,d0.w)
        move.w  d0,d1
        addq.w  #1,d1
        move.w  d1,net_me
        mulu.w  #NET_NAME+2,d0
        lea     net_names,a1
        add.w   d0,a1
        lea     net_name,a0
        bsr     copy
        bra.s   .done
.here:  bset    d0,net_there
        lea     net_ver,a0                      ; (nothing known of them yet)
        clr.b   (a0,d0.w)
        lea     net_where,a0
        clr.b   (a0,d0.w)
        lea     net_rtt,a0
        clr.b   (a0,d0.w)
        lea     net_far,a0
        clr.b   (a0,d0.w)
        mulu.w  #NET_NAME+2,d0
        lea     net_names,a0
        clr.b   (a0,d0.w)
        bsr     net_say_hello
        bsr     net_say_status
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; D5 = a player (0–2), D0 = a frame → A1 = what they hold in it, as it is kept
net_slot:
        movem.l d0/d5,-(sp)
        and.w   #NET_KEPT-1,d0
        mulu.w  #NET_KEPT,d5
        add.w   d0,d5
        lea     net_ring,a1
        add.w   d5,a1
        movem.l (sp)+,d0/d5
        rts

; ════════════════════════════════════════════════════════════════════════
; A match
; ════════════════════════════════════════════════════════════════════════

; The host starts one: told to all, and begun here
net_start:
        movem.l d0-d1/a0-a2,-(sp)
        addq.b  #1,net_matchno
        lea     net_out,a1
        move.b  #1+NM_START_LEN,(a1)+
        move.b  #NM_START,(a1)+
        move.b  net_there,(a1)+
        lea     net_far,a0                      ; the longest way between two and back → what a player does is
        moveq   #0,d0                           ; for so many frames later: half of it, and two for luck
        moveq   #NET_PLACES-1,d1
.far:   btst    d1,net_there
        beq.s   .next
        cmp.b   (a0,d1.w),d0
        bhs.s   .next
        move.b  (a0,d1.w),d0
.next:  dbf     d1,.far
        lsr.b   #1,d0
        addq.b  #2,d0
        cmp.b   #24,d0
        bls.s   .delay
        moveq   #24,d0
.delay: move.b  d0,(a1)+
        move.b  net_matchno,(a1)+
        moveq   #0,d0                           ; (chance: from when it was started, too)
        move.w  clock,d0
        mulu.l  #65537,d0
        eor.l   d0,seed
        bne.s   .chance
        addq.l  #1,seed                         ; (from 0 there is none)
.chance:
        move.l  seed,d0
        moveq   #3,d1
.seed:  rol.l   #8,d0
        move.b  d0,(a1)+
        dbf     d1,.seed
        lea     opts,a0
        moveq   #OPTS-1,d1
.opts:  move.b  (a0)+,(a1)+
        dbf     d1,.opts
        lea     net_out,a0
        bsr     net_send
        lea     net_out+2,a2
        bsr.s   net_begin
        movem.l (sp)+,d0-d1/a0-a2
        rts

; A2 = what the host's word to start says: ready to fight so
net_begin:
        movem.l d0-d2/a0-a2,-(sp)
        move.b  (a2)+,net_match
        move.b  net_there,d0                    ; (one who went just as it was started: never in it)
        not.b   d0
        move.b  d0,net_gone
        lea     net_names,a0
        lea     net_who,a1
        moveq   #(NET_PLACES*(NET_NAME+2))/2-1,d0
.who:   move.w  (a0)+,(a1)+
        dbf     d0,.who
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.w   #NET_KEPT/2,d0
        bls.s   .delay
        moveq   #NET_KEPT/2,d0
.delay: move.l  d0,net_delay
        move.l  d0,d2                           ; D2: the delay
        move.b  (a2)+,net_matchno
        move.b  #1,net_mine                     ; (in it from now: told with this number that you are in the room, the
                                                ; others would think you had left it)
        moveq   #3,d1
.seed:  lsl.l   #8,d0
        move.b  (a2)+,d0
        dbf     d1,.seed
        move.l  d0,net_seed
        lea     net_opts,a0
        moveq   #OPTS-1,d1
.opts:  move.b  (a2)+,(a0)+
        dbf     d1,.opts
        lea     net_opts,a0
        bsr     check_options
        lea     net_ring,a0                     ; the first frames: nothing held
        move.w  #NET_PLACES*NET_KEPT/2-1,d1
.ring:  clr.w   (a0)+
        dbf     d1,.ring
        lea     net_have,a0
        lea     net_theirat,a1
        moveq   #NET_PLACES-1,d1
.have:  move.l  d2,(a0)+
        clr.w   (a1)+
        dbf     d1,.have
        lea     net_sumat,a0
        moveq   #7,d1
.sums:  clr.w   (a0)+
        dbf     d1,.sums
        clr.l   net_f
        clr.w   net_off
        clr.w   net_wait
        clr.w   net_waits
        clr.l   net_msg
        move.w  #1,net_go
        movem.l (sp)+,d0-d2/a0-a2
        rts

; A match begins: everything the fight goes by as it is on the others' machines
net_setup:
        bsr     net_rest
        clr.w   net_go
        move.w  #1,net_run
        moveq   #1,d0
        bsr     net_state
        lea     opts,a0                         ; the host's settings, but the music yours
        lea     net_ownopts,a1
        moveq   #OPTS-1,d0
.own:   move.b  (a0)+,(a1)+
        dbf     d0,.own
        move.w  #1,net_lent
        lea     net_opts,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.opts:  move.b  (a0)+,(a1)+
        dbf     d0,.opts
        move.b  net_ownopts+OPT_MUSIC,opts+OPT_MUSIC
        move.b  net_ownopts+OPT_SOUND,opts+OPT_SOUND
        bsr     use_options
        lea     fighters,a0
        moveq   #(FT_SIZE*N_FIGHT)/4-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        clr.w   burst_t
        clr.w   net_done
        move.l  net_seed,seed
        move.w  #1,players                      ; (it is no title: heard, and quicker each round)
        clr.w   out1
        clr.w   out2
        moveq   #1,d0
        add.b   opts+OPT_FIRST,d0
        move.w  d0,level
        lea     song_fight,a0
        bsr     play
        bra     new_round

; At the start of a round: whose the fighters are
net_whose:
        movem.l d0-d1/a0,-(sp)
        lea     fighters,a0
        moveq   #0,d0
.one:   move.w  d0,d1
        addq.w  #1,d1
        btst    d0,net_match
        beq.s   .next
        move.w  d1,FT_WHO(a0)
.next:  lea     FT_SIZE(a0),a0
        move.w  d1,d0
        cmp.w   #N_FIGHT,d0
        blo.s   .one
        movem.l (sp)+,d0-d1/a0
        rts

; A frame of a match: what has come is read, what you hold now sent, for a frame a little later. → Z clear: what
; everyone holds in the next frame is here (input1 – input3), so it is fought
net_frame:
        movem.l d0-d7/a0-a2,-(sp)
        addq.w  #1,net_clock
        bsr     net_poll
        tst.l   net_err
        bne     .lost
        tst.w   net_off
        bne     .apart
        tst.w   net_go
        bne     .again
        tst.w   esc_new
        bne     .leave
        move.w  net_me,d5                       ; yours, unless there are enough of them there already
        subq.w  #1,d5
        lea     net_have,a0
        move.l  (a0,d5.w*4),d0
        sub.l   net_f,d0
        cmp.l   net_delay,d0
        bgt.s   .sent
        bsr     net_own
.sent:  bsr     net_missing
        tst.w   d0
        bmi.s   .on
        addq.w  #1,net_wait
        cmp.w   #30,net_wait
        blo     .still
        addq.w  #1,d0
        move.w  d0,net_waits                    ; (WAITING FOR …)
        cmp.w   #8*60,net_wait                  ; nothing for eight seconds: they are put out (the room agrees, if
        blo     .still                          ; it has heard nothing either)
        move.w  net_wait,d1
        and.w   #63,d1
        bne     .still
        lea     net_out,a0
        clr.b   (a0)
        move.b  d0,1(a0)
        move.l  net_h,d1
        moveq   #2,d2
        rom     ROM_WRITE
        bra     .still
.on:    clr.w   net_wait
        clr.w   net_waits
        move.l  net_f,d0                        ; now and then: do all agree how things stand?
        and.w   #63,d0
        bne.s   .agree
        bsr     net_sum
.agree: moveq   #0,d5                           ; what each holds in this frame
        lea     input1,a2
.each:  btst    d5,net_match
        beq.s   .next
        move.l  net_f,d0
        lea     net_have,a0
        cmp.l   (a0,d5.w*4),d0
        bhs.s   .left
        bsr     net_slot
        moveq   #0,d1
        move.b  (a1),d1
        move.w  d1,(a2,d5.w*2)
        bra.s   .next
.left:  bclr    d5,net_match                    ; gone: the fighter the computer's from here
        lea     fighters,a0
        move.w  d5,d0
        mulu.w  #FT_SIZE,d0
        add.l   d0,a0
        clr.w   FT_WHO(a0)
.next:  addq.w  #1,d5
        cmp.w   #NET_PLACES,d5
        blo.s   .each
        addq.l  #1,net_f
        movem.l (sp)+,d0-d7/a0-a2
        andi.b  #$FB,ccr
        rts
.lost:  bsr     net_lost
        bra.s   .still
.apart: moveq   #NET_APART,d0
        bsr     net_why
        bsr     room_open
        bra.s   .still
.again: bsr     net_setup
        bra.s   .still
.leave: clr.l   net_msg
        bsr     room_open
.still: movem.l (sp)+,d0-d7/a0-a2
        ori.b   #4,ccr
        rts

; What you hold now (either player's keys, or the controller), for the first frame there is nothing of yours for:
; kept and sent
net_own:
        movem.l d0-d1/d5/a0-a1,-(sp)
        move.w  net_me,d5
        subq.w  #1,d5
        lea     net_have,a0
        move.l  (a0,d5.w*4),d0
        addq.l  #1,(a0,d5.w*4)
        bsr     net_slot
        move.w  input1,d1
        or.w    input2,d1
        move.b  d1,(a1)
        lea     net_out,a0
        move.b  #3,(a0)
        move.b  #NM_INPUT,1(a0)
        move.b  d0,2(a0)
        move.b  d1,3(a0)
        bsr     net_send
        movem.l (sp)+,d0-d1/d5/a0-a1
        rts

; → D0 = a player (0–2) whose keys in this frame have not come, −1: all are here (or they are gone)
net_missing:
        movem.l d1/a0,-(sp)
        lea     net_have,a0
        move.l  net_f,d1
        moveq   #NET_PLACES-1,d0
.each:  btst    d0,net_match
        beq.s   .next
        btst    d0,net_gone
        bne.s   .next
        cmp.l   (a0,d0.w*4),d1
        bhs.s   .done
.next:  dbf     d0,.each
        moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0
        rts

; The sum of where the fighters are and what they do: kept, sent, and against those that came before ours
net_sum:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  seed,d1
        lea     fighters,a0
        moveq   #N_FIGHT-1,d2
.one:   add.l   FT_POS(a0),d1
        rol.l   #5,d1
        add.l   FT_PUSH(a0),d1
        rol.l   #5,d1
        moveq   #0,d0
        move.w  FT_MOVE(a0),d0
        add.l   d0,d1
        rol.l   #5,d1
        move.w  FT_AGE(a0),d0
        add.l   d0,d1
        rol.l   #5,d1
        move.w  FT_POINTS(a0),d0
        add.l   d0,d1
        rol.l   #5,d1
        lea     FT_SIZE(a0),a0
        dbf     d2,.one
        moveq   #0,d0
        move.w  time,d0
        add.l   d0,d1
        move.l  net_f,d0
        lsr.l   #6,d0
        and.w   #255,d0
        lea     net_out,a0
        move.b  #6,(a0)+
        move.b  #NM_CHECK,(a0)+
        move.b  d0,(a0)+
        moveq   #3,d2
.byte:  rol.l   #8,d1
        move.b  d1,(a0)+
        dbf     d2,.byte
        lea     net_out,a0
        bsr     net_send
        move.w  d0,d2
        and.w   #7,d2
        or.w    #$100,d0
        lea     net_sumat,a0
        move.w  d0,(a0,d2.w*2)
        lea     net_sums,a0
        move.l  d1,(a0,d2.w*4)
        lea     net_theirat,a0
        lea     net_theirs,a1
        moveq   #NET_PLACES-1,d3
.their: cmp.w   (a0,d3.w*2),d0
        bne.s   .next
        cmp.l   (a1,d3.w*4),d1
        beq.s   .next
        move.w  #1,net_off
.next:  dbf     d3,.their
        movem.l (sp)+,d0-d3/a0-a1
        rts

; A round of the match is over: has somebody won as many as it takes?
net_count:
        movem.l d0-d1/a0,-(sp)
        moveq   #1,d1
        add.b   opts+OPT_ROUNDS,d1
        clr.w   net_done
        lea     fighters,a0
        moveq   #N_FIGHT-1,d0
.one:   cmp.w   FT_WINS(a0),d1
        bhi.s   .next
        move.w  #1,net_done
.next:  lea     FT_SIZE(a0),a0
        dbf     d0,.one
        movem.l (sp)+,d0-d1/a0
        rts

; A frame between two rounds, the winner's arm up; after it the next one, or the match's end
net_over:
        tst.w   net_done
        bne.s   .won
        cmp.w   #NET_BETWEEN,state_t
        blo.s   .done
        addq.w  #1,level
        bra     new_round
.won:   cmp.w   #60,state_t
        blo.s   .done
        move.w  #2,net_run                      ; (no longer in step: each goes from it as they like)
        move.w  #ST_FINAL,state
        clr.w   state_t
        moveq   #2,d0
        bra     net_state
.done:  rts

; The match's end: who won it, till a kick; then the room again
run_final:
        bsr     poses
        bsr     net_tick
        tst.l   net_err
        bne     net_lost
        tst.w   net_go
        bne     net_setup
        tst.w   esc_new
        bne     room_open
        cmp.w   #30,state_t
        blo.s   .done
        tst.w   start_new
        bne     room_open
        cmp.w   #20*60,state_t
        bhs     room_open
.done:  rts

; Over the fight: who is waited for; as a round begins each player's name over their fighter
net_tags:
        movem.l d0-d7/a0-a3,-(sp)
        tst.w   net_waits
        beq.s   .names
        lea     line_buf,a1
        lea     txt_waitfor(pc),a0
        bsr     copy
        move.w  net_waits,d0
        subq.w  #1,d0
        bsr     net_name_of
        bsr     copy
        lea     line_buf,a0
        moveq   #66,d2
        moveq   #2,d3
        bsr     text_c
.names: cmp.w   #ST_BOW,state
        bne.s   .done
        lea     fighters,a3
        moveq   #0,d7
.one:   tst.w   FT_WHO(a3)
        beq.s   .next
        move.w  d7,d0
        bsr     net_name_of
        moveq   #0,d3
        move.w  d7,d1
        addq.w  #1,d1
        cmp.w   net_me,d1
        bne.s   .them
        lea     txt_you(pc),a0
        moveq   #1,d3
.them:  bsr     length
        lsr.w   #1,d0
        move.w  FT_POS(a3),d1
        sub.w   d0,d1
        move.w  #FLOOR_Y-142,d2
        bsr     text
.next:  lea     FT_SIZE(a3),a3
        addq.w  #1,d7
        cmp.w   #N_FIGHT,d7
        blo.s   .one
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; ════════════════════════════════════════════════════════════════════════

txt_onl:        dc.b    "ONLINE: UP TO THREE, EACH ON A MACHINE",0
txt_fname:      dc.b    "NAME",0
txt_froom:      dc.b    "ROOM",0
txt_fserver:    dc.b    "SERVER",0
txt_noname:     dc.b    "PLAYER",0
txt_anyone:     dc.b    "ANYONE",0
txt_noserver:   dc.b    "NONE",0
txt_hname:      dc.b    "WHAT THE OTHERS CALL YOU",0
txt_hroom:      dc.b    "THE SAME ROOM MEETS - BLANK: ANYONE",0
txt_hserver:    dc.b    "BLANK: THIS COMPUTER, ON THE WEB ITS SERVER",0
txt_formkeys:   dc.b    "UP/DOWN - TYPE - RETURN: GO - ESC: BACK",0
txt_link:       dc.b    "link://",0
txt_game:       dc.b    "threemoons",0
txt_places:     dc.b    "?3",0
txt_room:       dc.b    "ROOM: ",0
txt_computer:   dc.b    "THE COMPUTER",0
txt_you:        dc.b    "YOU",0
txt_version:    dc.b    "ANOTHER VERSION",0
txt_ms:         dc.b    " MS",0
txt_host:       dc.b    "HOST",0
txt_fights:     dc.b    "FIGHTING",0
txt_left:       dc.b    "< ",0
txt_right:      dc.b    " >",0
txt_firstto:    dc.b    "FIRST TO ",0
txt_rounds:     dc.b    " ROUNDS",0
txt_around:     dc.b    " ROUND",0
txt_joining:    dc.b    "CONNECTING ...",0
txt_waiting:    dc.b    "WAITING FOR THE OTHERS",0
txt_waitfor:    dc.b    "WAITING FOR ",0
txt_tostart:    dc.b    " TO START",0
txt_start:      dc.b    "KICK TO START",0
txt_hostkeys:   dc.b    "LEFT/RIGHT - KICK: START - ESC: LEAVE",0
txt_roomkeys:   dc.b    "THE HOST CHOOSES - ESC: LEAVE",0
txt_match:      dc.b    " WINS THE MATCH",0
txt_toroom:     dc.b    "KICK: BACK TO THE ROOM",0
txt_won:        dc.b    "WON ",0
txt_players:                                    ; (10 bytes each)
                dc.b    "PLAYER 1",0,0,"PLAYER 2",0,0,"PLAYER 3",0,0
net_file:       dc.b    "threemoons.net",0
txt_wnone:      dc.b    "NO ANSWER FROM THAT SERVER",0
txt_waccess:    dc.b    "IT WAS NOT ALLOWED",0
txt_wmany:      dc.b    "TOO MANY THERE NOW",0
txt_wnonet:     dc.b    "THERE ARE NO LINKS TO BE HAD THERE",0
txt_wbad:       dc.b    "THAT IS NOT A SERVER",0
txt_wclosed:    dc.b    "THE LINK WAS CLOSED",0
txt_wapart:     dc.b    "OUT OF STEP: THE MATCH WAS STOPPED",0
txt_wbroke:     dc.b    "THE LINK BROKE",0
        even
form_words:     dc.l    txt_fname,txt_noname,txt_froom,txt_anyone,txt_fserver,txt_noserver
form_help:      dc.l    txt_hname,txt_hroom,txt_hserver
net_whys:       dc.l    ERR_NOT_FOUND,txt_wnone,ERR_ACCESS,txt_waccess,ERR_TOO_MANY,txt_wmany
                dc.l    ERR_NO_NET,txt_wnonet,ERR_BAD_ARG,txt_wbad,ERR_CLOSED,txt_wclosed
                dc.l    NET_APART,txt_wapart,0,txt_wbroke

        bss
        even
net_kept:       ds.l    1                       ; threemoons.net: NET_MAGIC,
net_name:       ds.b    NET_NAME+2              ;   what the others call you,
net_room:       ds.b    NET_ROOM+2              ;   the room,
net_server:     ds.b    NET_SERVER+2            ;   and the server ("" none)
NET_KEEP        equ     4+NET_NAME+2+NET_ROOM+2+NET_SERVER+2
form_sel:       ds.w    1                       ; the field chosen
form_held:      ds.w    1                       ; frames Backspace is held
form_prev:      ds.b    1
        even
net_msg:        ds.l    1                       ; what went wrong, to be said (0: nothing)
net_on:         ds.w    1                       ; 1: in a room
net_run:        ds.w    1                       ; 1: a match, in step with the others; 2: its end
net_lent:       ds.w    1                       ; 1: opts are the host's, …
net_ownopts:    ds.b    OPTS                    ; … yours here meanwhile
                even
net_h:          ds.l    1                       ; the link's handle
net_vars:                                       ; cleared when a room is joined:
net_err:        ds.l    1                       ; the link's error, 0 = none
net_f:          ds.l    1                       ; the match's next frame
net_delay:      ds.l    1                       ; what is done now is for so many frames later
net_seed:       ds.l    1
net_me:         ds.w    1                       ; your number, 1–3 (0: not told yet)
net_go:         ds.w    1                       ; 1: a match is to begin
net_off:        ds.w    1                       ; 1: the machines no longer agree
net_done:       ds.w    1                       ; 1: somebody has won the match
net_rounds:     ds.w    1                       ; the host's rounds, as told in the room (0: not yet)
net_clock:      ds.w    1                       ; frames in the room
net_wait:       ds.w    1                       ; frames waited for somebody's keys, …
net_waits:      ds.w    1                       ; … and whose, when it is to be said (1–3)
net_n:          ds.w    1                       ; bytes in net_buf
net_there:      ds.b    1                       ; who is in the room, a bit each (you too) …
net_match:      ds.b    1                       ; … who plays in this match, …
net_gone:       ds.b    1                       ; … and who has gone since
net_matchno:    ds.b    1
net_mine:       ds.b    1                       ; where you are: 0 the room, 1 a match, 2 its end
net_where:      ds.b    NET_PLACES              ; each player's
net_ver:        ds.b    NET_PLACES              ; their game's version (0: not said yet)
net_rtt:        ds.b    NET_PLACES              ; frames to each and back
net_far:        ds.b    NET_PLACES              ; each player's longest
net_opts:       ds.b    OPTS                    ; the match's settings (the host's)
        even
net_names:      ds.b    NET_PLACES*(NET_NAME+2) ; who is in the room, …
net_who:        ds.b    NET_PLACES*(NET_NAME+2) ; … and who was as the match began
net_have:       ds.l    NET_PLACES              ; frames there are keys of each for
net_sums:       ds.l    8                       ; our last sums …
net_sumat:      ds.w    8                       ; … and which they are (+ $100, 0 = none)
net_theirs:     ds.l    NET_PLACES              ; a sum of each that came before ours, …
net_theirat:    ds.w    NET_PLACES              ; … and which
net_ring:       ds.b    NET_PLACES*NET_KEPT     ; what each holds, frame by frame
net_vars_end:
net_addr:       ds.b    7+NET_SERVER+1+11+NET_ROOM+2+2
net_out:        ds.b    64                      ; a word on its way out
net_buf:        ds.b    NET_BUF                 ; what has come
        text
