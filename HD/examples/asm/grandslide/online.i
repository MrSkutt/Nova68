; Grand Slide online: two to four, each on a machine and a screen of their own.
;
; They meet in a room of the link's (link://grandslide?4, on one computer, or link://<server>/grandslide-<room>?4
; over the internet), where what one writes all the others read, in the same order everyone. Nothing of the race
; itself is sent, only what each player does with the wheel, the gas and the brake: every machine works out the
; whole race, the computer's cars too, and since each does the same with the same, the races are the same race.
;
; What a player does in a frame is for a frame a little later (net_delay, from how long a word takes there and
; back), so that it has come to the others by the time it is raced. A frame is raced when everyone's is there;
; if one is late, all wait. Now and then each tells the others a sum of where the cars are: if they differ the
; race is stopped.
;
; The one with the lowest number in the room is its host: they choose the track and the weather, and start. A
; player who goes in a race leaves the car to the computer, from the first frame there is nothing of theirs for,
; which is the same everywhere. All cars are as they came (no upgrades), with the host's operator settings;
; no records, ghosts or season's points.

        text
NET_PLACES      equ     NCARS
NET_VERSION     equ     1               ; another: they would not race the same race
NET_NAME        equ     8               ; a player's name, at most …
NET_ROOM        equ     12              ; … a room's …
NET_SERVER      equ     36              ; … and a server's
NET_KEPT        equ     64              ; frames of each player's driving kept
NET_BUF         equ     1024
NET_LATE        equ     30*60           ; frames the others have when the first player is over the line
NET_MAGIC       equ     $47534E31       ; "GSN1"
NET_APART       equ     -100            ; (for net_why: the machines no longer agree)

; a word in the room: its length, then one of these and what it says
NM_HELLO        equ     1               ; version, name
NM_STATUS       equ     2               ; where they are (0 the room, 1 a race, 2 the results), frames there and back,
                                        ; the last race's number
NM_PING         equ     3               ; a stamp
NM_PONG         equ     4               ; whose, their stamp
NM_TRACK        equ     5               ; the host's: track, weather, laps
NM_START        equ     6               ; the host's: who races (bits), track, weather, delay, race, seed.l, opts
NM_INPUT        equ     7               ; frame.b, wheel.w, gas, brake
NM_CHECK        equ     8               ; which.b, sum.l
NM_START_LEN    equ     5+4+OPTS

; the room's own news (from number 0)
ROOM_YOU        equ     1
ROOM_HERE       equ     2
ROOM_GONE       equ     3

; ════════════════════════════════════════════════════════════════════════
; Before the room: what the others call you, which room, through which server
; ════════════════════════════════════════════════════════════════════════

online: move.w  #ST_TITLE,state
        clr.w   net_run
        move.l  #-1,ghost_pos
        bsr     clear_sprites
        bsr     music
        moveq   #1,d0
        bsr     set_screen
        and.w   #$FFFF-INP_KEYPAD,INP+INP_CTRL  ; (letters are letters now: Z is not the gas)
        st      form_prev                       ; (keys held from before are not presses)
.flush: tst.l   INP+INP_CHAR
        bne.s   .flush
.loop:  bsr     next_frame
        bsr     drive_by
        bsr     form_text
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
        beq.s   .loop
        bsr     net_save
        bsr     net_join
        bmi.s   .loop                           ; (no: said in the form)
        or.w    #INP_KEYPAD,INP+INP_CTRL
        bra     room
.back:  bsr     net_save
        clr.l   net_msg
        or.w    #INP_KEYPAD,INP+INP_CTRL
        bra     title

; The four cars round by themselves behind the words
drive_by:
        movem.l d7/a0,-(sp)
        lea     cars,a0
        moveq   #NCARS-1,d7
.drive: bsr     ai_drive
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     draw_world
        movem.l (sp)+,d7/a0
        rts

; → D0: the form's keys pressed this frame (or a controller's): 0 up, 1 down, 2 Return, 3 Esc, 4 Backspace (again
; and again while it is held)
form_keys:
        movem.l d1-d2/a0,-(sp)
        lea     INP,a0
        moveq   #0,d0
        move.w  INP_PAD+PAD_BUTTONS(a0),d1
        btst    #2,INP_KEYS+10(a0)              ; Up ($52)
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

form_text:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     clear_text
        moveq   #0,d0
        move.l  #(14<<16)|18,d1
        move.l  #(292<<16)|108,d2
        bsr     panel
        moveq   #1,d0
        move.l  #(26<<16)|146,d1
        move.l  #(268<<16)|15,d2
        bsr     panel
        lea     txt_onl(pc),a0
        move.l  #(SW/2)<<16|24,d1
        moveq   #1,d2
        bsr     text_centred
        moveq   #0,d6                           ; each field: its word, what is in it (or what that means)
.field: move.w  d6,d5
        mulu.w  #14,d5
        add.l   #44,d5
        lea     form_words(pc),a3
        move.w  d6,d0
        lsl.w   #3,d0
        add.w   d0,a3
        move.l  (a3)+,a0
        move.l  #24<<16,d1
        add.l   d5,d1
        moveq   #0,d3
        cmp.w   form_sel,d6
        bne.s   .word
        moveq   #1,d3
.word:  bsr     text_line
        lea     form_fields(pc),a0
        move.l  (a0,d6.w*8),a0
        lea     line_buf,a1
        tst.b   (a0)
        bne.s   .some
        cmp.w   form_sel,d6                     ; (empty, and chosen: only the cursor)
        beq.s   .cursor
        move.l  (a3),a0
.some:  bsr     copy
        cmp.w   form_sel,d6
        bne.s   .end
.cursor:
        btst    #4,title_t+1
        bne.s   .end
        move.b  #'<',(a1)+
.end:   clr.b   (a1)
        addq.w  #1,title_t
        lea     line_buf,a0
        move.l  #78<<16,d1
        add.l   d5,d1
        bsr     text_line
        addq.w  #1,d6
        cmp.w   #3,d6
        blo     .field
        move.w  form_sel,d0                     ; what the one chosen is
        lea     form_help(pc),a0
        move.l  (a0,d0.w*4),a0
        move.l  #(SW/2)<<16|94,d1
        moveq   #0,d2
        bsr     text_centred
        move.l  net_msg,d0                      ; what went wrong
        beq.s   .well
        move.l  d0,a0
        move.l  #(SW/2)<<16|111,d1
        moveq   #1,d2
        bsr     text_centred
.well:  lea     txt_formkeys(pc),a0
        move.l  #(SW/2)<<16|149,d1
        moveq   #0,d2
        bsr     text_centred
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The name, the room and the server, kept in grandslide.net beside the game
net_load:
        movem.l d0-d1/a0-a1,-(sp)
        lea     net_file(pc),a0
        lea     net_kept,a1
        move.l  #NET_KEEP,d1
        rom     ROM_LOAD
        cmp.l   #NET_KEEP,d0
        bne.s   .new
        cmp.l   #NET_MAGIC,net_kept
        beq.s   .done
.new:   lea     net_kept,a0
        move.w  #NET_KEEP/2-1,d0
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
        move.l  #NET_KEEP,d2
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
        lea     net_addr,a1                     ; link://[server/]grandslide[-room]?4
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
        clr.b   (a1)
        lea     net_vars,a0                     ; nobody there yet
        move.w  #(net_vars_end-net_vars)/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        lea     net_addr,a0
        moveq   #0,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,net_h
        move.w  #1,net_on
        lea     season,a0                       ; the season and the operator's settings, as they were after it
        lea     net_season,a1
        move.w  #(SAVE_SIZE+1)/2-1,d0
.season:
        move.w  (a0)+,(a1)+
        dbf     d0,.season
        lea     opts,a0
        lea     net_ownopts,a1
        moveq   #OPTS-1,d0
.opts:  move.b  (a0)+,(a1)+
        dbf     d0,.opts
        movem.l (sp)+,d0-d1/a0-a1
        move.w  #0,ccr
        rts
.no:    bsr     net_why
        movem.l (sp)+,d0-d1/a0-a1
        move.w  #8,ccr
        rts

; Out of the room: the link closed, the season and the settings back
net_leave:
        movem.l d0-d1/a0-a1,-(sp)
        tst.w   net_on
        beq.s   .done
        clr.w   net_on
        clr.w   net_run
        clr.w   net_go
        move.l  net_h,d1
        rom     ROM_CLOSE
        lea     net_season,a0
        lea     season,a1
        move.w  #(SAVE_SIZE+1)/2-1,d0
.season:
        move.w  (a0)+,(a1)+
        dbf     d0,.season
        lea     net_ownopts,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.opts:  move.b  (a0)+,(a1)+
        dbf     d0,.opts
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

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

; Something ended a race that was going on (or the results): another began, the link broke, the machines no longer
; agree, or Esc: back to the room
net_ended:
        bsr     quiet
        tst.w   net_go
        bne     race
        tst.l   net_err
        bne.s   net_lost
        tst.w   net_off
        beq     room
        moveq   #NET_APART,d0
        bsr     net_why
        bra     room

net_lost:
        move.l  net_err,d0
        bsr     net_why
        bsr     net_leave
        bra     online

; ════════════════════════════════════════════════════════════════════════
; The room: who is there, the track, and the host starts
; ════════════════════════════════════════════════════════════════════════

room:   move.w  #ST_TITLE,state
        clr.w   net_run
        clr.w   net_off
        clr.w   net_new
        move.l  #-1,ghost_pos
        move.w  #1,players
        bsr     clear_sprites
        bsr     quiet
        bsr     music
        moveq   #1,d0
        bsr     set_screen
        move.w  track_no,d0
        bsr     load_track
        bsr     grid_cars
        bsr     paint_weather
        bsr     snap_camera
        moveq   #0,d0
        bsr     net_state
        bsr     net_host
        cmp.w   net_me,d0
        bne.s   .loop
        bsr     net_say_track                   ; (the host's: told at once)
.loop:  bsr     next_frame
        bsr     drive_by
        bsr     net_tick
        tst.l   net_err
        bne     net_lost
        tst.w   net_go
        bne     race
        tst.w   net_new                         ; the host chose another track, or weather
        bne     room
        btst    #IN_ESC,joy_new
        bne     .leave
        bsr     room_text
        bsr     title_keys                      ; (R: the weather)
        move.l  d0,d4
        bsr     net_host                        ; the host's keys
        tst.w   d0
        beq.s   .loop
        cmp.w   net_me,d0
        bne.s   .loop
        btst    #2,d4
        beq.s   .weather
        eor.w   #1,weather
        clr.l   net_msg
        moveq   #6,d0
        bsr     sfx
        bra     room
.weather:
        move.w  track_no,d0
        btst    #IN_LEFT,joy_new
        beq.s   .noleft
        subq.w  #1,d0
        bpl.s   .other
        moveq   #TRACKS-1,d0
        bra.s   .other
.noleft:
        btst    #IN_RIGHT,joy_new
        beq.s   .noright
        addq.w  #1,d0
        cmp.w   #TRACKS,d0
        blo.s   .other
        moveq   #0,d0
.other: move.w  d0,track_no
        clr.l   net_msg
        moveq   #6,d0
        bsr     sfx
        bra     room
.noright:
        btst    #IN_FIRE,joy_new
        beq     .loop
        bsr     net_ready
        bne.s   .not
        bsr     net_start
        bra     race
.not:   moveq   #2,d0                           ; (alone, or one still racing: a thud)
        bsr     sfx
        bra     .loop
.leave: clr.l   net_msg
        bsr     net_leave
        bra     online

; → Z set: a race can start: two or more, all with the same game, none in a race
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

room_text:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     clear_text
        moveq   #0,d0
        move.l  #(14<<16)|14,d1
        move.l  #(292<<16)|126,d2
        bsr     panel
        moveq   #1,d0
        move.l  #(26<<16)|150,d1
        move.l  #(268<<16)|15,d2
        bsr     panel
        lea     line_buf,a1                     ; ROOM: ANYONE
        lea     txt_room(pc),a0
        bsr     copy
        lea     net_room,a0
        tst.b   (a0)
        bne.s   .room
        lea     txt_anyone(pc),a0
.room:  bsr     copy
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|19,d1
        moveq   #1,d2
        bsr     text_centred
        lea     net_server,a0
        move.l  #(SW/2)<<16|30,d1
        moveq   #0,d2
        bsr     text_centred
        bsr     net_host
        move.w  d0,d7                           ; D7: the host
        moveq   #0,d6                           ; each place: its car, who
.place: move.w  d6,d5
        mulu.w  #13,d5
        add.l   #46,d5                          ; D5: its line
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  #S_CAR_1-S_CAR_0,d1
        lea     sprites+S_CAR_0,a0
        add.l   d1,a0
        moveq   #32-(S_CAR_0_W/2),d1
        move.l  d5,d2
        add.l   #4-(S_CAR_0_H/2),d2
        move.l  #(S_CAR_0_W<<16)|S_CAR_0_H,d3
        move.l  #PRIO3,d4
        move.l  d6,d0
        add.l   #SPR_TITLE,d0
        bsr     put_sprite
        lea     line_buf,a1
        moveq   #0,d3
        btst    d6,net_there
        bne.s   .there
        lea     txt_computer(pc),a0             ; (nobody: the computer drives it)
        bsr     copy
        bra     .line
.there: move.w  d6,d0
        bsr     net_name_of
        bsr     copy
        moveq   #12,d1                          ; to a column
        bsr     pad_to
        move.w  d6,d0
        addq.w  #1,d0
        cmp.w   net_me,d0
        bne.s   .them
        moveq   #1,d3
        lea     txt_you2(pc),a0
        bsr     copy
        bra.s   .host
.them:  lea     net_ver,a0
        move.b  (a0,d6.w),d1
        beq.s   .host                           ; (not said yet)
        cmp.b   #NET_VERSION,d1
        beq.s   .same
        lea     txt_version(pc),a0
        bsr     copy
        bra.s   .line
.same:  lea     net_rtt,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        beq.s   .host
        mulu.w  #50,d0                          ; there and back: frames, in milliseconds
        divu.w  #3,d0
        bsr     number
        lea     txt_ms(pc),a0
        bsr     copy
.host:  moveq   #20,d1
        bsr     pad_to
        move.w  d6,d0
        addq.w  #1,d0
        cmp.w   d7,d0
        bne.s   .nothost
        lea     txt_host(pc),a0
        bsr     copy
.nothost:
        lea     net_where,a0
        cmp.b   #1,(a0,d6.w)
        bne.s   .line
        lea     txt_racing(pc),a0
        bsr     copy
.line:  clr.b   (a1)
        lea     line_buf,a0
        move.l  #50<<16,d1
        add.l   d5,d1
        bsr     text_line
        addq.w  #1,d6
        cmp.w   #NET_PLACES,d6
        blo     .place
        lea     line_buf,a1                     ; < THE TRACK >  3 LAPS (the arrows the host's)
        cmp.w   net_me,d7
        bne.s   .noleft
        move.b  #'<',(a1)+
        move.b  #' ',(a1)+
.noleft:
        move.l  track,a0
        move.l  TK_NAME(a0),a0
        bsr     copy
        cmp.w   net_me,d7
        bne.s   .noright
        move.b  #' ',(a1)+
        move.b  #'>',(a1)+
.noright:
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.w  net_laps,d0
        cmp.w   net_me,d7
        bne.s   .laps
        moveq   #0,d0
        move.b  net_ownopts+OPT_LAPS,d0
        addq.w  #1,d0
.laps:  bsr     number
        lea     txt_laps(pc),a0
        cmp.w   #1,d0
        bne.s   .many
        lea     txt_onelap(pc),a0
.many:  bsr     copy
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|102,d1
        moveq   #1,d2
        bsr     text_centred
        move.w  weather,d0
        cmp.w   #2,ground
        bne.s   .wet
        addq.w  #2,d0
.wet:   lsl.w   #2,d0
        lea     txt_weathers,a0
        move.l  (a0,d0.w),a0
        cmp.w   net_me,d7
        beq.s   .key
        addq.l  #2,a0                           ; (without the host's R)
.key:
        move.l  #(SW/2)<<16|113,d1
        moveq   #0,d2
        bsr     text_centred
        move.l  net_msg,d0                      ; what went wrong, or what is waited for
        beq.s   .well
        move.l  d0,a0
        moveq   #1,d2
        bra.s   .say
.well:  moveq   #0,d2
        lea     txt_joining(pc),a0
        tst.w   net_me
        beq.s   .say
        lea     line_buf,a1
        cmp.w   net_me,d7
        beq.s   .ours
        lea     txt_waitfor(pc),a0              ; WAITING FOR … TO START
        bsr     copy
        move.w  d7,d0
        subq.w  #1,d0
        bsr     net_name_of
        bsr     copy
        lea     txt_tostart(pc),a0
        bsr     copy
        clr.b   (a1)
        lea     line_buf,a0
        bra.s   .say
.ours:  lea     txt_waiting(pc),a0
        bsr     net_ready
        bne.s   .say
        moveq   #1,d2
        lea     txt_start(pc),a0
.say:   move.l  #(SW/2)<<16|127,d1
        bsr     text_centred
        lea     txt_hostkeys(pc),a0
        cmp.w   net_me,d7
        beq.s   .keys
        lea     txt_roomkeys(pc),a0
.keys:  move.l  #(SW/2)<<16|153,d1
        moveq   #0,d2
        bsr     text_centred
        movem.l (sp)+,d0-d7/a0-a3
        rts

; A1 = where the next letter goes in line_buf: spaces until there are D1 letters
pad_to: movem.l d1/a0,-(sp)
        lea     line_buf,a0
        add.w   d1,a0
.pad:   cmp.l   a0,a1
        bhs.s   .done
        move.b  #' ',(a1)+
        bra.s   .pad
.done:  movem.l (sp)+,d1/a0
        rts

; D0 = a place (0–3) → A0 = the name of the one there, in a race who it was when it began (PLAYER 2 of one who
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

; D0 = a car → A0 = whose it is, in a race online: a player's name, or its colour
net_car_name:
        move.l  d1,-(sp)
        moveq   #0,d1
        move.b  net_began,d1
        btst    d0,d1
        beq.s   .computer
        bsr     net_name_of
        bra.s   .done
.computer:
        lea     net_colours(pc),a0
        move.l  (a0,d0.w*4),a0
.done:  move.l  (sp)+,d1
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

; D0 = where you are now (0 the room, 1 a race, 2 the results): told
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
        move.b  net_raceno,4(a0)
        bsr     net_send
.done:  movem.l (sp)+,d0-d2/a0
        rts

net_say_track:
        movem.l d0/a0,-(sp)
        tst.w   net_me
        beq.s   .done
        lea     net_out,a0
        move.b  #4,(a0)
        move.b  #NM_TRACK,1(a0)
        move.b  track_no+1,2(a0)
        move.b  weather+1,3(a0)
        move.b  net_ownopts+OPT_LAPS,d0
        addq.b  #1,d0
        move.b  d0,4(a0)
        bsr     net_send
.done:  movem.l (sp)+,d0/a0
        rts

; A frame in the room or at the results: what has come, and each half second how it is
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
        tst.b   net_mine                        ; (the host's track, from the room)
        bne.s   .done
        bsr     net_host
        cmp.w   net_me,d0
        bne.s   .done
        bsr     net_say_track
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
        subq.w  #1,d5                           ; (0–3)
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
        cmp.w   #NM_TRACK,d0
        beq     .track
        cmp.w   #NM_START,d0
        bne     .done
        cmp.w   #NM_START_LEN,d4                ; (whoever says it was the host as they did)
        bne     .done
        lea     net_ver,a0
        cmp.b   #NET_VERSION,(a0,d5.w)
        bne     .done
        move.w  net_me,d0                       ; (a race without you: you came too late for it)
        beq     .done
        subq.w  #1,d0
        btst    d0,(a2)
        beq     .done
        bsr     net_begin
        bra     .done

; what a player does, for the next frame there is nothing of theirs for
.input: cmp.w   #5,d4
        bne     .done
        btst    d5,net_race
        beq     .done
        btst    d5,net_gone
        bne     .done
        lea     net_have,a0
        move.l  (a0,d5.w*4),d0
        addq.l  #1,(a0,d5.w*4)
        bsr     net_slot                        ; A1: its place
        move.b  1(a2),(a1)+
        move.b  2(a2),(a1)+
        move.b  3(a2),(a1)+
        move.b  4(a2),(a1)+
        bra     .done

; a player's sum of where the cars are: against ours, if we have come as far
.check: cmp.w   #5,d4
        bne     .done
        btst    d5,net_race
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
        lea     fontmap,a1
        bra.s   .nextchar
.char:  moveq   #0,d0
        move.b  (a2)+,d0
        sub.w   #33,d0                          ; (only letters there are)
        bmi.s   .dot
        cmp.w   #95-1,d0
        bhs.s   .dot
        cmp.b   #255,1(a1,d0.w)
        bne.s   .letter
.dot:   moveq   #'.'-33,d0
.letter:
        add.w   #33,d0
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
        beq.s   .racing
        cmp.b   net_raceno,d0                   ; the last race's number, known to one who came since
        bls     .done
        move.b  d0,net_raceno
        bra     .done
.racing:
        cmp.b   net_raceno,d0                   ; one of this race, in the room again: they have left it (word for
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

.track: cmp.w   #3,d4
        bne     .done
        bsr     net_host                        ; (only the host's)
        subq.w  #1,d0
        cmp.w   d0,d5
        bne     .done
        tst.b   net_mine                        ; (heeded in the room)
        bne     .done
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.w   #TRACKS,d0
        bhs     .done
        moveq   #0,d1
        move.b  (a2)+,d1
        and.w   #1,d1
        moveq   #0,d2
        move.b  (a2)+,d2
        move.w  d2,net_laps
        cmp.w   track_no,d0
        bne.s   .new
        cmp.w   weather,d1
        beq     .done
.new:   move.w  d0,track_no
        move.w  d1,weather
        move.w  #1,net_new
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

; D5 = a player (0–3), D0 = a frame → A1 = what they do in it, as it is kept: the wheel.w, the gas and the brake
net_slot:
        movem.l d0/d5,-(sp)
        and.w   #NET_KEPT-1,d0
        lsl.w   #2,d0
        mulu.w  #NET_KEPT*4,d5
        add.w   d0,d5
        lea     net_ring,a1
        add.w   d5,a1
        movem.l (sp)+,d0/d5
        rts

; ════════════════════════════════════════════════════════════════════════
; A race
; ════════════════════════════════════════════════════════════════════════

; The host starts one: told to all, and begun here
net_start:
        movem.l d0-d3/a0-a2,-(sp)
        addq.b  #1,net_raceno
        lea     net_out,a1
        move.b  #1+NM_START_LEN,(a1)+
        move.b  #NM_START,(a1)+
        move.b  net_there,(a1)+
        move.b  track_no+1,(a1)+
        move.b  weather+1,(a1)+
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
        move.b  net_raceno,(a1)+
        move.l  frame,d0                        ; (chance: from when it was started)
        mulu.l  #65537,d0
        eor.l   d0,seed
        bsr     random
        move.l  seed,d0
        moveq   #3,d1
.seed:  rol.l   #8,d0
        move.b  d0,(a1)+
        dbf     d1,.seed
        lea     net_ownopts,a0
        moveq   #OPTS-1,d1
.opts:  move.b  (a0)+,(a1)+
        dbf     d1,.opts
        lea     net_out,a0
        bsr     net_send
        lea     net_out+2,a2
        bsr.s   net_begin
        movem.l (sp)+,d0-d3/a0-a2
        rts

; A2 = what the host's word to start says: ready to race so
net_begin:
        movem.l d0-d2/a0-a2,-(sp)
        move.b  (a2),net_race
        move.b  (a2)+,net_began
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
        cmp.w   #TRACKS,d0
        blo.s   .track
        moveq   #0,d0
.track: move.w  d0,net_track
        move.b  (a2)+,d0
        and.w   #1,d0
        move.w  d0,net_wet
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.w   #NET_KEPT/2,d0
        bls.s   .delay
        moveq   #NET_KEPT/2,d0
.delay: move.l  d0,d2                           ; D2: the delay
        move.b  (a2)+,net_raceno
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
        lea     net_ring,a0                     ; the first frames: nothing done
        move.w  #NET_PLACES*NET_KEPT-1,d1
.ring:  clr.l   (a0)+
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
        clr.w   net_late
        clr.w   net_off
        clr.w   net_new
        clr.l   net_msg
        move.w  #1,net_go
        movem.l (sp)+,d0-d2/a0-a2
        rts

; At the start of a race online: the track, the weather and the rules it is raced by
net_setup:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   net_go
        move.w  #1,net_run
        move.w  #1,players
        moveq   #1,d0
        bsr     net_state
        lea     net_opts,a0                     ; the host's settings, but how it looks and sounds yours
        lea     opts,a1
        moveq   #OPTS-1,d0
.opts:  move.b  (a0)+,(a1)+
        dbf     d0,.opts
        move.b  net_ownopts+OPT_MUSIC,opts+OPT_MUSIC
        move.b  net_ownopts+OPT_SIZE,opts+OPT_SIZE
        move.b  net_ownopts+OPT_SOUND,opts+OPT_SOUND
        lea     kits,a0                         ; no upgrades: all cars alike
        moveq   #NCARS-1,d0
.kits:  clr.l   (a0)+
        dbf     d0,.kits
        move.w  net_wet,weather
        move.w  net_track,d0
        move.w  d0,track_no
        bsr     load_track
        bsr     paint_weather
        clr.l   frame                           ; (the computer's cars change lanes by it, and by chance)
        move.l  net_seed,seed
        movem.l (sp)+,d0-d1/a0-a1
        rts

; → A2 = each car's place on the grid: the computer's first, then the players, another in front each race
net_order:
        movem.l d0-d3,-(sp)
        lea     net_grid,a2
        moveq   #0,d2                           ; D2: the next place
        moveq   #0,d0
.computer:
        btst    d0,net_race
        bne.s   .nextc
        move.b  d2,(a2,d0.w)
        addq.w  #1,d2
.nextc: addq.w  #1,d0
        cmp.w   #NCARS,d0
        blo.s   .computer
        moveq   #0,d1
.player:
        moveq   #0,d0
        move.b  net_raceno,d0
        add.w   d1,d0
        and.w   #NCARS-1,d0
        btst    d0,net_race
        beq.s   .nextp
        move.b  d2,(a2,d0.w)
        addq.w  #1,d2
.nextp: addq.w  #1,d1
        cmp.w   #NCARS,d1
        blo.s   .player
        movem.l (sp)+,d0-d3
        rts

; The cars of an online race: each player's, and yours
net_cars:
        movem.l d0-d1/a0,-(sp)
        lea     cars,a0
        moveq   #0,d0
.car:   move.w  d0,d1
        addq.w  #1,d1
        btst    d0,net_race
        beq.s   .next
        move.w  d1,CR_HUMAN(a0)
        cmp.w   net_me,d1
        bne.s   .next
        move.w  #1,CR_MINE(a0)
.next:  lea     CR_SIZE(a0),a0
        move.w  d1,d0
        cmp.w   #NCARS,d0
        blo.s   .car
        movem.l (sp)+,d0-d1/a0
        rts

; → A0 = your car
net_my_car:
        move.l  d0,-(sp)
        move.w  net_me,d0
        subq.w  #1,d0
        mulu.w  #CR_SIZE,d0
        lea     cars,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; A player's car (A0) in an online race: what they do in this frame
net_controls:
        movem.l d0/a1,-(sp)
        move.w  CR_HUMAN(a0),d0
        subq.w  #1,d0
        lea     net_ctl,a1
        move.w  (a1,d0.w*4),CR_STEER(a0)
        move.b  2(a1,d0.w*4),CR_GAS(a0)
        move.b  3(a1,d0.w*4),CR_BRAKE(a0)
        movem.l (sp)+,d0/a1
        rts

; The next frame of an online race: what you do sent, for a frame a little later, and on when all the others' for
; this one is here. Esc in joy_new when the race is to be left (net_ended knows why)
net_frame:
        movem.l d0-d7/a0-a2,-(sp)
        rom     ROM_WAITVBL
        bsr     read_input
        bsr     update_sfx
        bsr     net_own
        moveq   #0,d6                           ; D6: frames waited
.look:  bsr     net_poll
        tst.l   net_err
        bne.s   .out
        tst.w   net_off
        bne.s   .out
        tst.w   net_go
        bne.s   .out
        bsr     net_missing
        tst.w   d0
        bmi.s   .on
        addq.w  #1,d6
        cmp.w   #30,d6
        bne.s   .quiet
        bsr     net_waiting                     ; WAITING FOR …
.quiet: cmp.w   #8*60,d6                        ; nothing for eight seconds: they are put out (the room agrees,
        blo.s   .wait                           ; if it has heard nothing either)
        move.w  d6,d1
        and.w   #63,d1
        bne.s   .wait
        lea     net_out,a0
        clr.b   (a0)
        addq.w  #1,d0
        move.b  d0,1(a0)
        move.l  net_h,d1
        moveq   #2,d2
        rom     ROM_WRITE
.wait:  rom     ROM_WAITVBL
        bsr     read_input
        bsr     update_sfx
        btst    #IN_ESC,joy_new
        beq.s   .look
.out:   bset    #IN_ESC,joy_new
        bra     .done
.on:    move.l  net_f,d0                        ; now and then: do all agree where the cars are?
        and.w   #63,d0
        bne.s   .agree
        bsr     net_sum
.agree: moveq   #0,d5                           ; what each does in this frame
.each:  btst    d5,net_race
        beq.s   .next
        move.l  net_f,d0
        lea     net_have,a0
        cmp.l   (a0,d5.w*4),d0
        bhs.s   .left
        bsr     net_slot
        lea     net_ctl,a0
        move.l  (a1),(a0,d5.w*4)
        bra.s   .next
.left:  bclr    d5,net_race                     ; gone: the car the computer's from here
        lea     cars,a0
        move.w  d5,d0
        mulu.w  #CR_SIZE,d0
        add.l   d0,a0
        clr.w   CR_HUMAN(a0)
.next:  addq.w  #1,d5
        cmp.w   #NET_PLACES,d5
        blo.s   .each
        addq.l  #1,net_f
        addq.l  #1,frame
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; What you do now, for the first frame there is nothing of yours for: kept and sent
net_own:
        movem.l d0/d5/a0-a1,-(sp)
        move.w  net_me,d5
        subq.w  #1,d5
        lea     net_have,a0
        move.l  (a0,d5.w*4),d0
        addq.l  #1,(a0,d5.w*4)
        bsr     net_slot
        move.w  steer_in,(a1)
        move.b  gas_in+1,2(a1)
        move.b  brake_in+1,3(a1)
        lea     net_out,a0
        move.b  #6,(a0)+
        move.b  #NM_INPUT,(a0)+
        move.b  d0,(a0)+
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
        move.b  (a1)+,(a0)+
        lea     net_out,a0
        bsr     net_send
        movem.l (sp)+,d0/d5/a0-a1
        rts

; → D0 = a player (0–3) whose doings in this frame have not come, −1: all are here (or they are gone)
net_missing:
        movem.l d1/a0,-(sp)
        lea     net_have,a0
        move.l  net_f,d1
        moveq   #NET_PLACES-1,d0
.each:  btst    d0,net_race
        beq.s   .next
        btst    d0,net_gone
        bne.s   .next
        cmp.l   (a0,d0.w*4),d1
        bhs.s   .done
.next:  dbf     d0,.each
        moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0
        rts

; D0 = a player waited for: said over the race
net_waiting:
        movem.l d0-d2/a0-a1,-(sp)
        lea     line_buf,a1
        lea     txt_waitfor(pc),a0
        bsr     copy
        bsr     net_name_of
        bsr     copy
        clr.b   (a1)
        bsr.s   net_above
        movem.l (sp)+,d0-d2/a0-a1
        rts

; line_buf, above, between the corners' words
net_above:
        movem.l d0-d2/a0,-(sp)
        moveq   #4,d0
        move.l  #((SW/2-70)<<16)|2,d1
        move.l  #(140<<16)|13,d2
        bsr     panel
        lea     line_buf,a0
        move.l  #(SW/2)<<16|4,d1
        moveq   #1,d2
        bsr     text_centred
        movem.l (sp)+,d0-d2/a0
        rts

; The sum of where the cars are and how they go: kept, sent, and against those that came before ours
net_sum:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  seed,d1
        lea     cars,a0
        moveq   #NCARS-1,d2
.car:   add.l   CR_X(a0),d1
        rol.l   #5,d1
        add.l   CR_Y(a0),d1
        rol.l   #5,d1
        add.l   CR_VX(a0),d1
        rol.l   #5,d1
        add.l   CR_VY(a0),d1
        rol.l   #5,d1
        moveq   #0,d0
        move.w  CR_DIR(a0),d0
        add.l   d0,d1
        rol.l   #5,d1
        lea     CR_SIZE(a0),a0
        dbf     d2,.car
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

; A player is still racing: once another is over the line they have NET_LATE frames more, so that no one is kept
; waiting for one who has gone from their keys
net_hurry:
        movem.l d0/a0,-(sp)
        lea     cars,a0
        moveq   #NCARS-1,d0
.each:  tst.w   CR_HUMAN(a0)
        beq.s   .next
        tst.w   CR_DONE(a0)
        bne.s   .one
.next:  lea     CR_SIZE(a0),a0
        dbf     d0,.each
        bra.s   .done
.one:   addq.w  #1,net_late
        cmp.w   #NET_LATE,net_late
        blo.s   .done
        move.w  #ST_RESULTS,state
.done:  movem.l (sp)+,d0/a0
        rts

; The seconds the last ones have, above; and each other player's name over their car (after the race's own words)
net_tags:
        tst.w   net_run
        bne.s   .online
        rts
.online:
        movem.l d0-d7/a0-a3,-(sp)
        tst.w   net_late
        beq.s   .names
        cmp.w   #ST_RACE,state
        bne.s   .names
        lea     line_buf,a1
        lea     txt_left(pc),a0
        bsr     copy
        moveq   #0,d0
        move.w  #NET_LATE+59,d0
        sub.w   net_late,d0
        divu.w  #60,d0
        bsr     number
        clr.b   (a1)
        bsr     net_above
.names: lea     cars,a3
        moveq   #0,d7
.car:   btst    d7,net_race
        beq.s   .next
        tst.w   CR_MINE(a3)
        bne.s   .next
        move.w  d7,d0
        bsr     net_name_of
        moveq   #-1,d2
.len:   addq.w  #1,d2
        tst.b   (a0,d2.w)
        bne.s   .len
        mulu.w  #3,d2                           ; half its width
        move.l  CR_X(a3),d0
        sub.l   camx,d0
        asr.l   #8,d0
        sub.w   d2,d0
        bmi.s   .next                           ; (off the screen: none)
        move.w  #SW,d1
        sub.w   d2,d1
        sub.w   d2,d1
        cmp.w   d1,d0
        bgt.s   .next
        move.l  CR_Y(a3),d1
        sub.l   camy,d1
        asr.l   #8,d1
        sub.w   #24,d1
        cmp.w   #28,d1
        blt.s   .next
        cmp.w   #SH-12,d1
        bgt.s   .next
        swap    d0
        move.w  d1,d0
        move.l  d0,d1
        moveq   #0,d3
        bsr     text_line
.next:  lea     CR_SIZE(a3),a3
        addq.w  #1,d7
        cmp.w   #NCARS,d7
        blo.s   .car
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The places at the end; then the room again, the next track chosen
net_results:
        bsr     clear_sprites
        bsr     quiet
        bsr     music
        move.l  #-1,ghost_pos
        moveq   #1,d0
        bsr     set_screen
        moveq   #2,d0
        bsr     net_state
        clr.w   net_shown
.loop:  bsr     next_frame
        bsr     drive_by
        bsr     results_text
        bsr     net_tick
        tst.l   net_err
        bne     net_ended
        tst.w   net_go
        bne     race
        addq.w  #1,net_shown
        cmp.w   #20*60,net_shown
        bhs.s   .room
        btst    #IN_FIRE,joy_new
        beq.s   .loop
.room:  addq.w  #1,track_no
        cmp.w   #TRACKS,track_no
        blo     room
        clr.w   track_no
        bra     room

; ════════════════════════════════════════════════════════════════════════

txt_onl:    dc.b    "ONLINE - UP TO 4 - EACH ON A MACHINE",0
txt_fname:  dc.b    "NAME",0
txt_froom:  dc.b    "ROOM",0
txt_fserver:
            dc.b    "SERVER",0
txt_noname: dc.b    "PLAYER",0
txt_anyone: dc.b    "ANYONE",0
txt_noserver:
            dc.b    "NONE",0
txt_hname:  dc.b    "WHAT THE OTHERS CALL YOU",0
txt_hroom:  dc.b    "THE SAME ROOM MEETS - BLANK: ANYONE",0
txt_hserver:
            dc.b    "BLANK: THIS COMPUTER - ON THE WEB ITS SERVER",0
txt_formkeys:
            dc.b    "UP/DOWN - TYPE - RETURN: GO - ESC: BACK",0
txt_link:   dc.b    "link://",0
txt_game:   dc.b    "grandslide",0
txt_places: dc.b    "?4",0
txt_room:   dc.b    "ROOM: ",0
txt_computer:
            dc.b    "THE COMPUTER",0
txt_you2:   dc.b    "YOU",0
txt_version:
            dc.b    "ANOTHER VERSION",0
txt_ms:     dc.b    " MS",0
txt_host:   dc.b    "HOST ",0
txt_racing: dc.b    "RACING",0
txt_laps:   dc.b    " LAPS",0
txt_onelap: dc.b    " LAP",0
txt_joining:
            dc.b    "CONNECTING ...",0
txt_waiting:
            dc.b    "WAITING FOR THE OTHERS",0
txt_waitfor:
            dc.b    "WAITING FOR ",0
txt_tostart:
            dc.b    " TO START",0
txt_start:  dc.b    "PRESS SPACE TO START",0
txt_hostkeys:
            dc.b    "LEFT/RIGHT - R - SPACE - ESC: LEAVE",0
txt_roomkeys:
            dc.b    "THE HOST CHOOSES - ESC: LEAVE",0
txt_left:   dc.b    "TIME LEFT ",0
txt_toroom: dc.b    "PRESS SPACE FOR THE ROOM",0
txt_players:                                    ; (10 bytes each)
            dc.b    "PLAYER 1",0,0,"PLAYER 2",0,0,"PLAYER 3",0,0,"PLAYER 4",0,0
name_red:   dc.b    "RED   ",0
net_file:   dc.b    "grandslide.net",0
txt_wnone:  dc.b    "NO ANSWER FROM THAT SERVER",0
txt_waccess:
            dc.b    "IT WAS NOT ALLOWED",0
txt_wmany:  dc.b    "TOO MANY THERE NOW",0
txt_wnonet: dc.b    "THERE ARE NO LINKS TO BE HAD THERE",0
txt_wbad:   dc.b    "THAT IS NOT A SERVER",0
txt_wclosed:
            dc.b    "THE LINK WAS CLOSED",0
txt_wapart: dc.b    "OUT OF STEP: THE RACE WAS STOPPED",0
txt_wbroke: dc.b    "THE LINK BROKE",0
            even
form_words: dc.l    txt_fname,txt_noname,txt_froom,txt_anyone,txt_fserver,txt_noserver
form_help:  dc.l    txt_hname,txt_hroom,txt_hserver
net_colours:
            dc.l    name_red,name_blue,name_yell,name_green
net_whys:   dc.l    ERR_NOT_FOUND,txt_wnone,ERR_ACCESS,txt_waccess,ERR_TOO_MANY,txt_wmany,ERR_NO_NET,txt_wnonet
            dc.l    ERR_BAD_ARG,txt_wbad,ERR_CLOSED,txt_wclosed,NET_APART,txt_wapart,0,txt_wbroke

        bss
        even
net_kept:   ds.l    1                           ; grandslide.net: NET_MAGIC,
net_name:   ds.b    NET_NAME+2                  ;   what the others call you,
net_room:   ds.b    NET_ROOM+2                  ;   the room,
net_server: ds.b    NET_SERVER+2                ;   and the server ("" none)
NET_KEEP        equ     4+NET_NAME+2+NET_ROOM+2+NET_SERVER+2
title_mode: ds.w    1                           ; the title's: 0 one player, 1 two, 2 online
form_sel:   ds.w    1                           ; the field chosen
form_held:  ds.w    1                           ; frames Backspace is held
form_prev:  ds.b    1
            even
net_msg:    ds.l    1                           ; what went wrong, to be said (0: nothing)
net_on:     ds.w    1                           ; 1: in a room
net_run:    ds.w    1                           ; 1: a race online (or its results)
net_h:      ds.l    1                           ; the link's handle
net_season: ds.b    SAVE_SIZE+1                 ; the season, and the operator's settings, while online
            even
net_ownopts:
            ds.b    OPTS
net_vars:                                       ; cleared when a room is joined:
net_err:    ds.l    1                           ; the link's error, 0 = none
net_f:      ds.l    1                           ; the race's next frame
net_seed:   ds.l    1
net_me:     ds.w    1                           ; your number, 1–4 (0: not told yet)
net_go:     ds.w    1                           ; 1: a race is to begin
net_off:    ds.w    1                           ; 1: the machines no longer agree
net_new:    ds.w    1                           ; 1: the host chose another track or weather
net_track:  ds.w    1                           ; the race's track and weather
net_wet:    ds.w    1
net_laps:   ds.w    1                           ; the host's laps, as told in the room
net_clock:  ds.w    1                           ; frames in the room
net_shown:  ds.w    1
net_late:   ds.w    1                           ; frames since the first player was over the line, others still racing
net_n:      ds.w    1                           ; bytes in net_buf
net_there:  ds.b    1                           ; who is in the room, a bit each (you too) …
net_race:   ds.b    1                           ; … who drives in this race, …
net_began:  ds.b    1                           ; … who did when it began, …
net_gone:   ds.b    1                           ; … and who has gone since
net_raceno: ds.b    1
net_mine:   ds.b    1                           ; where you are: 0 the room, 1 a race, 2 the results
net_where:  ds.b    NET_PLACES                  ; each player's
net_ver:    ds.b    NET_PLACES                  ; their game's version (0: not said yet)
net_rtt:    ds.b    NET_PLACES                  ; frames to each and back
net_far:    ds.b    NET_PLACES                  ; each player's longest
net_grid:   ds.b    NET_PLACES
net_opts:   ds.b    OPTS                        ; the race's settings (the host's)
            even
net_names:  ds.b    NET_PLACES*(NET_NAME+2)     ; who is in the room, …
net_who:    ds.b    NET_PLACES*(NET_NAME+2)     ; … and who was as the race began
net_have:   ds.l    NET_PLACES                  ; frames there are doings of each for
net_ctl:    ds.l    NET_PLACES                  ; what each does in this frame
net_sums:   ds.l    8                           ; our last sums …
net_sumat:  ds.w    8                           ; … and which they are (+ $100, 0 = none)
net_theirs: ds.l    NET_PLACES                  ; a sum of each that came before ours, …
net_theirat:
            ds.w    NET_PLACES                  ; … and which
net_ring:   ds.l    NET_PLACES*NET_KEPT         ; what each does, frame by frame
net_vars_end:
net_addr:   ds.b    7+NET_SERVER+1+11+NET_ROOM+2+2
net_out:    ds.b    64                          ; a word on its way out
net_buf:    ds.b    NET_BUF                     ; what has come
