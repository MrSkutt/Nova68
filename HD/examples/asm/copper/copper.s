; The line list ("copper"): a new backdrop colour on every line gives the sky, three
; raster bars swing, and one tile layer shows two text rows scrolling
; opposite ways, with rainbow colours line by line. No graphics needed: the text
; is drawn with the ROM's font.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o copper.n68 copper.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- copper.n68

        include "nova68.i"

LINES           equ     180             ; mode 0: 320 × 180
TOP             equ     34              ; the upper text row
BOTTOM          equ     138             ; the lower text row
BARS            equ     3
BAR_LINES       equ     14
MAPW            equ     160             ; characters per text row: the map wraps after that

        text

start:
        lea     VID,a5
        clr.w   VID_MODE(a5)            ; 320 × 180
        clr.w   VID_CTRL(a5)

        ; The ROM's font (its address is in the ROM header) to tiles: colour 1 where the bits are set
        move.l  ROM_BASE+$10,a0
        lea     tiles,a1
        move.w  #(256*8)-1,d0
.font:  move.b  (a0)+,d1
        moveq   #8-1,d2
.pixel: add.b   d1,d1
        scs     d3
        and.b   #1,d3
        move.b  d3,(a1)+
        dbf     d2,.pixel
        dbf     d0,.font

        ; The map: rows 0 and 1 are one text each, MAPW characters wide
        lea     map,a1
        lea     message1,a0
        bsr     fill_row
        lea     message2,a0
        bsr     fill_row

        ; Tile layer 0 is off; the line list turns it on for the text rows
        lea     VID_TILE(a5),a0
        move.w  #MAPW,TL_MAPW(a0)
        move.w  #2,TL_MAPH(a0)
        move.l  #map,TL_MAP(a0)
        move.l  #tiles,TL_TILES(a0)
        clr.w   TL_CTRL(a0)

        bsr     build_list
        move.l  #copper_list,VID_COPPER(a5)
        move.w  #VID_CTRL_COPPER,VID_CTRL(a5)

loop:   rom     ROM_WAITVBL
        move.l  d0,d7                   ; the frame
        bsr     build_list
        bra.s   loop

; Builds a new line list for frame D7.
build_list:
        ; The bars' centres: 90 + sin((2t + 85i) · 2π / 256) · 62
        lea     bars,a0
        moveq   #0,d5
.bar:   move.w  d5,d0
        mulu.w  #85,d0
        move.w  d7,d1
        add.w   d1,d1
        add.w   d1,d0
        and.w   #255,d0
        fmove.w d0,fp0
        fmul.d  c_pi(pc),fp0
        fdiv.l  #128,fp0
        fsin.x  fp0,fp0
        fmul.l  #62,fp0
        fadd.l  #90,fp0
        fmove.w fp0,(a0)+
        addq.w  #1,d5
        cmp.w   #BARS,d5
        blo.s   .bar

        lea     copper_list,a6
        moveq   #0,d6                   ; the line
.line:  bsr     line_color
        move.w  d6,(a6)+
        move.w  #VID_BACKDROP,(a6)+
        move.l  d0,(a6)+

        ; Upper text row: map row 0 from line TOP, scrolling left
        cmp.w   #TOP,d6
        bne.s   .nottop
        move.l  d7,d0
        add.l   d0,d0
        move.l  #VID_TILE+TL_SCROLLX,d1
        bsr     add_entry
        move.l  #-TOP,d0
        move.l  #VID_TILE+TL_SCROLLY,d1
        bsr     add_entry
        moveq   #TL_ON,d0
        move.l  #(VID_TILE+TL_CTRL)|COP_WORD,d1
        bsr     add_entry
.nottop:
        ; Lower text row: map row 1 from line BOTTOM, scrolling right and faster
        cmp.w   #BOTTOM,d6
        bne.s   .notbottom
        move.l  d7,d0                   ; 400 − 3t: the text in view from the start
        mulu.w  #3,d0
        neg.l   d0
        add.l   #400,d0
        move.l  #VID_TILE+TL_SCROLLX,d1
        bsr     add_entry
        move.l  #8-BOTTOM,d0
        move.l  #VID_TILE+TL_SCROLLY,d1
        bsr     add_entry
        moveq   #TL_ON,d0
        move.l  #(VID_TILE+TL_CTRL)|COP_WORD,d1
        bsr     add_entry
.notbottom:
        ; After eight lines of text: the layer off again
        cmp.w   #TOP+8,d6
        beq.s   .off
        cmp.w   #BOTTOM+8,d6
        bne.s   .noff
.off:   moveq   #0,d0
        move.l  #(VID_TILE+TL_CTRL)|COP_WORD,d1
        bsr     add_entry
.noff:
        ; Rainbow: the text colour (palette 1) changes on every line
        move.w  d6,d0
        sub.w   #TOP,d0
        cmp.w   #8,d0
        blo.s   .rainbow
        move.w  d6,d0
        sub.w   #BOTTOM,d0
        cmp.w   #8,d0
        bhs.s   .next
.rainbow:
        move.w  d6,d0
        add.w   d7,d0
        and.w   #7,d0
        lsl.w   #2,d0
        move.l  rainbow(pc,d0.w),d0
        move.l  #VID_PALETTE+4,d1
        bsr     add_entry
.next:  addq.w  #1,d6
        cmp.w   #LINES,d6
        blo     .line
        move.w  #COP_END,(a6)+
        rts

rainbow:
        dc.l    $FFFF5050,$FFFFA040,$FFFFF040,$FF60FF60,$FF40E0FF,$FF6080FF,$FFC070FF,$FFFF60C0 ; $AARRGGBB

; An entry for line D6: register D1, value D0
add_entry:
        move.w  d6,(a6)+
        move.w  d1,(a6)+
        move.l  d0,(a6)+
        rts

; The backdrop colour for line D6: a gradient from night to sunset, with the bars
; on top. Out: D0 = $00RRGGBB.
line_color:
        move.w  d6,d0                   ; red   = 3y / 4
        mulu.w  #3,d0
        lsr.w   #2,d0
        swap    d0
        clr.w   d0
        move.w  d6,d1                   ; green = y / 4
        lsr.w   #2,d1
        lsl.w   #8,d1
        or.w    d1,d0
        move.w  d6,d1                   ; blue  = 60 + y / 2
        lsr.w   #1,d1
        add.w   #60,d1
        or.w    d1,d0

        lea     bars,a0
        lea     bar_hues,a1
        moveq   #BARS-1,d5
.bar:   move.w  d6,d1
        sub.w   (a0)+,d1
        add.w   #BAR_LINES/2,d1
        cmp.w   #BAR_LINES,d1
        bhs.s   .nobar
        moveq   #0,d2
        move.b  bar_shape(pc,d1.w),d2   ; brightness 0–255
        moveq   #0,d0
        moveq   #3-1,d4                 ; red, green, blue
.channel:
        lsl.l   #8,d0
        moveq   #0,d3
        move.b  (a1,d4.w),d3
        mulu.w  d2,d3
        lsr.w   #8,d3
        or.b    d3,d0
        dbf     d4,.channel
.nobar: addq.l  #4,a1
        dbf     d5,.bar
        rts

bar_shape:
        dc.b    40,90,140,185,225,250,255,255,250,225,185,140,90,40
        even

; A0 = text (UTF-8, zero-terminated), A1 = the map row. Fills MAPW characters, with spaces after the text.
fill_row:
        move.w  #MAPW-1,d0
.char:  moveq   #0,d1
        move.b  (a0),d1
        beq.s   .space
        addq.l  #1,a0
        cmp.b   #$C0,d1                 ; two-byte sequence: Latin-1 such as å, ä and ö
        blo.s   .put
        and.w   #$1F,d1
        lsl.w   #6,d1
        moveq   #$3F,d2
        and.b   (a0)+,d2
        or.w    d2,d1
        bra.s   .put
.space: moveq   #' ',d1
.put:   move.w  d1,(a1)+
        dbf     d0,.char
        rts

c_pi:   dc.l    $400921FB,$54442D18

        data

; The colours as blue, green, red (read backwards)
bar_hues:
        dc.b    $40,$60,$FF,0           ; red
        dc.b    $60,$FF,$70,0           ; green
        dc.b    $FF,$90,$50,0           ; blue

message1:
        dc.b    "    Nova 68 · the line list changes the backdrop colour on every line, "
        dc.b    "moves the bars and splits the screen into two text rows that scroll on their own ·    ",0
message2:
        dc.b    "    One tile layer, another map row and another scroll · The rainbow is palette colour 1 "
        dc.b    "changed line by line · UTF-8 works too: Räksmörgås ·    ",0
        even

        bss

bars:   ds.w    BARS
map:    ds.w    MAPW*2
tiles:  ds.b    256*64
copper_list:
        ds.b    8*600
