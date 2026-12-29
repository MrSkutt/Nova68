; Three Moons: the belts and the best.
;
; A belt for every round won: white to begin with, then yellow, orange, green, blue, brown and black, and after the
; black one a dan more each time. The computer's fighters wear one as good as they are. The belts are recoloured in
; the pictures themselves, a part of them each frame.
;
; The eight best are kept in threemoons.hi. A score that belongs among them gets a name, typed, or chosen a letter at
; a time with the arrows or a controller. The list is shown after that, from the title, and by itself now and then.

        text
BELTS           equ     7
BELT_STEP       equ     6000                    ; pixels of belts coloured in a frame

HS_ROWS         equ     8
HS_LETTERS      equ     8                       ; a name, at most
HS_NAME         equ     0                       ; its letters, 0 after them (and always at 8)
HS_BELT         equ     9                       ; B  rounds won
HS_SCORE        equ     10                      ; L
HS_ROUND        equ     14                      ; W  the round it ended in
HS_SIZE         equ     16
HS_MAGIC        equ     $544D4831               ; "TMH1"
HS_FILE         equ     4+(HS_ROWS*HS_SIZE)
HS_SHOWN        equ     720                     ; frames the list stays by itself
HS_WAIT         equ     1100                    ; frames on the title before it comes

; ── The belts ─────────────────────────────────────────────────────────────

; Where in the pictures the belts are: a long each, its place · 8 + its shade (0–7)
make_belts:
        lea     fighter,a0
        lea     belt_pixels,a1
        move.l  #FIGHTER_SIZE,d0
        moveq   #0,d1
        moveq   #0,d2
.pixel: move.b  (a0)+,d2
        sub.w   #17,d2
        cmp.w   #8,d2
        bhs.s   .none
        move.l  d1,d3
        lsl.l   #3,d3
        or.w    d2,d3
        move.l  d3,(a1)+
.none:  moveq   #0,d2
        addq.l  #1,d1
        cmp.l   d0,d1
        bne.s   .pixel
        lea     belt_has,a0                     ; (none is as it should be yet)
        moveq   #N_FIGHT-1,d0
.first: move.w  #-1,(a0)+
        dbf     d0,.first
        move.w  #-1,belt_doing
        rts

; Which belt each should have: a player for the rounds won, the computer's for the round it is
belts:  movem.l d0/d7/a0-a1/a6,-(sp)
        lea     fighters,a6
        lea     belt_want,a0
        lea     belt_demo(pc),a1
        moveq   #N_FIGHT-1,d7
.one:   move.w  (a1)+,d0
        tst.w   players                         ; (on the title three good ones)
        beq.s   .this
        move.w  FT_WINS(a6),d0
        tst.w   FT_WHO(a6)
        bne.s   .most
        move.w  level,d0
        subq.w  #1,d0
.most:  cmp.w   #BELTS-1,d0
        bls.s   .this
        moveq   #BELTS-1,d0
.this:  move.w  d0,(a0)+
        lea     FT_SIZE(a6),a6
        dbf     d7,.one
        movem.l (sp)+,d0/d7/a0-a1/a6
        rts
belt_demo:      dc.w    3,6,5

; A frame's work on them: some 49,000 pixels a fighter, so it takes a few frames
update_belts:
        movem.l d0-d5/a0-a3,-(sp)
        lea     belt_want,a0
        lea     belt_has,a1
        moveq   #0,d2
.find:  move.w  (a0)+,d0
        cmp.w   (a1)+,d0
        bne.s   .this
        addq.w  #1,d2
        cmp.w   #N_FIGHT,d2
        bne.s   .find
        bra     .done
.this:  move.w  d2,d1                           ; whose, and which belt: begun already?
        lsl.w   #8,d1
        or.w    d0,d1
        cmp.w   belt_doing,d1
        beq.s   .go
        move.w  d1,belt_doing
        clr.l   belt_at
.go:    lea     belt_colours,a0
        move.w  d0,d5
        lsl.w   #4,d5
        add.w   d5,a0
        lea     looks,a3
        move.w  d2,d5
        mulu.l  #FIGHTER_SIZE*2,d5
        add.l   d5,a3
        move.l  belt_at,d3
        lea     belt_pixels,a2
        lea     (a2,d3.l*4),a2
        move.l  #BELT_PIXELS,d4                 ; as many as are left, a step's at most
        sub.l   d3,d4
        cmp.l   #BELT_STEP,d4
        bls.s   .some
        move.l  #BELT_STEP,d4
.some:  add.l   d4,d3
        move.l  d3,belt_at
        subq.w  #1,d4
.pixel: move.l  (a2)+,d1
        move.w  d1,d5
        and.w   #7,d5
        lsr.l   #3,d1
        move.w  (a0,d5.w*2),(a3,d1.l*2)
        dbf     d4,.pixel
        cmp.l   #BELT_PIXELS,d3
        bne.s   .done
        lea     belt_has,a1
        move.w  d0,(a1,d2.w*2)
.done:  movem.l (sp)+,d0-d5/a0-a3
        rts

; D0 = rounds won → A0: the belt's name, after the black one with its dan
belt_name:
        movem.l d0/a1,-(sp)
        cmp.w   #BELTS-1,d0
        bhi.s   .dan
        lea     belt_names(pc),a0
        move.l  (a0,d0.w*4),a0
        bra.s   .done
.dan:   lea     belt_buf,a1                     ; BLACK 2 DAN … BLACK 10 DAN
        lea     tb_black(pc),a0
        bsr     copy
        move.b  #' ',(a1)+
        subq.w  #BELTS-2,d0
        cmp.w   #10,d0
        bls.s   .number
        moveq   #10,d0
.number:
        ext.l   d0
        bsr     number
        bsr     copy
        lea     tb_dan(pc),a0
        bsr     copy
        lea     belt_buf,a0
.done:  movem.l (sp)+,d0/a1
        rts

; D0 = rounds won, D1, D2 = where: its picture
belt_icon:
        movem.l d0-d4/a0,-(sp)
        cmp.w   #BELTS-1,d0
        bls.s   .this
        moveq   #BELTS-1,d0
.this:  lea     belt_pics,a0
        lsl.w   #8,d0
        lsl.w   #2,d0
        add.w   d0,a0
        moveq   #32,d3
        moveq   #0,d4
        bsr     sprite
        movem.l (sp)+,d0-d4/a0
        rts

; After a round a player has won: PLAYER 1 EARNS THE YELLOW BELT
belt_earned:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  winner,d0
        bmi.s   .done
        move.w  d0,d1
        mulu.w  #FT_SIZE,d1
        lea     fighters,a0
        tst.w   FT_WHO(a0,d1.w)
        beq.s   .done
        move.w  FT_WINS(a0,d1.w),d2
        lea     line_buf,a1
        bsr     name_of
        bsr     copy
        lea     tb_earns(pc),a0
        cmp.w   #BELTS-1,d2
        bls.s   .the
        lea     tb_earns2(pc),a0
.the:   bsr     copy
        move.w  d2,d0
        bsr     belt_name
        bsr     copy
        cmp.w   #BELTS-1,d2
        bhi.s   .shown
        lea     tb_belt(pc),a0
        bsr     copy
.shown: lea     line_buf,a0
        move.w  #140,d2
        moveq   #1,d3
        bsr     text_c
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; ── The scores ────────────────────────────────────────────────────────────

; A6's round is added to the score at A1: a hundred a point, five hundred and ten a second left for the one that won
add_score:
        movem.l d0-d1,-(sp)
        tst.w   FT_WHO(a6)
        beq.s   .done
        move.w  FT_POINTS(a6),d0
        mulu.w  #100,d0
        add.l   d0,(a1)
        move.w  FT_BIT(a6),d1
        cmp.w   winner,d1
        bne.s   .done
        moveq   #0,d0
        move.w  time,d0
        divu.w  #60,d0
        mulu.w  #10,d0
        add.l   #500,d0
        add.l   d0,(a1)
.done:  movem.l (sp)+,d0-d1
        rts

; The best so far, if one of the two is better
new_best:
        move.l  d0,-(sp)
        move.l  score,d0
        bsr.s   .one
        move.l  score2,d0
        bsr.s   .one
        move.l  (sp)+,d0
        rts
.one:   cmp.l   best,d0
        bls.s   .no
        move.l  d0,best
.no:    rts

; With two players each has a score, under the points: A6 a fighter, D7 its number, D6 its panel's left edge
panel_score:
        movem.l d0-d3/a0,-(sp)
        cmp.w   #2,players
        bne.s   .done
        tst.w   net_run
        bne.s   .done
        tst.w   FT_WHO(a6)
        beq.s   .done
        move.l  score,d0
        tst.w   d7
        beq.s   .show
        move.l  score2,d0
.show:  bsr     number
        move.w  d6,d1
        moveq   #44,d2
        moveq   #0,d3
        bsr     text
.done:  movem.l (sp)+,d0-d3/a0
        rts

; The foot's score, at the right: the only player's
foot_score:
        cmp.w   #2,players
        beq.s   .done
        move.l  score,d0
        bsr     number
        bsr     length
        move.w  #626,d1
        sub.w   d0,d1
        moveq   #0,d3
        bra     text
.done:  rts

; ── The list ──────────────────────────────────────────────────────────────

; D0 = a score → D1: its row in the list, HS_ROWS if it has none (one as good as another comes under it)
hs_rank:
        move.l  a0,-(sp)
        moveq   #HS_ROWS,d1
        tst.l   d0
        beq.s   .done
        moveq   #0,d1
        lea     hs_list,a0
.one:   cmp.l   HS_SCORE(a0),d0
        bhi.s   .done
        lea     HS_SIZE(a0),a0
        addq.w  #1,d1
        cmp.w   #HS_ROWS,d1
        bne.s   .one
.done:  move.l  (sp)+,a0
        rts

; A game on this computer is over (or left): the players whose scores belong in the list, each in turn
game_end:
        tst.w   net_run
        bne     to_title
        move.w  level,hs_level
        move.w  players,hs_players
        move.w  fighters+FT_WINS,hs_wins
        move.w  fighters+(2*FT_SIZE)+FT_WINS,hs_wins+2
        bsr     demo
        move.w  #-1,hs_who
        move.w  #-1,hs_row
hs_next:
        addq.w  #1,hs_who
        move.w  hs_who,d3
        cmp.w   hs_players,d3
        bhs.s   .all
        move.l  score,d0
        tst.w   d3
        beq.s   .score
        move.l  score2,d0
.score: bsr     hs_rank
        cmp.w   #HS_ROWS,d1
        beq.s   hs_next
        bsr     hs_insert
        and.w   #$FFFF-INP_KEYPAD,INP+INP_CTRL  ; (letters are letters now)
        st      form_prev
        clr.w   name_held
        move.w  #1,name_new
.flush: tst.l   INP+INP_CHAR
        bne.s   .flush
        move.w  #ST_NAME,state
        clr.w   state_t
        moveq   #5,d0
        bra     sfx
.all:   or.w    #INP_KEYPAD,INP+INP_CTRL
        clr.w   state_t
        move.w  #ST_TITLE,state
        tst.w   hs_row
        bmi.s   .done
        bsr     hs_save
        move.w  #ST_LIST,state
.done:  rts

; D0 = a score, D1 = its row, D3 = whose (0, 1): into the list, those under it a row down, the last one out
hs_insert:
        movem.l d0-d2/a0-a2,-(sp)
        move.w  d1,hs_row
        lea     hs_list+(HS_ROWS*HS_SIZE),a0
        lea     hs_list+((HS_ROWS-1)*HS_SIZE),a1
        moveq   #HS_ROWS-1,d2
        sub.w   d1,d2
        lsl.w   #2,d2                           ; longs
        bra.s   .in
.move:  move.l  -(a1),-(a0)
.in:    dbf     d2,.move
        bsr     hs_entry                        ; → A0
        move.l  d0,HS_SCORE(a0)
        move.w  hs_level,HS_ROUND(a0)
        lea     hs_wins,a1
        move.w  (a1,d3.w*2),d2
        cmp.w   #255,d2
        bls.s   .wins
        move.w  #255,d2
.wins:  lea     hs_last,a2                      ; the name this player had before
        move.w  d3,d1
        mulu.w  #10,d1
        add.w   d1,a2
        move.l  (a2)+,(a0)+
        move.l  (a2)+,(a0)+
        clr.b   (a0)+
        move.b  d2,(a0)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; → A0: the entry the name goes into
hs_entry:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  hs_row,d0
        lsl.w   #4,d0
        lea     hs_list,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; A frame of the name: letters typed, or the arrows (a controller's d-pad): up and down turn the last letter, right
; adds one, left takes one away
run_name:
        bsr     fight_on
.char:  move.l  INP+INP_CHAR,d0
        beq.s   .typed
        bsr     name_type
        bra.s   .char
.typed: bsr     form_keys
        move.l  d0,d4
        moveq   #3,d0                           ; up and down held: again and again
        and.b   form_prev,d0
        bne.s   .held
        clr.w   name_held
        bra.s   .keys
.held:  addq.w  #1,name_held
        cmp.w   #24,name_held
        blo.s   .keys
        subq.w  #4,name_held
        or.b    d0,d4
.keys:  moveq   #0,d1
        btst    #0,d4
        beq.s   .noup
        moveq   #1,d1
        bsr     name_turn
.noup:  btst    #1,d4
        beq.s   .nodown
        moveq   #-1,d1
        bsr     name_turn
.nodown:
        btst    #6,d4                           ; right: another A
        beq.s   .noright
        clr.w   name_new
        moveq   #'A',d0
        bsr     name_add
.noright:
        move.w  d4,d0                           ; Backspace, left
        and.w   #(1<<4)|(1<<5),d0
        beq.s   .noleft
        clr.w   name_new
        bsr     name_length
        beq.s   .noleft
        clr.b   -1(a0,d1.w)
.noleft:
        and.w   #(1<<2)|(1<<3),d4               ; Return or Esc: it is right
        beq.s   .done
        bsr     name_length
        bne.s   .named
        lea     names(pc),a1                    ; (none: the fighter's own)
        tst.w   hs_who
        beq.s   .own
        lea     16(a1),a1
.own:   move.l  (a1)+,(a0)
        move.l  (a1),4(a0)
.named: bsr     hs_entry                        ; what is after its 0 is nothing; kept for the next time
        bsr     name_clean
        lea     hs_last,a1
        move.w  hs_who,d0
        mulu.w  #10,d0
        add.w   d0,a1
        move.l  (a0)+,(a1)+
        move.l  (a0),(a1)
        bra     hs_next
.done:  rts

; → A0 = the name, D1 = how many letters it has (Z: none)
name_length:
        bsr     hs_entry
        moveq   #-1,d1
.each:  addq.w  #1,d1
        tst.b   (a0,d1.w)
        bne.s   .each
        tst.w   d1
        rts

; A0 = an entry: all after its name's end 0
name_clean:
        movem.l d0/a0,-(sp)
        moveq   #HS_LETTERS-1,d0
.each:  tst.b   (a0)+
        dbeq    d0,.each
        bne.s   .done                           ; (it is as long as it can be)
        bra.s   .in
.zero:  clr.b   (a0)+
.in:    subq.w  #1,d0
        bpl.s   .zero
.done:  movem.l (sp)+,d0/a0
        rts

; D0 = a letter typed: Å and Ä are A here, Ö is O, É is E; the first one begins the name anew
name_type:
        movem.l d0-d1/a0,-(sp)
        cmp.l   #$FF,d0
        bhi.s   .done
        cmp.w   #'a',d0
        blo.s   .big
        cmp.w   #'z',d0
        bls.s   .small
        cmp.w   #$E0,d0
        blo.s   .big
.small: sub.w   #32,d0
.big:   lea     name_as(pc),a0
.as:    move.b  (a0)+,d1
        beq.s   .is
        cmp.b   d0,d1
        beq.s   .so
        addq.l  #1,a0
        bra.s   .as
.so:    move.b  (a0),d0
.is:    lea     name_letters(pc),a0
.find:  move.b  (a0)+,d1
        beq.s   .done
        cmp.b   d0,d1
        bne.s   .find
        tst.w   name_new
        beq.s   .add
        clr.w   name_new
        bsr     hs_entry
        clr.b   (a0)
.add:   bsr.s   name_add
.done:  movem.l (sp)+,d0-d1/a0
        rts

; D0 = a letter: last in the name, if there is room
name_add:
        movem.l d1/a0,-(sp)
        bsr     name_length
        cmp.w   #HS_LETTERS,d1
        bhs.s   .done
        move.b  d0,(a0,d1.w)
        clr.b   1(a0,d1.w)
.done:  movem.l (sp)+,d1/a0
        rts

; D1 = 1 or −1: the last letter becomes the next or the one before (no letters: the first or the last of them)
name_turn:
        movem.l d0-d3/a0-a1,-(sp)
        clr.w   name_new
        move.w  d1,d2
        bsr     name_length
        bne.s   .some
        moveq   #'A',d0
        tst.w   d2
        bpl.s   .add
        moveq   #'.',d0
.add:   bsr.s   name_add
        bra.s   .done
.some:  lea     -1(a0,d1.w),a0
        move.b  (a0),d0
        lea     name_letters(pc),a1
        moveq   #-1,d3
.find:  addq.w  #1,d3
        tst.b   (a1,d3.w)
        beq.s   .put                            ; (none of them: the first)
        cmp.b   (a1,d3.w),d0
        bne.s   .find
        add.w   d2,d3
        bpl.s   .put
        moveq   #N_LETTERS-1,d3
.put:   cmp.w   #N_LETTERS,d3
        blo.s   .this
        moveq   #0,d3
.this:  move.b  (a1,d3.w),(a0)
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; The list, from the title
list_open:
        move.w  #-1,hs_row
        move.w  #ST_LIST,state
        clr.w   state_t
        moveq   #0,d0
        bra     sfx

; A frame of it: till a button, or a while
run_list:
        bsr     fight_on
        cmp.w   #20,state_t
        blo.s   .done
        move.w  new1,d0                         ; (the arrows go on to the title: they may be the code's)
        and.w   #(1<<IN_LEFT)|(1<<IN_RIGHT)|(1<<IN_UP)|(1<<IN_DOWN),d0
        beq.s   .button
        move.w  #20,state_t
        move.w  #ST_TITLE,state
        bra     run_title
.button:
        tst.w   start_new
        bne.s   .back
        tst.w   esc_new
        bne.s   .back
        cmp.w   #HS_SHOWN,state_t
        blo.s   .done
.back:  move.w  #ST_TITLE,state
        clr.w   state_t
.done:  rts

; The list on the page: the row that is new in gold, its name with a cursor while it is written
draw_list:
        lea     tb_best(pc),a0
        cmp.w   #ST_NAME,state
        bne.s   .head
        lea     tb_name(pc),a0
        cmp.w   #2,hs_players
        bne.s   .head
        lea     tb_name1(pc),a0
        tst.w   hs_who
        beq.s   .head
        lea     tb_name2(pc),a0
.head:  moveq   #18,d2
        moveq   #1,d3
        bsr     text_c
        moveq   #56,d2
        moveq   #0,d3
        lea     tb_fighter(pc),a0
        moveq   #84,d1
        bsr     text
        lea     tb_beltword(pc),a0
        move.w  #258,d1
        bsr     text
        lea     tb_round(pc),a0
        move.w  #486,d1
        bsr     .right
        lea     tb_score(pc),a0
        move.w  #598,d1
        bsr     .right
        lea     hs_list,a2
        moveq   #0,d7
.row:   move.w  d7,d2
        mulu.w  #29,d2
        add.w   #86,d2
        moveq   #0,d3
        cmp.w   hs_row,d7
        bne.s   .plain
        moveq   #1,d3
.plain: moveq   #1,d0
        add.w   d7,d0
        bsr     number
        moveq   #44,d1
        bsr     text
        lea     line_buf,a1                     ; the name (from a file: eight letters at most)
        move.l  a2,a0
        bsr     copy
        cmp.w   #ST_NAME,state
        bne.s   .name
        cmp.w   hs_row,d7
        bne.s   .name
        btst    #4,clock+1
        bne.s   .name
        cmp.l   #line_buf+HS_LETTERS,a1
        bhs.s   .name
        move.b  #'_',(a1)+
        clr.b   (a1)
.name:  lea     line_buf,a0
        moveq   #84,d1
        bsr     text
        moveq   #0,d0
        move.b  HS_BELT(a2),d0
        move.w  #216,d1
        bsr     belt_icon
        bsr     belt_name
        move.w  #258,d1
        bsr     text
        moveq   #0,d0
        move.w  HS_ROUND(a2),d0
        bsr     number
        move.w  #486,d1
        bsr.s   .right
        move.l  HS_SCORE(a2),d0
        bsr     number
        move.w  #598,d1
        bsr.s   .right
        lea     HS_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #HS_ROWS,d7
        bne     .row
        lea     tb_namekeys(pc),a0
        cmp.w   #ST_NAME,state
        beq.s   .foot
        lea     tb_listkeys(pc),a0
.foot:  move.w  #334,d2
        moveq   #0,d3
        bra     text_c
.right: bsr     length                          ; A0 = words, D1 = where they end
        sub.w   d0,d1
        bra     text

; From threemoons.hi; none, or not a list: the first eight
hs_load:
        movem.l d0-d2/a0-a1,-(sp)
        lea     hs_name(pc),a0
        lea     hs_file,a1
        move.l  #HS_FILE,d1
        rom     ROM_LOAD
        cmp.l   #HS_FILE,d0
        bne.s   .new
        cmp.l   #HS_MAGIC,hs_file
        bne.s   .new
        lea     hs_list,a0                      ; the best first
        moveq   #-1,d1
        moveq   #HS_ROWS-1,d2
.one:   move.l  HS_SCORE(a0),d0
        cmp.l   d1,d0
        bhi.s   .new
        move.l  d0,d1
        clr.b   HS_BELT-1(a0)                   ; (whatever was in the file, a name ends)
        lea     HS_SIZE(a0),a0
        dbf     d2,.one
        bra.s   .done
.new:   bsr.s   hs_first
.done:  move.l  hs_list+HS_SCORE,best
        movem.l (sp)+,d0-d2/a0-a1
        rts

hs_first:
        movem.l d0/a0-a1,-(sp)
        lea     hs_begin(pc),a0
        lea     hs_list,a1
        moveq   #(HS_ROWS*HS_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        movem.l (sp)+,d0/a0-a1
        rts

; (the operator's: the list as it came)
svc_clear:
        bsr     hs_first
        move.l  hs_list+HS_SCORE,best
        ; (into hs_save)
hs_save:
        movem.l d0-d2/a0,-(sp)
        move.l  #HS_MAGIC,hs_file
        lea     hs_name(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     hs_file,a0
        move.l  #HS_FILE,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

        even
hs_begin:       dc.b    "LUNA",0,0,0,0,0,7
                dc.l    10000
                dc.w    9
                dc.b    "TITAN",0,0,0,0,6
                dc.l    8000
                dc.w    7
                dc.b    "EUROPA",0,0,0,5
                dc.l    6500
                dc.w    6
                dc.b    "CALLISTO",0,4
                dc.l    5000
                dc.w    5
                dc.b    "IO",0,0,0,0,0,0,0,3
                dc.l    4000
                dc.w    4
                dc.b    "RHEA",0,0,0,0,0,2
                dc.l    3000
                dc.w    3
                dc.b    "MIMAS",0,0,0,0,1
                dc.l    2000
                dc.w    2
                dc.b    "ARIEL",0,0,0,0,0
                dc.l    1000
                dc.w    1
hs_name:        dc.b    "threemoons.hi",0
N_LETTERS       equ     38
name_letters:   dc.b    "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-.",0
name_as:        dc.b    $C5,'A',$C4,'A',$D6,'O',$C9,'E',0
tb_white:       dc.b    "WHITE",0
tb_yellow:      dc.b    "YELLOW",0
tb_orange:      dc.b    "ORANGE",0
tb_green:       dc.b    "GREEN",0
tb_blue:        dc.b    "BLUE",0
tb_brown:       dc.b    "BROWN",0
tb_black:       dc.b    "BLACK",0
tb_dan:         dc.b    " DAN",0
tb_earns:       dc.b    " EARNS THE ",0
tb_earns2:      dc.b    " EARNS ",0
tb_belt:        dc.b    " BELT",0
tb_best:        dc.b    "THE BEST UNDER THE THREE MOONS",0
tb_name:        dc.b    "ONE OF THE BEST! WHAT IS YOUR NAME?",0
tb_name1:       dc.b    "PLAYER 1, ONE OF THE BEST! YOUR NAME?",0
tb_name2:       dc.b    "PLAYER 2, ONE OF THE BEST! YOUR NAME?",0
tb_fighter:     dc.b    "NAME",0
tb_beltword:    dc.b    "BELT",0
tb_round:       dc.b    "ROUND",0
tb_score:       dc.b    "SCORE",0
tb_namekeys:    dc.b    "LETTERS, OR THE ARROWS.  RETURN: DONE",0
tb_listkeys:    dc.b    "A KICK: BACK",0
        even
belt_names:     dc.l    tb_white,tb_yellow,tb_orange,tb_green,tb_blue,tb_brown,tb_black

        data
        even
belt_pics:      incbin  "belts.bin"

        bss
        even
score2:         ds.l    1                       ; player 2's
belt_at:        ds.l    1                       ; how far the one that is coloured has come
belt_doing:     ds.w    1                       ; whose · 256 + which belt
belt_want:      ds.w    N_FIGHT
belt_has:       ds.w    N_FIGHT
hs_level:       ds.w    1                       ; the game that is over: its round, its players, what they won
hs_players:     ds.w    1
hs_wins:        ds.w    2
hs_who:         ds.w    1                       ; whose score is asked about (0, 1)
hs_row:         ds.w    1                       ; the newest row, −1 none
name_held:      ds.w    1
name_new:       ds.w    1                       ; ≠ 0: the name is the last one's, a letter begins it anew
hs_last:        ds.b    2*10
belt_buf:       ds.b    16
                even
hs_file:        ds.l    1                       ; threemoons.hi: HS_MAGIC,
hs_list:        ds.b    HS_ROWS*HS_SIZE         ;   the best
belt_pixels:    ds.l    BELT_PIXELS
        text
