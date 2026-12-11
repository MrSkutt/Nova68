; Nova 68 – system ROM: drawing, and the controls NovaOS draws, for programs and apps
;
; A canvas is a picture in memory, a byte a pixel (a palette index), a line of so many bytes;
; all drawing is cut to its clip. The text is NovaOS's: proportional, 10 rows a letter, UTF-8.
; The controls take their colours from the theme, eight palette indices, NovaOS's by default.

UI_FONT_H       equ     10                      ; a letter's rows
UI_FONT_ROWS    equ     104                     ; where the rows start in uifont.bin

; The theme: what each of its eight bytes is
TH_TEXT         equ     0                       ; text
TH_TEXTDIM      equ     1                       ; text less seen
TH_ACCENT       equ     2                       ; a chosen thing, the default button
TH_ONACCENT     equ     3                       ; text on the accent
TH_BUTTON       equ     4                       ; a button's face
TH_EDGE         equ     5                       ; a button's edge
TH_WINDOW       equ     6                       ; a window's inside (round a button's corners)
TH_SHADE        equ     7                       ; a line, a field's edge

; The canvas: the text screen, until a program gives another; the theme NovaOS's
gui_init:
        move.l  #TEXT_SCREEN,(sv_cvbuf).w
        move.w  #SCREEN_W,(sv_cvstride).w
        move.w  #SCREEN_W,(sv_cvw).w
        move.w  #SCREEN_H,(sv_cvh).w
        clr.w   (sv_clipx0).w
        clr.w   (sv_clipy0).w
        move.w  #SCREEN_W,(sv_clipx1).w
        move.w  #SCREEN_H,(sv_clipy1).w
        move.l  default_theme,(sv_theme).w
        move.l  default_theme+4,(sv_theme+4).w
        rts

; NovaOS's colours (system/assets.i): C_TEXT, C_TEXTDIM, C_ACCENT, C_WHITE, C_BUTTON,
; C_BUTTONEDGE, C_WHITE, C_SEPARATOR
default_theme:
        dc.b    7,8,9,2,17,18,2,12

; ── The calls ───────────────────────────────────────────────────────────────

; 23 GfxCanvas: A0 = the pixels, D1 = bytes a line, D2 = width, D3 = height; the clip all of it
f_gfx_canvas:
        move.l  a0,(sv_cvbuf).w
        move.w  d1,(sv_cvstride).w
        move.w  d2,(sv_cvw).w
        move.w  d3,(sv_cvh).w
        clr.w   (sv_clipx0).w
        clr.w   (sv_clipy0).w
        move.w  d2,(sv_clipx1).w
        move.w  d3,(sv_clipy1).w
        moveq   #0,d0
        rts

; 24 GfxClip: D1, D2 = the top left, D3, D4 = the bottom right (not included), within the canvas
f_gfx_clip:
        tst.w   d1
        bpl.s   .x0
        moveq   #0,d1
.x0:    tst.w   d2
        bpl.s   .y0
        moveq   #0,d2
.y0:    cmp.w   (sv_cvw).w,d3
        ble.s   .x1
        move.w  (sv_cvw).w,d3
.x1:    cmp.w   (sv_cvh).w,d4
        ble.s   .y1
        move.w  (sv_cvh).w,d4
.y1:    move.w  d1,(sv_clipx0).w
        move.w  d2,(sv_clipy0).w
        move.w  d3,(sv_clipx1).w
        move.w  d4,(sv_clipy1).w
        moveq   #0,d0
        rts

; D1–D5 (x, y, w, h, colour) → D0–D4, as the drawing routines take them
gfx_args:
        move.w  d1,d0
        move.w  d2,d1
        move.w  d3,d2
        move.w  d4,d3
        move.l  d5,d4
        rts

; 25 GfxFill: D1 = x, D2 = y, D3 = w, D4 = h, D5 = colour
f_gfx_fill:
        bsr.s   gfx_args
        bsr     g_fill
        moveq   #0,d0
        rts

; 26 GfxFrame: the same, a frame a pixel wide
f_gfx_frame:
        bsr.s   gfx_args
        bsr     g_frame
        moveq   #0,d0
        rts

; 27 GfxText: A0 = UTF-8 text, D1 = x, D2 = y (its letters' top), D3 = colour, D4 = style
;   (bit 0 bold, bit 1 each letter 6 wide) → D0 = x after it
f_gfx_text:
        move.w  d1,d0
        move.w  d2,d1
        move.w  d3,d2
        move.w  d4,d3
        bsr     g_text
        ext.l   d0
        rts

; 28 GfxTextWidth: A0 = UTF-8 text, D1 = style → D0 = its width
f_gfx_text_width:
        move.w  d1,d3
        bsr     g_text_width
        ext.l   d0
        rts

; 29 GfxPicture: A0 = its pixels (a byte each, 0 see-through), D1 = x, D2 = y, D3 = w, D4 = h
f_gfx_picture:
        bsr.s   gfx_args
        bsr     g_pic
        moveq   #0,d0
        rts

; 30 GuiButton: A0 = its label, D1 = x, D2 = y, D3 = w, D4 = h, D5 = 0 a button, 1 the default
;   (or pressed): NovaOS's, on a window
f_gui_button:
        bsr     gfx_args
        move.l  d4,d6
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        moveq   #0,d5
        move.b  (sv_theme+TH_TEXT).w,d5
        tst.w   d6
        beq.s   .plain
        move.b  (sv_theme+TH_ACCENT).w,d4
        move.b  (sv_theme+TH_ONACCENT).w,d5
.plain: bsr     g_box
        bsr     g_centre
        moveq   #0,d0
        rts

; 31 GuiTheme: A0 = eight colours (TH_TEXT …) to use, or 0 → D0 = where the theme is
f_gui_theme:
        move.l  a0,d0
        beq.s   .read
        move.l  (a0),(sv_theme).w
        move.l  4(a0),(sv_theme+4).w
.read:  move.l  #sv_theme,d0
        rts

; 32 GuiSegments: A0 = the labels one after another (each ending with 0, an empty one after the
;   last), D1 = x, D2 = y, D3 = each one's width, D4 = height, D5 = the one chosen (−1 none)
;   → D0 = how many there are. The one at a point: (its x − x) / D3
f_gui_segments:
        move.l  d5,d7
        bsr     gfx_args
        move.w  d2,d6                           ; each one's width
        move.l  a0,a1                           ; how many
        moveq   #0,d5
.count: tst.b   (a1)
        beq.s   .counted
        addq.w  #1,d5
.skip:  tst.b   (a1)+
        bne.s   .skip
        bra.s   .count
.counted:
        move.w  d5,a4
        tst.w   d5
        beq     .none
        move.w  d6,d2                           ; all of them: one button
        mulu.w  d5,d2
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_box
        move.w  d0,a2                           ; the left
        moveq   #0,d5
        move.w  d5,a3                           ; this one
.seg:   move.w  a3,d0
        mulu.w  d6,d0
        add.w   a2,d0
        move.w  d6,d2
        moveq   #0,d5
        move.b  (sv_theme+TH_TEXT).w,d5
        cmp.w   a3,d7
        bne.s   .plain
        moveq   #0,d4                           ; chosen: on the accent
        move.b  (sv_theme+TH_ACCENT).w,d4
        bsr     g_fill
        move.b  (sv_theme+TH_ONACCENT).w,d5
        bra.s   .name
.plain: move.w  a3,d4                           ; a line before it
        beq.s   .name
        move.w  d2,-(sp)
        moveq   #1,d2
        moveq   #0,d4
        move.b  (sv_theme+TH_EDGE).w,d4
        bsr     g_fill
        move.w  (sp)+,d2
.name:  bsr     g_centre
.next:  tst.b   (a0)+
        bne.s   .next
        addq.w  #1,a3
        cmp.w   a4,a3
        blo.s   .seg
        move.w  a2,d0                           ; the row's ends rounded, as one button
        move.w  a4,d4
        move.w  d6,d2
        mulu.w  d4,d2
        moveq   #0,d4
        move.b  (sv_theme+TH_WINDOW).w,d4
        bsr     g_corners
.none:  move.w  a4,d0
        ext.l   d0
        rts

; 33 GuiCheckbox: A0 = its label, D1 = x, D2 = y, D5 ≠ 0 ticked: a box 12 × 12 and the label
;   after it → D0 = the width of both (to press)
f_gui_checkbox:
        move.l  d5,d7
        move.w  d1,d0
        move.w  d2,d1
        moveq   #12,d2
        moveq   #12,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_WINDOW).w,d4
        tst.l   d7
        beq.s   .box
        move.b  (sv_theme+TH_ACCENT).w,d4
.box:   bsr     g_box
        move.w  d0,d6
        move.w  d1,d5
        tst.l   d7
        beq.s   .label
        moveq   #0,d4                           ; the tick
        move.b  (sv_theme+TH_ONACCENT).w,d4
        lea     tick,a1
.tick:  move.b  (a1)+,d0
        bmi.s   .label
        ext.w   d0
        add.w   d6,d0
        move.b  (a1)+,d1
        ext.w   d1
        add.w   d5,d1
        moveq   #1,d2
        moveq   #2,d3
        bsr     g_fill
        bra.s   .tick
.label: move.w  d6,d0
        add.w   #17,d0
        move.w  d5,d1
        addq.w  #1,d1
        moveq   #0,d2
        move.b  (sv_theme+TH_TEXT).w,d2
        moveq   #0,d3
        bsr     g_text
        sub.w   d6,d0
        ext.l   d0
        rts
tick:   dc.b    3,5,4,6,5,7,6,6,7,5,8,4,9,3,-1
        even

; 34 GuiSlider: D1 = x, D2 = y, D3 = width, D5 = its value, 0–1000: a track and a knob, 14 high.
;   The value at a point: (its x − x − 5) × 1000 / (width − 10)
f_gui_slider:
        move.w  d1,d6
        move.w  d2,d7
        tst.l   d5
        bpl.s   .low
        moveq   #0,d5
.low:   cmp.l   #1000,d5
        ble.s   .high
        move.l  #1000,d5
.high:  move.w  d3,d4                           ; the knob's place
        sub.w   #10,d4
        mulu.w  d5,d4
        divu.w  #1000,d4
        move.w  d3,d2                           ; the track …
        move.w  d6,d0
        move.w  d7,d1
        addq.w  #5,d1
        moveq   #4,d3
        move.w  d4,-(sp)
        moveq   #0,d4
        move.b  (sv_theme+TH_SHADE).w,d4
        bsr     g_fill
        move.w  (sp),d2                         ; … the accent up to the knob …
        addq.w  #5,d2
        move.b  (sv_theme+TH_ACCENT).w,d4
        bsr     g_fill
        move.w  (sp)+,d0                        ; … and the knob
        add.w   d6,d0
        move.w  d7,d1
        moveq   #10,d2
        moveq   #14,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_box
        moveq   #0,d0
        rts

; 35 GuiField: A0 = its text, D1 = x, D2 = y, D3 = w, D4 = h, D5 = the cursor, before letter D5
;   (−1 none): a field to type in, its text cut to it
f_gui_field:
        move.l  d5,d7
        bsr     gfx_args
        moveq   #0,d4
        move.b  (sv_theme+TH_SHADE).w,d4
        bsr     g_frame
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        move.b  (sv_theme+TH_WINDOW).w,d4
        bsr     g_fill
        move.l  (sv_clipx0).w,-(sp)
        move.l  (sv_clipx1).w,-(sp)
        bsr     g_clip_in
        move.w  d0,d6                           ; the text
        addq.w  #3,d6
        move.w  d3,d5
        sub.w   #UI_FONT_H,d5
        asr.w   #1,d5
        add.w   d1,d5
        move.w  d5,a3
        move.w  d6,d0
        move.w  d5,d1
        moveq   #0,d2
        move.b  (sv_theme+TH_TEXT).w,d2
        moveq   #0,d3
        bsr     g_text
        tst.l   d7                              ; the cursor: after D7 letters
        bmi.s   .done
        lea     uifont,a2
        move.w  d6,d0
.walk:  subq.l  #1,d7
        bmi.s   .at
        bsr     g_next_glyph
        tst.l   d4
        bmi.s   .at
        moveq   #0,d5
        move.b  (a2,d4.w),d5
        bsr     g_advance
        add.w   d5,d0
        bra.s   .walk
.at:    subq.w  #1,d0
        move.w  a3,d1
        subq.w  #1,d1
        moveq   #1,d2
        moveq   #UI_FONT_H+1,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_TEXT).w,d4
        bsr     g_fill
.done:  move.l  (sp)+,(sv_clipx1).w
        move.l  (sp)+,(sv_clipx0).w
        moveq   #0,d0
        rts

; 36 GuiListRow: A0 = its text, D1 = x, D2 = y, D3 = w, D4 = h, D5 = 0 plain, 1 chosen, 2 a stripe
f_gui_list_row:
        move.l  d5,d7
        bsr     gfx_args
        moveq   #0,d4
        move.b  (sv_theme+TH_WINDOW).w,d4
        moveq   #0,d5
        move.b  (sv_theme+TH_TEXT).w,d5
        cmp.w   #1,d7
        bne.s   .notchosen
        move.b  (sv_theme+TH_ACCENT).w,d4
        move.b  (sv_theme+TH_ONACCENT).w,d5
        bra.s   .fill
.notchosen:
        cmp.w   #2,d7
        bne.s   .fill
        move.b  (sv_theme+TH_BUTTON).w,d4
.fill:  bsr     g_fill
        move.l  (sv_clipx0).w,-(sp)
        move.l  (sv_clipx1).w,-(sp)
        bsr     g_clip_in
        addq.w  #6,d0
        sub.w   #UI_FONT_H,d3
        asr.w   #1,d3
        add.w   d3,d1
        move.w  d5,d2
        moveq   #0,d3
        bsr     g_text
        move.l  (sp)+,(sv_clipx1).w
        move.l  (sp)+,(sv_clipx0).w
        moveq   #0,d0
        rts

; 37 GuiStepper: A0 = its text, D1 = x, D2 = y, D3 = w, D4 = h: the text between < and >
f_gui_stepper:
        bsr     gfx_args
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_box
        moveq   #0,d5
        move.b  (sv_theme+TH_TEXT).w,d5
        bsr     g_centre
        move.b  (sv_theme+TH_TEXTDIM).w,d5
        move.w  d2,d6
        moveq   #14,d2
        lea     txt_lt,a0
        bsr     g_centre
        add.w   d6,d0
        sub.w   #14,d0
        lea     txt_gt,a0
        bsr     g_centre
        moveq   #0,d0
        rts
txt_lt: dc.b    "<",0
txt_gt: dc.b    ">",0
        even

; 38 GuiHit: D1 = x, D2 = y, D3 = w, D4 = h, D5, D6 = a point → D0 = 1 if it is in it, 0 if not
f_gui_hit:
        moveq   #0,d0
        sub.w   d1,d5
        bmi.s   .out
        cmp.w   d3,d5
        bge.s   .out
        sub.w   d2,d6
        bmi.s   .out
        cmp.w   d4,d6
        bge.s   .out
        moveq   #1,d0
.out:   rts

; ── Drawing (as NovaOS's) ───────────────────────────────────────────────────

; A box: D0, D1, D2 × D3, its edge the theme's, its face D4, the window's colour at its corners
g_box:
        movem.l d0-d4,-(sp)
        move.l  d4,-(sp)
        moveq   #0,d4
        move.b  (sv_theme+TH_EDGE).w,d4
        bsr     g_fill
        move.l  (sp)+,d4
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        bsr     g_fill
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_WINDOW).w,d4
        bsr     g_corners
        movem.l (sp)+,d0-d4
        rts

; The text A0 in the middle of D0, D1, D2 × D3, in colour D5
g_centre:
        movem.l d0-d5,-(sp)
        move.w  d0,d4
        move.w  d3,-(sp)
        moveq   #0,d3
        bsr     g_text_width
        neg.w   d0
        add.w   d2,d0
        asr.w   #1,d0
        add.w   d4,d0
        move.w  (sp)+,d4
        sub.w   #UI_FONT_H,d4
        asr.w   #1,d4
        add.w   d4,d1
        move.w  d5,d2
        bsr     g_text
        movem.l (sp)+,d0-d5
        rts

; The clip made no more than the inside of D0, D1, D2 × D3
g_clip_in:
        movem.l d0-d4,-(sp)
        cmp.w   (sv_clipx0).w,d0
        ble.s   .x0
        move.w  d0,(sv_clipx0).w
.x0:    cmp.w   (sv_clipy0).w,d1
        ble.s   .y0
        move.w  d1,(sv_clipy0).w
.y0:    move.w  d0,d4
        add.w   d2,d4
        cmp.w   (sv_clipx1).w,d4
        bge.s   .x1
        move.w  d4,(sv_clipx1).w
.x1:    move.w  d1,d4
        add.w   d3,d4
        cmp.w   (sv_clipy1).w,d4
        bge.s   .y1
        move.w  d4,(sv_clipy1).w
.y1:    movem.l (sp)+,d0-d4
        rts


; D0 = x, D1 = y, D2 = w, D3 = h, D4 = colour
g_fill:
        movem.l d0-d6/a0,-(sp)
        move.w  d0,d5
        add.w   d2,d5                           ; the right edge
        cmp.w   (sv_clipx0).w,d0
        bge.s   .cl
        move.w  (sv_clipx0).w,d0
.cl:     cmp.w   (sv_clipx1).w,d5
        ble.s   .cr
        move.w  (sv_clipx1).w,d5
.cr:     sub.w   d0,d5                           ; the width
        ble.s   .done
        move.w  d1,d6
        add.w   d3,d6
        cmp.w   (sv_clipy0).w,d1
        bge.s   .ct
        move.w  (sv_clipy0).w,d1
.ct:     cmp.w   (sv_clipy1).w,d6
        ble.s   .bot
        move.w  (sv_clipy1).w,d6
.bot:   sub.w   d1,d6                           ; the height
        ble.s   .done
        move.l  (sv_cvbuf).w,a0
        mulu.w  (sv_cvstride).w,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0
        moveq   #0,d2
        move.w  (sv_cvstride).w,d2
        sub.w   d5,d2                           ; to the next line
        subq.w  #1,d6
        and.l   #$FF,d4                         ; the colour in all four bytes of a long
        move.l  d4,d0
        lsl.l   #8,d0
        or.l    d0,d4
        move.l  d4,d0
        swap    d0
        or.l    d0,d4
.row:   move.w  d5,d3                           ; a long at a time, then the bytes left
        lsr.w   #2,d3
        bra.s   .lgo
.lng:   move.l  d4,(a0)+
.lgo:   dbf     d3,.lng
        move.w  d5,d3
        and.w   #3,d3
        bra.s   .bgo
.byt:   move.b  d4,(a0)+
.bgo:   dbf     d3,.byt
        add.l   d2,a0
        dbf     d6,.row
.done:  movem.l (sp)+,d0-d6/a0
        rts

; A frame round D0, D1, D2 × D3 in colour D4, a pixel wide
g_frame:
        movem.l d0-d3,-(sp)
        move.w  d3,-(sp)
        moveq   #1,d3
        bsr     g_fill                       ; top
        add.w   (sp),d1
        subq.w  #1,d1
        bsr     g_fill                       ; bottom
        sub.w   (sp),d1
        addq.w  #1,d1
        move.w  (sp)+,d3
        move.w  d2,-(sp)
        moveq   #1,d2
        bsr     g_fill                       ; left
        add.w   (sp)+,d0
        subq.w  #1,d0
        bsr     g_fill                       ; right
        movem.l (sp)+,d0-d3
        rts

; A picture A0 of D2 × D3 at D0, D1; colour 0 see-through
g_pic:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d2,d6                           ; its line
        moveq   #0,d7
.yy:     move.w  d1,d4
        add.w   d7,d4
        cmp.w   (sv_clipy0).w,d4
        blt.s   .nexty
        cmp.w   (sv_clipy1).w,d4
        bge.s   .done
        move.l  (sv_cvbuf).w,a1
        mulu.w  (sv_cvstride).w,d4
        add.l   d4,a1
        moveq   #0,d5                           ; x in the picture
.xx:     move.b  (a0,d5.w),d4
        beq.s   .nextx
        move.w  d0,d3
        add.w   d5,d3
        cmp.w   (sv_clipx0).w,d3
        blt.s   .nextx
        cmp.w   (sv_clipx1).w,d3
        bge.s   .nextx
        move.b  d4,(a1,d3.w)
.nextx: addq.w  #1,d5
        cmp.w   d6,d5
        blo.s   .xx
.nexty: add.w   d6,a0
        addq.w  #1,d7
        move.w  (sp),d4                         ; (the height was D3, saved third: at 12(sp))
        cmp.w   14(sp),d7
        blo.s   .yy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The text A0 (UTF-8) at D0, D1 (the top of its letters' cell) in colour D2 → D0 = after it.
; D3: bit 0 bold, bit 1 every letter UI_MONO_W wide (for code)
UI_MONO_W          equ     6
g_text:
        movem.l d1-d7/a0-a3,-(sp)
        lea     uifont,a2
        move.w  d0,d7                           ; x
.char:  bsr     g_next_glyph
        tst.l   d4
        bmi     .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5                    ; its width
        mulu.w  #UI_FONT_H,d4
        lea     UI_FONT_ROWS(a2),a3
        add.w   d4,a3                           ; its rows
        move.w  d7,-(sp)
        btst    #1,d3                           ; the same width for all: in the middle of its cell
        beq.s   .left
        moveq   #UI_MONO_W-1,d0
        sub.w   d5,d0
        asr.w   #1,d0
        add.w   d0,d7
.left:  moveq   #0,d6                           ; the row
.row:   move.b  (a3)+,d4
        beq.s   .nextrow
        move.w  d1,-(sp)
        add.w   d6,d1
        cmp.w   (sv_clipy0).w,d1
        blt.s   .skiprow
        cmp.w   (sv_clipy1).w,d1
        bge.s   .skiprow
        move.l  (sv_cvbuf).w,a1
        move.w  d1,d0
        mulu.w  (sv_cvstride).w,d0
        add.l   d0,a1
        move.w  d7,d0
.bit:   lsl.b   #1,d4
        bcc.s   .clear
        bsr.s   .plot
        btst    #0,d3
        beq.s   .clear
        addq.w  #1,d0
        bsr.s   .plot
        subq.w  #1,d0
.clear: addq.w  #1,d0
        tst.b   d4
        bne.s   .bit
.skiprow:
        move.w  (sp)+,d1
.nextrow:
        addq.w  #1,d6
        cmp.w   #UI_FONT_H,d6
        blo.s   .row
        move.w  (sp)+,d7
        bsr     g_advance
        add.w   d5,d7
        bra     .char
.done:  move.w  d7,d0
        movem.l (sp)+,d1-d7/a0-a3
        rts
.plot:  cmp.w   (sv_clipx0).w,d0
        blt.s   .out
        cmp.w   (sv_clipx1).w,d0
        bge.s   .out
        move.b  d2,(a1,d0.w)
.out:   rts

; D5 = a letter's width, D3 the text's kind → D5 = how far it moves the pen
g_advance:
        btst    #1,d3
        beq.s   .prop
        moveq   #UI_MONO_W,d5
        rts
.prop:  addq.w  #1,d5
        btst    #0,d3
        beq.s   .done
        addq.w  #1,d5
.done:  rts

; The width of the text A0, as g_text would draw it with D3 → D0
g_text_width:
        movem.l d4-d5/a0/a2,-(sp)
        lea     uifont,a2
        moveq   #0,d0
.char:  bsr     g_next_glyph
        tst.l   d4
        bmi.s   .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5
        bsr     g_advance
        add.w   d5,d0
        bra.s   .char
.done:  movem.l (sp)+,d4-d5/a0/a2
        rts

; A0 = UTF-8 text → D4 = its next letter's glyph (0 – FONT_GLYPHS − 1), −1 at its end; A0 moves on.
; Letters the uifont does not have are ?, or the nearest it has (– is -, ” is ")
g_next_glyph:
        movem.l d5/a1,-(sp)
.again: moveq   #0,d4
        move.b  (a0)+,d4
        beq     .end
        cmp.w   #$80,d4
        blo     .ascii
        cmp.w   #$C0,d4
        blo.s   .again                          ; a stray later byte
        cmp.w   #$E0,d4
        bhs.s   .three
        and.w   #$1F,d4                         ; two bytes
        bsr.s   .later
        bra.s   .map
.three: cmp.w   #$F0,d4
        bhs.s   .four
        and.w   #$0F,d4
        bsr.s   .later
        bsr.s   .later
        bra.s   .map
.four:  bsr.s   .later
        bsr.s   .later
        bsr.s   .later
        moveq   #'?'-32,d4
        bra.s   .done
.later: move.b  (a0),d5                         ; a later byte: 6 more bits (not if it is not one)
        and.b   #$C0,d5
        cmp.b   #$80,d5
        bne.s   .notlater
        move.b  (a0)+,d5
        and.l   #$3F,d5
        lsl.l   #6,d4
        or.l    d5,d4
.notlater:
        rts
.map:   lea     g_unicode,a1                  ; the code point → the glyph
.find:  move.w  (a1)+,d5
        beq.s   .unknown
        cmp.w   d4,d5
        beq.s   .found
        addq.l  #2,a1
        bra.s   .find
.found: move.w  (a1),d4
        bra.s   .done
.unknown:
        moveq   #'?'-32,d4
        bra.s   .done
.ascii: sub.w   #32,d4
        bpl.s   .print
        moveq   #0,d4                           ; a control character: a space
.print: cmp.w   #95,d4
        blo.s   .done
        moveq   #'?'-32,d4
        bra.s   .done
.end:   moveq   #-1,d4
.done:  movem.l (sp)+,d5/a1
        rts

; Unicode code points → glyphs: the uifont's own letters, and stand-ins from ASCII
g_unicode:
        dc.w    $00E4,95,$00E5,96,$00F6,97,$00C4,98,$00C5,99,$00D6,100,$00E9,101,$00FC,102
        dc.w    $2013,'-'-32,$2014,'-'-32,$2212,'-'-32,$2018,39-32,$2019,39-32,$201C,'"'-32
        dc.w    $201D,'"'-32,$2026,'.'-32,$00D7,'x'-32,$2192,'>'-32,$2190,'<'-32,$00B7,'.'-32
        dc.w    $00A0,0,$2022,'*'-32,$00B0,'o'-32,$2264,'<'-32,$2265,'>'-32,$00E8,'e'-32
        dc.w    $00F8,97,$00E6,'a'-32,$00D8,100
        dc.w    0

; The same, the g_corners_go in colour D4 (a button on a window)
g_corners:
        movem.l d0-d7/a0-a1,-(sp)
g_corners_go:
        cmp.w   #4,d2
        blt.s   .done
        cmp.w   #4,d3
        blt.s   .done
        move.w  d0,d5                           ; the left, the right, the top, the bottom
        move.w  d0,d6
        add.w   d2,d6
        subq.w  #1,d6
        move.w  d1,d7
        add.w   d3,d1
        subq.w  #1,d1
        move.w  d1,a0
        move.w  d5,d0                           ; each corner, and which way is in from it
        move.w  d7,d1
        moveq   #1,d2
        moveq   #1,d3
        bsr.s   .one
        move.w  d6,d0
        moveq   #-1,d2
        bsr.s   .one
        move.w  a0,d1
        moveq   #-1,d3
        bsr.s   .one
        move.w  d5,d0
        moveq   #1,d2
        bsr.s   .one
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
; The corner at D0, D1, D2 and D3 in from it (±1), D4 round it
.one:   movem.l d0-d1/d5/a1,-(sp)
        move.w  d4,d5                           ; the edge's colour: two in along the side
        add.w   d2,d0
        add.w   d2,d0
        bsr     g_pix_addr
        beq.s   .noedge
        move.b  (a1),d5
.noedge:
        movem.l (sp),d0-d1
        bsr.s   .put                            ; the corner …
        add.w   d2,d0
        bsr.s   .put                            ; … the one beside it …
        sub.w   d2,d0
        add.w   d3,d1
        bsr.s   .put                            ; … and the other
        add.w   d2,d0
        bsr     g_pix_addr                        ; the one in from it: the edge
        beq.s   .out
        move.b  d5,(a1)
.out:   movem.l (sp)+,d0-d1/d5/a1
        rts
.put:   bsr     g_pix_addr
        beq.s   .off
        move.b  d4,(a1)
.off:   rts

; The canvas's pixel at D0, D1 → A1 (Z clear), or Z set if it is outside the clip
g_pix_addr:
        cmp.w   (sv_clipx0).w,d0
        blt.s   .outside
        cmp.w   (sv_clipx1).w,d0
        bge.s   .outside
        cmp.w   (sv_clipy0).w,d1
        blt.s   .outside
        cmp.w   (sv_clipy1).w,d1
        bge.s   .outside
        move.l  d1,-(sp)
        mulu.w  (sv_cvstride).w,d1
        move.l  (sv_cvbuf).w,a1
        add.l   d1,a1
        move.l  (sp)+,d1
        add.w   d0,a1
        move.l  a1,-(sp)                        ; (a canvas is never at 0: Z clear)
        tst.l   (sp)+
        rts
.outside:
        cmp.w   d0,d0
        rts

; NovaOS's font: 95 widths (ASCII 32–126), then 10 rows a letter, a byte a row
uifont: incbin  "uifont.bin"
        even
