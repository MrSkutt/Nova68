; The blitter in RGB565 (mode 2) with double buffering: every frame it clears the
; back buffer, blends twelve translucent rectangles and draws a golden ball that is
; scaled from a 64 × 64 image, with a mask colour around it. The ball is made with
; the FPU at start; no graphics files are needed.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o blitter.n68 blitter.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- blitter.n68

        include "nova68.i"

SCREEN_W        equ     640
SCREEN_H        equ     360
FRAME_BYTES     equ     SCREEN_W*SCREEN_H*2
RECTS           equ     12
RECT_W          equ     80
RECT_H          equ     60
BALL            equ     64              ; the ball image is 64 × 64
MASK            equ     $F81F           ; magenta: transparent around the ball
BACKGROUND      equ     $0863           ; a dark blue-grey

        text

start:
        ; Two frame buffers and the ball image in free RAM after the program
        move.l  a1,d0
        add.l   #15,d0
        and.b   #$F0,d0
        move.l  d0,a4                   ; front buffer
        add.l   #FRAME_BYTES,d0
        move.l  d0,a5                   ; back buffer
        add.l   #FRAME_BYTES,d0
        move.l  d0,a3                   ; the ball
        bsr     make_sine
        bsr     make_ball

        lea     VID,a6
        move.w  #2,VID_MODE(a6)         ; 640 × 360, RGB565
        move.l  a4,VID_BITMAP(a6)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a6)
        moveq   #0,d7                   ; the frame

loop:   bsr     draw                    ; into the back buffer
        rom     ROM_WAITVBL
        move.l  d0,d7
        move.l  a5,VID_BITMAP(a6)       ; show it from the next picture on
        exg     a4,a5
        bra.s   loop

; Draws frame D7 into the back buffer A5.
draw:
        lea     BLT,a0
        move.w  #BLT_RGB565,BLT_FORMAT(a0)
        move.l  #SCREEN_W*2,BLT_DST_STRIDE(a0)

        ; Clear the whole buffer
        move.l  a5,BLT_DST(a0)
        move.w  #SCREEN_W,BLT_W(a0)
        move.w  #SCREEN_H,BLT_H(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BACKGROUND,BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
        bsr     wait_blit

        ; Translucent rectangles: x = 280 + sin(4t + 84i) · 250, y = 150 + cos(6t + 148i) · 130,
        ; angles in 1024ths of a turn
        move.w  #RECT_W,BLT_W(a0)
        move.w  #RECT_H,BLT_H(a0)
        move.w  #BLT_BLEND,BLT_FLAGS(a0)
        move.w  #120,BLT_ALPHA(a0)
        moveq   #0,d6
.rect:  move.w  d7,d0
        lsl.w   #2,d0
        move.w  d6,d1
        mulu.w  #84,d1
        add.w   d1,d0
        bsr     sin
        muls.w  #250,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #280,d0
        move.w  d0,d4                   ; x

        move.w  d7,d0
        mulu.w  #6,d0
        move.w  d6,d1
        mulu.w  #148,d1
        add.w   d1,d0
        add.w   #256,d0                 ; cos
        bsr     sin
        muls.w  #130,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #150,d0                 ; y

        bsr     pixel_address
        move.l  a1,BLT_DST(a0)
        move.w  d6,d0
        add.w   d0,d0
        lea     rect_colors,a1
        moveq   #0,d1
        move.w  (a1,d0.w),d1
        move.l  d1,BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
        bsr     wait_blit
        addq.w  #1,d6
        cmp.w   #RECTS,d6
        blo     .rect

        ; The ball: 40–152 pixels (size from sin(8t)), centre (320 + sin(2t) · 200, 180 + sin(6t) · 80)
        move.w  d7,d0
        lsl.w   #3,d0
        bsr     sin
        muls.w  #56,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #96,d0
        move.w  d0,d5                   ; size

        move.w  d7,d0
        add.w   d0,d0
        bsr     sin
        muls.w  #200,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #320,d0
        move.w  d5,d1
        lsr.w   #1,d1
        sub.w   d1,d0
        move.w  d0,d4                   ; x

        move.w  d7,d0
        mulu.w  #6,d0
        bsr     sin
        muls.w  #80,d0
        moveq   #15,d1
        asr.l   d1,d0
        add.w   #180,d0
        move.w  d5,d1
        lsr.w   #1,d1
        sub.w   d1,d0                   ; y
        bsr     pixel_address

        move.l  a3,BLT_SRC(a0)
        move.l  #BALL*2,BLT_SRC_STRIDE(a0)
        move.w  #BALL,BLT_SRC_W(a0)
        move.w  #BALL,BLT_SRC_H(a0)
        move.l  a1,BLT_DST(a0)
        move.w  d5,BLT_W(a0)
        move.w  d5,BLT_H(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        move.l  #MASK,BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        bsr     wait_blit
        clr.w   BLT_SRC_W(a0)
        clr.w   BLT_SRC_H(a0)
        rts

; Waits until the blitter is done.
wait_blit:
        btst    #0,BLT_CMD+3(a0)
        bne.s   wait_blit
        rts

; D4.W = x, D0.W = y. Out: A1 = their address in the back buffer A5.
pixel_address:
        move.l  d1,-(sp)
        mulu.w  #SCREEN_W*2,d0
        moveq   #0,d1
        move.w  d4,d1
        add.l   d1,d1
        add.l   d1,d0
        move.l  a5,a1
        add.l   d0,a1
        move.l  (sp)+,d1
        rts

; D0.W = angle, 1024 per turn. Out: D0.W = sine · 32767.
sin:    move.l  a1,-(sp)
        lea     sine,a1
        and.w   #1023,d0
        add.w   d0,d0
        move.w  (a1,d0.w),d0
        move.l  (sp)+,a1
        rts

; The sine table: sin(k · 2π / 1024) · 32767 for k = 0–1023, made with the FPU.
make_sine:
        lea     sine,a1
        moveq   #0,d0
.next:  fmove.w d0,fp0
        fmul.d  c_pi(pc),fp0
        fdiv.l  #512,fp0
        fsin.x  fp0,fp0
        fmul.l  #32767,fp0
        fmove.w fp0,(a1)+
        addq.w  #1,d0
        cmp.w   #1024,d0
        bne.s   .next
        rts

; The ball, 64 × 64 RGB565 at A3: golden, lit from the top left, MASK outside.
make_ball:
        move.l  a3,a1
        moveq   #0,d1                   ; y
.row:   moveq   #0,d0                   ; x
.px:    fmove.w d0,fp0
        fsub.d  c_centre(pc),fp0        ; dx
        fmove.w d1,fp1
        fsub.d  c_centre(pc),fp1        ; dy
        fmove.x fp0,fp2
        fmul.x  fp0,fp2
        fmove.x fp1,fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2                 ; dx² + dy²
        fcmp.d  c_radius2(pc),fp2
        fblt.w  .inside
        move.w  #MASK,(a1)+
        bra.s   .nextpx
.inside:
        ; Light: 1 − ((dx + 12)² + (dy + 12)²) / 46², at least 0.15
        fadd.l  #12,fp0
        fadd.l  #12,fp1
        fmul.x  fp0,fp0
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fdiv.l  #46*46,fp0
        fneg.x  fp0,fp0
        fadd.l  #1,fp0
        fcmp.d  c_dark(pc),fp0
        fbge.w  .lit
        fmove.d c_dark(pc),fp0
.lit:   fmove.x fp0,fp1
        fmul.l  #31,fp1                 ; red 0–31
        fmove.l fp1,d2
        lsl.w   #8,d2
        lsl.w   #3,d2
        fmove.x fp0,fp1
        fmul.l  #52,fp1                 ; green 0–63
        fmove.l fp1,d3
        lsl.w   #5,d3
        or.w    d3,d2
        fmul.l  #10,fp0                 ; blue 0–31
        fmove.l fp0,d3
        or.w    d3,d2
        move.w  d2,(a1)+
.nextpx:
        addq.w  #1,d0
        cmp.w   #BALL,d0
        bne     .px
        addq.w  #1,d1
        cmp.w   #BALL,d1
        bne     .row
        rts

c_pi:       dc.l    $400921FB,$54442D18 ; π
c_centre:   dc.l    $403F8000,$00000000 ; 31.5
c_radius2:  dc.l    $408F0200,$00000000 ; 31.5² = 992.25
c_dark:     dc.l    $3FC33333,$33333333 ; 0.15

        data

; RGB565 colours of the rectangles
rect_colors:
        dc.w    $F800,$FC00,$FFE0,$87E0,$07E0,$07F0,$07FF,$041F,$001F,$801F,$F81F,$F810

        bss

sine:   ds.w    1024
