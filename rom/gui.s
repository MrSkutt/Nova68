; Nova 68 – system ROM: drawing, the controls NovaOS draws, and forms of them, for programs and apps
;
; A canvas is a picture in memory, a byte a pixel (a palette index), a line of so many bytes;
; all drawing is cut to its clip. The text is NovaOS's: proportional, 10 rows a letter, UTF-8.
; The controls take their colours from the theme, eight palette indices, NovaOS's by default.

UI_FONT_H       equ     10                      ; a letter's rows
UI_FONT_ROWS    equ     106                     ; where the rows start in uifont.bin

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

; NovaOS's colours (system/assets.i): C_TEXT, C_TEXTDIM, C_ACCENT, C_ONACCENT (white in every
; look), C_BUTTON, C_BUTTONEDGE, C_WHITE (a window's inside, as the look has it), C_SEPARATOR
default_theme:
        dc.b    7,8,9,255,17,18,2,12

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

; 43 GfxCanvasGet: the canvas GfxCanvas set → D0 = its pixels' address (D1 = 0), its bytes a line
; (D1 = 1), its width (2) or its height (3): a program may draw on it itself, or with the blitter
f_gfx_canvas_get:
        moveq   #0,d0
        tst.l   d1
        bne.s   .stride
        move.l  (sv_cvbuf).w,d0
        rts
.stride:
        cmp.l   #1,d1
        bne.s   .width
        move.w  (sv_cvstride).w,d0
        rts
.width: cmp.l   #2,d1
        bne.s   .height
        move.w  (sv_cvw).w,d0
        rts
.height:
        move.w  (sv_cvh).w,d0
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
        move.l  (sv_guifont).w,-(sp)            ; one too wide for its place in the look's font: all
        beq.s   .fit                            ; of them in the ROM's letters (as g_centre has it,
        movem.l d0/d3/a0,-(sp)                  ; but not one of them alone)
        moveq   #0,d3
.wide:  tst.b   (a0)
        beq.s   .fits
        bsr     g_text_width
        addq.w  #4,d0
        cmp.w   d6,d0
        bgt.s   .rom
.over:  tst.b   (a0)+
        bne.s   .over
        bra.s   .wide
.rom:   clr.l   (sv_guifont).w
.fits:  movem.l (sp)+,d0/d3/a0
.fit:   move.w  d6,d2                           ; all of them: one button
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
        move.l  (sp)+,(sv_guifont).w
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
;   (−1 none): a field to type in, its text cut to it, drawn from a letter far enough on that the
;   cursor is in sight (ROM_GUIFIELDKEY moves it)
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
        move.l  d6,-(sp)                        ; the cursor in sight
        bsr     gf_scroll
        move.l  (sp)+,d6
        move.w  d6,d0
        move.w  d5,d1
        moveq   #0,d2
        move.b  (sv_theme+TH_TEXT).w,d2
        moveq   #0,d3
        bsr     g_text
        tst.l   d7                              ; the cursor: after D7 letters
        bmi.s   .done
        move.w  d6,d0
.walk:  subq.l  #1,d7
        bmi.s   .at
        bsr     g_next_width
        tst.l   d4
        bmi.s   .at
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

; 60 GuiFieldKey: a key for a text field, as EV_KEY gives it (D1 a character typed, or 0 and D2 a
; key, D3 MOD_…): A0 = its text (UTF-8, ending with 0), D4 = its room (bytes, the 0 too), D5 = its
; cursor (letters from its start; −1, or past its end: at its end) → D0 = its cursor after it, bit 16
; set when the text changed; −1 when it is not a field's key (Return, Esc, Tab, Up, Down, Cmd with
; another …). A letter typed goes in at the cursor; Left and Right move it (Cmd: to the start, the
; end), Home and End too; Backspace and Delete take the letter before it, after it away (Cmd+Backspace:
; all before it); Cmd+V pastes the clipboard's first line at it, as much as there is room for;
; Cmd+C copies the whole text, Cmd+X cuts it
FK_HOME         equ     $4A                     ; (the keys, as nova68.i has them: KEY_…)
FK_END          equ     $4D
FK_LEFT         equ     $50
FK_RIGHT        equ     $4F
FK_BACKSPACE    equ     $2A
FK_DELETE       equ     $4C
FK_V            equ     $19
FK_C            equ     $06
FK_X            equ     $1B
FK_CHANGED      equ     $10000

f_gui_fieldkey:
        moveq   #0,d7                           ; (changed: FK_CHANGED)
        bsr     fk_at                           ; → A1 the cursor's byte, D5 its letter
        tst.l   d1
        beq     .key
        btst    #3,d3                           ; a letter with Cmd: as its key (a host may give it)
        bne     .cmdchar
        btst    #1,d3                           ; with Ctrl: not a field's
        bne     .not
        cmp.l   #32,d1
        blo     .not
        cmp.l   #127,d1
        beq     .not
        subq.l  #4,sp                           ; the letter as UTF-8 → (sp), D2 its bytes
        move.l  sp,a3
        bsr     fk_utf8
        move.l  a3,d2
        sub.l   sp,d2
        bsr     fk_len                          ; room for it?
        move.l  d6,d0
        add.l   d2,d0
        addq.l  #1,d0
        cmp.l   d4,d0
        bhi.s   .full
        lea     (a0,d6.l),a4                    ; what is after the cursor (its 0 too) D2 bytes on
        lea     (a4,d2.l),a5
.up:    move.b  (a4),(a5)
        cmp.l   a1,a4
        beq.s   .gap
        subq.l  #1,a4
        subq.l  #1,a5
        bra.s   .up
.gap:   move.l  sp,a3                           ; the letter in the gap
        subq.w  #1,d2
.put:   move.b  (a3)+,(a1)+
        dbf     d2,.put
        addq.l  #1,d5
        move.l  #FK_CHANGED,d7
.full:  addq.l  #4,sp
        bra     .done
.cmdchar:
        or.b    #$20,d1                         ; (small)
        move.w  #FK_V,d2
        cmp.b   #'v',d1
        beq     .cmd
        move.w  #FK_C,d2
        cmp.b   #'c',d1
        beq     .cmd
        move.w  #FK_X,d2
        cmp.b   #'x',d1
        beq     .cmd
        bra     .not
.key:   btst    #3,d3
        bne     .cmd
        cmp.w   #FK_LEFT,d2
        bne.s   .right
        tst.l   d5
        beq     .done
        subq.l  #1,d5
        bra     .done
.right: cmp.w   #FK_RIGHT,d2
        bne.s   .home
        tst.b   (a1)
        beq     .done
        addq.l  #1,d5
        bra     .done
.home:  cmp.w   #FK_HOME,d2
        beq     .start
        cmp.w   #FK_END,d2
        beq     .end
        cmp.w   #FK_BACKSPACE,d2
        beq.s   .back
        cmp.w   #FK_DELETE,d2
        bne     .not
        tst.b   (a1)                            ; Delete: the letter after it
        beq     .done
        move.l  a1,a3
        lea     1(a1),a4
        bsr     fk_letter_end
        bsr     fk_cut
        move.l  #FK_CHANGED,d7
        bra     .done
.back:  tst.l   d5                              ; Backspace: the letter before it
        beq     .done
        move.l  a1,a3
.lead:  subq.l  #1,a3
        cmp.l   a0,a3
        bls.s   .lead0
        move.b  (a3),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .lead
.lead0: move.l  a1,a4
        bsr     fk_cut
        subq.l  #1,d5
        move.l  #FK_CHANGED,d7
        bra     .done
.cmd:   cmp.w   #FK_LEFT,d2                    ; Cmd: to the start, the end; all before it out;
        beq.s   .start                          ; the clipboard
        cmp.w   #FK_RIGHT,d2
        beq.s   .end
        cmp.w   #FK_BACKSPACE,d2
        bne.s   .paste
        tst.l   d5
        beq     .done
        move.l  a0,a3
        move.l  a1,a4
        bsr     fk_cut
        moveq   #0,d5
        move.l  #FK_CHANGED,d7
        bra     .done
.start: moveq   #0,d5
        bra     .done
.end:   moveq   #-1,d5
        bsr     fk_at
        bra     .done
.paste: cmp.w   #FK_V,d2
        bne     .copy
        bsr     fk_len
        move.l  d4,d1                           ; the room left
        subq.l  #1,d1
        sub.l   d6,d1
        ble     .done
        lea     (a0,d6.l),a4                    ; what is after the cursor to the room's end
        lea     -1(a0,d4.l),a5
.tail:  move.b  (a4),(a5)
        cmp.l   a1,a4
        beq.s   .moved
        subq.l  #1,a4
        subq.l  #1,a5
        bra.s   .tail
.moved: lea     HOST,a6                         ; the clipboard into the gap
        move.l  a1,HOST_ARG0(a6)
        move.l  d1,HOST_ARG1(a6)
        move.l  #HOST_CLIPGET,HOST_CMD(a6)
        move.l  HOST_RESULT(a6),d0
        bpl.s   .got
        moveq   #0,d0
.got:   cmp.l   d1,d0
        bls.s   .inroom
        move.l  d1,d0
.inroom:
        move.l  a1,a3                           ; its whole letters up to the line's end → A3, D6
        lea     (a1,d0.l),a4
        moveq   #0,d6
.letter:
        cmp.l   a4,a3
        bhs.s   .taken
        move.b  (a3),d1
        cmp.b   #32,d1
        blo.s   .taken
        cmp.b   #127,d1
        beq.s   .taken
        moveq   #1,d2
        cmp.b   #$C0,d1
        blo.s   .bytes
        moveq   #2,d2
        cmp.b   #$E0,d1
        blo.s   .bytes
        moveq   #3,d2
        cmp.b   #$F0,d1
        blo.s   .bytes
        moveq   #4,d2
.bytes: lea     (a3,d2.l),a6
        cmp.l   a4,a6
        bhi.s   .taken                          ; (cut by the room)
        move.l  a6,a3
        addq.l  #1,d6
        bra.s   .letter
.taken: move.b  (a5)+,(a3)+                     ; and what was after the cursor after them
        bne.s   .taken
        add.l   d6,d5
        tst.l   d6
        beq.s   .done
        move.l  #FK_CHANGED,d7
        bra.s   .done
.copy:  cmp.w   #FK_C,d2
        beq.s   .copied
        cmp.w   #FK_X,d2
        bne.s   .not
.copied:
        bsr     fk_len
        lea     HOST,a6
        move.l  a0,HOST_ARG0(a6)
        move.l  d6,HOST_ARG1(a6)
        move.l  #HOST_CLIPPUT,HOST_CMD(a6)
        cmp.w   #FK_X,d2
        bne.s   .done
        tst.l   d6
        beq.s   .done
        clr.b   (a0)                            ; cut: none left
        moveq   #0,d5
        move.l  #FK_CHANGED,d7
.done:  move.l  d5,d0
        or.l    d7,d0
        rts
.not:   moveq   #-1,d0
        rts

; The letter D5 of the text A0 (−1, or past its end: its end) → A1 its first byte, D5 which it is
fk_at:  move.l  a0,a1
        tst.l   d5
        bpl.s   .from
        move.l  #$7FFFFFFF,d5
.from:  moveq   #0,d0
.walk:  cmp.l   d5,d0
        beq.s   .at
        tst.b   (a1)
        beq.s   .at
        addq.l  #1,a1
.cont:  move.b  (a1),d6
        and.b   #$C0,d6
        cmp.b   #$80,d6
        bne.s   .next
        addq.l  #1,a1
        bra.s   .cont
.next:  addq.l  #1,d0
        bra.s   .walk
.at:    move.l  d0,d5
        rts

; The text A0's bytes → D6 (its 0 not counted)
fk_len: move.l  a0,a6
.byte:  tst.b   (a6)+
        bne.s   .byte
        move.l  a6,d6
        sub.l   a0,d6
        subq.l  #1,d6
        rts

; A4 past the continuation bytes of a letter there
fk_letter_end:
        move.b  (a4),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .done
        addq.l  #1,a4
        bra.s   fk_letter_end
.done:  rts

; The bytes from A3 to A4 taken out of the text (what is after them, its 0 too, to A3)
fk_cut: move.b  (a4)+,(a3)+
        bne.s   fk_cut
        rts

; The character D1 as UTF-8 at A3, A3 after it
fk_utf8:
        cmp.l   #$80,d1
        bhs.s   .two
        move.b  d1,(a3)+
        rts
.two:   move.l  d1,d0
        cmp.l   #$800,d1
        bhs.s   .three
        lsr.l   #6,d0
        or.b    #$C0,d0
        move.b  d0,(a3)+
        bra.s   .last
.three: cmp.l   #$10000,d1
        bhs.s   .four
        lsr.l   #8,d0
        lsr.l   #4,d0
        or.b    #$E0,d0
        move.b  d0,(a3)+
        bra.s   .mid
.four:  lsr.l   #8,d0
        lsr.l   #8,d0
        lsr.l   #2,d0
        or.b    #$F0,d0
        move.b  d0,(a3)+
        move.l  d1,d0
        lsr.l   #8,d0
        lsr.l   #4,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a3)+
.mid:   move.l  d1,d0
        lsr.l   #6,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a3)+
.last:  move.l  d1,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a3)+
        rts

; The text A0 of a field D2 wide inside, its cursor D7 (letters; −1 none): drawn from a letter far
; enough on that the cursor is in sight → A0 that letter, D7 the cursor among those drawn, D6 the
; letters left out before it
gf_scroll:
        moveq   #0,d6
        tst.l   d7
        bmi.s   .done
        movem.l d0-d5/a1-a2,-(sp)
        moveq   #0,d3                           ; (plain letters)
        move.w  d2,d1
        sub.w   #8,d1                           ; D1: the room for the letters before it
        move.l  a0,a1
        moveq   #0,d0                           ; their width
        move.l  d7,d2
.wide:  subq.l  #1,d2
        bmi.s   .widths
        bsr     g_next_width
        tst.l   d4
        bmi.s   .widths
        add.w   d5,d0
        bra.s   .wide
.widths:
        move.l  a1,a0
.drop:  cmp.w   d1,d0                           ; too wide: its first letters left out
        ble.s   .fits
        tst.l   d7
        beq.s   .fits
        bsr     g_next_width
        tst.l   d4
        bmi.s   .fits
        sub.w   d5,d0
        subq.l  #1,d7
        addq.l  #1,d6
        bra.s   .drop
.fits:  movem.l (sp)+,d0-d5/a1-a2
.done:  rts

; 61 GuiFieldHit: A0 = a field's text, D1 = its x, D2 = a press's x, D3 = its width, D5 = its cursor
; as GuiField was given it (−1 none) → D0 = the letter the press is before: the nearer side of the
; one it is on (its letters' count past the last)
f_gui_field_hit:
        move.l  d2,-(sp)                        ; (the press's x)
        move.l  d5,d7
        move.w  d3,d2
        subq.w  #2,d2                           ; (inside its frame)
        bsr     gf_scroll                       ; → A0, D6
        move.l  (sp)+,d7
        move.w  d1,d0                           ; where its letters start (as GuiField draws them)
        addq.w  #4,d0
        move.l  d6,d1
        moveq   #0,d3
.letter:
        bsr     g_next_width
        tst.l   d4
        bmi.s   .done
        move.w  d5,d2                           ; before its middle: before it
        lsr.w   #1,d2
        add.w   d0,d2
        cmp.w   d2,d7
        blt.s   .done
        add.w   d5,d0
        addq.l  #1,d1
        bra.s   .letter
.done:  move.l  d1,d0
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

; 37 GuiStepper: A0 = its text, D1 = x, D2 = y, D3 = w, D4 = h: the text between < and >, each
;   end as wide as it is high, a line inside it (NovaOS's Control Panel's)
f_gui_stepper:
        bsr     gfx_args
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_box
        move.w  d2,d6                           ; (its width)
        movem.w d0/d2,-(sp)                     ; a line inside each end
        move.b  (sv_theme+TH_EDGE).w,d4
        add.w   d0,d2
        sub.w   d3,d2
        add.w   d3,d0
        move.w  d2,-(sp)
        moveq   #1,d2
        bsr     g_fill
        move.w  (sp)+,d0
        bsr     g_fill
        movem.w (sp)+,d0/d2
        moveq   #0,d5
        move.b  (sv_theme+TH_TEXT).w,d5
        add.w   d3,d0                           ; the text: in the middle of what is between the ends
        sub.w   d3,d2
        sub.w   d3,d2
        bsr     g_centre
        sub.w   d3,d0
        move.w  d3,d2                           ; < and >, each in its end
        lea     txt_lt,a0
        bsr     g_centre
        add.w   d6,d0
        sub.w   d3,d0
        lea     txt_gt,a0
        bsr     g_centre
        moveq   #0,d0
        rts
txt_lt: dc.b    "<",0
txt_gt: dc.b    ">",0
        even

; 54 GuiRadio: A0 = its label, D1 = x, D2 = y, D5 ≠ 0 chosen: a round button 12 × 12 and the label
;   after it → D0 = the width of both (to press)
f_gui_radio:
        move.l  d5,d7
        move.w  d1,d6                           ; its left and top
        move.w  d2,d5
        moveq   #0,d2                           ; its colours: the edge, the face, the dot
        moveq   #0,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_EDGE).w,d2
        move.b  (sv_theme+TH_WINDOW).w,d3
        move.b  d3,d4
        tst.l   d7
        beq     .plain
        move.b  (sv_theme+TH_ACCENT).w,d2
        move.b  d2,d3
        move.b  (sv_theme+TH_ONACCENT).w,d4
.plain: lea     radio_dots,a2
        move.w  d5,d1
        move.w  d5,a3
        add.w   #12,a3
.row:   move.w  d6,d0
        move.w  d6,a4
        add.w   #12,a4
.col:   move.b  (a2)+,d7
        beq     .skip
        bsr     g_pix_addr
        beq     .skip
        cmp.b   #1,d7
        bne     .face
        move.b  d2,(a1)
        bra     .skip
.face:  cmp.b   #2,d7
        bne     .dot
        move.b  d3,(a1)
        bra     .skip
.dot:   move.b  d4,(a1)
.skip:  addq.w  #1,d0
        cmp.w   a4,d0
        blt     .col
        addq.w  #1,d1
        cmp.w   a3,d1
        blt     .row
        move.w  d6,d0                           ; the label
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
; 12 × 12: 1 its edge, 2 its face, 3 the dot when chosen
radio_dots:
        dc.b    0,0,0,0,1,1,1,1,0,0,0,0
        dc.b    0,0,1,1,2,2,2,2,1,1,0,0
        dc.b    0,1,2,2,2,2,2,2,2,2,1,0
        dc.b    0,1,2,2,2,2,2,2,2,2,1,0
        dc.b    1,2,2,2,2,3,3,2,2,2,2,1
        dc.b    1,2,2,2,3,3,3,3,2,2,2,1
        dc.b    1,2,2,2,3,3,3,3,2,2,2,1
        dc.b    1,2,2,2,2,3,3,2,2,2,2,1
        dc.b    0,1,2,2,2,2,2,2,2,2,1,0
        dc.b    0,1,2,2,2,2,2,2,2,2,1,0
        dc.b    0,0,1,1,2,2,2,2,1,1,0,0
        dc.b    0,0,0,0,1,1,1,1,0,0,0,0

; 55 GuiPopup: A0 = the text chosen, D1 = x, D2 = y, D3 = w, D4 = h: a button that opens a menu,
;   the text at its left and ▾ at its right
f_gui_popup:
        bsr     gfx_args
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_box
        move.l  (sv_clipx0).w,-(sp)
        move.l  (sv_clipx1).w,-(sp)
        movem.l d0-d3,-(sp)
        sub.w   #20,d2                          ; the text, cut before ▾
        bsr     g_clip_in
        addq.w  #8,d0
        sub.w   #UI_FONT_H,d3
        asr.w   #1,d3
        add.w   d3,d1
        moveq   #0,d2
        move.b  (sv_theme+TH_TEXT).w,d2
        moveq   #0,d3
        bsr     g_text
        movem.l (sp)+,d0-d3
        move.l  (sp)+,(sv_clipx1).w
        move.l  (sp)+,(sv_clipx0).w
        add.w   d2,d0                           ; ▾: rows 7, 5, 3 and 1 wide
        sub.w   #14,d0
        sub.w   #4,d3
        asr.w   #1,d3
        add.w   d3,d1
        moveq   #0,d4
        move.b  (sv_theme+TH_TEXT).w,d4
        moveq   #7,d2
        moveq   #1,d3
.tri:   bsr     g_fill
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        bgt     .tri
        moveq   #0,d0
        rts

; 56 GuiProgress: D1 = x, D2 = y, D3 = w, D4 = h, D5 = how far, 0–1000: a bar filled so far
f_gui_progress:
        tst.l   d5
        bpl     .low
        moveq   #0,d5
.low:   cmp.l   #1000,d5
        ble     .high
        move.l  #1000,d5
.high:  move.l  d5,d6
        bsr     gfx_args
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_box_flat              ; (a bar is no key)
        addq.w  #1,d0                           ; filled so far, inside its edge
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        mulu.w  d6,d2
        divu.w  #1000,d2
        tst.w   d2
        beq     .none
        move.b  (sv_theme+TH_ACCENT).w,d4
        bsr     g_fill
.none:  moveq   #0,d0
        rts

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

; ── Forms (.form): a window's controls, as a form designer lays them out ────

; A form: its header, then its controls, then their texts
FORM_MAGIC      equ     0                       ; L  "NFRM"
FORM_VERSION    equ     4                       ; W  1
FORM_W          equ     6                       ; W  its size: the window's contents
FORM_H          equ     8
FORM_COUNT      equ     10                      ; W  its controls
FORM_TITLE      equ     12                      ; L  its title (from the form's start), or 0
FORM_HEAD       equ     16                      ; (the first control)
; A control
CTL_KIND        equ     0                       ; B  FK_…
CTL_FLAGS       equ     1                       ; B  FF_…
CTL_ID          equ     2                       ; W  its number for the program (1 on), 0 none: not pressed
CTL_X           equ     4                       ; W  its place and size
CTL_Y           equ     6
CTL_W           equ     8
CTL_H           equ     10
CTL_TEXT        equ     12                      ; L  its text (from the form's start), or 0
CTL_NAME        equ     16                      ; L  its name, for the designer and the program, or 0
CTL_SIZE        equ     20
FK_LABEL        equ     1
FK_BUTTON       equ     2
FK_CHECKBOX     equ     3
FK_SEGMENTS     equ     4
FK_SLIDER       equ     5
FK_FIELD        equ     6
FK_STEPPER      equ     7
FK_BOX          equ     8
FK_RADIO        equ     9
FK_LIST         equ     10
FK_POPUP        equ     11
FK_PROGRESS     equ     12
FK_NUMBERS      equ     (1<<FK_CHECKBOX)|(1<<FK_SEGMENTS)|(1<<FK_SLIDER)|(1<<FK_RADIO)|(1<<FK_LIST)|(1<<FK_POPUP)|(1<<FK_PROGRESS)
LIST_ROW_H      equ     16                      ; a list's rows, a popup's menu's
LIST_BAR        equ     8                       ; a list's scroll bar
FF_BOLD         equ     1                       ; a label's text bold; a button: the default
FF_DIM          equ     2                       ; a label's text less seen
FF_RIGHT        equ     4                       ; a label's text at its right …
FF_CENTRE       equ     8                       ; … or in its middle
FF_FIXED        equ     16                      ; a label's letters each 6 wide

; 40 FormDraw: A0 = a form, A1 = its values (a long for each id, from 1: a text, ticked, the
;   segment or option chosen, the slider's 0–1000; 0 for a text: the form's) or 0, D1 = the id of the
;   field with the cursor, or 0: each of its controls drawn, then the menus of its popups that are
;   open over them → D0 = 0, or −1 if it is not a form
f_form_draw:
        cmp.l   #"NFRM",(a0)
        bne     form_bad
        move.l  a0,a2                           ; the form
        move.l  a1,a3                           ; its values
        move.l  d1,d6                           ; the field with the cursor
        moveq   #0,d7
        move.w  FORM_COUNT(a2),d7
        lea     FORM_HEAD(a2),a4
        bra     .next
.ctl:   movem.l d6-d7/a2-a4,-(sp)
        bsr     form_ctl
        movem.l (sp)+,d6-d7/a2-a4
        lea     CTL_SIZE(a4),a4
.next:  dbf     d7,.ctl
        move.w  FORM_COUNT(a2),d7               ; the popups open: their menus over all else
        lea     FORM_HEAD(a2),a4
        bra     .mnext
.menu:  cmp.b   #FK_POPUP,CTL_KIND(a4)
        bne     .mskip
        bsr     ctl_value
        swap    d0
        tst.w   d0
        beq     .mskip
        swap    d0
        move.l  d0,d5
        movem.l d7/a2-a4,-(sp)
        bsr     form_menu
        movem.l (sp)+,d7/a2-a4
.mskip: lea     CTL_SIZE(a4),a4
.mnext: dbf     d7,.menu
        moveq   #0,d0
        rts
form_bad:
        moveq   #-1,d0
        rts

; Control A4 of form A2 drawn (A3 the values, D6 the field with the cursor)
form_ctl:
        bsr     form_value                      ; → D5
        lea     form_empty,a0                   ; its text: the value's, or the form's
        move.l  CTL_TEXT(a4),d0
        beq.s   .text
        lea     (a2,d0.l),a0
.text:  moveq   #0,d0
        move.b  CTL_KIND(a4),d0
        move.l  #FK_NUMBERS,d1                  ; (the others take their value as a text)
        btst    d0,d1
        bne     .kept
        tst.l   d5
        beq     .kept
        move.l  d5,a0
.kept:  movem.w CTL_X(a4),d1-d4
        cmp.b   #FK_LABEL,d0
        beq     .label
        cmp.b   #FK_BUTTON,d0
        bne.s   .notbutton
        moveq   #0,d5
        btst    #0,CTL_FLAGS(a4)
        beq.s   .plain
        moveq   #1,d5
.plain: bra     f_gui_button
.notbutton:
        cmp.b   #FK_CHECKBOX,d0
        beq     f_gui_checkbox
        cmp.b   #FK_SLIDER,d0
        beq     f_gui_slider
        cmp.b   #FK_STEPPER,d0
        beq     f_gui_stepper
        cmp.b   #FK_SEGMENTS,d0
        bne.s   .notseg
        bsr     form_parts                      ; → D3 each one's width
        bra     f_gui_segments
.notseg:
        cmp.b   #FK_FIELD,d0
        bne.s   .notfield
        moveq   #-1,d5                          ; the cursor after its letters, if it has it
        tst.w   CTL_ID(a4)
        beq.s   .nocursor
        cmp.w   CTL_ID(a4),d6
        bne.s   .nocursor
        moveq   #0,d5
        move.l  a0,a1
.letter:
        move.b  (a1)+,d0
        beq.s   .counted
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .letter
        addq.l  #1,d5
        bra.s   .letter
.counted:
        move.l  d6,d0                           ; (D1's upper word: before letter n − 1, 0 its end)
        swap    d0
        tst.w   d0
        beq.s   .nocursor
        subq.w  #1,d0
        and.l   #$FFFF,d0
        cmp.l   d5,d0
        bhs.s   .nocursor
        move.l  d0,d5
.nocursor:
        bra     f_gui_field
.notfield:
        cmp.b   #FK_RADIO,d0
        beq     form_radio
        cmp.b   #FK_LIST,d0
        beq     form_list
        cmp.b   #FK_PROGRESS,d0
        beq     f_gui_progress
        cmp.b   #FK_POPUP,d0
        bne     .notpopup
        move.w  d5,d0                           ; the one chosen ($FFFF none: nothing)
        ext.l   d0
        bpl     .chosen
        lea     form_empty,a0
        bra     f_gui_popup
.chosen:
        bsr     item_at
        bra     f_gui_popup
.notpopup:
        cmp.b   #FK_BOX,d0
        bne.s   .none
        moveq   #0,d5
        move.b  (sv_theme+TH_SHADE).w,d5
        bra     f_gfx_frame
.none:  rts
.label: moveq   #0,d5                           ; its style …
        btst    #0,CTL_FLAGS(a4)
        beq.s   .notbold
        moveq   #1,d5
.notbold:
        btst    #4,CTL_FLAGS(a4)
        beq.s   .notfixed
        or.w    #2,d5
.notfixed:
        movem.l d1-d5/a0,-(sp)                  ; … its width …
        move.l  d5,d1
        bsr     f_gfx_text_width
        movem.l (sp)+,d1-d5/a0
        btst    #2,CTL_FLAGS(a4)                ; … its place: at the left, the right or the middle
        beq.s   .notright
        add.w   d3,d1
        sub.w   d0,d1
        bra.s   .placed
.notright:
        btst    #3,CTL_FLAGS(a4)
        beq.s   .placed
        sub.w   d0,d3
        asr.w   #1,d3
        add.w   d3,d1
.placed:
        sub.w   #UI_FONT_H,d4                   ; in the middle of its height
        asr.w   #1,d4
        add.w   d4,d2
        moveq   #0,d3
        move.b  (sv_theme+TH_TEXT).w,d3
        btst    #1,CTL_FLAGS(a4)
        beq.s   .colour
        move.b  (sv_theme+TH_TEXTDIM).w,d3
.colour:
        move.l  d5,d4
        bra     f_gfx_text

; Control A4's value (A3 the values) → D5, 0 if it has none
form_value:
        bsr     ctl_value
        move.l  d0,d5
        rts

; Control A4's value (A3 the values, or 0) → D0, 0 if it has none; the rest kept
ctl_value:
        move.l  d1,-(sp)
        moveq   #0,d0
        cmp.w   #0,a3
        beq     .none
        moveq   #0,d1
        move.w  CTL_ID(a4),d1
        beq     .none
        subq.l  #1,d1
        lsl.l   #2,d1
        move.l  (a3,d1.l),d0
.none:  move.l  (sp)+,d1
        rts

; Control A4's text (form A2) → A0: its items, for segments, options, a list or a popup
ctl_text:
        move.l  d0,-(sp)
        lea     form_empty,a0
        move.l  CTL_TEXT(a4),d0
        beq     .none
        lea     (a2,d0.l),a0
.none:  move.l  (sp)+,d0
        rts

; The items at A0 (each ending with 0, an empty one after the last) → D0, how many (A0 kept)
item_count:
        move.l  a0,-(sp)
        moveq   #0,d0
.count: tst.b   (a0)
        beq     .done
        addq.l  #1,d0
.skip:  tst.b   (a0)+
        bne     .skip
        bra     .count
.done:  move.l  (sp)+,a0
        rts

; The items at A0, D0 = which (from 0) → A0 at it (past the last: at the empty one)
item_at:
        move.l  d0,-(sp)
        bra     .next
.item:  tst.b   (a0)
        beq     .done
.skip:  tst.b   (a0)+
        bne     .skip
.next:  subq.l  #1,d0
        bpl     .item
.done:  move.l  (sp)+,d0
        rts

; Options A4 at D1–D4 (their texts A0, the one chosen D5): one under another, each H / their count
form_radio:
        move.l  d5,d7
        bsr     item_count
        move.l  d0,d6
        beq     .done
        moveq   #0,d5                           ; each one's height
        move.w  d4,d5
        divu.w  d6,d5
        and.l   #$FFFF,d5
        moveq   #0,d0                           ; this one
.one:   movem.l d0-d7/a0,-(sp)
        move.w  d5,d3                           ; its button in the middle of its row
        sub.w   #12,d3
        asr.w   #1,d3
        add.w   d3,d2
        mulu.w  d0,d5
        add.w   d5,d2
        moveq   #0,d5
        cmp.w   d7,d0
        bne     .plain
        moveq   #1,d5
.plain: bsr     f_gui_radio
        movem.l (sp)+,d0-d7/a0
.skip:  tst.b   (a0)+
        bne     .skip
        addq.l  #1,d0
        cmp.l   d6,d0
        blo     .one
.done:  rts

; List A4 (A3 the values) with D0 items → D0 = the first shown (as far as it can go), D1 = the
; rows shown whole; the rest kept
list_view:
        movem.l d2-d3,-(sp)
        move.l  d0,d3
        moveq   #0,d1
        move.w  CTL_H(a4),d1
        subq.l  #2,d1
        bpl     .high
        moveq   #0,d1
.high:  divu.w  #LIST_ROW_H,d1
        and.l   #$FFFF,d1
        bsr     ctl_value                       ; its upper word: the first shown
        swap    d0
        ext.l   d0
        move.l  d3,d2
        sub.l   d1,d2
        bpl     .most
        moveq   #0,d2
.most:  cmp.l   d2,d0
        ble     .low
        move.l  d2,d0
.low:   tst.l   d0
        bpl     .done
        moveq   #0,d0
.done:  movem.l (sp)+,d2-d3
        rts

; List A4 at D1–D4 (its items A0, its value D5: the one chosen in its low word, $FFFF none, the
; first shown in its upper; A3 the values, where the first shown is kept as far as it can go)
form_list:
        link    a6,#-20
        movem.w d1-d4,-8(a6)                    ; -8 x, -6 y, -4 w, -2 h
        move.l  d5,-12(a6)                      ; its value
        move.l  a0,-16(a6)                      ; its items
        move.w  d1,d0                           ; its edge and inside
        move.w  d2,d1
        move.w  d3,d2
        move.w  d4,d3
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
        bsr     g_clip_in                       ; (its rows cut to its inside)
        move.l  -16(a6),a0
        bsr     item_count
        move.l  d0,d6                           ; how many
        bsr     list_view                       ; → D0 the first shown, D1 those shown whole
        move.l  d1,d7
        move.l  d0,-20(a6)
        cmp.w   #0,a3                           ; (kept in its value)
        beq     .kept
        moveq   #0,d1
        move.w  CTL_ID(a4),d1
        beq     .kept
        subq.l  #1,d1
        lsl.l   #2,d1
        move.w  d0,(a3,d1.l)
.kept:  move.l  -20(a6),d0
        bsr     item_at                         ; → A0 the first shown
        move.l  d0,d5                           ; this one
        moveq   #0,d4                           ; the scroll bar's width, if there are more than fit
        cmp.l   d7,d6
        bls     .nobar
        moveq   #LIST_BAR,d4
.nobar: move.w  -6(a6),a5                       ; this row's top
        addq.w  #1,a5
.row:   tst.b   (a0)
        beq     .rows
        move.w  -6(a6),d0                       ; (below its inside: no more)
        add.w   -2(a6),d0
        subq.w  #1,d0
        cmp.w   a5,d0
        ble     .rows
        movem.l d4-d7/a0/a5,-(sp)
        moveq   #0,d1
        move.w  -8(a6),d1
        addq.w  #1,d1
        move.w  a5,d2
        move.w  -4(a6),d3
        subq.w  #2,d3
        sub.w   d4,d3
        moveq   #LIST_ROW_H,d4
        move.w  -10(a6),d0                      ; chosen?
        cmp.w   d0,d5
        seq     d5
        and.l   #1,d5
        bsr     f_gui_list_row
        movem.l (sp)+,d4-d7/a0/a5
.next:  tst.b   (a0)+
        bne     .next
        addq.l  #1,d5
        add.w   #LIST_ROW_H,a5
        bra     .row
.rows:  tst.w   d4                              ; the scroll bar: its track, and its thumb
        beq     .done
        move.w  -8(a6),d0
        add.w   -4(a6),d0
        sub.w   #1+LIST_BAR,d0
        move.w  -6(a6),d1
        addq.w  #1,d1
        moveq   #LIST_BAR,d2
        move.w  -2(a6),d3
        subq.w  #2,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        bsr     g_fill
        move.w  d3,d2                           ; the thumb: as tall as the part shown, at least 10
        mulu.w  d7,d2
        divu.w  d6,d2
        cmp.w   #10,d2
        bge     .tall
        moveq   #10,d2
.tall:  move.w  d3,d4                           ; its place: the first shown of as far as it goes
        sub.w   d2,d4
        mulu.w  -18(a6),d4
        move.w  d6,d5
        sub.w   d7,d5
        divu.w  d5,d4
        add.w   d4,d1
        move.w  d2,d3
        addq.w  #1,d0
        moveq   #LIST_BAR-2,d2
        moveq   #0,d4
        move.b  (sv_theme+TH_EDGE).w,d4
        bsr     g_fill
.done:  move.l  (sp)+,(sv_clipx1).w
        move.l  (sp)+,(sv_clipx0).w
        unlk    a6
        rts

; Popup A4's menu (form A2), D0 items → D1 x, D2 y, D3 width, D4 height: under it, or over it if
; the form has not room for it under it
menu_place:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        moveq   #0,d4
        move.w  CTL_X(a4),d1
        move.w  CTL_W(a4),d3
        move.w  d0,d4
        mulu.w  #LIST_ROW_H,d4
        addq.w  #2,d4
        move.w  CTL_Y(a4),d2
        add.w   CTL_H(a4),d2
        subq.w  #1,d2
        move.l  d2,-(sp)
        add.w   d4,d2                           ; (its bottom past the form's?)
        cmp.w   FORM_H(a2),d2
        movem.l (sp)+,d2                        ; (the flags kept)
        bls     .done
        move.w  CTL_Y(a4),d2
        sub.w   d4,d2
        addq.w  #1,d2
        bpl     .done
        moveq   #0,d2
.done:  rts

; Popup A4's menu (form A2, its value D5: the one chosen in its low word), over the rest
form_menu:
        bsr     ctl_text                        ; → A0 its items
        bsr     item_count
        move.l  d0,d6
        beq     .done
        bsr     menu_place                      ; → D1–D4
        move.l  d5,d7
        movem.l d1-d4,-(sp)
        move.w  d1,d0                           ; its edge and inside
        move.w  d2,d1
        move.w  d3,d2
        move.w  d4,d3
        moveq   #0,d4
        move.b  (sv_theme+TH_EDGE).w,d4
        bsr     g_frame
        movem.l (sp)+,d1-d4
        addq.w  #1,d1                           ; its rows
        addq.w  #1,d2
        subq.w  #2,d3
        moveq   #LIST_ROW_H,d4
        moveq   #0,d0
.row:   movem.l d0-d4/d6-d7/a0,-(sp)
        moveq   #0,d5
        cmp.w   d7,d0
        bne     .plain
        moveq   #1,d5
.plain: bsr     f_gui_list_row
        movem.l (sp)+,d0-d4/d6-d7/a0
.skip:  tst.b   (a0)+
        bne     .skip
        add.w   #LIST_ROW_H,d2
        addq.l  #1,d0
        cmp.l   d6,d0
        blo     .row
.done:  rts

; Segments A4, their labels A0 → D3 = each one's width (D0 kept), D7 = how many
form_parts:
        movem.l d0/a0,-(sp)
        moveq   #0,d7
.count: tst.b   (a0)
        beq.s   .counted
        addq.l  #1,d7
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .count
.counted:
        moveq   #0,d3
        move.w  CTL_W(a4),d3
        tst.l   d7
        beq.s   .done
        divu.w  d7,d3
        and.l   #$FFFF,d3
.done:  movem.l (sp)+,d0/a0
        rts

; 41 FormHit: A0 = a form, A1 = its values (for its lists and popups), D1, D2 = a point → D0 = the id
;   of the control there (the last of them, with an id; an open popup's menu first), 0 none; in its
;   upper word the part: which segment or option, the slider's value there (0–1000), a stepper's
;   side ($FFFF its <, 1 its >), a list's item (from 0; $FFFF none there; $8000 + the first to show
;   when on its scroll bar), a popup's item in its menu ($FFFF: the popup itself)
f_form_hit:
        cmp.l   #"NFRM",(a0)
        bne     form_bad
        move.l  a0,a2
        move.l  a1,a3
        move.w  d1,d5
        move.w  d2,d6
        cmp.w   #0,a3                           ; an open popup's menu first: it is over the rest
        beq     .controls
        moveq   #0,d7
        move.w  FORM_COUNT(a2),d7
        lea     FORM_HEAD(a2),a4
        bra     .mnext
.menu:  cmp.b   #FK_POPUP,CTL_KIND(a4)
        bne     .mskip
        tst.w   CTL_ID(a4)
        beq     .mskip
        bsr     ctl_value
        swap    d0
        tst.w   d0
        beq     .mskip
        bsr     ctl_text
        bsr     item_count
        move.l  d0,-(sp)
        bsr     menu_place                      ; → D1–D4
        movem.l d5-d6,-(sp)
        bsr     f_gui_hit
        move.w  d6,d1                           ; (in it: from its top)
        movem.l (sp)+,d5-d6
        move.l  (sp)+,d2
        tst.l   d0
        beq     .mskip
        moveq   #0,d0                           ; its item: (from its top − 1) / a row, within them
        subq.w  #1,d1
        bmi     .mfirst
        move.w  d1,d0
        divu.w  #LIST_ROW_H,d0
        and.l   #$FFFF,d0
.mfirst:
        cmp.l   d2,d0
        blo     .mitem
        move.l  d2,d0
        subq.l  #1,d0
.mitem: swap    d0
        move.w  CTL_ID(a4),d0
        rts
.mskip: lea     CTL_SIZE(a4),a4
.mnext: dbf     d7,.menu
.controls:
        moveq   #0,d7
        move.w  FORM_COUNT(a2),d7
        move.l  d7,d0
        mulu.w  #CTL_SIZE,d0
        lea     FORM_HEAD(a2,d0.l),a4           ; after the last: back from there
        bra.s   .next
.ctl:   lea     -CTL_SIZE(a4),a4
        tst.w   CTL_ID(a4)
        beq.s   .next
        movem.w CTL_X(a4),d1-d4
        movem.l d5-d6,-(sp)
        bsr     f_gui_hit
        movem.l (sp)+,d5-d6
        tst.l   d0
        bne.s   .hit
.next:  dbf     d7,.ctl
        moveq   #0,d0
        rts
.hit:   moveq   #0,d0                           ; (D1–D4: its place and size)
        cmp.b   #FK_STEPPER,CTL_KIND(a4)        ; a stepper: which side
        bne     .notstep
        move.w  #$FFFF,d0
        move.w  d5,d7
        sub.w   d1,d7
        add.w   d7,d7
        cmp.w   d3,d7
        blt     .part
        moveq   #1,d0
        bra     .part
.notstep:
        cmp.b   #FK_POPUP,CTL_KIND(a4)          ; a popup: itself
        bne     .notpop
        move.w  #$FFFF,d0
        bra     .part
.notpop:
        cmp.b   #FK_RADIO,CTL_KIND(a4)          ; options: which, each H / their count
        bne     .notradio
        bsr     ctl_text
        bsr     item_count
        move.l  d0,d7
        moveq   #0,d0
        tst.l   d7
        beq     .part
        move.w  d4,d3
        and.l   #$FFFF,d3
        divu.w  d7,d3
        tst.w   d3
        beq     .part
        move.w  d6,d0
        sub.w   d2,d0
        and.l   #$FFFF,d0
        divu.w  d3,d0
        and.l   #$FFFF,d0
        cmp.l   d7,d0
        blo     .part
        move.l  d7,d0
        subq.l  #1,d0
        bra     .part
.notradio:
        cmp.b   #FK_LIST,CTL_KIND(a4)
        bne     .notlist
        bsr     list_hit
        bra     .part
.notlist:
        cmp.b   #FK_SLIDER,CTL_KIND(a4)
        bne.s   .notslider
        move.w  d5,d0                           ; (x − its x − 5) × 1000 / (width − 10)
        sub.w   d1,d0
        subq.w  #5,d0
        bpl.s   .low
        moveq   #0,d0
.low:   sub.w   #10,d3
        ble.s   .part
        mulu.w  #1000,d0
        divu.w  d3,d0
        and.l   #$FFFF,d0
        cmp.l   #1000,d0
        bls.s   .part
        move.l  #1000,d0
        bra.s   .part
.notslider:
        cmp.b   #FK_SEGMENTS,CTL_KIND(a4)
        bne.s   .part
        move.l  CTL_TEXT(a4),d0
        beq.s   .part
        lea     (a2,d0.l),a0
        bsr     form_parts                      ; → D3
        moveq   #0,d0
        tst.w   d3
        beq.s   .part
        move.w  d5,d0
        sub.w   d1,d0
        divu.w  d3,d0
        and.l   #$FFFF,d0
.part:  swap    d0
        move.w  CTL_ID(a4),d0
        rts

; List A4 (A3 the values, A2 the form) at D1–D4, pressed at D5, D6 → D0 = the part: its item there,
; $FFFF none, or on its scroll bar $8000 + the first to show
list_hit:
        movem.l d1-d7,-(sp)
        bsr     ctl_text
        bsr     item_count
        move.l  d0,d7                           ; how many
        bsr     list_view                       ; → D0 the first shown, D1 those shown whole
        move.l  d1,a1
        movem.l (sp),d1-d4                      ; (its place again)
        cmp.l   a1,d7                           ; on its scroll bar?
        bls     .rows
        move.w  d1,a0
        add.w   d3,a0
        sub.w   #1+LIST_BAR,a0
        cmp.w   a0,d5
        blt     .rows
        move.l  d7,d0                           ; as far as it goes, + 1, over its height
        sub.l   a1,d0
        move.l  d0,a0
        addq.l  #1,d0
        move.w  d6,d5
        sub.w   d2,d5
        subq.w  #1,d5
        bpl     .in
        moveq   #0,d5
.in:    mulu.w  d5,d0
        subq.w  #2,d4
        ble     .first
        divu.w  d4,d0
        and.l   #$FFFF,d0
        cmp.l   a0,d0
        bls     .bar
        move.l  a0,d0
        bra     .bar
.first: moveq   #0,d0
.bar:   or.w    #$8000,d0
        bra     .done
.rows:  move.w  d6,d5                           ; its item: (from its top − 1) / a row, + the first
        sub.w   d2,d5
        subq.w  #1,d5
        bpl     .row
        moveq   #0,d5
.row:   and.l   #$FFFF,d5
        divu.w  #LIST_ROW_H,d5
        and.l   #$FFFF,d5
        add.l   d5,d0
        cmp.l   d7,d0
        blo     .done
        move.w  #$FFFF,d0
.done:  and.l   #$FFFF,d0
        movem.l (sp)+,d1-d7
        rts

; 53 FormText: A0 = a form, D1 = an id, A1 = a text in place of its control's (segments', options',
;   a list's or a popup's items one after another, each ending with 0, an empty one after the last)
;   → D0 = 0, or −1 if the form has no control with that id. The text is not copied: it stays where
;   it is, and is read where it is each time the form is drawn
f_form_text:
        move.l  a1,-(sp)
        bsr     f_form_find
        move.l  (sp)+,a1
        tst.l   d0
        beq     .none
        move.l  d0,a2
        move.l  a1,d0
        beq     .put
        sub.l   a0,d0
.put:   move.l  d0,CTL_TEXT(a2)
        moveq   #0,d0
        rts
.none:  moveq   #-1,d0
        rts

; 42 FormFind: A0 = a form, D1 = an id → D0 = its control (its record, CTL_…), or 0
f_form_find:
        cmp.l   #"NFRM",(a0)
        bne.s   .none
        moveq   #0,d7
        move.w  FORM_COUNT(a0),d7
        lea     FORM_HEAD(a0),a1
        bra.s   .next
.ctl:   cmp.w   CTL_ID(a1),d1
        beq.s   .found
        lea     CTL_SIZE(a1),a1
.next:  dbf     d7,.ctl
.none:  moveq   #0,d0
        rts
.found: move.l  a1,d0
        rts

form_empty:
        dc.b    0
        even

; ── Drawing (as NovaOS's) ───────────────────────────────────────────────────

; A box: D0, D1, D2 × D3, its edge the theme's, its face D4, the window's colour at its corners; raised if
; the controls are (GuiShape) and its face is a button's
g_box:
        bsr.s   g_box_flat
        cmp.w   #2,(sv_guishape).w
        bne.s   .flat
        cmp.b   (sv_theme+TH_BUTTON).w,d4
        bne.s   .flat
        cmp.w   #8,d2
        blt.s   .flat
        cmp.w   #8,d3
        blt.s   .flat
        movem.l d0-d6,-(sp)
        addq.w  #1,d0                           ; inside the edge: the dark all round …
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #0,d4
        move.b  (sv_guidark).w,d4
        bsr     g_frame
        move.b  (sv_guilight).w,d4              ; … and the light over its top and left
        subq.w  #1,d2
        subq.w  #1,d3
        move.w  d3,d5
        moveq   #1,d3
        bsr     g_fill
        move.w  d5,d3
        moveq   #1,d2
        bsr     g_fill
        movem.l (sp)+,d0-d6
.flat:  rts

; The same, never raised
g_box_flat:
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

; The text A0 in the middle of D0, D1, D2 × D3, in colour D5. With a look's own font (GuiFont), a
; text too wide for its place there is drawn in the ROM's letters, which are narrower: a label is
; not to run into what is beside it (an app laid out for the ROM's letters, in a look with wider)
g_centre:
        movem.l d0-d5,-(sp)
        move.l  (sv_guifont).w,-(sp)
        move.w  d0,d4
        move.w  d3,-(sp)
        moveq   #0,d3
        bsr     g_text_width
        addq.w  #4,d0                           ; (two pixels of air each side)
        cmp.w   d2,d0
        ble.s   .fits
        tst.l   (sv_guifont).w
        beq.s   .fits
        clr.l   (sv_guifont).w
        bsr     g_text_width
        addq.w  #4,d0
.fits:  subq.w  #4,d0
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
        move.l  (sp)+,(sv_guifont).w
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
        movem.l d0-d6/a0-a1,-(sp)
        move.w  d0,d5
        add.w   d2,d5                           ; the right edge
        cmp.w   (sv_clipx0).w,d0
        bge.s   .cl
        move.w  (sv_clipx0).w,d0
.cl:     cmp.w   (sv_clipx1).w,d5
        ble.s   .cr
        move.w  (sv_clipx1).w,d5
.cr:     sub.w   d0,d5                           ; the width
        ble     .done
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
        move.w  d5,d1                           ; the longs left after the rounds of eight: jumped
        lsr.w   #2,d1                           ; into the eight that far from their end
        and.w   #7,d1
        neg.w   d1
        add.w   d1,d1
        lea     .tail(pc,d1.w),a1
.row:   move.w  d5,d3                           ; eight longs at a time, then the longs and bytes left
        lsr.w   #5,d3
        bra.s   .go8
.lng8:  move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
.go8:   dbf     d3,.lng8
        jmp     (a1)
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
        move.l  d4,(a0)+
.tail:  move.w  d5,d3
        and.w   #3,d3
        bra.s   .bgo
.byt:   move.b  d4,(a0)+
.bgo:   dbf     d3,.byt
        add.l   d2,a0
        dbf     d6,.row
.done:  movem.l (sp)+,d0-d6/a0-a1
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
        tst.l   (sv_guifont).w                  ; the GUI's own font (GuiFont): FontText draws it
        beq.s   .rom
        btst    #1,d3                           ; (code: the ROM's, all as wide)
        bne.s   .rom
        movem.l d1-d4/a1-a2,-(sp)
        move.l  (sv_guifont).w,a1
        move.w  d3,d4                           ; bold, and stand-ins for what it lacks
        and.w   #1,d4                           ; (STYLE_BOLD)
        or.w    #FNT_STANDIN,d4
        move.w  d2,d3
        move.w  d1,d2
        move.w  #UI_FONT_H,d1                   ; (lower ones in the middle of the cell)
        sub.w   FNT_H(a1),d1
        asr.w   #1,d1
        add.w   d1,d2
        move.w  d0,d1
        bsr     f_font_text
        movem.l (sp)+,d1-d4/a1-a2
        rts
.rom:   movem.l d1-d7/a0-a3,-(sp)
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
        moveq   #0,d0
.char:  bsr     g_next_width
        tst.l   d4
        bmi.s   .done
        add.w   d5,d0
        bra.s   .char
.done:  movem.l (sp)+,d4-d5/a0/a2
        rts

; A0 = UTF-8 text, D3 its kind (as g_text's) → D4 = −1 at its end, D5 = how far its next letter moves
; the pen, with the GUI's font or the uifont; A0 moves on
g_next_width:
        tst.l   (sv_guifont).w
        beq.s   .rom
        btst    #1,d3
        bne.s   .rom
        movem.l d0/a1-a2/a4,-(sp)
        bsr     g_utf8
        tst.l   d4
        bmi.s   .end
        move.l  (sv_guifont).w,a2
        bsr     g_ellipsis                      ; … the font lacks: three full stops wide
        seq     d0
        ext.w   d0
        beq.s   .stand
        moveq   #'.',d4
        bra.s   .look
.stand: bsr     g_stand_in
.look:  bsr     fnt_letter
        moveq   #0,d4
        tst.l   d5
        bpl.s   .has
        moveq   #0,d5                           ; (no such letter, nor ?: nothing, as FontText)
        bra.s   .end
.has:   move.w  d3,a4
        move.w  d0,-(sp)
        bsr     fnt_advance
        move.w  d0,d5
        tst.w   (sp)+
        beq.s   .end
        add.w   d0,d5
        add.w   d0,d5
.end:   movem.l (sp)+,d0/a1-a2/a4
        rts
.rom:   bsr     g_next_glyph
        tst.l   d4
        bmi.s   .done
        move.l  a2,-(sp)
        lea     uifont,a2
        moveq   #0,d5
        move.b  (a2,d4.w),d5
        move.l  (sp)+,a2
        bsr     g_advance
.done:  rts

; 66 GuiFont: A0 = a font (.n68f) at most UI_FONT_H rows high, or 0: the ROM's (NovaOS's). The text of
;   the controls, GfxText and GfxTextWidth are its letters from now on (code's, all as wide, the ROM's
;   still) → D0 = 0, −1 if it is no such font. A program started has the ROM's
f_gui_font:
        move.l  a0,d0
        beq.s   .set
        cmp.l   #'N68F',(a0)
        bne.s   .not
        move.w  FNT_H(a0),d0
        beq.s   .not
        cmp.w   #UI_FONT_H,d0
        bhi.s   .not
        move.w  FNT_RB(a0),d0
        beq.s   .not
        cmp.w   #2,d0
        bhi.s   .not
.set:   move.l  a0,(sv_guifont).w
        moveq   #0,d0
        rts
.not:   moveq   #-1,d0
        rts

; 69 GuiShape: the controls' boxes from now on: D1 = 0 with round corners, 1 with square ones, 2 square and
;   raised: inside the edge of what has a button's face a light line at the top and the left, colour D2,
;   and a dark one at the foot and the right, D3; any other D1: as they are → D0 = the shape there was.
;   A program started has round ones
f_gui_shape:
        moveq   #0,d0
        move.w  (sv_guishape).w,d0
        cmp.l   #2,d1
        bhi.s   .done
        move.w  d1,(sv_guishape).w
        move.b  d2,(sv_guilight).w
        move.b  d3,(sv_guidark).w
.done:  rts

; A2 = a font, D4 = a code point → Z set if it is an ellipsis the font has no letter for (but a full stop)
g_ellipsis:
        cmp.l   #$2026,d4
        bne.s   .not
        movem.l d0/d4,-(sp)
        bsr     fnt_index
        bpl.s   .has                            ; (its own)
        moveq   #'.',d4
        bsr     fnt_index
        bmi.s   .has                            ; (nor a full stop: as it was)
        movem.l (sp)+,d0/d4
        cmp.w   d0,d0
        rts
.has:   movem.l (sp)+,d0/d4
        cmp.l   #0,d4                           ; (not zero: Z clear)
.not:   rts

; A2 = a font, D4 = a code point it may lack → D4 = the one to draw for it: the nearest it has, as the
; uifont's (– as -, … as .), else as it was (its ? is drawn)
g_stand_in:
        movem.l d0/d5/a1,-(sp)
        bsr.s   fnt_index
        bpl.s   .done
        cmp.l   #$10000,d4
        bhs.s   .done
        lea     g_unicode,a1
.find:  move.w  (a1)+,d5
        beq.s   .done
        cmp.w   d4,d5
        beq.s   .found
        addq.l  #2,a1
        bra.s   .find
.found: move.w  (a1),d5                         ; the uifont's glyph
        cmp.w   #95,d5
        bhs.s   .own
        add.w   #32,d5                          ; (an ASCII one)
        bra.s   .use
.own:   sub.w   #95,d5                          ; (one of its own: its letter)
        add.w   d5,d5
        lea     g_own_letters,a1
        move.w  (a1,d5.w),d5
.use:   moveq   #0,d4
        move.w  d5,d4
.done:  movem.l (sp)+,d0/d5/a1
        rts
g_own_letters:
        dc.w    $E4,$E5,$F6,$C4,$C5,$D6,$E9,$FC,'.',$D6,'o'     ; (… ; Ø and ° as near as a font may have)

; A2 = a font, D4 = a code point → D0 = its letter's index, −1 (N set) if the font has no such letter
fnt_index:
        move.l  d1,-(sp)
        move.l  d4,d0
        moveq   #0,d1
        move.w  FNT_FIRST(a2),d1
        sub.l   d1,d0
        bmi.s   .none
        move.w  FNT_COUNT(a2),d1
        cmp.l   d1,d0
        bhs.s   .none
        tst.w   FNT_FIXED(a2)
        bne.s   .has
        tst.b   FNT_WIDTHS(a2,d0.w)
        bne.s   .has
.none:  moveq   #-1,d0
.has:   move.l  (sp)+,d1
        tst.l   d0
        rts

; A0 = UTF-8 text → D4 = its next character's code point, −1 at its end; A0 moves on (a stray later
; byte is passed over)
g_utf8:
        move.l  d5,-(sp)
.again: moveq   #0,d4
        move.b  (a0)+,d4
        beq     .end
        cmp.w   #$80,d4
        blo     .done
        cmp.w   #$C0,d4
        blo.s   .again                          ; a stray later byte
        cmp.w   #$E0,d4
        bhs.s   .three
        and.w   #$1F,d4                         ; two bytes
        bsr.s   .later
        bra.s   .done
.three: cmp.w   #$F0,d4
        bhs.s   .four
        and.w   #$0F,d4
        bsr.s   .later
        bsr.s   .later
        bra.s   .done
.four:  and.w   #$07,d4
        bsr.s   .later
        bsr.s   .later
        bsr.s   .later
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
.end:   moveq   #-1,d4
.done:  move.l  (sp)+,d5
        rts

; A0 = UTF-8 text → D4 = its next letter's glyph (0 – FONT_GLYPHS − 1), −1 at its end; A0 moves on.
; Letters the uifont does not have are ?, or the nearest it has (– is -, ” is ")
g_next_glyph:
        movem.l d5/a1,-(sp)
        bsr     g_utf8
        tst.l   d4
        bmi.s   .done
        cmp.l   #$80,d4
        blo.s   .ascii
        cmp.l   #$10000,d4
        bhs.s   .unknown
        cmp.w   #$2026,d4                       ; … : the uifont's own, three dots (g_unicode has
        bne.s   .map                            ; a point for it: a program's font's stand-in)
        moveq   #103,d4
        bra.s   .done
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
.done:  movem.l (sp)+,d5/a1
        rts

; ── A program's own fonts (.n68f, the editor's Font Editor makes them) ─────────────────────────────
;
;  0 L "N68F"   4 W height   6 W bytes a row (1, 2)   8 W the first letter's code   10 W how many
; 12 W every letter's width (0: each its own)   14 W pixels between letters   16 the widths (B each, 0:
; not in the font), even; then each letter's rows, bit 7 of a row's first byte the leftmost pixel

FNT_H           equ     4
FNT_RB          equ     6
FNT_FIRST       equ     8
FNT_COUNT       equ     10
FNT_FIXED       equ     12
FNT_SPACE       equ     14
FNT_WIDTHS      equ     16
FNT_STANDIN     equ     $100                    ; (a style's bit for g_text: a letter the font lacks as the uifont has it)

; 62 FontText: A0 = UTF-8 text, A1 = a font, D1 = x, D2 = y (its letters' top), D3 = colour, D4 = style
;   (bit 0 bold) → D0 = x after it. On the canvas, cut to its clip; a letter the font lacks as its ?
f_font_text:
        movem.l d1-d7/a0-a4,-(sp)
        move.l  a1,a2
        move.w  d1,d7                           ; the pen
        move.w  d2,d6                           ; the letters' top
        move.w  d4,a4                           ; the style
        sub.l   a3,a3                           ; (full stops still to draw, of an ellipsis)
.letter:
        move.w  a3,d0
        beq.s   .read
        subq.w  #1,a3
        moveq   #'.',d4
        bra.s   .as
.read:  bsr     g_utf8
        tst.l   d4
        bmi     .done
        move.w  a4,d0
        btst    #8,d0                           ; (FNT_STANDIN)
        beq.s   .as
        bsr     g_ellipsis                      ; … the font lacks: three of its full stops
        bne.s   .stand
        moveq   #'.',d4
        addq.w  #2,a3
        bra.s   .as
.stand: bsr     g_stand_in
.as:    bsr     fnt_letter                      ; → A1 its rows, D5 its width
        tst.l   d5
        bmi.s   .letter
        moveq   #0,d2                           ; the row
.row:   moveq   #0,d4
        move.b  (a1)+,d4
        lsl.w   #8,d4
        cmp.w   #2,FNT_RB(a2)
        bne.s   .bits
        move.b  (a1)+,d4
.bits:  move.w  d7,d0
        move.w  d5,d1                           ; (its columns)
.col:   subq.w  #1,d1
        bmi.s   .rowdone
        add.w   d4,d4
        bcc.s   .next
        movem.l d0-d1,-(sp)
        move.w  d6,d1
        add.w   d2,d1
        bsr.s   fnt_dot
        move.w  a4,-(sp)
        btst    #0,1(sp)                        ; bold: the pixel beside it too
        addq.l  #2,sp
        beq.s   .thin
        addq.w  #1,d0
        bsr.s   fnt_dot
.thin:  movem.l (sp)+,d0-d1
.next:  addq.w  #1,d0
        bra.s   .col
.rowdone:
        addq.w  #1,d2
        cmp.w   FNT_H(a2),d2
        blo.s   .row
        bsr.s   fnt_advance
        add.w   d0,d7
        bra     .letter
.done:  move.w  d7,d0
        ext.l   d0
        movem.l (sp)+,d1-d7/a0-a4
        rts

; A pixel at D0, D1 in colour D3, on the canvas if in its clip
fnt_dot:
        cmp.w   (sv_clipx0).w,d0
        blt.s   .out
        cmp.w   (sv_clipx1).w,d0
        bge.s   .out
        cmp.w   (sv_clipy0).w,d1
        blt.s   .out
        cmp.w   (sv_clipy1).w,d1
        bge.s   .out
        movem.l d1/a0,-(sp)
        move.l  (sv_cvbuf).w,a0
        mulu.w  (sv_cvstride).w,d1
        add.l   d1,a0
        move.b  d3,(a0,d0.w)
        movem.l (sp)+,d1/a0
.out:   rts

; D5 = a letter's width, A2 = its font, A4 = the style → D0 = how far it moves the pen
fnt_advance:
        move.w  FNT_FIXED(a2),d0
        bne.s   .bold
        move.w  d5,d0
        add.w   FNT_SPACE(a2),d0
.bold:  move.l  d1,-(sp)
        move.w  a4,d1
        btst    #0,d1
        beq.s   .done
        addq.w  #1,d0
.done:  move.l  (sp)+,d1
        rts

; A2 = a font, D4 = a code point → A1 = its letter's rows, D5 = its width; its ? if it has no such letter,
; D5 = −1 if it has no ? either
fnt_letter:
        movem.l d0-d2,-(sp)
        moveq   #1,d2                           ; (once more, as ?)
.try:   move.l  d4,d0
        moveq   #0,d1
        move.w  FNT_FIRST(a2),d1
        sub.l   d1,d0                           ; its index
        bmi.s   .none
        move.w  FNT_COUNT(a2),d1
        cmp.l   d1,d0
        bhs.s   .none
        moveq   #0,d5
        move.w  FNT_FIXED(a2),d5
        bne.s   .has
        move.b  FNT_WIDTHS(a2,d0.w),d5
        beq.s   .none
.has:   addq.w  #1,d1                           ; its rows: after the widths (even), so many a letter
        and.w   #$FFFE,d1
        add.w   #FNT_WIDTHS,d1
        lea     (a2,d1.w),a1
        mulu.w  FNT_H(a2),d0
        mulu.w  FNT_RB(a2),d0
        add.l   d0,a1
        movem.l (sp)+,d0-d2
        rts
.none:  moveq   #'?',d4
        dbf     d2,.try
        moveq   #-1,d5
        movem.l (sp)+,d0-d2
        rts

; 63 FontTextWidth: A0 = UTF-8 text, A1 = a font, D1 = style → D0 = its width, as FontText draws it
f_font_text_width:
        movem.l d1-d7/a0-a4,-(sp)
        move.l  a1,a2
        moveq   #0,d7
        move.w  d1,a4
.letter:
        bsr     g_utf8
        tst.l   d4
        bmi.s   .done
        bsr     fnt_letter
        tst.l   d5
        bmi.s   .letter
        bsr     fnt_advance
        add.w   d0,d7
        bra.s   .letter
.done:  move.l  d7,d0
        movem.l (sp)+,d1-d7/a0-a4
        rts

; Unicode code points → glyphs: the uifont's own letters, and stand-ins from ASCII
g_unicode:
        dc.w    $00E4,95,$00E5,96,$00F6,97,$00C4,98,$00C5,99,$00D6,100,$00E9,101,$00FC,102
        dc.w    $2013,'-'-32,$2014,'-'-32,$2212,'-'-32,$2018,39-32,$2019,39-32,$201C,'"'-32
        dc.w    $201D,'"'-32,$2026,'.'-32,$00D7,'x'-32,$2192,'>'-32,$2190,'<'-32,$00B7,'.'-32
        dc.w    $00A0,0,$2022,'*'-32,$00B0,105,$2264,'<'-32,$2265,'>'-32,$00E8,'e'-32
        dc.w    $00F8,97,$00E6,'a'-32,$00D8,104
        dc.w    0

; The same, the g_corners_go in colour D4 (a button on a window)
g_corners:
        tst.w   (sv_guishape).w                 ; (square: as they are)
        beq.s   .round
        rts
.round: movem.l d0-d7/a0-a1,-(sp)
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
