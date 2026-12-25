; The secret menu of the demos Silver Box and Acid Box: left, right, left, right, up, up, down (the arrows, or a controller)
; opens it, at any time. Up and down choose a line, left and right change it, Space or Return leaves, as Esc does. What was
; chosen is kept in a file beside the demo.
;
; It is a tile layer of its own, in front, so that what is behind it goes on. The program that includes this has said
;   SECRET_BIG      1: letters of 16 × 16 (each of the ROM's 8 × 8 twice as large), 0: 8 × 8
;   SECRET_W, _H    the screen in such letters; SECRET_LAYER, which tile layer
;   SECRET_BACK, SECRET_TEXT, SECRET_LIT   colours: what is behind the words, the words, the line chosen
;   SECRET_ITEMS    how many lines there are to change, and has made
;   secret_name     the menu's name, secret_file the file's
;   secret_items    for each line: its name, its choices (addresses of words; the choices end with 0), how many there are and which it
;                   is at first, a word each
;   secret_changed  a routine for when something has been chosen: D0 = the line
; and calls secret_load at its start and secret each frame. secret: D0 = 0 if the keys are the demo's own.

SI_NAME         equ     0
SI_CHOICES      equ     4
SI_COUNT        equ     8
SI_FIRST        equ     10
SI_SIZE         equ     12
SECRET_MAGIC    equ     $53454352               ; "SECR"
SECRET_WIDE     equ     36                      ; the menu, in letters
SECRET_HIGH     equ     (SECRET_ITEMS*2)+8      ; (a line of air between its lines)

SECRET_TILE     equ     64+(192*SECRET_BIG)     ; bytes to a letter

        text

; The letters made (once as the words are, once as the line chosen), and what was chosen the last time
secret_load:
        lea     secret_tiles+SECRET_TILE,a1     ; (tile 0: nothing at all)
        move.w  #SECRET_TEXT,d5
        bsr.s   .letters
        move.w  #SECRET_LIT,d5
        bsr.s   .letters
        lea     secret_file,a0
        lea     secret_kept,a1
        moveq   #4+SECRET_ITEMS,d1
        rom     ROM_LOAD
        cmp.l   #4+SECRET_ITEMS,d0
        bne.s   .new
        cmp.l   #SECRET_MAGIC,secret_kept
        bne.s   .new
        lea     secret_items,a2                 ; each within its choices?
        lea     chosen,a0
        moveq   #SECRET_ITEMS-1,d1
.item:  moveq   #0,d0
        move.b  (a0)+,d0
        cmp.w   SI_COUNT(a2),d0
        bhs.s   .new
        lea     SI_SIZE(a2),a2
        dbf     d1,.item
        rts
.new:   lea     secret_items,a2
        lea     chosen,a0
        moveq   #SECRET_ITEMS-1,d1
.first: move.b  SI_FIRST+1(a2),(a0)+
        lea     SI_SIZE(a2),a2
        dbf     d1,.first
        rts

; The ROM's letters from the space to the underline as tiles, their pixels D5, what is behind them SECRET_BACK
.letters:
        move.l  ROM_BASE+$10,a0                 ; (its font: 8 × 8, a byte a row)
        lea     ' '*8(a0),a0
        move.w  #(64*8)-1,d7
.row:   move.b  (a0)+,d0
        if      SECRET_BIG
        moveq   #1,d4                           ; (each row twice)
.twice: move.b  d0,d1
        moveq   #7,d6
.pixel: move.w  #SECRET_BACK,d2
        add.b   d1,d1
        bcc.s   .behind
        move.w  d5,d2
.behind:
        move.b  d2,(a1)+
        move.b  d2,(a1)+
        dbf     d6,.pixel
        dbf     d4,.twice
        else
        moveq   #7,d6
.one:   move.w  #SECRET_BACK,d2
        add.b   d0,d0
        bcc.s   .none
        move.w  d5,d2
.none:  move.b  d2,(a1)+
        dbf     d6,.one
        endif
        dbf     d7,.row
        rts

; Each frame. D0 = 1 while the menu has the keys
secret: bsr     secret_keys                     ; D0 = what was pressed just now
        tst.w   secret_on
        bne     .open
        tst.w   secret_left                     ; (the key that left it is still its own, until it is let go)
        beq.s   .closed
        moveq   #1,d0
        btst    #4,secret_were+1
        bne.s   .held
        clr.w   secret_left
.held:  rts
.closed:
        move.w  d0,d1                           ; the code: only its own keys count
        and.w   #15,d1
        beq.s   .shut
        lea     secret_code(pc),a0
        move.w  secret_at,d2
        moveq   #0,d3
        move.b  (a0,d2.w),d3
        cmp.w   d3,d1
        beq.s   .right
        clr.w   secret_at                       ; (a wrong one: from the start, which it may be)
        cmp.w   #1,d1
        bne.s   .shut
        addq.w  #1,secret_at
        bra.s   .shut
.right: addq.w  #1,secret_at
        cmp.w   #7,secret_at
        blo.s   .shut
        clr.w   secret_at
        clr.w   secret_line
        move.w  #1,secret_on
        bsr     secret_show
        moveq   #1,d0
        rts
.shut:  moveq   #0,d0
        rts

.open:  move.w  d0,d5
        beq     .stays
        btst    #4,d5
        bne     .leave
        move.w  secret_line,d6
        btst    #2,d5
        beq.s   .noup
        subq.w  #1,d6
        bpl.s   .noup
        moveq   #SECRET_ITEMS-1,d6
.noup:  btst    #3,d5
        beq.s   .nodown
        addq.w  #1,d6
        cmp.w   #SECRET_ITEMS,d6
        blo.s   .nodown
        moveq   #0,d6
.nodown:
        move.w  d6,secret_line
        moveq   #3,d0
        and.w   d5,d0
        beq.s   .draw
        lea     secret_items,a2                 ; another choice, round and round
        move.w  d6,d1
        mulu.w  #SI_SIZE,d1
        add.l   d1,a2
        lea     chosen,a0
        moveq   #0,d2
        move.b  (a0,d6.w),d2
        btst    #0,d5
        beq.s   .more
        subq.w  #1,d2
        bpl.s   .chose
        move.w  SI_COUNT(a2),d2
        subq.w  #1,d2
        bra.s   .chose
.more:  addq.w  #1,d2
        cmp.w   SI_COUNT(a2),d2
        blo.s   .chose
        moveq   #0,d2
.chose: move.b  d2,(a0,d6.w)
        move.w  d6,d0
        bsr     secret_changed
.draw:  bsr     secret_show
.stays: moveq   #1,d0
        rts
.leave: clr.w   secret_on
        move.w  #1,secret_left
        clr.w   VID+VID_TILE+(SECRET_LAYER*VID_TILE_SIZE)+TL_CTRL
        move.l  #SECRET_MAGIC,secret_kept       ; kept for the next time
        lea     secret_file,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .still
        move.l  d0,d1
        lea     secret_kept,a0
        moveq   #4+SECRET_ITEMS,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.still: moveq   #1,d0
        rts

secret_code:
        dc.b    1,2,1,2,4,4,8                   ; left, right, left, right, up, up, down
        even

; → D0 = what was pressed just now: 1 left, 2 right, 4 up, 8 down, 16 Space, Return or Esc (or a controller's button)
secret_keys:
        moveq   #0,d1
        move.b  INP+INP_KEYS+9,d0
        btst    #7,d0                           ; right ($4F)
        beq.s   .noright
        bset    #1,d1
.noright:
        move.b  INP+INP_KEYS+10,d0
        btst    #0,d0                           ; left ($50)
        beq.s   .noleft
        bset    #0,d1
.noleft:
        btst    #1,d0                           ; down ($51)
        beq.s   .nodown
        bset    #3,d1
.nodown:
        btst    #2,d0                           ; up ($52)
        beq.s   .noup
        bset    #2,d1
.noup:  move.b  INP+INP_KEYS+5,d0
        and.b   #$13,d0                         ; Return ($28), Esc ($29), Space ($2C)
        beq.s   .nobutton
        bset    #4,d1
.nobutton:
        move.w  INP+INP_PAD+PAD_LX,d0           ; a controller's stick
        cmp.w   #-16000,d0
        bge.s   .notwest
        bset    #0,d1
.notwest:
        cmp.w   #16000,d0
        ble.s   .noteast
        bset    #1,d1
.noteast:
        move.w  INP+INP_PAD+PAD_LY,d0
        cmp.w   #-16000,d0
        bge.s   .notnorth
        bset    #2,d1
.notnorth:
        cmp.w   #16000,d0
        ble.s   .notsouth
        bset    #3,d1
.notsouth:
        move.w  secret_were,d0
        move.w  d1,secret_were
        not.w   d0
        and.w   d1,d0
        rts

; The menu as it is now, written in its map
secret_show:
        lea     secret_map,a1
        move.w  #(SECRET_W*SECRET_H)-1,d0
.none:  clr.w   (a1)+
        dbf     d0,.none
        lea     secret_map+(((((SECRET_H-SECRET_HIGH)/2)*SECRET_W)+((SECRET_W-SECRET_WIDE)/2))*2),a1
        move.w  #SECRET_HIGH-1,d1               ; what is behind it
.back:  moveq   #SECRET_WIDE-1,d0
        move.l  a1,a0
.wide:  move.w  #1,(a0)+
        dbf     d0,.wide
        lea     SECRET_W*2(a1),a1
        dbf     d1,.back
        lea     secret_map+(((((SECRET_H-SECRET_HIGH)/2)*SECRET_W)+((SECRET_W-SECRET_WIDE)/2))*2)+((SECRET_W+2)*2),a1
        lea     secret_name,a0
        moveq   #64,d3
        bsr     .write
        lea     SECRET_W*6(a1),a1
        lea     secret_items,a2
        moveq   #0,d7
.line:  moveq   #0,d3
        cmp.w   secret_line,d7
        bne.s   .plain
        moveq   #64,d3
.plain: move.l  SI_NAME(a2),a0
        bsr     .write
        lea     chosen,a0
        moveq   #0,d0
        move.b  (a0,d7.w),d0
        move.l  SI_CHOICES(a2),a0
.word:  subq.w  #1,d0                           ; (the choices follow each other, each ended by 0)
        bmi.s   .this
.over:  tst.b   (a0)+
        bne.s   .over
        bra.s   .word
.this:  move.l  a1,-(sp)
        lea     17*2(a1),a1
        bsr     .write
        move.l  (sp)+,a1
        lea     SECRET_W*4(a1),a1
        lea     SI_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #SECRET_ITEMS,d7
        blo.s   .line
        lea     SECRET_W*2(a1),a1
        lea     secret_foot(pc),a0
        moveq   #0,d3
        bsr     .write
        lea     VID+VID_TILE+(SECRET_LAYER*VID_TILE_SIZE),a0
        move.w  #SECRET_W,TL_MAPW(a0)
        move.w  #SECRET_H,TL_MAPH(a0)
        move.l  #secret_map,TL_MAP(a0)
        move.l  #secret_tiles,TL_TILES(a0)
        clr.l   TL_SCROLLX(a0)
        clr.l   TL_SCROLLY(a0)
        move.w  #TL_ON|(TL_16*SECRET_BIG),TL_CTRL(a0)
        rts

; The words A0 at A1, D3 = 0 or 64 for the lit letters
.write: move.l  a1,-(sp)
.letter:
        moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .end
        sub.w   #' '-1,d1
        add.w   d3,d1
        move.w  d1,(a1)+
        bra.s   .letter
.end:   move.l  (sp)+,a1
        rts
secret_foot:
        dc.b    "ARROWS CHANGE - SPACE GOES BACK",0
        even

        bss
        even
secret_on:      ds.w    1
secret_at:      ds.w    1
secret_line:    ds.w    1
secret_were:    ds.w    1
secret_left:    ds.w    1
secret_kept:    ds.l    1                       ; the file: SECRET_MAGIC, and the choices
chosen: ds.b    SECRET_ITEMS
        even
secret_map:     ds.w    SECRET_W*SECRET_H
secret_tiles:   ds.b    SECRET_TILE*129
        even
        text
