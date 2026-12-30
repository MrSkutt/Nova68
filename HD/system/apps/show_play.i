; show_play.i — Show's Play: the slides one after the other on the whole screen, 640 × 360 in all colours (whole.s), so
; that a picture is as its file has it and not in NovaOS's 256 colours. A slide is drawn as the window's are, a byte a
; pixel, turned into red, green and blue, and its picture put in its place. There are two screens: while a slide is
; seen the next is made in the other, and is there at once. NovaOS waits until it is over.

PLAY_RGB        equ     ((WHOLE_W*WHOLE_H*3)+16)        ; a screen
PLAY_MEM        equ     ((WHOLE_W*WHOLE_H)+16+PLAY_RGB+PLAY_RGB)

        text

play:   movem.l d1-d7/a0-a6,-(sp)
        clr.w   field
        sub.l   a3,a3
        move.l  #PLAY_MEM,d1
        bsr     pic_memory
        beq     .full
        move.l  d0,play_canvas
        add.l   #(WHOLE_W*WHOLE_H)+16,d0
        move.l  d0,play_seen
        add.l   #PLAY_RGB,d0
        move.l  d0,play_next
        move.w  #1,playing
        move.w  #-1,play_made
        move.w  cur,d6                          ; D6 the slide
        moveq   #0,d5                           ; D5: the screen is Show's
.slide: move.w  d6,d0                           ; made already, or now
        cmp.w   play_made,d0
        beq.s   .made
        bsr     play_make
.made:  move.w  d6,cur
        move.l  play_next,a0                    ; seen from the next frame on
        move.l  play_seen,play_next
        move.l  a0,play_seen
        tst.w   d5
        bne.s   .turn
        moveq   #1,d5
        jsr     whole_on
        move.w  INP+INP_MOUSE_PRESSED,d0        ; (Play itself was pressed)
        move.w  INP+INP_MOUSE_WHEEL,d0
        bra.s   .ahead
.turn:  jsr     whole_frame
        move.l  a0,VID+VID_BITMAP
.ahead: move.w  #-1,play_made
        move.w  d6,d0                           ; the next one, before it is asked for
        addq.w  #1,d0
        cmp.w   count,d0
        bhs.s   .wait
        bsr     play_make
.wait:  jsr     whole_frame
.chars: tst.l   INP+INP_CHAR
        bne.s   .chars
.key:   move.l  INP+INP_KEY,d0
        beq.s   .mouse
        bpl.s   .key
        and.l   #$FFFF,d0
        cmp.w   #$E0,d0                         ; (Shift, Cmd … by themselves: no)
        bhs.s   .key
        cmp.w   #KEY_ESC,d0
        beq.s   .end
        cmp.w   #KEY_LEFT,d0
        beq.s   .back
        cmp.w   #KEY_UP,d0
        beq.s   .back
        cmp.w   #KEY_BACKSPACE,d0
        beq.s   .back
        cmp.w   #KEY_PAGEUP,d0
        beq.s   .back
        bra.s   .next
.mouse: move.w  INP+INP_MOUSE_WHEEL,d0
        bmi.s   .back
        bne.s   .next
        move.w  INP+INP_MOUSE_PRESSED,d0
        btst    #0,d0
        bne.s   .next
        btst    #1,d0
        beq.s   .wait
.back:  tst.w   d6
        beq.s   .wait
        subq.w  #1,d6
        bra     .slide
.next:  move.w  d6,d0
        addq.w  #1,d0
        cmp.w   count,d0
        bhs.s   .end
        move.w  d0,d6
        bra     .slide
.end:   jsr     whole_off
        clr.w   playing
        move.l  play_canvas,a0
        rom     ROM_MEMFREE
        lea     pics,a3                         ; the pictures as large as they were there
        moveq   #PICS-1,d1
.each:  move.l  PI_SIZES+(PV_SIZE*2)+PV_PTR(a3),d0
        beq.s   .none
        clr.l   PI_SIZES+(PV_SIZE*2)+PV_PTR(a3)
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  lea     PI_SIZE(a3),a3
        dbf     d1,.each
.done:  movem.l (sp)+,d1-d7/a0-a6
        bra     redraw
.full:  move.l  #txt_playmemory,msg
        bsr     beep
        bra.s   .done

; Slide D0 made in the screen that is not seen
play_make:
        movem.l d0-d7/a0-a4,-(sp)
        move.w  d0,play_made
        move.w  cur,-(sp)
        move.w  d0,cur
        move.l  play_canvas,a0
        move.l  #WHOLE_W,d1
        move.l  d1,d2
        move.l  #WHOLE_H,d3
        rom     ROM_GFXCANVAS
        bsr     get_canvas
        clr.l   play_pic
        move.w  win_w,-(sp)
        move.w  win_h,-(sp)
        move.w  #WHOLE_W,win_w
        move.w  #WHOLE_H,win_h
        bsr     draw_play
        move.w  (sp)+,win_h
        move.w  (sp)+,win_w
        move.w  (sp)+,cur
        lea     VID+VID_PALETTE,a0              ; its colours, one by one
        lea     pic_pal,a2
        move.w  #255,d0
.colour:
        move.l  (a0)+,(a2)+
        dbf     d0,.colour
        lea     pic_pal,a2
        move.l  play_canvas,a0
        move.l  play_next,a1
        move.l  #(WHOLE_W*WHOLE_H)-1,d2
.pixel: moveq   #0,d0
        move.b  (a0)+,d0
        move.l  (a2,d0.l*4),d1
        swap    d1
        move.b  d1,(a1)+
        rol.l   #8,d1
        move.b  d1,(a1)+
        rol.l   #8,d1
        move.b  d1,(a1)+
        subq.l  #1,d2
        bpl.s   .pixel
        move.l  play_pic,d0                     ; and its picture, in all of its own
        beq.s   .out
        move.l  d0,a0
        movem.l play_box,d1-d4
        mulu.l  #WHOLE_W,d2
        add.l   d1,d2
        move.l  d2,d0
        add.l   d2,d0
        add.l   d2,d0
        move.l  play_next,a1
        add.l   d0,a1
        move.l  d3,d5
        add.l   d3,d5
        add.l   d3,d5                           ; D5 bytes a row
        move.l  #WHOLE_W*3,d6
        sub.l   d5,d6
        bra.s   .rows
.row:   move.l  d5,d0
.byte:  move.b  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .byte
        add.l   d6,a1
.rows:  subq.l  #1,d4
        bpl.s   .row
.out:   movem.l (sp)+,d0-d7/a0-a4
        rts

        data
txt_playmemory: dc.b    "There is no memory to show the slides.",0
        even
        bss
play_canvas:    ds.l    1                       ; a slide, a byte a pixel (and the block's start)
play_seen:      ds.l    1                       ; the screen shown, and the other
play_next:      ds.l    1
play_pic:       ds.l    1                       ; the slide's picture, three bytes a pixel, 0 none …
play_box:       ds.l    4                       ; … and where it is
play_made:      ds.w    1                       ; the slide made in the other, −1 none
                even
        text
