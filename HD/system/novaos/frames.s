; ════════════════════════════════════════════════════════════════════════
; A window's title bar in the look's shapes: its ground, its buttons and its name. The look says
; whether the bar is flat, raised, lined, dotted or striped; whether the buttons are dots at the left,
; boxes at both ends, keys there (raised, in the buttons' colour) or keys at the right, close last; what
; is on them; and where the name is (looks.s: look_bar, look_buttons, look_signs, look_words)
; ════════════════════════════════════════════════════════════════════════

B_CLOSE         equ     0                       ; the buttons
B_MIN           equ     1
B_ZOOM          equ     2
B_BACK          equ     3                       ; (a folder's: back and forward)
B_FWD           equ     4
BUTTONS         equ     5
BOX_W           equ     20                      ; a box in the title bar
BAR_H           equ     TITLE_H-2               ; the bar inside its edges

; Window A3's button D0 → D1: −1 it has none, 0 it is grey, 1 it can be pressed, 2 it is held down
button_is:
        move.w  W_KIND(a3),d1
        cmp.w   #B_CLOSE,d0                     ; (they all have it)
        beq.s   .close
        cmp.w   #B_BACK,d0
        bhs.s   .ways
        cmp.w   #KIND_ABOUT,d1
        beq.s   .none
        cmp.w   #KIND_ALERT,d1
        beq.s   .none
        cmp.w   #B_MIN,d0
        beq.s   .min
        cmp.w   #KIND_PANEL,d1
        beq.s   .none
        cmp.w   #KIND_INFO,d1
        beq.s   .none
        jsr     fixed_app                       ; (an app's that keeps its size has no zoom)
        beq.s   .none
        move.w  W_ZPRESSED(a3),d1
        bra.s   .front
.min:   move.w  W_MPRESSED(a3),d1
        bra.s   .front
.close: move.w  W_PRESSED(a3),d1
.front: jsr     is_front
        bne.s   .grey
.held:  tst.w   d1
        beq.s   .up
        moveq   #2,d1
        rts
.up:    moveq   #1,d1
        rts
.grey:  moveq   #0,d1
        rts
.none:  moveq   #-1,d1
        rts
.ways:  cmp.w   #KIND_FOLDER,d1
        bne.s   .none
        cmp.w   #B_FWD,d0
        beq.s   .fwd
        jsr     can_back
        bne.s   .grey
        move.w  W_BPRESSED(a3),d1
        bra.s   .held
.fwd:   jsr     can_fwd
        bne.s   .grey
        move.w  W_FPRESSED(a3),d1
        bra.s   .held

; The dots' places and widths, by the button
dots:   dc.w    7,16,MIN_X-2,16,ZOOM_X-2,16,BACK_X,P_BACK_W,BACK_X+18,P_FWD_W

; Where window A3's button D0 is pressed → D0 its left edge in the window, D1 how wide
button_at:
        tst.w   look_buttons
        bne.s   .boxes
        lsl.w   #2,d0
        movem.w dots(pc,d0.w),d0-d1
        rts
.boxes: moveq   #BOX_W,d1
        cmp.w   #3,look_buttons
        beq.s   .keys
        cmp.w   #B_CLOSE,d0                     ; close, back, forward from the left …
        bne.s   .notclose
        moveq   #1,d0
        rts
.notclose:
        cmp.w   #B_BACK,d0
        blo.s   .right
        sub.w   #B_BACK-1,d0
        mulu.w  #BOX_W,d0
        addq.w  #1,d0
        rts
.right: cmp.w   #B_ZOOM,d0                      ; … zoom at the right, and minimize before it
        beq.s   .last
        moveq   #B_ZOOM,d0
        bsr     button_is
        tst.w   d1
        smi     d0
        ext.w   d0                              ; (−1 without a zoom button)
        addq.w  #1,d0
        mulu.w  #BOX_W,d0
        neg.w   d0
        moveq   #BOX_W,d1
        bra.s   .from
.last:  moveq   #0,d0
.from:  add.w   W_W(a3),d0
        sub.w   #BOX_W+1,d0
        rts
.keys:  cmp.w   #B_BACK,d0                      ; all at the right: back and forward first at the left …
        blo.s   .fromright
        sub.w   #B_BACK,d0
        mulu.w  #BOX_W,d0
        addq.w  #1,d0
        rts
.fromright:
        move.w  d2,-(sp)                        ; … and D2 more at the right of this one
        moveq   #0,d2
        cmp.w   #B_CLOSE,d0
        beq.s   .more
        moveq   #1,d2
        cmp.w   #B_ZOOM,d0
        beq.s   .more
        moveq   #B_ZOOM,d0
        bsr     button_is
        tst.w   d1
        bmi.s   .more
        moveq   #2,d2
.more:  mulu.w  #BOX_W,d2
        move.w  W_W(a3),d0
        sub.w   #BOX_W+1,d0
        sub.w   d2,d0
        moveq   #BOX_W,d1
        move.w  (sp)+,d2
        rts

; → D0 = 1 if the pointer is on window A3's button D0, else 0 (back and forward only if there is a way)
on_button:
        movem.l d1-d2,-(sp)
        bsr     button_is
        tst.w   d1
        bmi.s   .no
        bne.s   .there
        cmp.w   #B_BACK,d0
        bhs.s   .no
.there: bsr     button_at
        move.w  mouse_x,d2
        sub.w   W_X(a3),d2
        sub.w   d0,d2
        cmp.w   d1,d2
        bhs.s   .no
        move.w  mouse_y,d2
        sub.w   W_Y(a3),d2
        cmp.w   #TITLE_H,d2
        bhs.s   .no
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d1-d2
        rts

; Z set if the desktop is so light, where its icons are, that their names must be dark (a picture on
; it: never)
light_desk:
        movem.l d0-d1/a1,-(sp)
        tst.b   desk_pic
        bne.s   .out
        move.w  theme,d0
        jsr     theme_at                        ; → A1: red, green, blue
        moveq   #0,d0
        moveq   #0,d1
        move.b  (a1)+,d0                        ; red twice, green five times, blue once: eighths
        add.w   d0,d0
        move.b  (a1)+,d1
        mulu.w  #5,d1
        add.w   d1,d0
        moveq   #0,d1
        move.b  (a1),d1
        add.w   d1,d0
        cmp.w   #155*8,d0
        slo     d0                              ; (0 light)
        tst.b   d0
.out:   movem.l (sp)+,d0-d1/a1
        rts

; What the Dock is drawn on → D4: a title bar's colour, or, square, the buttons' (the bar's may be dark)
dock_ground:
        moveq   #C_TITLE,d4
        tst.w   look_frame
        beq.s   .done
        moveq   #C_BUTTON,d4
.done:  rts

; What is written on the menu bar with → D2
bar_ink:
        moveq   #C_TEXT,d2
        cmp.w   #2,look_bar
        bne.s   .done
        moveq   #C_WHITE,d2
.done:  rts

; What is free in window A3's bar between its buttons → D0 from, D1 to
bar_room:
        movem.l d2-d4,-(sp)
        moveq   #1,d2
        move.w  W_W(a3),d3
        subq.w  #1,d3
        moveq   #BUTTONS-1,d4
.each:  move.w  d4,d0
        bsr     button_is
        tst.w   d1
        bmi.s   .next
        move.w  d4,d0
        bsr     button_at
        tst.w   look_buttons                    ; (dots are all at the left)
        beq.s   .left
        cmp.w   #B_MIN,d4
        beq.s   .right
        cmp.w   #B_ZOOM,d4
        beq.s   .right
        cmp.w   #3,look_buttons
        bne.s   .left
        cmp.w   #B_CLOSE,d4
        beq.s   .right
.left:  add.w   d1,d0
        cmp.w   d2,d0
        ble.s   .next
        move.w  d0,d2
        bra.s   .next
.right: cmp.w   d3,d0
        bge.s   .next
        move.w  d0,d3
.next:  dbf     d4,.each
        move.w  d2,d0
        move.w  d3,d1
        movem.l (sp)+,d2-d4
        rts

; Window A3's title bar on its picture (the canvas), all of it
draw_bar:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #C_TITLEOFF,d4                  ; its ground: darker on the window in front
        jsr     is_front
        bne.s   .bar
        moveq   #C_TITLE,d4
.bar:   cmp.w   #2,look_bar                     ; (lined: the text's colours for a ground, and the
        blo.s   .ground                         ; window's for what is on it; dotted, striped: the window's)
        beq.s   .lined
        moveq   #C_WHITE,d4
        bra.s   .ground
.lined:
        moveq   #C_TEXTDIM,d4
        jsr     is_front
        bne.s   .ground
        moveq   #C_TEXT,d4
.ground:
        move.w  d4,d6                           ; D6 the ground's colour
        moveq   #1,d0
        moveq   #1,d1
        move.w  W_W(a3),d2
        subq.w  #2,d2
        moveq   #BAR_H,d3
        jsr     fill_rect
        moveq   #0,d0
        moveq   #TITLE_H-1,d1
        move.w  W_W(a3),d2
        moveq   #1,d3
        moveq   #C_BORDER,d4
        jsr     fill_rect
        cmp.w   #1,look_bar                     ; raised: between the boxes, or all of it under the dots
        bne.s   .notraised
        moveq   #1,d0
        move.w  W_W(a3),d1
        subq.w  #1,d1
        tst.w   look_buttons
        beq.s   .raise
        bsr     bar_room
.raise: move.w  d1,d2
        sub.w   d0,d2
        moveq   #0,d4
        bsr     bevel
.notraised:
        bsr     bar_name
        moveq   #0,d5                           ; the buttons
.button:
        move.w  d5,d0
        bsr     button_is
        move.w  d1,d2                           ; D2 how it is
        bmi.s   .none
        tst.w   look_buttons
        beq.s   .dot
        bsr     box_button
        bra.s   .none
.dot:   lea     dot_pics,a2                     ; a picture: grey, as it is, held down
        move.w  d5,d0
        mulu.w  #20,d0
        add.l   d0,a2
        movem.w (a2)+,d0-d1/d3-d4
        lsl.w   #2,d2
        move.l  (a2,d2.w),a0
        move.w  d3,d2
        move.w  d4,d3
        jsr     draw_pic
.none:  addq.w  #1,d5
        cmp.w   #BUTTONS,d5
        blo.s   .button
        movem.l (sp)+,d0-d7/a0-a2
        rts

; Each dot's place, its size, and its three pictures
dot_pics:
        dc.w    9,(TITLE_H-P_CLOSE_H)/2,P_CLOSE_W,P_CLOSE_H
        dc.l    pictures+P_CLOSEOFF,pictures+P_CLOSE,pictures+P_CLOSEDOWN
        dc.w    MIN_X,(TITLE_H-P_MIN_H)/2,P_MIN_W,P_MIN_H
        dc.l    pictures+P_MINOFF,pictures+P_MIN,pictures+P_MINDOWN
        dc.w    ZOOM_X,(TITLE_H-P_ZOOM_H)/2,P_ZOOM_W,P_ZOOM_H
        dc.l    pictures+P_ZOOMOFF,pictures+P_ZOOM,pictures+P_ZOOMDOWN
        dc.w    BACK_X,(TITLE_H-P_BACK_H)/2,P_BACK_W,P_BACK_H
        dc.l    pictures+P_BACKOFF,pictures+P_BACK,pictures+P_BACKDOWN
        dc.w    BACK_X+18,(TITLE_H-P_FWD_H)/2,P_FWD_W,P_FWD_H
        dc.l    pictures+P_FWDOFF,pictures+P_FWD,pictures+P_FWDDOWN

; Window A3's name in its bar of the colour D6, and in a lined one the lines round it
bar_name:
        movem.l d0-d7/a0-a1,-(sp)
        jsr     window_title                    ; → A0
        jsr     title_sum                       ; (kept: an app's own drawing again needs it no more,
        move.l  d0,W_TSUM(a3)                   ; unless it changed)
        bsr     bar_room
        move.w  d0,d4                           ; D4 – D5 what there is
        move.w  d1,d5
        cmp.w   #2,look_bar                     ; the lines, or the dots, on the window in front
        blo.s   .nolines
        jsr     is_front
        bne.s   .nolines
        cmp.w   #3,look_bar
        blo.s   .lines
        bhi.s   .stripes
        bsr     bar_dots
        bra.s   .nolines
.stripes:
        movem.w d4-d5,-(sp)                     ; from edge to edge: the boxes have their own ground
        moveq   #2,d0
        moveq   #5,d1
        move.w  W_W(a3),d2
        subq.w  #4,d2
        moveq   #1,d3
        moveq   #C_TEXT,d4
.stripe:
        jsr     fill_rect
        addq.w  #2,d1
        cmp.w   #17,d1
        blo.s   .stripe
        movem.w (sp)+,d4-d5
        bra.s   .nolines
.lines: moveq   #5,d1
.line:  movem.w d4-d5,-(sp)
        move.w  d4,d0
        addq.w  #4,d0
        move.w  d5,d2
        sub.w   d0,d2
        subq.w  #4,d2
        ble.s   .short
        moveq   #1,d3
        moveq   #C_WHITE,d4
        jsr     fill_rect
.short: movem.w (sp)+,d4-d5
        addq.w  #3,d1
        cmp.w   #18,d1
        blo.s   .line
.nolines:
        tst.w   look_words
        bne.s   .atleft
        ; in the middle of the window, clear of the buttons on both sides
        move.w  W_W(a3),d0
        tst.w   look_buttons
        bne.s   .boxes
        sub.w   #200,d0                         ; (dots, at the left only: with a folder's arrows, or without)
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        beq.s   .wide
        add.w   #100,d0
        bra.s   .wide
.boxes:
        sub.w   d4,d0
        sub.w   d4,d0                           ; (what is left if the right is as the left …)
        move.w  d5,d1
        add.w   d1,d1
        sub.w   W_W(a3),d1                      ; (… and if the left is as the right)
        cmp.w   d1,d0
        ble.s   .less
        move.w  d1,d0
.less:  sub.w   #12,d0
.wide:  cmp.w   #40,d0
        bge.s   .fits
        moveq   #40,d0
.fits:  lea     line_buf,a1
        moveq   #1,d3
        jsr     fit_text
        lea     line_buf,a0
        jsr     text_width
        move.w  d0,d7                           ; D7 how wide it is
        neg.w   d0
        add.w   W_W(a3),d0
        asr.w   #1,d0
        bra.s   .write
.atleft:
        move.w  d5,d0
        sub.w   d4,d0
        sub.w   #16,d0
        cmp.w   #24,d0
        blt.s   .done
        lea     line_buf,a1
        moveq   #1,d3
        jsr     fit_text
        lea     line_buf,a0
        jsr     text_width
        move.w  d0,d7
        move.w  d4,d0
        addq.w  #8,d0
.write: cmp.w   #2,look_bar                     ; on lines or dots: on the bar's own colour …
        blo.s   .plain
        movem.w d0,-(sp)
        subq.w  #5,d0
        moveq   #1,d1
        move.w  d7,d2
        add.w   #10,d2
        moveq   #BAR_H,d3
        move.w  d6,d4
        jsr     fill_rect
        movem.w (sp)+,d0
        cmp.w   #2,look_bar
        bne.s   .plain
        moveq   #C_WHITE,d2                     ; … and on a lined one in the window's
        bra.s   .text
.plain: moveq   #C_TEXTDIM,d2
        jsr     is_front
        bne.s   .text
        bsr     title_ink
.text:  moveq   #(TITLE_H-FONT_H)/2,d1
        moveq   #1,d3
        jsr     draw_text
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; What is written with on the colour D6 → D2: the text's colour, or, too like it, white or ink
title_ink:
        movem.l d0-d1/d3/a0,-(sp)
        move.w  d6,d0
        bsr.s   .light
        move.w  d0,d3
        moveq   #C_TEXT,d2
        moveq   #C_TEXT,d0
        bsr.s   .light
        sub.w   d3,d0
        bpl.s   .apart
        neg.w   d0
.apart: cmp.w   #90,d0
        bhs.s   .done
        moveq   #C_INK,d2
        cmp.w   #128,d3
        bhs.s   .done
        moveq   #0,d2
        not.b   d2                              ; (C_SNOW)
.done:  movem.l (sp)+,d0-d1/d3/a0
        rts
; The palette's colour D0 → D0 how light it is, 0–255
.light: lsl.w   #2,d0
        lea     VID+VID_PALETTE,a0
        move.l  (a0,d0.w),d0
        moveq   #0,d1
        move.b  d0,d1                           ; blue once, green five times, red twice: eighths
        move.w  d1,-(sp)
        lsr.l   #8,d0
        move.b  d0,d1
        mulu.w  #5,d1
        add.w   d1,(sp)
        lsr.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        add.w   d1,d1
        move.w  (sp)+,d0
        add.w   d1,d0
        lsr.w   #3,d0
        rts

; Rows of dots in the text's colour over the bar from D4 to D5
bar_dots:
        movem.l d0-d3/a1,-(sp)
        moveq   #3,d3                           ; every other row, every other pixel
.row:   move.w  d4,d0
        addq.w  #2,d0
        btst    #1,d3                           ; (each row's between those over it)
        beq.s   .from
        addq.w  #1,d0
.from:  move.w  d3,d1
        jsr     pix_addr                        ; → A1
        beq.s   .next
        move.w  d5,d2
        sub.w   d0,d2
        subq.w  #2,d2
        lsr.w   #1,d2
        bra.s   .in
.dot:   move.b  #C_TEXT,(a1)
        addq.l  #2,a1
.in:    dbf     d2,.dot
.next:  addq.w  #2,d3
        cmp.w   #TITLE_H-3,d3
        blo.s   .row
        movem.l (sp)+,d0-d3/a1
        rts

; Light along the top and the left of D0, 1, D2 wide and as high as the bar, dark along the others;
; the other way round if D4 (it is pressed in). bevel_at: of D0, D1, D2 × D3
bevel:  movem.l d1/d3,-(sp)
        moveq   #1,d1
        moveq   #BAR_H,d3
        bsr.s   bevel_at
        movem.l (sp)+,d1/d3
        rts
bevel_at:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d1,a0
        move.w  d3,a1
        tst.w   d2
        ble.s   .done
        moveq   #C_BORDERDARK,d6                ; D6 the dark
        moveq   #0,d7                           ; D7 the light
        not.b   d7                              ; (C_SNOW)
        tst.w   d4
        beq.s   .out
        exg     d6,d7
.out:   move.w  d2,d5
        add.w   a1,d1                           ; the foot and the right
        subq.w  #1,d1
        moveq   #1,d3
        move.w  d6,d4
        jsr     fill_rect
        move.w  d0,-(sp)
        add.w   d2,d0
        subq.w  #1,d0
        move.w  a0,d1
        moveq   #1,d2
        move.w  a1,d3
        jsr     fill_rect
        move.w  (sp)+,d0
        move.w  d7,d4                           ; the top and the left
        move.w  d5,d2
        subq.w  #1,d2
        moveq   #1,d3
        jsr     fill_rect
        moveq   #1,d2
        move.w  a1,d3
        subq.w  #1,d3
        jsr     fill_rect
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Window A3's button D5 as a box, D2 how it is (button_is), in the bar of the colour D6
box_button:
        movem.l d0-d7/a0,-(sp)
        move.w  d5,d0
        bsr     button_at
        move.w  d0,a0                           ; A0 where
        moveq   #C_TEXT,d1                      ; D1 the lines' colour, D6 the ground's, D7 the light one's
        moveq   #0,d7
        not.b   d7
        cmp.w   #2,look_bar
        bne.s   .notlined
        moveq   #C_WHITE,d1
        move.w  d6,d7
.notlined:
        cmp.w   #2,look_buttons                 ; (keys: on the buttons' colour, whatever the bar's)
        blo.s   .onbar
        moveq   #C_BUTTON,d6
.onbar: btst    #0,look_signs+1                 ; (crosses and frames: nothing light on them)
        beq.s   .light
        move.w  d6,d7
.light: cmp.w   #2,d2
        beq.s   .held
        cmp.w   #3,look_bar                     ; (dotted, striped: all dim on a window not in front)
        blo.s   .lit
        tst.w   d2
        beq.s   .dim
.lit:
        cmp.w   #B_BACK,d5                      ; nowhere to go: dim
        blo.s   .ink
        tst.w   d2
        bne.s   .ink
.dim:   moveq   #C_TEXTDIM,d1
        cmp.w   #2,look_bar
        bne.s   .ink
        moveq   #C_GREYDARK,d1
        bra.s   .ink
.held:  cmp.w   #2,look_buttons                 ; (a key goes down)
        bhs.s   .ink
        moveq   #C_ACCENT,d6
        moveq   #C_ACCENT,d7
        moveq   #0,d1
        not.b   d1
.ink:   swap    d7
        move.w  d1,d7                           ; (D7: the light one's colour, the lines')
        cmp.w   #2,look_buttons
        bhs     .key
        movem.w d2/d5,-(sp)
        move.w  a0,d0
        moveq   #1,d1
        moveq   #BOX_W,d2
        moveq   #BAR_H,d3
        move.w  d6,d4
        jsr     fill_rect
        movem.w (sp)+,d2/d5
        cmp.w   #4,look_bar                     ; (between the stripes: no line beside it)
        beq     .sign
        cmp.w   #1,look_bar
        beq.s   .raised
        moveq   #C_BORDER,d4                    ; a line between it and the bar
        cmp.w   #2,look_bar
        bne.s   .line
        moveq   #C_WHITE,d4
.line:  moveq   #1,d2
        cmp.w   #B_MIN,d5
        beq.s   .atleft
        cmp.w   #B_ZOOM,d5
        beq.s   .atleft
        add.w   #BOX_W-1,d0
.atleft:
        jsr     fill_rect
        bra.s   .sign
.raised:
        moveq   #0,d4
        cmp.w   #2,d2
        bne.s   .up
        moveq   #1,d4
.up:    moveq   #BOX_W,d2
        bsr     bevel
.sign:  move.w  a0,d6                           ; what is on it: rectangles
        lsl.w   #2,d5
        move.w  look_signs,d0
        mulu.w  #BUTTONS*4,d0
        lea     box_signs,a0
        add.w   d0,a0
        move.l  (a0,d5.w),a0
.piece: moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.b  (a0)+,d0
        beq.s   .done
        move.b  (a0)+,d1
        move.b  (a0)+,d2
        move.b  (a0)+,d3
        add.w   d6,d0
        move.w  d7,d4
        tst.b   (a0)+
        beq.s   .put
        swap    d7
        move.w  d7,d4
        swap    d7
.put:   jsr     fill_rect
        bra.s   .piece
.done:  movem.l (sp)+,d0-d7/a0
        rts
.key:   move.w  a0,d0
        moveq   #0,d4
        cmp.w   #2,d2                           ; (down)
        seq     d4
        moveq   #1,d1                           ; at both ends: as high as the bar, a line beside it …
        moveq   #BOX_W-1,d2
        moveq   #BAR_H,d3
        cmp.w   #3,look_buttons
        beq.s   .small
        movem.w d0/d2-d4,-(sp)
        cmp.w   #B_MIN,d5
        beq.s   .before
        cmp.w   #B_ZOOM,d5
        beq.s   .before
        add.w   #BOX_W-1,d0
.before:
        moveq   #1,d2
        moveq   #C_BORDER,d4
        jsr     fill_rect
        movem.w (sp)+,d0/d2-d4
        cmp.w   #B_MIN,d5
        beq.s   .after
        cmp.w   #B_ZOOM,d5
        bne.s   .face
.after: addq.w  #1,d0
        bra.s   .face
.small: addq.w  #1,d0                           ; … or a little lower, the bar's colour round them
        moveq   #3,d1
        moveq   #BOX_W-2,d2
        moveq   #BAR_H-4,d3
.face:  move.w  d4,-(sp)
        move.w  d6,d4
        jsr     fill_rect
        move.w  (sp)+,d4
        bsr     bevel_at
        bra     .sign

; Each box's sign: x, y, width, height and 0 the lines' colour, 1 the light one; 0 ends it
box_signs:
        dc.l    sign_close,sign_min,sign_zoom,sign_back,sign_fwd     ; squares
        dc.l    sign2_close,sign2_min,sign2_zoom,sign_back,sign_fwd  ; crosses
        dc.l    sign3_close,sign3_min,sign3_zoom,sign_back,sign_fwd  ; arrows
        dc.l    sign4_close,sign4_min,sign4_zoom,sign_back,sign_fwd  ; frames
sign2_close:                                    ; a cross
        dc.b    5,6,2,2,0, 6,7,2,2,0, 7,8,2,2,0, 8,9,3,3,0, 10,8,2,2,0, 11,7,2,2,0, 12,6,2,2,0
        dc.b    7,11,2,2,0, 6,12,2,2,0, 5,13,2,2,0, 10,11,2,2,0, 11,12,2,2,0, 12,13,2,2,0, 0
sign2_min:                                      ; a line at the foot
        dc.b    5,13,9,2,0, 0
sign2_zoom:                                     ; a frame
        dc.b    4,5,11,11,0, 6,7,7,7,1, 0
sign3_close:                                    ; a bar
        dc.b    4,9,12,4,0, 5,10,10,2,1, 0
sign3_min:                                      ; down
        dc.b    6,8,9,1,0, 7,9,7,1,0, 8,10,5,1,0, 9,11,3,1,0, 10,12,1,1,0, 0
sign3_zoom:                                     ; up
        dc.b    10,8,1,1,0, 9,9,3,1,0, 8,10,5,1,0, 7,11,7,1,0, 6,12,9,1,0, 0
sign4_close:                                    ; a frame
        dc.b    4,5,11,11,0, 5,6,9,9,1, 0
sign4_min:                                      ; … with a line across
        dc.b    4,5,11,11,0, 5,6,9,9,1, 5,9,9,1,0, 5,11,9,1,0, 0
sign4_zoom:                                     ; … with a smaller one in its corner
        dc.b    4,5,11,11,0, 5,6,9,9,1, 5,12,7,1,0, 11,6,1,7,0, 0
sign_close:
        dc.b    6,6,8,10,0, 7,7,6,8,1, 9,10,2,2,0, 0
sign_min:
        dc.b    4,6,12,10,0, 5,7,10,8,1, 4,11,6,5,0, 0
sign_zoom:
        dc.b    4,6,12,10,0, 5,7,10,8,1, 4,6,7,6,0, 5,7,5,4,1, 0
sign_back:
        dc.b    5,10,2,2,0, 7,9,2,4,0, 9,8,2,6,0, 11,7,2,8,0, 13,6,2,10,0, 0
sign_fwd:
        dc.b    13,10,2,2,0, 11,9,2,4,0, 9,8,2,6,0, 7,7,2,8,0, 5,6,2,10,0, 0
        even
