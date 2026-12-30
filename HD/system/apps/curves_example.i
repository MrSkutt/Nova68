; Curves' example: what is copied or exported as a program that uses it, a ball that goes where the curves
; say, as Curves' Test shows it (included by curves.s).
;
; Its text is in pieces, one for what is said once and one for each curve, filled in as they are put:
; a % and a letter is what fill says of the letter, and a % and a digit first in a line has the line
; only where it is needed (an entry with a sign; a curve round another number than 0, or higher than
; the screen), so that a plain sine gives a plain program. With Z the ball is larger and smaller too.

EX_X            equ     1                       ; the curves in it: a bit each, in their order
EX_Y            equ     2
EX_Z            equ     4
EX_ROOM_X       equ     312                     ; as far as the ball goes from the middle of 640 × 360
EX_ROOM_Y       equ     172
EX_MID_X        equ     (320-4)                 ; the sprite's place there: 8 × 8, made larger about its middle
EX_MID_Y        equ     (180-4)

; The program at A1 (A1 at its 0), without the tables, for the curves D0 (EX_…)
put_example:
        movem.l d0-d3/a0,-(sp)
        move.l  d0,d2
        bsr     ex_scale
        lea     ex_asm,a0
        tst.l   doc+DOC_AS
        beq.s   .pieces
        lea     ex_basic,a0
.pieces:
        move.b  (a0)+,d3                        ; when a piece is there, and for whom (EX_ONCE …)
        beq.s   .done
        btst    #0,d3
        bne.s   .each
        btst    d2,d3                           ; once, if these curves are among those it is for
        beq.s   .next
        moveq   #CURVE_Z,d0
        cmp.b   #EX_SIZE,d3
        beq.s   .fill
        moveq   #CURVE_X,d0                     ; (filled in for the first there is)
        btst    #0,d2
        bne.s   .fill
        moveq   #CURVE_Y,d0
        btst    #1,d2
        bne.s   .fill
        moveq   #CURVE_Z,d0
.fill:  bsr     fill
        bra.s   .next
.each:  moveq   #CURVE_X,d0                     ; for each there is, or of X and Y
.one:   btst    d0,d2
        beq.s   .after
        cmp.l   #CURVE_Z,d0
        bne.s   .its
        cmp.b   #EX_PLACE,d3
        beq.s   .after
.its:   bsr     fill
.after: addq.l  #1,d0
        cmp.l   #CURVES,d0
        blo.s   .one
.next:  tst.b   (a0)+
        bne.s   .next
        bra.s   .pieces
.done:  movem.l (sp)+,d0-d3/a0
        rts

; How many times the curves D0 (EX_…) are halved for the ball to stay on the screen: ex_shift
ex_scale:
        movem.l d0-d3/a1-a4,-(sp)
        move.l  d0,d3
        moveq   #0,d2
        btst    #0,d3
        beq.s   .y
        moveq   #0,d0
        move.l  #EX_ROOM_X,d1
        bsr.s   .fit
.y:     btst    #1,d3
        beq.s   .done
        moveq   #1,d0
        move.l  #EX_ROOM_Y,d1
        bsr.s   .fit
.done:  move.l  d2,ex_shift
        movem.l (sp)+,d0-d3/a1-a4
        rts
.fit:   bsr     curve_at
        move.l  MK_HIGH(a4),d0
        sub.l   MK_LOW(a4),d0
        asr.l   #1,d0
        asr.l   d2,d0
.half:  cmp.l   d1,d0
        ble.s   .fits
        asr.l   #1,d0
        addq.l  #1,d2
        bra.s   .half
.fits:  rts

; The piece A0 at A1 (A1 at its 0), filled in for curve D0
fill:   movem.l d0-d4/a0/a2-a4,-(sp)
        move.l  d0,d4
        move.l  a1,d1
        bsr     curve_at
        move.l  d1,a1
        move.l  MK_LOW(a4),d3                   ; its middle
        add.l   MK_HIGH(a4),d3
        asr.l   #1,d3
.letter:
        move.b  (a0)+,d1
        cmp.b   #'%',d1
        beq.s   .code
        move.b  d1,(a1)+
        bne.s   .letter
        subq.l  #1,a1
        movem.l (sp)+,d0-d4/a0/a2-a4
        rts
.code:  move.b  (a0)+,d1
        cmp.b   #'1',d1                         ; the line only where …
        bne.s   .not1
        cmp.l   #2,doc+DOC_ENTRY                ; … an entry is a byte or a word with a sign
        beq.s   .skip
        tst.l   MK_LOW(a4)
        bmi.s   .letter
        bra.s   .skip
.not1:  cmp.b   #'2',d1                         ; … or without one
        bne.s   .not2
        cmp.l   #2,doc+DOC_ENTRY
        beq.s   .skip
        tst.l   MK_LOW(a4)
        bpl.s   .letter
        bra.s   .skip
.not2:  cmp.b   #'3',d1                         ; … it is not round 0
        bne.s   .not3
        tst.l   d3
        bne.s   .letter
        bra.s   .skip
.not3:  cmp.b   #'4',d1                         ; … it is higher than the screen
        bne.s   .not4
        tst.l   ex_shift
        bne.s   .letter
.skip:  cmp.b   #10,(a0)+
        bne.s   .skip
        bra.s   .letter
.not4:  cmp.b   #'a',d1                         ; x or y
        bne.s   .nota
        moveq   #'x',d0
        add.b   d4,d0
        bra.s   .put
.nota:  cmp.b   #'A',d1                         ; X or Y
        bne.s   .notcap
        moveq   #'X',d0
        add.b   d4,d0
        bra.s   .put
.notcap:
        cmp.b   #'r',d1                         ; the register its entry is in: 4 or 5
        bne.s   .notr
        moveq   #'4',d0
        add.b   d4,d0
        bra.s   .put
.notr:  cmp.b   #'s',d1                         ; an entry's size: b, w or l
        bne.s   .nots
        move.l  doc+DOC_ENTRY,d0
        move.l  a2,-(sp)
        lea     ex_sizes,a2
        move.b  (a2,d0.l),d0
        move.l  (sp)+,a2
.put:   move.b  d0,(a1)+
        bra     .letter
.nots:  cmp.b   #'z',d1                         ; … in bytes
        bne.s   .notz
        moveq   #1,d0
        move.l  doc+DOC_ENTRY,d1
        lsl.l   d1,d0
        bra     .number
.notz:  cmp.b   #'n',d1                         ; its entries
        bne.s   .notn
        move.l  CV_COUNT(a2),d0
        bra     .number
.notn:  cmp.b   #'N',d1                         ; the last one's number
        bne.s   .notlast
        move.l  CV_COUNT(a2),d0
        subq.l  #1,d0
        bra.s   .number
.notlast:
        cmp.b   #'t',d1                         ; the entries a frame (less than there are)
        bne.s   .nott
        move.l  CV_STEP(a2),d0
        divul.l CV_COUNT(a2),d2:d0
        move.l  d2,d0
        bra.s   .number
.nott:  cmp.b   #'m',d1                         ; its middle
        bne.s   .notm
        move.l  d3,d0
        bra.s   .number
.notm:  cmp.b   #'h',d1                         ; the times it is halved
        bne.s   .noth
        move.l  ex_shift,d0
        bra.s   .number
.noth:  cmp.b   #'d',d1                         ; … and what it is divided by then
        bne.s   .notd
        moveq   #1,d0
        move.l  ex_shift,d1
        lsl.l   d1,d0
        bra.s   .number
.notd:  cmp.b   #'o',d1                         ; Z's entry for a ball as large as it is
        bne.s   .noto
        bsr     own_size
        bra.s   .number
.noto:  cmp.b   #'k',d1                         ; … and how far that is to be moved up, after 8, to be 2 in 16.16
        bne.s   .notk
        moveq   #1,d0
        tst.l   doc+DOC_ENTRY
        bne.s   .number
        moveq   #2,d0
        bra.s   .number
.notk:  cmp.b   #'c',d1                         ; the ball's place in the middle of the screen
        bne.s   .word
        move.l  #EX_MID_X,d0
        tst.l   d4
        beq.s   .number
        move.l  #EX_MID_Y,d0
.number:
        bsr     number
        bra     .letter
.word:  move.l  a0,-(sp)
        lea     ex_words,a0                     ; e: extb.l or ext.l
        moveq   #0,d0
        cmp.b   #'e',d1
        bne.s   .way
        tst.l   doc+DOC_ENTRY
        beq.s   .say
        moveq   #1,d0
        bra.s   .say
.way:   moveq   #2,d0                           ; w: across or down
        add.l   d4,d0
.say:   bsr     nth
        bsr     copy
        move.l  (sp)+,a0
        bra     .letter

; The pieces, ended by a 0, each after when it is there: a bit for each number the curves can be (EX_X, EX_Y and
; EX_Z together), said once then; or for each curve
EX_ONCE         equ     $FE
EX_BOTH         equ     $88                     ; X and Y
EX_ONE          equ     $66                     ; one of the two
EX_ZALONE       equ     $10
EX_THREE        equ     $80
EX_NOSIZE       equ     $0E                     ; without Z
EX_SIZE         equ     $F0                     ; with it, and filled in for it
EX_EACH         equ     1                       ; for each there is
EX_PLACE        equ     3                       ; for each of X and Y

        data
ex_sizes:       dc.b    "bwl"
ex_words:       dc.b    "extb.l",0,"ext.l ",0,"across",0,"down",0

ex_asm:         dc.b    EX_BOTH
        dc.b    "; A ball on the two curves: each frame X's next entry is its place across and Y's its",10
        dc.b    "; place down, from the middle of the screen. Esc ends it",10,0
                dc.b    EX_ONE
        dc.b    "; A ball on the curve: each frame its next entry is its place %w, from the middle of",10
        dc.b    "; the screen. Esc ends it",10,0
                dc.b    EX_THREE
        dc.b    "; And Z's is how large it is: %o is its own size",10,0
                dc.b    EX_ZALONE
        dc.b    "; A ball on the curve: each frame its next entry is how large it is, %o its own size.",10
        dc.b    "; Esc ends it",10,0
                dc.b    EX_ONCE
        dc.b    "        include ",34,"nova68.i",34,10
        dc.b    10
        dc.b    "        text",10
        dc.b    "start:  lea     VID,a5",10
        dc.b    "        move.w  #1,VID_MODE(a5)                 ; 640 x 360",10
        dc.b    "        clr.w   VID_CTRL(a5)                    ; the ball alone, on colour 0",10
        dc.b    "        move.l  #$FF101838,VID_PALETTE(a5)",10
        dc.b    "        move.l  #$FFFFC020,VID_PALETTE+4(a5)",10
        dc.b    "        move.l  #$FFFFF0C0,VID_PALETTE+8(a5)",10
        dc.b    "        lea     VID+VID_SPRITE,a4               ; the ball: a sprite of 8 x 8 pixels,",10
        dc.b    "        move.l  #ball,SPR_IMAGE(a4)             ; made twice as large about its middle",10
        dc.b    "        move.w  #8,SPR_W(a4)",10
        dc.b    "        move.w  #8,SPR_H(a4)",10
        dc.b    "        move.l  #2<<16,SPR_SCALEX(a4)",10
        dc.b    "        move.l  #2<<16,SPR_SCALEY(a4)",10
        dc.b    "        move.l  #(320-4)<<16,SPR_X(a4)          ; in the middle (a place is 16.16)",10
        dc.b    "        move.l  #(180-4)<<16,SPR_Y(a4)",10
        dc.b    "        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a4)",10,0
                dc.b    EX_EACH
        dc.b    "        moveq   #0,d%r                           ; the entry %A is at",10,0
                dc.b    EX_ONCE
        dc.b    10
        dc.b    ".frame: rom     ROM_WAITVBL",10,0
                dc.b    EX_PLACE
        dc.b    "        lea     curve_%a,a0                      ; %A: its entry is how far from the middle",10
        dc.b    "%2        moveq   #0,d0",10
        dc.b    "        move.%s  (a0,d%r.l*%z),d0",10
        dc.b    "%1        %e  d0",10
        dc.b    "%3        sub.l   #%m,d0                       ; (the curve's middle is not 0)",10
        dc.b    "%4        moveq   #%h,d1                           ; (higher than the screen: 1/%d of it)",10
        dc.b    "%4        asr.l   d1,d0",10
        dc.b    "        add.l   #%c,d0",10
        dc.b    "        swap    d0",10
        dc.b    "        clr.w   d0",10
        dc.b    "        move.l  d0,SPR_%A(a4)",10
        dc.b    "        add.l   #%t,d%r                           ; the next entry; after the last the first",10
        dc.b    "        cmp.l   #%n,d%r",10
        dc.b    "        blo.s   .%a_in",10
        dc.b    "        sub.l   #%n,d%r",10
        dc.b    ".%a_in:",10,0
                dc.b    EX_SIZE
        dc.b    "        lea     curve_z,a0                      ; Z: its entry is how large, %o its own size",10
        dc.b    "        moveq   #0,d0",10
        dc.b    "        move.%s  (a0,d6.l*%z),d0",10
        dc.b    "        lsl.l   #8,d0                           ; (a scale is 16.16: twice as large then)",10
        dc.b    "        lsl.l   #%k,d0",10
        dc.b    "        move.l  d0,SPR_SCALEX(a4)",10
        dc.b    "        move.l  d0,SPR_SCALEY(a4)",10
        dc.b    "        add.l   #%t,d6                           ; the next entry; after the last the first",10
        dc.b    "        cmp.l   #%n,d6",10
        dc.b    "        blo.s   .z_in",10
        dc.b    "        sub.l   #%n,d6",10
        dc.b    ".z_in:",10,0
                dc.b    EX_ONCE
        dc.b    "        btst    #($29&7),INP+INP_KEYS+($29>>3)  ; Esc held?",10
        dc.b    "        beq     .frame",10
        dc.b    "        moveq   #0,d1",10
        dc.b    "        rom     ROM_EXIT",10
        dc.b    10
        dc.b    "        data",10
        dc.b    "ball:   dc.b    0,0,1,1,1,1,0,0                 ; (colour 0 is see-through)",10
        dc.b    "        dc.b    0,1,1,1,1,1,1,0",10
        dc.b    "        dc.b    1,1,2,2,1,1,1,1",10
        dc.b    "        dc.b    1,1,2,2,1,1,1,1",10
        dc.b    "        dc.b    1,1,1,1,1,1,1,1",10
        dc.b    "        dc.b    1,1,1,1,1,1,1,1",10
        dc.b    "        dc.b    0,1,1,1,1,1,1,0",10
        dc.b    "        dc.b    0,0,1,1,1,1,0,0",10
        dc.b    10,0
                dc.b    0

ex_basic:       dc.b    EX_BOTH
        dc.b    "' A ball on the two curves: each frame X's next entry is its place across and Y's its",10
        dc.b    "' place down, from the middle of the screen. Esc ends it",10,0
                dc.b    EX_ONE
        dc.b    "' A ball on the curve: each frame its next entry is its place %w, from the middle of",10
        dc.b    "' the screen. Esc ends it",10,0
                dc.b    EX_THREE
        dc.b    "' And Z's is how large it is: %o is its own size",10,0
                dc.b    EX_ZALONE
        dc.b    "' A ball on the curve: each frame its next entry is how large it is, %o its own size.",10
        dc.b    "' Esc ends it",10,0
                dc.b    EX_ONCE
        dc.b    "SCREEN 640, 360",10
        dc.b    "DOUBLE BUFFER",10,0
                dc.b    EX_EACH
        dc.b    "DIM C%A(%N) : FOR I = 0 TO %N : READ C%A(I) : NEXT",10,0
                dc.b    EX_ONCE
        dc.b    10
        dc.b    "REPEAT",10,0
                dc.b    EX_PLACE
        dc.b    "  %A = C%A(I%A) : I%A = (I%A + %t) MOD %n",10
        dc.b    "%3  %A = %A - %m  ' (the curve's middle is not 0)",10
        dc.b    "%4  %A = %A / %d  ' (higher than the screen)",10,0
                dc.b    EX_SIZE
        dc.b    "  Z = CZ(IZ) : IZ = (IZ + %t) MOD %n",10,0
                dc.b    EX_ONCE
        dc.b    "  CLSG",10,0
                dc.b    EX_NOSIZE
        dc.b    "  INKG 14 : CIRCLEF 320 + X, 180 + Y, 8",10,0
                dc.b    EX_SIZE
        dc.b    "  INKG 14 : CIRCLEF 320 + X, 180 + Y, 8 * Z / %o",10,0
                dc.b    EX_ONCE
        dc.b    "  WAIT VBL",10
        dc.b    "UNTIL KEYSTATE(",34,"Esc",34,")",10
        dc.b    10,0
                dc.b    0
                even

        text
