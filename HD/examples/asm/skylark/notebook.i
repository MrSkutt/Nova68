; notebook.i – the mechanic's notebook: left, right, left, right, up, up, down on the start opens it, as in the other games.
; Up and down choose a line, left and right change it; Esc closes it. It is kept in skylark.cfg with the rest.

BOOK_LINES      equ     13
BOOK_RESET      equ     BOOK_LINES-2            ; the last two: as it came, and close it
BOOK_CLOSE      equ     BOOK_LINES-1
CODE_LEN        equ     7

        text
; D6 = what was pressed just now → Z clear: the code has been keyed
code_step:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #1,d1                           ; 1 left, 2 right, 3 up, 4 down
        btst    #12,d6
        bne.s   .key
        moveq   #2,d1
        btst    #13,d6
        bne.s   .key
        moveq   #3,d1
        btst    #10,d6
        bne.s   .key
        moveq   #4,d1
        btst    #11,d6
        beq.s   .no
.key:   lea     code_keys,a0                    ; the last seven, the newest last
        moveq   #CODE_LEN-2,d2
.shift: move.b  1(a0),(a0)+
        dbf     d2,.shift
        move.b  d1,(a0)
        lea     code_keys,a0
        lea     the_code,a1
        moveq   #CODE_LEN-1,d2
.same:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .no
        dbf     d2,.same
        clr.b   code_keys+CODE_LEN-1            ; (from nothing again)
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts                                     ; (movem leaves the flags as they are)

; A frame with it open: D6 = what was pressed
book:   btst    #16,d6
        bne     .close
        moveq   #0,d5
        move.w  book_line,d5
        btst    #10,d6
        beq.s   .not_up
        subq.w  #1,d5
        bpl.s   .not_up
        moveq   #BOOK_LINES-1,d5
.not_up:
        btst    #11,d6
        beq.s   .not_down
        addq.w  #1,d5
        cmp.w   #BOOK_LINES,d5
        blo.s   .not_down
        moveq   #0,d5
.not_down:
        cmp.w   book_line,d5
        beq.s   .same
        move.w  d5,book_line
        bsr     tick
.same:  moveq   #0,d4
        move.w  d6,d0
        and.w   #$2085,d0
        beq.s   .not_on
        moveq   #1,d4
.not_on:
        btst    #12,d6
        beq.s   .not_back
        moveq   #-1,d4
.not_back:
        tst.w   d4
        beq     by_itself
        cmp.w   #BOOK_RESET,d5
        blo.s   .change
        move.w  d6,d0                           ; (left and right only change things)
        and.w   #$0085,d0
        beq     by_itself
        cmp.w   #BOOK_CLOSE,d5
        beq.s   .close
        lea     opt_rules,a0
        bsr     rules_new
        bsr     bell
        bra.s   .use
.change:
        lea     book_lines_of,a0
        bsr     change_line
.use:   bsr     plane_as_set
        bra     by_itself
.close: clr.w   book_open
        bsr     settings_save
        bsr     tick
        bra     by_itself

; Its words
book_words:
        moveq   #MENU_COLUMN,d0
        moveq   #0,d1
        bsr     at_half
        lea     txt_book,a0
        move.w  #128,d2
        bsr     write_in
        lea     book_lines_of,a3
        lea     book_choices,a5
        moveq   #BOOK_LINES,d6
        moveq   #3,d5
        moveq   #2*16,d4
        move.w  book_line,d3
        bra     lines_out

        data
        even
; as menu_lines in menu.i
book_lines_of:  dc.l    txt_b_speed,opt_speed
                dc.w    4,0
                dc.l    txt_b_turns,opt_turns
                dc.w    3,4
                dc.l    txt_b_camera,opt_camera
                dc.w    3,7
                dc.l    txt_b_engine,opt_engine
                dc.w    3,10
                dc.l    txt_b_day,opt_day
                dc.w    4,13
                dc.l    txt_b_weather,opt_weather
                dc.w    3,17
                dc.l    txt_b_bag,opt_bag
                dc.w    2,20
                dc.l    txt_b_square,opt_square
                dc.w    3,22
                dc.l    txt_b_ring,opt_ring
                dc.w    2,25
                dc.l    txt_b_arrow,opt_arrow
                dc.w    2,25
                dc.l    txt_b_rings,opt_rings
                dc.w    2,27
                dc.l    txt_b_reset,0
                dc.w    0,0
                dc.l    txt_b_close,0
                dc.w    0,0
book_choices:   dc.l    txt_slower,txt_as_built,txt_quicker,txt_much_quicker
                dc.l    txt_wide,txt_as_built,txt_tight
                dc.l    txt_near,txt_as_built,txt_far
                dc.l    txt_off,txt_soft,txt_as_built
                dc.l    txt_6,txt_12,txt_24,txt_60
                dc.l    txt_seldom,txt_usual,txt_often
                dc.l    txt_parachute,txt_no_parachute
                dc.l    txt_large,txt_as_built,txt_small
                dc.l    txt_shown,txt_hidden
                dc.l    txt_evening,txt_any_hour
the_code:       dc.b    1,2,1,2,3,3,4
txt_book:       dc.b    "THE MECHANIC'S NOTEBOOK",0
txt_b_speed:    dc.b    "THE ENGINE",0
txt_b_turns:    dc.b    "TURNS",0
txt_b_camera:   dc.b    "SEEN FROM",0
txt_b_engine:   dc.b    "ENGINE SOUND",0
txt_b_day:      dc.b    "A DAY LASTS",0
txt_b_weather:  dc.b    "NEW WEATHER",0
txt_b_bag:      dc.b    "THE BAG HAS",0
txt_b_square:   dc.b    "THE SQUARES",0
txt_b_ring:     dc.b    "RING BELOW",0
txt_b_arrow:    dc.b    "ARROW",0
txt_b_rings:    dc.b    "THE RINGS AT",0
txt_b_reset:    dc.b    "AS IT CAME",0
txt_b_close:    dc.b    "CLOSE IT",0
txt_slower:     dc.b    "SLOWER",0
txt_as_built:   dc.b    "AS BUILT",0
txt_quicker:    dc.b    "QUICKER",0
txt_much_quicker:
                dc.b    "MUCH QUICKER",0
txt_wide:       dc.b    "WIDE",0
txt_tight:      dc.b    "TIGHT",0
txt_near:       dc.b    "NEARER",0
txt_far:        dc.b    "FURTHER OFF",0
txt_soft:       dc.b    "SOFT",0
txt_6:          dc.b    "6 MINUTES",0
txt_12:         dc.b    "12 MINUTES",0
txt_24:         dc.b    "24 MINUTES",0
txt_60:         dc.b    "AN HOUR",0
txt_seldom:     dc.b    "SELDOM",0
txt_usual:      dc.b    "AS USUAL",0
txt_often:      dc.b    "OFTEN",0
txt_parachute:  dc.b    "A PARACHUTE",0
txt_no_parachute:
                dc.b    "NO PARACHUTE",0
txt_large:      dc.b    "LARGE",0
txt_small:      dc.b    "SMALL",0
txt_shown:      dc.b    "SHOWN",0
txt_hidden:     dc.b    "HIDDEN",0
txt_any_hour:   dc.b    "ANY HOUR",0
                even

        bss
        even
book_open:      ds.w    1
book_line:      ds.w    1
code_keys:      ds.b    CODE_LEN+1
