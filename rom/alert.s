; Nova 68 – system ROM: an alert (a message box), as NovaOS draws its own: a message, wrapped to
; its width, a title, an icon and up to four buttons, the first the default (at the right). The
; program waits until one is pressed (a click, Return for the default, Esc for the last) and
; gets its number. A program's alert is drawn on the canvas, in its middle, and what was under it
; put back; NovaOS shows them in a window of its own (AlertHook), drawn by AlertDraw.

AL_REC          equ     $00050000               ; the layout (in RAM the ROM does not otherwise use)
AL_SAVE         equ     $00052000               ; what was under a program's alert
AL_SAVE_MAX     equ     $00040000               ; (256 KB: a box up to 640 × 400)
AL_W            equ     0                       ; W  the box's width
AL_H            equ     2                       ; W  its height
AL_ICON         equ     4                       ; W  its icon: 0 none, 1 information, 2 warning, 3 question, 4 error
AL_COUNT        equ     6                       ; W  its buttons, 1–4
AL_LINES        equ     8                       ; W  its message's lines
AL_TEXTX        equ     10                      ; W  where its title and message start
AL_TITLE        equ     12                      ; L  its title (0 none)
AL_BTN          equ     16                      ; 4 × x, y, w, h (words): each button in the box, the first the default
AL_LABEL        equ     48                      ; 4 × L: their labels
AL_LINE         equ     64                      ; 16 × L: the message's lines
AL_YELLOWC      equ     128                     ; B  the warning's colour …
AL_REDC         equ     129                     ; B  … and the error's
AL_PLAIN        equ     130                     ; B  drawn without its edge (in a window of its own)
AL_TEXT         equ     136                     ; the lines and the labels, each ending with 0
AL_TEXT_END     equ     $1C00
AL_MAXLINES     equ     16
AL_MAXBTN       equ     4

AL_PAD          equ     16                      ; round its contents
AL_ICON_ROOM    equ     48                      ; the icon's (32) and the room after it
AL_LINE_H       equ     14
AL_BTN_H        equ     22
AL_BTN_MIN      equ     72
AL_BTN_GAP      equ     10
AL_MIN_W        equ     260
AL_MAX_TEXT     equ     420                     ; a line of the message at most this wide

AK_RETURN       equ     $28                     ; (nova68.i's KEY_RETURN, KEY_ESC, KEY_ENTER)
AK_ESC          equ     $29
AK_ENTER        equ     $58
AL_RED          equ     19                      ; NovaOS's palette: red, yellow
AL_YELLOW       equ     36
AL_ROM_RED      equ     COL_RED                 ; the ROM's: red, yellow
AL_ROM_YELLOW   equ     7

; 46 Alert: A0 = the message (UTF-8; a line feed starts a new line, a long line is wrapped), A1 =
;   the buttons ("Save|Don't Save|Cancel": | between them; 0 or "" is OK), A2 = a title or 0, D1 =
;   the icon (0 none, 1 information, 2 warning, 3 question, 4 error) → D0 = the button pressed
;   (1 the first, the default)
f_alert:
        bsr     al_layout
        move.l  (sv_alerthook).w,d0             ; NovaOS shows it, in a window of its own
        beq   .rom
        move.l  d0,a1
        lea     AL_REC,a0
        jmp     (a1)
.rom:   movem.l (sv_clipx0).w,a4-a5             ; (the clip, as it was: four words)
        lea     AL_REC,a3
        move.l  (sv_theme).w,-(sp)              ; (the theme, as it was)
        move.l  (sv_theme+4).w,-(sp)
        bsr     al_rom_theme
        move.w  (sv_cvw).w,d4                   ; in the middle of the canvas
        sub.w   AL_W(a3),d4
        asr.w   #1,d4
        bpl   .inx
        moveq   #0,d4
.inx:   move.w  (sv_cvh).w,d5
        sub.w   AL_H(a3),d5
        asr.w   #1,d5
        bpl   .iny
        moveq   #0,d5
.iny:
        clr.w   (sv_clipx0).w                   ; drawn on all of it
        clr.w   (sv_clipy0).w
        move.w  (sv_cvw).w,(sv_clipx1).w
        move.w  (sv_cvh).w,(sv_clipy1).w
        moveq   #0,d0                           ; what was under it kept
        bsr     al_under
        move.w  d4,d1
        move.w  d5,d2
        moveq   #0,d3
        bsr     al_draw
.drain: tst.l   INP+INP_KEY                     ; (keys pressed before it: not its answer)
        bne   .drain
        moveq   #0,d7                           ; the button held down (0 none)
        moveq   #1,d6                           ; the mouse's button must be let go first
.wait:  bsr     wait_vbl
.key:   move.l  INP+INP_KEY,d0
        beq   .mouse
        bpl   .key                            ; (let go: no matter)
        and.l   #$FFFF,d0
        moveq   #1,d1
        cmp.w   #AK_RETURN,d0
        beq   .answer
        cmp.w   #AK_ENTER,d0
        beq   .answer
        move.w  AL_COUNT(a3),d1
        cmp.w   #AK_ESC,d0
        beq   .answer
        bra   .key
.mouse: move.w  INP+INP_MOUSE_X,d1
        sub.w   d4,d1
        move.w  INP+INP_MOUSE_Y,d2
        sub.w   d5,d2
        btst    #0,INP+INP_MOUSE_BTN+1
        beq   .up
        tst.w   d6
        bne   .wait                           ; (held: the press was before)
        moveq   #1,d6
        bsr     al_hit
        move.w  d0,d7
        beq   .wait
        move.w  d4,d1                           ; it, pressed
        move.w  d5,d2
        move.w  d7,d3
        bsr     al_draw
        bra   .wait
.up:    tst.w   d6
        beq   .wait
        moveq   #0,d6
        tst.w   d7
        beq   .wait
        bsr     al_hit                          ; let go over it: its answer
        cmp.w   d7,d0
        beq   .chose
        moveq   #0,d7                           ; (elsewhere: not pressed after all)
        move.w  d4,d1
        move.w  d5,d2
        moveq   #0,d3
        bsr     al_draw
        bra   .wait
.chose: move.w  d7,d1
.answer:
        moveq   #1,d0                           ; what was under it, back, the clip and the theme as they were
        bsr     al_under
        movem.l a4-a5,(sv_clipx0).w
        move.l  (sp)+,(sv_theme+4).w
        move.l  (sp)+,(sv_theme).w
        moveq   #0,d0
        move.w  d1,d0
        rts

; A program that did not give its own theme has the ROM's palette, not NovaOS's: its alert in the
; ROM's colours (a white box, grey edges, the default on blue)
al_rom_theme:
        move.l  (sv_theme).w,d0
        cmp.l   default_theme,d0
        bne.s   .own
        move.l  (sv_theme+4).w,d0
        cmp.l   default_theme+4,d0
        bne.s   .own
        move.l  rom_theme,(sv_theme).w
        move.l  rom_theme+4,(sv_theme+4).w
        move.b  #AL_ROM_YELLOW,AL_YELLOWC(a3)
        move.b  #AL_ROM_RED,AL_REDC(a3)
.own:   rts

; TH_TEXT, TH_TEXTDIM, TH_ACCENT, TH_ONACCENT, TH_BUTTON, TH_EDGE, TH_WINDOW, TH_SHADE in the ROM's palette
rom_theme:
        dc.b    COL_BLACK,13,2,COL_WHITE,COL_WHITE,13,COL_WHITE,COL_LIGHTGRAY

; What is under a program's alert (A3) at D4, D5: kept (D0 = 0), or put back (1)
al_under:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d0,d7
        move.w  AL_W(a3),d2
        move.w  AL_H(a3),d3
        move.w  d2,d1
        mulu.w  d3,d1
        cmp.l   #AL_SAVE_MAX,d1
        bhi   .done                           ; (too large to keep: left as drawn)
        move.l  (sv_cvbuf).w,a0                 ; its first line in the canvas
        moveq   #0,d1
        move.w  (sv_cvstride).w,d1
        moveq   #0,d6
        move.w  d5,d6
        mulu.w  d1,d6
        add.l   d6,a0
        moveq   #0,d6
        move.w  d4,d6
        add.l   d6,a0
        lea     AL_SAVE,a1
        subq.w  #1,d3
.line:  move.w  d2,d6
        subq.w  #1,d6
        tst.w   d7
        bne   .back
.keep:  move.b  (a0,d6.w),(a1,d6.w)
        dbf     d6,.keep
        bra   .next
.back:  move.b  (a1,d6.w),(a0,d6.w)
        dbf     d6,.back
.next:  add.l   d1,a0
        add.w   d2,a1
        dbf     d3,.line
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; 47 AlertDraw: the last alert's box drawn at D1, D2 on the canvas, its button D3 pressed (0 none),
;   D4 = 1 without its edge
f_alert_draw:
        move.b  d4,AL_REC+AL_PLAIN
        bsr     al_draw
        moveq   #0,d0
        rts

; 48 AlertHit: D1, D2 = a point in the last alert's box → D0 = its button there (0 none)
f_alert_hit:
        bra     al_hit

; 49 AlertHook: A0 = the routine that shows alerts instead (NovaOS's), 0 the ROM again: it is called
;   with A0 = the layout (its size at AL_W and AL_H), and answers D0 = the button
f_alert_hook:
        move.l  a0,(sv_alerthook).w
        moveq   #0,d0
        rts

; 67 PrintAsk: Print's sheet, asked before a printout is sent. D1 = its pages (0: not known), D2 = the
;   page shown (0: none), A1 = 0, or six bytes for what is chosen: the first page, the last (0: to
;   the end) and the copies, words → D0 = 1 print it, 0 not (Cancel). NovaOS shows it (PrintHook),
;   sets the printer chosen (HOST_PRNPAPER) and, where A1 is 0, has the printer print the pages
;   and copies chosen of what is sent next (HOST_PRNPAGES). Without NovaOS nothing is asked: all of
;   it, once
f_print_ask:
        move.l  (sv_printhook).w,d0
        beq.s   .none
        move.l  d0,-(sp)                        ; (NovaOS's, the registers as they came)
        rts
.none:  move.l  a1,d0
        beq.s   .all
        move.w  #1,(a1)
        clr.w   2(a1)
        move.w  #1,4(a1)
.all:   moveq   #1,d0
        rts

; 68 PrintHook: A0 = the routine that shows Print's sheet (NovaOS's), 0 none: it is called with
;   PrintAsk's registers, and answers D0
f_print_hook:
        move.l  a0,(sv_printhook).w
        moveq   #0,d0
        rts

; ── Laying it out ───────────────────────────────────────────────────────────

; A0 = the message, A1 = the buttons, A2 = the title, D1 = the icon → AL_REC: what it is, wrapped
al_layout:
        movem.l d0-d7/a0-a5,-(sp)
        lea     AL_REC,a3
        moveq   #0,d0
        cmp.l   #4,d1
        bhi   .icon
        move.w  d1,d0
.icon:  move.w  d0,AL_ICON(a3)
        move.l  a2,AL_TITLE(a3)
        clr.b   AL_PLAIN(a3)
        move.b  #AL_YELLOW,AL_YELLOWC(a3)
        move.b  #AL_RED,AL_REDC(a3)
        clr.w   AL_COUNT(a3)
        clr.w   AL_LINES(a3)
        moveq   #AL_PAD,d0
        tst.w   AL_ICON(a3)
        beq   .textx
        add.w   #AL_ICON_ROOM,d0
.textx: move.w  d0,AL_TEXTX(a3)
        lea     AL_TEXT(a3),a4                  ; where the text goes
        lea     AL_TEXT_END(a3),a5
        ; the buttons: | between them, OK when there are none
        move.l  a1,d0
        beq   .ok
        tst.b   (a1)
        bne   .buttons
.ok:    lea     al_ok(pc),a1
.buttons:
        move.w  AL_COUNT(a3),d0
        lsl.w   #2,d0
        move.l  a4,AL_LABEL(a3,d0.w)
        addq.w  #1,AL_COUNT(a3)
.label: move.b  (a1)+,d0
        beq   .labelled
        cmp.b   #'|',d0
        beq   .bar
        cmp.l   a5,a4
        bhs   .label
        move.b  d0,(a4)+
        bra   .label
.bar:   clr.b   (a4)+
        cmp.w   #AL_MAXBTN,AL_COUNT(a3)
        blo   .buttons
.skip:  tst.b   (a1)+                           ; (more than four: the rest left out)
        bne   .skip
        bra   .labels
.labelled:
        clr.b   (a4)+
.labels:
        ; the message, wrapped: a line ends at a line feed, or before the word that would make it too wide
        move.w  (sv_cvw).w,d7                   ; as wide as a line may be
        sub.w   #2*AL_PAD+32,d7
        sub.w   AL_TEXTX(a3),d7
        cmp.w   #AL_MAX_TEXT,d7
        ble   .maxok
        move.w  #AL_MAX_TEXT,d7
.maxok: move.l  a4,a2                           ; the line's start
        sub.l   a1,a1                           ; its last space (0 none)
.char:  move.b  (a0)+,d0
        beq   .word
        cmp.b   #10,d0
        beq   .word
        cmp.b   #' ',d0
        beq   .word
        cmp.l   a5,a4
        bhs   .char
        move.b  d0,(a4)+
        bra   .char
.word:  clr.b   (a4)                            ; a word ended: does the line still fit?
        move.l  a0,-(sp)
        move.l  a2,a0
        moveq   #0,d3
        bsr     g_text_width
        move.l  (sp)+,a0
        cmp.w   d7,d0
        ble   .fits
        move.l  a1,d1
        beq   .fits                           ; (one word, too wide: as it is)
        clr.b   (a1)                            ; cut at its last space
        bsr   .emit
        lea     1(a1),a2
        sub.l   a1,a1
.fits:  move.b  -1(a0),d0
        cmp.b   #' ',d0
        bne   .end
        move.l  a4,a1                           ; a space: where it may be cut
        cmp.l   a5,a4
        bhs   .char
        move.b  d0,(a4)+
        bra   .char
.end:   clr.b   (a4)+                           ; a line feed, or the end: the line ends
        bsr   .emit
        move.l  a4,a2
        sub.l   a1,a1
        tst.b   d0
        bne   .char
        ; the box: wide enough for the widest line, the title and the buttons; high enough for them all
        moveq   #0,d6                           ; the widest line
        move.w  AL_LINES(a3),d5
        lea     AL_LINE(a3),a1
        bra   .measure_next
.measure:
        move.l  (a1)+,a0
        moveq   #0,d3
        bsr     g_text_width
        cmp.w   d6,d0
        ble   .measure_next
        move.w  d0,d6
.measure_next:
        dbf     d5,.measure
        move.l  AL_TITLE(a3),d0
        beq   .untitled
        move.l  d0,a0
        moveq   #1,d3
        bsr     g_text_width
        cmp.w   d6,d0
        ble   .untitled
        move.w  d0,d6
.untitled:
        add.w   AL_TEXTX(a3),d6
        add.w   #AL_PAD,d6
        moveq   #0,d5                           ; the buttons' row: each at least AL_BTN_MIN wide
        move.w  AL_COUNT(a3),d4
        subq.w  #1,d4
        lea     AL_LABEL(a3),a1
        lea     AL_BTN(a3),a2
.bw:    move.l  (a1)+,a0
        moveq   #0,d3
        bsr     g_text_width
        add.w   #24,d0
        cmp.w   #AL_BTN_MIN,d0
        bge   .bwide
        moveq   #AL_BTN_MIN,d0
.bwide: move.w  d0,4(a2)
        addq.l  #8,a2
        add.w   d0,d5
        add.w   #AL_BTN_GAP,d5
        dbf     d4,.bw
        add.w   #2*AL_PAD-AL_BTN_GAP,d5
        cmp.w   d5,d6
        bge   .w1
        move.w  d5,d6
.w1:    cmp.w   #AL_MIN_W,d6
        bge   .w2
        move.w  #AL_MIN_W,d6
.w2:    move.w  d6,AL_W(a3)
        moveq   #AL_PAD,d5                      ; its height: the title, the lines (at least the icon's)
        tst.l   AL_TITLE(a3)
        beq   .h1
        add.w   #AL_LINE_H+4,d5
.h1:    move.w  AL_LINES(a3),d0
        mulu.w  #AL_LINE_H,d0
        add.w   d0,d5
        tst.w   AL_ICON(a3)
        beq   .h2
        cmp.w   #AL_PAD+32,d5
        bge   .h2
        moveq   #AL_PAD+32,d5
.h2:    add.w   #AL_PAD+AL_BTN_H+AL_PAD,d5
        move.w  d5,AL_H(a3)
        move.w  AL_COUNT(a3),d4                 ; the buttons from the right, the first the rightmost
        subq.w  #1,d4
        lea     AL_BTN(a3),a2
        move.w  d6,d0
        sub.w   #AL_PAD,d0
        sub.w   #AL_PAD+AL_BTN_H,d5
.place: sub.w   4(a2),d0
        move.w  d0,(a2)
        move.w  d5,2(a2)
        move.w  #AL_BTN_H,6(a2)
        sub.w   #AL_BTN_GAP,d0
        addq.l  #8,a2
        dbf     d4,.place
        movem.l (sp)+,d0-d7/a0-a5
        rts
; The line from A2 one of the message's (as many as there is room for)
.emit:  move.w  AL_LINES(a3),d1
        cmp.w   #AL_MAXLINES,d1
        bhs   .full
        lsl.w   #2,d1
        move.l  a2,AL_LINE(a3,d1.w)
        addq.w  #1,AL_LINES(a3)
.full:  rts

al_ok:  dc.b    "OK",0
        even

; ── Drawing it, and where it is pressed ─────────────────────────────────────

; The box at D1, D2, button D3 pressed (0 none): its face and edge, the icon, the title and the
; message, the buttons
al_draw:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  d3,-(sp)                        ; (the button pressed)
        lea     AL_REC,a3
        move.w  d1,d6                           ; its top left
        move.w  d2,d7
        move.w  d6,d0
        move.w  d7,d1
        move.w  AL_W(a3),d2
        move.w  AL_H(a3),d3
        moveq   #0,d4
        move.b  (sv_theme+TH_WINDOW).w,d4
        bsr     g_fill
        tst.b   AL_PLAIN(a3)
        bne     .edged
        move.b  (sv_theme+TH_EDGE).w,d4
        bsr     g_frame
.edged: move.w  d6,d0                           ; the icon
        add.w   #AL_PAD,d0
        move.w  d7,d1
        add.w   #AL_PAD,d1
        bsr     al_icon
        move.w  d6,d0                           ; the title, bold
        add.w   AL_TEXTX(a3),d0
        move.w  d7,d1
        add.w   #AL_PAD,d1
        move.l  AL_TITLE(a3),d2
        beq   .lines
        move.l  d2,a0
        moveq   #0,d2
        move.b  (sv_theme+TH_TEXT).w,d2
        moveq   #1,d3
        movem.l d0-d1,-(sp)
        bsr     g_text
        movem.l (sp)+,d0-d1
        add.w   #AL_LINE_H+4,d1
.lines: move.w  AL_LINES(a3),d5                 ; the message
        lea     AL_LINE(a3),a1
        bra   .nextline
.line:  move.l  (a1)+,a0
        moveq   #0,d2
        move.b  (sv_theme+TH_TEXT).w,d2
        moveq   #0,d3
        movem.l d0-d1,-(sp)
        bsr     g_text
        movem.l (sp)+,d0-d1
        add.w   #AL_LINE_H,d1
.nextline:
        dbf     d5,.line
        move.w  AL_COUNT(a3),d5                 ; the buttons: the default on the accent, one pressed darker
        subq.w  #1,d5
        lea     AL_BTN(a3),a1
        lea     AL_LABEL(a3),a2
        moveq   #1,d3
.button:
        move.l  (a2)+,a0
        movem.l d3/d5,-(sp)
        move.w  (a1),d0
        add.w   d6,d0
        move.w  2(a1),d1
        add.w   d7,d1
        move.w  4(a1),d2
        moveq   #0,d4
        move.b  (sv_theme+TH_BUTTON).w,d4
        moveq   #0,d5
        move.b  (sv_theme+TH_TEXT).w,d5
        cmp.w   #1,d3
        bne   .plain
        move.b  (sv_theme+TH_ACCENT).w,d4
        move.b  (sv_theme+TH_ONACCENT).w,d5
.plain: cmp.w   8(sp),d3                        ; (the button pressed, under D3 and D5)
        bne   .face
        move.b  (sv_theme+TH_EDGE).w,d4
        move.b  (sv_theme+TH_ONACCENT).w,d5
.face:  move.w  6(a1),d3
        bsr     g_box
        bsr     g_centre
        movem.l (sp)+,d3/d5
        addq.l  #8,a1
        addq.w  #1,d3
        dbf     d5,.button
        addq.l  #2,sp
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The icon at D0, D1 (A3's kind): a rounded square, its sign on it
al_icon:
        movem.l d0-d5/a0,-(sp)
        move.w  AL_ICON(a3),d5
        beq   .done
        moveq   #0,d4
        moveq   #0,d2                           ; its colour, the sign's
        move.b  (sv_theme+TH_ONACCENT).w,d2
        move.b  (sv_theme+TH_ACCENT).w,d4
        lea     al_info(pc),a0
        cmp.w   #2,d5
        bne   .ask
        move.b  AL_YELLOWC(a3),d4
        move.b  (sv_theme+TH_TEXT).w,d2
        lea     al_warn(pc),a0
.ask:   cmp.w   #3,d5
        bne   .err
        lea     al_ask(pc),a0
.err:   cmp.w   #4,d5
        bne   .draw
        move.b  AL_REDC(a3),d4
        lea     al_err(pc),a0
.draw:  move.l  d2,-(sp)
        moveq   #32,d2
        moveq   #32,d3
        bsr     g_fill
        movem.l d4,-(sp)
        moveq   #0,d4
        move.b  (sv_theme+TH_WINDOW).w,d4
        bsr     g_corners
        movem.l (sp)+,d4
        move.l  (sp)+,d5                        ; the sign, bold, in its middle
        bsr     g_centre
.done:  movem.l (sp)+,d0-d5/a0
        rts

al_info:        dc.b    "i",0
al_warn:        dc.b    "!",0
al_ask:         dc.b    "?",0
al_err:         dc.b    "x",0
        even

; D1, D2 = a point in the box → D0 = the button there (0 none)
al_hit:
        movem.l d1-d4/a1,-(sp)
        lea     AL_REC+AL_BTN,a1
        moveq   #1,d0
        move.w  AL_REC+AL_COUNT,d4
.each:  move.w  d1,d3
        sub.w   (a1),d3
        bmi   .next
        cmp.w   4(a1),d3
        bge   .next
        move.w  d2,d3
        sub.w   2(a1),d3
        bmi   .next
        cmp.w   6(a1),d3
        blt   .done
.next:  addq.l  #8,a1
        addq.w  #1,d0
        cmp.w   d4,d0
        bls   .each
        moveq   #0,d0
.done:  movem.l (sp)+,d1-d4/a1
        rts
