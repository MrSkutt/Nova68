; draft_dxf.i — Draft: a drawing from another CAD program, a DXF (AutoCAD's exchange format, as text).
;
;   is_dxf     A0 = a path → Z set if it ends in .dxf
;   load_dxf   A0 = the file: opened as a new drawing, which has no file of its own → Z set if it was (else
;              said, and all as before)
;
; Read are LINE, CIRCLE, ARC, ELLIPSE, POLYLINE, LWPOLYLINE, SPLINE, TEXT, MTEXT, ATTRIB, SOLID, TRACE, 3DFACE and
; LEADER, and what INSERT and DIMENSION show of the file's BLOCKS. The rest is counted, and said to be left out.
; draft_dxfout.i writes one.
;
; A DXF is pairs of lines: a number that says what it is, and the value. A 0 begins a thing of the kind it names:
; dx_record reads all of one, its numbers into dx_num and its texts into dx_str by what they are. All is gone
; through twice (dx_pass): the first time tells how far it reaches and which layers are used, so that a sheet, a
; scale and Draft's eight layers can be chosen, the second makes the lines and shapes. Meanwhile a place is in
; hundredths of a millimetre, but doubles: a map may be a hundred kilometres from its own origin.
;
; A4 is where it reads. dx_m takes a place in the file (or in a block) to the drawing: x' = a x + c y + e,
; y' = b x + d y + f; dx_mm is the same for what is read now, mirrored if that lies with its back up.

DX_FILE_MAX     equ     50000000                ; so many bytes at most
DX_CODES        equ     96                      ; the numbers kept, each by its own code …
DX_LINEW        equ     80                      ; … but the line's width (370) and which way is up (210, 220,
DX_UPX          equ     81                      ; 230) here
DX_UPY          equ     82
DX_UP           equ     83
DX_VERTS        equ     20000                   ; one polyline's points, DV_SIZE each
DV_X            equ     0
DV_Y            equ     8
DV_BULGE        equ     16                      ; (how round the way to the next is: the tangent of a quarter of it)
DV_SIZE         equ     24
DX_KNOTS        equ     20100                   ; one spline's knots, and as many weights
DX_BLOCKS       equ     2000
DB_NAME         equ     0                       ; L  a block: its name and how long that is,
DB_LEN          equ     4
DB_X            equ     8                       ; D  the place in it that is put where it is wanted,
DB_Y            equ     16
DB_AT           equ     24                      ; L  and where what is in it begins
DB_SIZE         equ     32
DX_LAYERS       equ     1000
DL_NAME         equ     0                       ; L  a layer: its name,
DL_LEN          equ     4
DL_COLOUR       equ     8                       ; W  its colour (1 to 255),
DL_FLAGS        equ     10                      ; W  LF_…,
DL_STYLE        equ     12                      ; W  and its lines, S_…
DL_SIZE         equ     16
DX_STYLES       equ     200
DS_NAME         equ     0                       ; L  a style of text: its name,
DS_LEN          equ     4
DS_FONT         equ     8                       ; W  0 Sans or 1 Serif,
DS_LOOK         equ     10                      ; W  bit 0 bold, 1 italic
DS_SIZE         equ     16
DX_USED         equ     64                      ; the layers used, each in the colours it is used in
DU_LAYER        equ     0                       ; L  its DL_…,
DU_COLOUR       equ     4                       ; W  Draft's layer that has that colour,
DU_OWN          equ     6                       ; W  1 if it is the layer's own,
DU_TO           equ     8                       ; W  and the one it is put on
DU_SIZE         equ     12
DX_TEXT         equ     4000                    ; a text's bytes
DX_DEEP         equ     8                       ; blocks in blocks
DX_MUCH         equ     500000                  ; things gone through (blocks in blocks may be very many)
DX_MARK         equ     100                     ; our own mark on a hatching's lines: Draft makes them itself
DX_WORK         equ     (DX_VERTS*DV_SIZE)+(DX_KNOTS*16)+(DX_BLOCKS*DB_SIZE)+(DX_LAYERS*DL_SIZE)+(DX_STYLES*DS_SIZE)

is_dxf: movem.l d0-d1/a0-a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #5,a1
        cmp.l   a0,a1
        blo.s   .no
        cmp.b   #'.',(a1)+
        bne.s   .no
        lea     txt_dxf,a0
        moveq   #3-1,d1
.each:  move.b  (a1)+,d0
        or.b    #$20,d0
        cmp.b   (a0)+,d0
        bne.s   .no
        dbf     d1,.each
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1               ; (the flags kept)
        rts

load_dxf:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a0,a3
        clr.l   dx_file
        clr.l   dx_mem
        move.l  #txt_dxfnot,d5                  ; D5 what is said if it is not to be
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .fail
        move.l  d0,d7
        move.l  d7,d1
        moveq   #0,d2
        moveq   #SEEK_END,d3
        rom     ROM_SEEK
        move.l  d0,d6                           ; D6 its bytes
        move.l  d7,d1
        rom     ROM_CLOSE
        cmp.l   #16,d6
        blt     .fail
        move.l  #txt_dxfroom,d5
        cmp.l   #DX_FILE_MAX,d6
        bgt     .fail
        move.l  d6,d1
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,dx_file
        beq     .fail
        move.l  #DX_WORK,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,dx_mem
        beq     .fail
        move.l  d0,dx_verts
        add.l   #DX_VERTS*DV_SIZE,d0
        move.l  d0,dx_knots
        add.l   #DX_KNOTS*8,d0
        move.l  d0,dx_weights
        add.l   #DX_KNOTS*8,d0
        move.l  d0,dx_blocks
        add.l   #DX_BLOCKS*DB_SIZE,d0
        move.l  d0,dx_layers
        add.l   #DX_LAYERS*DL_SIZE,d0
        move.l  d0,dx_styles
        move.l  #txt_dxfnot,d5
        move.l  a3,a0
        move.l  dx_file,a1
        move.l  d6,d1
        rom     ROM_LOAD
        cmp.l   d6,d0
        bne     .fail
        move.l  dx_file,a0
        move.l  a0,a1
        add.l   d6,a1
        move.b  #10,(a1)+                       ; (its last line ends)
        clr.b   (a1)
        move.l  a1,dx_end
        move.l  #txt_dxfbinary,d5
        cmp.l   #"Auto",(a0)                    ; ("AutoCAD Binary DXF")
        bne.s   .text
        cmp.l   #"CAD ",4(a0)
        beq     .fail
.text:  move.l  #txt_dxfnot,d5
        cmp.b   #$EF,(a0)                       ; (UTF-8's mark at its beginning)
        bne.s   .begins
        addq.l  #3,a0
.begins:
        move.l  a0,dx_start
        lea     dx_tens,a0                      ; 1, 10, 100 …
        fmove.d one,fp0
        moveq   #23-1,d0
.ten:   fmove.d fp0,(a0)+
        fmul.d  dx_ten,fp0
        dbf     d0,.ten
        clr.l   dx_nblocks
        clr.l   dx_nlayers
        clr.l   dx_nstyles
        clr.l   dx_nused
        clr.l   dx_units
        move.l  #1,dx_shrink
        clr.w   dx_limits
        clr.l   dx_ents
        fmove.d dx_most,fp0
        fmove.d fp0,dx_l
        fmove.d fp0,dx_b
        fneg.x  fp0,fp0
        fmove.d fp0,dx_r
        fmove.d fp0,dx_t
        move.w  #1,dx_pass
        bsr     dx_through
        tst.l   dx_ents                         ; (no part with things to draw: hardly a DXF)
        beq     .fail
        move.l  #txt_dxfempty,d5
        tst.l   dx_made
        beq     .fail
        bsr     dx_smaller
        bsr     dx_sheet
        jsr     new_doc                         ; taken
        move.w  dx_onsheet,sheet
        move.w  dx_scale,den
        moveq   #0,d0                           ; (its grid ten millimetres of paper, as when a scale is chosen)
        move.w  den,d0
        mulu.l  #10*UNIT,d0
        move.l  d0,grid
        bsr     dx_to_layers
        move.w  #2,dx_pass
        bsr     dx_through
        jsr     fresh
        lea     offered,a1                      ; the name it is offered to be saved by: the file's
        move.l  a3,a0
        jsr     append
        subq.l  #4,a1
        clr.b   (a1)
        bsr     dx_say
        move.l  #dx_told,msg
        moveq   #0,d7
        bra.s   .free
.fail:  move.l  d5,msg
        jsr     beep
        moveq   #1,d7
.free:  move.l  dx_mem,d0
        beq.s   .file
        move.l  d0,a0
        rom     ROM_MEMFREE
.file:  move.l  dx_file,d0
        beq.s   .done
        move.l  d0,a0
        rom     ROM_MEMFREE
.done:  tst.l   d7
        movem.l (sp)+,d0-d7/a0-a6               ; (the flags kept)
        rts

; What came of it → dx_told: "312 lines and shapes. Left out: 5 of kinds Draft does not have"
dx_say: movem.l d0/a0-a1,-(sp)
        lea     dx_told,a1
        move.l  count,d0
        jsr     put_num
        lea     txt_dxfmade,a0
        jsr     append
        move.l  dx_shrink,d0
        cmp.l   #1,d0
        beq.s   .large
        lea     txt_dxfsmall,a0
        jsr     append
        jsr     put_num
        lea     txt_dxftimes,a0
        jsr     append
.large:
        move.l  dx_left,d0
        beq.s   .all
        lea     txt_dxfleft,a0
        jsr     append
        jsr     put_num
        lea     txt_dxfkinds,a0
        jsr     append
.all:   move.l  dx_over,d0
        beq.s   .room
        lea     txt_dxfleft,a0
        jsr     append
        jsr     put_num
        lea     txt_dxfover,a0
        jsr     append
.room:  movem.l (sp)+,d0/a0-a1
        rts

; ── The file gone through ────────────────────────────────────────────────────

dx_through:
        movem.l d0-d7/a0-a6,-(sp)
        clr.l   dx_made
        clr.l   dx_left
        clr.l   dx_over
        clr.l   dx_work
        clr.w   dx_depth
        clr.l   dx_par
        clr.w   dx_group
        move.w  #255,dx_groups
        clr.w   dx_keepv
        move.l  dx_ents,a4                      ; the second time from the first part that is drawn
        cmp.w   #2,dx_pass
        beq     .drawn
        move.l  dx_start,a4
.next:  bsr     dx_read
        move.l  dx_code,d0
        bmi     .out
        bne.s   .next
        lea     dxn_section,a0
        bsr     dx_isval
        bne.s   .next
        bsr     dx_read                         ; (2, and which)
        cmp.w   #2,dx_pass
        beq.s   .which
        lea     dxn_header,a0
        bsr     dx_isval
        beq.s   .header
        lea     dxn_tables,a0
        bsr     dx_isval
        beq     .tables
        lea     dxn_blocks,a0
        bsr     dx_isval
        beq     .blocks
.which: lea     dxn_entities,a0
        bsr     dx_isval
        bne     .next
        tst.l   dx_ents
        bne.s   .drawn
        move.l  a4,dx_ents
.drawn: bsr     dx_read
        bsr     dx_root
        bsr     dx_entities
        bra     .next

; What the lengths are in, and how large the paper is
.header:
        moveq   #0,d7                           ; D7 the one it is at
.hpair: bsr     dx_read
        move.l  dx_code,d0
        ble     .out_or_next
        cmp.l   #9,d0
        bne.s   .hvalue
        moveq   #1,d7
        lea     dxn_insunits,a0
        bsr     dx_isval
        beq.s   .hpair
        moveq   #2,d7
        lea     dxn_limmin,a0
        bsr     dx_isval
        beq.s   .hpair
        moveq   #4,d7
        lea     dxn_limmax,a0
        bsr     dx_isval
        beq.s   .hpair
        moveq   #0,d7
        bra.s   .hpair
.hvalue:
        tst.l   d7
        beq.s   .hpair
        bsr     dx_float
        cmp.l   #1,d7
        bne.s   .limit
        fmove.l fp0,d0
        move.l  d0,dx_units
        bra.s   .hpair
.limit: lea     dx_lim,a0                       ; x, y at the bottom left, x, y at the top right
        move.l  d7,d1
        subq.l  #2,d1
        cmp.l   #10,d0
        beq.s   .lx
        cmp.l   #20,d0
        bne.s   .hpair
        addq.l  #1,d1
.lx:    fmove.d fp0,(a0,d1.l*8)
        bset    d1,dx_limits+1                  ; (all four: 15)
        bra     .hpair
.out_or_next:
        bmi     .out
        bra     .next

; Layers and styles of text, and whether Draft made the file
.nova:  cmp.l   #2,dx_code
        bne.s   .tables
        lea     dxn_nova,a0
        bsr     dx_isval
        bne.s   .tables
        st      dx_limits
.tables:
        bsr     dx_read
.table: tst.l   dx_code
        bmi     .out
        bne.s   .nova
        lea     dxn_endsec,a0
        bsr     dx_isval
        beq     .next
        lea     dxn_layer,a0
        bsr     dx_isval
        beq.s   .layer
        lea     dxn_style,a0
        bsr     dx_isval
        bne.s   .tables
        bsr     dx_record
        bsr     dx_new_style
        bra.s   .table
.layer: bsr     dx_record
        bsr     dx_new_layer
        bra.s   .table

; Where each block is
.blocks:
        bsr     dx_read
.block: tst.l   dx_code
        bmi     .out
        bne.s   .blocks
        lea     dxn_endsec,a0
        bsr     dx_isval
        beq     .next
        lea     dxn_block,a0
        bsr     dx_isval
        bne.s   .blocks
        bsr     dx_record
        move.l  dx_nblocks,d0
        cmp.l   #DX_BLOCKS,d0
        bhs.s   .block
        addq.l  #1,dx_nblocks
        lsl.l   #5,d0
        move.l  dx_blocks,a0
        add.l   d0,a0
        move.l  dx_str+(2*8),DB_NAME(a0)
        move.l  dx_str+(2*8)+4,DB_LEN(a0)
        fmove.d dx_num+(10*8),fp0
        fmove.d fp0,DB_X(a0)
        fmove.d dx_num+(20*8),fp0
        fmove.d fp0,DB_Y(a0)
        move.l  dx_here,DB_AT(a0)
        bra.s   .block
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts

; dx_m: from the file's units to hundredths of a millimetre (a file that does not say: millimetres)
dx_root:
        movem.l d0/a0,-(sp)
        move.l  dx_units,d0
        cmp.l   #DX_UNITS,d0
        blo.s   .known
        moveq   #0,d0
.known: lea     dx_unit,a0
        fmove.d (a0,d0.l*8),fp0
        fdiv.l  dx_shrink,fp0
        lea     dx_m,a0
        fmove.d zero,fp1
        fmove.d fp0,(a0)+
        fmove.d fp1,(a0)+
        fmove.d fp1,(a0)+
        fmove.d fp0,(a0)+
        fmove.d fp1,(a0)+
        fmove.d fp1,(a0)
        movem.l (sp)+,d0/a0
        rts

; ── Its lines ────────────────────────────────────────────────────────────────

; The next line → A1 it, D1 how long it is, A4 after it; Z set at the end (D0 used)
dx_line:
        cmp.l   dx_end,a4
        bhs.s   .end
        move.l  a4,a1
.byte:  move.b  (a4)+,d0
        cmp.b   #13,d0
        bhi.s   .byte
        beq.s   .cr
        cmp.b   #10,d0
        bne.s   .byte
        move.l  a4,d1
        sub.l   a1,d1
        subq.l  #1,d1
        moveq   #1,d0
        rts
.cr:    move.l  a4,d1
        sub.l   a1,d1
        subq.l  #1,d1
        cmp.b   #10,(a4)
        bne.s   .alone
        addq.l  #1,a4
.alone: moveq   #1,d0
        rts
.end:   moveq   #0,d0
        rts

; The next pair → dx_code (−1: there is none; 999: one that is nobody's), dx_val and dx_len; dx_here where it
; begins
dx_read:
        movem.l d0-d4/a1,-(sp)
        move.l  a4,dx_here
        bsr.s   dx_line
        beq.s   .end
        moveq   #0,d2
        moveq   #0,d3                           ; D3 its digits
.digit: subq.l  #1,d1
        bmi.s   .number
        moveq   #0,d0
        move.b  (a1)+,d0
        cmp.b   #' ',d0
        beq.s   .digit
        sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .none
        mulu.l  #10,d2
        add.l   d0,d2
        addq.l  #1,d3
        cmp.l   #5,d3
        blo.s   .digit
.none:  moveq   #0,d3
.number:
        tst.l   d3
        bne.s   .good
        move.l  #999,d2
.good:  bsr     dx_line
        beq.s   .end
        move.l  d2,dx_code
        move.l  a1,dx_val
        move.l  d1,dx_len
        movem.l (sp)+,d0-d4/a1
        rts
.end:   move.l  #-1,dx_code
        clr.l   dx_len
        movem.l (sp)+,d0-d4/a1
        rts

; The value just read as a number → FP0 (FP1 used)
dx_float:
        movem.l d0-d5/a0-a1,-(sp)
        move.l  dx_val,a1
        move.l  dx_len,d1
        fmove.d zero,fp0
        moveq   #0,d2                           ; D2 1 below nothing, D3 the digits after the point, D4 all,
        moveq   #0,d3                           ; D5 1 after the point
        moveq   #0,d4
        moveq   #0,d5
.each:  subq.l  #1,d1
        bmi     .scaled
        moveq   #0,d0
        move.b  (a1)+,d0
        cmp.b   #'0',d0
        blo.s   .sign
        cmp.b   #'9',d0
        bhi.s   .letter
        sub.b   #'0',d0
        cmp.l   #18,d4                          ; (more than a double has)
        bhs.s   .many
        addq.l  #1,d4
        fmul.d  dx_ten,fp0
        fadd.l  d0,fp0
        add.l   d5,d3
        bra.s   .each
.many:  tst.l   d5
        bne.s   .each
        subq.l  #1,d3
        bra.s   .each
.sign:  cmp.b   #'.',d0
        bne.s   .minus
        moveq   #1,d5
        bra.s   .each
.minus: cmp.b   #'-',d0
        bne.s   .each
        moveq   #1,d2
        bra.s   .each
.letter:
        or.b    #$20,d0
        cmp.b   #'e',d0
        bne.s   .scaled
        moveq   #0,d4                           ; its power of ten
        moveq   #0,d5
.power: subq.l  #1,d1
        bmi.s   .powered
        moveq   #0,d0
        move.b  (a1)+,d0
        cmp.b   #'-',d0
        bne.s   .pdigit
        moveq   #1,d5
        bra.s   .power
.pdigit:
        cmp.b   #'0',d0
        blo.s   .power
        cmp.b   #'9',d0
        bhi.s   .powered
        cmp.l   #1000,d4
        bhs.s   .power
        sub.b   #'0',d0
        mulu.w  #10,d4
        add.l   d0,d4
        bra.s   .power
.powered:
        tst.l   d5
        beq.s   .up
        neg.l   d4
.up:    sub.l   d4,d3
.scaled:
        lea     dx_tens,a0
        tst.l   d3
        beq.s   .signed
        bmi.s   .times
        cmp.l   #300,d3
        ble.s   .divide
        fmove.d zero,fp0
        bra.s   .signed
.divide:
        cmp.l   #22,d3
        ble.s   .last
        fdiv.d  22*8(a0),fp0
        sub.l   #22,d3
        bra.s   .divide
.last:  fdiv.d  (a0,d3.l*8),fp0
        bra.s   .signed
.times: neg.l   d3
        cmp.l   #30,d3                          ; (far outside every drawing)
        ble.s   .small
        moveq   #30,d3
.small: cmp.l   #22,d3
        ble.s   .tlast
        fmul.d  22*8(a0),fp0
        sub.l   #22,d3
.tlast: fmul.d  (a0,d3.l*8),fp0
.signed:
        tst.l   d2
        beq.s   .done
        fneg.x  fp0,fp0
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; Is the value just read the word A0? (dx_iskind: what the record is) → Z set
dx_iskind:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  dx_kind,a1
        move.l  dx_kindn,d1
        bra.s   dx_isit
dx_isval:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  dx_val,a1
        move.l  dx_len,d1
dx_isit:
        move.b  (a0)+,d0
        beq.s   .end
        subq.l  #1,d1
        bmi.s   .no
        cmp.b   (a1)+,d0
        beq.s   dx_isit
.no:    moveq   #1,d1
.end:   tst.l   d1
        beq.s   .done
        subq.l  #1,d1                           ; (spaces after it)
        cmp.b   #' ',(a1)+
        beq.s   .end
        moveq   #1,d1
.done:  movem.l (sp)+,d0-d1/a0-a1               ; (the flags kept)
        rts

; Are the names A0, D0 long, and A1, D1 long, the same, small letters as large? → Z set
dx_same:
        movem.l d0-d3/a0-a1,-(sp)
        cmp.l   d0,d1
        bne.s   .done
.each:  subq.l  #1,d1
        bmi.s   .yes
        move.b  (a0)+,d2
        move.b  (a1)+,d3
        cmp.b   d2,d3
        beq.s   .each
        bsr.s   dx_large
        exg     d2,d3
        bsr.s   dx_large
        cmp.b   d2,d3
        beq.s   .each
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts
; The letter D2 large
dx_large:
        cmp.b   #'a',d2
        blo.s   .done
        cmp.b   #'z',d2
        bhi.s   .done
        sub.b   #$20,d2
.done:  rts

; Is the word A0 (large letters) anywhere in the text A1, D1 long? → Z set
dx_has: movem.l d0-d4/a0-a3,-(sp)
.from:  tst.l   d1
        beq.s   .no
        move.l  a0,a2
        move.l  a1,a3
        move.l  d1,d4
.each:  move.b  (a2)+,d3
        beq.s   .yes
        subq.l  #1,d4
        bmi.s   .no
        move.b  (a3)+,d2
        bsr.s   dx_large
        cmp.b   d2,d3
        beq.s   .each
        addq.l  #1,a1
        subq.l  #1,d1
        bra.s   .from
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; What the pair just read (a 0) begins, all of it read: dx_kind, dx_num (dx_had: which of them it has),
; dx_str, dx_text its text (1, and 3 before it), its points, knots and weights; the next 0 is read then
dx_record:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  dx_val,dx_kind
        move.l  dx_len,dx_kindn
        lea     dx_num,a0
        moveq   #((DX_CODES*8)+DX_CODES+80)/16-1,d0
.clear: clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        dbf     d0,.clear
        clr.l   dx_nmarks
        clr.w   dx_ours
        clr.w   dx_past
        clr.l   dx_textn
        clr.l   dx_nknots
        clr.l   dx_nweights
        tst.w   dx_keepv
        bne.s   .kept
        clr.l   dx_nverts
.kept:  lea     dxn_spline,a0
        bsr     dx_iskind
        seq     dx_curved
.pair:  bsr     dx_read
        move.l  dx_code,d0
        ble     .done
        tst.w   dx_past
        bne.s   .pair
        cmp.l   #10,d0
        blo     .text
        cmp.l   #DX_LINEW,d0
        bhs     .far
        bsr     dx_float
.number:
        lea     dx_num,a0
        fmove.d fp0,(a0,d0.l*8)
        lea     dx_had,a0
        st      (a0,d0.l)
        cmp.l   #10,d0
        beq.s   .newx
        cmp.l   #20,d0
        beq     .newy
        cmp.l   #42,d0
        beq     .bulge
        tst.b   dx_curved
        beq.s   .pair
        cmp.l   #40,d0
        beq     .knot
        cmp.l   #41,d0
        beq     .weight
        cmp.l   #11,d0                          ; (a spline with only the places it goes through)
        beq.s   .fitx
        cmp.l   #21,d0
        bne     .pair
        tst.b   dx_had+10
        beq.s   .newy
        bra     .pair
.fitx:  tst.b   dx_had+10
        bne     .pair
.newx:  move.l  dx_nverts,d1
        cmp.l   #DX_VERTS,d1
        bhs     .pair
        addq.l  #1,dx_nverts
        mulu.l  #DV_SIZE,d1
        move.l  dx_verts,a0
        add.l   d1,a0
        fmove.d fp0,DV_X(a0)
        clr.l   DV_Y(a0)
        clr.l   DV_Y+4(a0)
        clr.l   DV_BULGE(a0)
        clr.l   DV_BULGE+4(a0)
        bra     .pair
.newy:  bsr     .last
        beq     .pair
        fmove.d fp0,DV_Y(a0)
        bra     .pair
.bulge: bsr     .last
        beq     .pair
        fmove.d fp0,DV_BULGE(a0)
        bra     .pair
.knot:  move.l  dx_nknots,d1
        cmp.l   #DX_KNOTS,d1
        bhs     .pair
        addq.l  #1,dx_nknots
        move.l  dx_knots,a0
        fmove.d fp0,(a0,d1.l*8)
        bra     .pair
.weight:
        move.l  dx_nweights,d1
        cmp.l   #DX_KNOTS,d1
        bhs     .pair
        addq.l  #1,dx_nweights
        move.l  dx_weights,a0
        fmove.d fp0,(a0,d1.l*8)
        bra     .pair
; The last point → A0, Z set if there is none
.last:  move.l  dx_nverts,d1
        beq.s   .rts
        subq.l  #1,d1
        mulu.l  #DV_SIZE,d1
        move.l  dx_verts,a0
        add.l   d1,a0
        moveq   #1,d1
.rts:   rts
.text:  move.l  dx_val,a1
        move.l  dx_len,d1
        lea     dx_str,a0
        move.l  a1,(a0,d0.l*8)
        move.l  d1,4(a0,d0.l*8)
        cmp.l   #1,d0
        beq.s   .more
        cmp.l   #3,d0
        bne     .pair
.more:  move.l  dx_textn,d2
        lea     dx_text,a0
        bra.s   .tnext
.letter:
        cmp.l   #DX_TEXT,d2
        bhs.s   .full
        move.b  (a1)+,(a0,d2.l)
        addq.l  #1,d2
.tnext: subq.l  #1,d1
        bpl.s   .letter
.full:  move.l  d2,dx_textn
        bra     .pair
.far:   cmp.l   #101,d0                         ; (another thing inside it: its numbers are not this one's)
        bne.s   .notin
        move.w  #1,dx_past
        bra     .pair
.notin: moveq   #DX_UPX,d1
        cmp.l   #210,d0
        beq.s   .up
        moveq   #DX_UPY,d1
        cmp.l   #220,d0
        beq.s   .up
        moveq   #DX_UP,d1
        cmp.l   #230,d0
        bne.s   .notup
.up:    bsr     dx_float
        move.l  d1,d0
        bra     .number
.notup: cmp.l   #370,d0
        bne.s   .notwide
        bsr     dx_float
        moveq   #DX_LINEW,d0
        bra     .number
.notwide:
        cmp.l   #1001,d0                        ; what Draft has put by itself
        bne.s   .notwhose
        lea     dxn_nova,a0
        bsr     dx_isval
        seq     dx_ours
        bra     .pair
.notwhose:
        cmp.l   #1070,d0
        bne     .pair
        tst.b   dx_ours
        beq     .pair
        move.l  dx_nmarks,d1
        cmp.l   #4,d1
        bhs     .pair
        addq.l  #1,dx_nmarks
        bsr     dx_float
        lea     dx_marks,a0
        fmove.l fp0,d0
        move.l  d0,(a0,d1.l*4)
        bra     .pair
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; ── Layers, styles ───────────────────────────────────────────────────────────

; The layer just read, one more
dx_new_layer:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  dx_str+(2*8),a1
        move.l  dx_str+(2*8)+4,d1
        bsr     dx_layer_of
        moveq   #7,d0
        tst.b   dx_had+62
        beq.s   .colour
        fmove.d dx_num+(62*8),fp0
        fmove.l fp0,d0
        tst.l   d0
        bpl.s   .colour
        neg.l   d0                              ; (below nothing: it is not shown)
        or.w    #LF_HIDDEN,DL_FLAGS(a2)
.colour:
        cmp.l   #255,d0
        bls.s   .is
        moveq   #7,d0
.is:    move.w  d0,DL_COLOUR(a2)
        fmove.d dx_num+(70*8),fp0
        fmove.l fp0,d0
        btst    #0,d0                           ; (frozen)
        beq.s   .thawed
        or.w    #LF_HIDDEN,DL_FLAGS(a2)
.thawed:
        btst    #2,d0
        beq.s   .free
        or.w    #LF_LOCKED,DL_FLAGS(a2)
.free:  move.l  dx_str+(6*8),a1
        move.l  dx_str+(6*8)+4,d1
        bsr     dx_dashes
        tst.l   d0
        bpl.s   .dashed
        moveq   #S_THICK,d0
.dashed:
        bsr     dx_width
        move.w  d0,DL_STYLE(a2)
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The layer named A1, D1 long → A2: made, if the file has not said what it is
dx_layer_of:
        movem.l d0/d2/a0,-(sp)
        move.l  dx_layers,a2
        move.l  dx_nlayers,d2
        bra.s   .next
.each:  move.l  DL_NAME(a2),a0
        move.l  DL_LEN(a2),d0
        bsr     dx_same
        beq.s   .done
        lea     DL_SIZE(a2),a2
.next:  subq.l  #1,d2
        bpl.s   .each
        cmp.l   #DX_LAYERS,dx_nlayers
        blo.s   .new
        move.l  dx_layers,a2                    ; (so many: the first)
        bra.s   .done
.new:   addq.l  #1,dx_nlayers
        move.l  a1,DL_NAME(a2)
        move.l  d1,DL_LEN(a2)
        move.w  #7,DL_COLOUR(a2)
        clr.w   DL_FLAGS(a2)
        clr.w   DL_STYLE(a2)
.done:  movem.l (sp)+,d0/d2/a0
        rts

; The kind of line named A1, D1 long → D0: S_…, or −1 if it is as its layer's
dx_dashes:
        movem.l d1/a0,-(sp)
        tst.l   d1
        beq.s   .layers
        lea     dxn_by,a0                       ; BYLAYER, BYBLOCK
        bsr     dx_has
        beq.s   .layers
        moveq   #S_THICK,d0
        lea     dxn_cont,a0
        bsr     dx_has
        beq.s   .done
        moveq   #S_CENTRE,d0
        lea     dxn_cent,a0
        bsr     dx_has
        beq.s   .done
        lea     dxn_dashdot,a0
        bsr     dx_has
        beq.s   .done
        lea     dxn_divide,a0
        bsr     dx_has
        beq.s   .done
        lea     dxn_phantom,a0
        bsr     dx_has
        beq.s   .done
        lea     dxn_chain,a0
        bsr     dx_has
        beq.s   .done
        moveq   #S_DASHED,d0
        bra.s   .done
.layers:
        moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0
        rts

; D0 as it is with the width of what was just read, if that has one: a solid line thick, or thin (under a
; quarter of a millimetre)
dx_width:
        movem.l d1,-(sp)
        cmp.l   #S_THIN,d0
        bhi.s   .done
        tst.b   dx_had+DX_LINEW
        beq.s   .done
        fmove.d dx_num+(DX_LINEW*8),fp0
        fmove.l fp0,d1
        tst.l   d1                              ; (−1 its layer's, −2 its block's, −3 the usual)
        bmi.s   .done
        moveq   #S_THICK,d0
        cmp.l   #25,d1
        bhs.s   .done
        moveq   #S_THIN,d0
.done:  movem.l (sp)+,d1
        rts

; The style of text just read, one more
dx_new_style:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  dx_nstyles,d0
        cmp.l   #DX_STYLES,d0
        bhs     .done
        addq.l  #1,dx_nstyles
        lsl.l   #4,d0
        move.l  dx_styles,a2
        add.l   d0,a2
        move.l  dx_str+(2*8),a1
        move.l  dx_str+(2*8)+4,d1
        move.l  a1,DS_NAME(a2)
        move.l  d1,DS_LEN(a2)
        clr.w   DS_FONT(a2)
        moveq   #0,d2
        bsr.s   .looks                          ; by its name, and by its font's file's
        move.l  dx_str+(3*8),a1
        move.l  dx_str+(3*8)+4,d1
        bsr.s   .looks
        lea     dxn_bd,a0
        bsr     dx_has
        bne.s   .light
        or.w    #1,d2
.light: fmove.d dx_num+(50*8),fp0
        fcmp.d  three,fp0
        fble    .upright
        or.w    #2,d2
.upright:
        move.w  d2,DS_LOOK(a2)
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts
.looks: lea     dxn_bold,a0
        bsr     dx_has
        bne.s   .notbold
        or.w    #1,d2
.notbold:
        lea     dxn_italic,a0
        bsr     dx_has
        beq.s   .slants
        lea     dxn_obliq,a0
        bsr     dx_has
        bne.s   .notslant
.slants:
        or.w    #2,d2
.notslant:
        lea     dxn_times,a0
        bsr     dx_has
        beq.s   .serif
        lea     dxn_serif,a0
        bsr     dx_has
        bne.s   .sans
        lea     dxn_sans,a0
        bsr     dx_has
        beq.s   .sans
.serif: move.w  #1,DS_FONT(a2)
.sans:  rts

; How what was just read is drawn: dx_style, dx_on the layer and colour it is used in (DU_…), dx_hatch,
; dx_pattern, dx_ownone; dx_mm where it goes
dx_look:
        movem.l d0-d5/a0-a3,-(sp)
        lea     dx_m,a0
        lea     dx_mm,a1
        moveq   #12-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.l  dx_str+(8*8),a1
        move.l  dx_str+(8*8)+4,d1
        beq.s   .zero
        cmp.l   #1,d1
        bne.s   .named
        cmp.b   #'0',(a1)
        bne.s   .named
.zero:  move.l  dx_par,a2                       ; (on layer 0 in a block: on the one the block is put on)
        cmp.l   #0,a2
        bne.s   .layer
        lea     dxn_zero,a1
        moveq   #1,d1
.named: bsr     dx_layer_of
.layer: move.l  a2,dx_layer
        move.w  DL_COLOUR(a2),d3                ; D3 its colour
        tst.b   dx_had+62
        beq.s   .coloured
        fmove.d dx_num+(62*8),fp0
        fmove.l fp0,d0
        tst.l   d0
        bgt.s   .own
        blt.s   .coloured
        tst.l   dx_par                          ; (its block's)
        beq.s   .coloured
        move.w  dx_par_colour,d3
        bra.s   .coloured
.own:   cmp.l   #255,d0
        bhi.s   .coloured
        move.w  d0,d3
.coloured:
        move.w  d3,dx_colour
        move.l  dx_str+(6*8),a1                 ; its line
        move.l  dx_str+(6*8)+4,d1
        bsr     dx_dashes
        tst.l   d0
        bgt.s   .dashed
        blt.s   .layers
        cmp.w   #S_THIN,DL_STYLE(a2)            ; (solid by itself: as thin as its layer's)
        bne.s   .dashed
.layers:
        moveq   #0,d0
        move.w  DL_STYLE(a2),d0
.dashed:
        bsr     dx_width
        moveq   #0,d1                           ; what Draft itself wrote: its line, and what it is a part of
        moveq   #0,d2
        moveq   #0,d4
        move.l  dx_nmarks,d5
        beq.s   .marked
        lea     dx_marks,a0
        cmp.l   #S_CENTRE,(a0)
        bhi.s   .marked
        move.l  (a0),d0
        cmp.l   #4,d5
        blo.s   .marked
        cmp.l   #255,4(a0)
        bhi.s   .marked
        cmp.l   #4,8(a0)
        bhi.s   .marked
        cmp.l   #255,12(a0)
        bhi.s   .marked
        move.l  4(a0),d1
        move.l  8(a0),d2
        move.l  12(a0),d4
.marked:
        move.w  d0,dx_style
        move.w  d1,dx_hatch
        move.w  d2,dx_pattern
        move.w  d4,dx_ownone
        bsr     dx_colour_of                    ; D0 Draft's layer of that colour
        move.l  d0,d4
        move.w  DL_COLOUR(a2),d3
        bsr     dx_colour_of
        cmp.l   d0,d4
        seq     d5                              ; D5 is it the layer's own?
        lea     dx_used,a3
        move.l  dx_nused,d2
        bra.s   .unext
.used:  cmp.l   DU_LAYER(a3),a2
        bne.s   .other
        cmp.w   DU_COLOUR(a3),d4
        beq.s   .found
.other: lea     DU_SIZE(a3),a3
.unext: subq.l  #1,d2
        bpl.s   .used
        cmp.l   #DX_USED,dx_nused
        blo.s   .new
        lea     dx_used,a3                      ; (so many: as the first)
        bra.s   .found
.new:   addq.l  #1,dx_nused
        move.l  a2,DU_LAYER(a3)
        move.w  d4,DU_COLOUR(a3)
        and.w   #1,d5
        move.w  d5,DU_OWN(a3)
        clr.w   DU_TO(a3)
.found: move.l  a3,dx_on
        movem.l (sp)+,d0-d5/a0-a3
        rts

; The colour D3 (AutoCAD's, 1 to 255) → D0 Draft's layer that has the one most like it
dx_colour_of:
        move.l  a0,-(sp)
        moveq   #0,d0
        move.w  d3,d0
        cmp.w   #10,d0
        blo.s   .first
        cmp.w   #250,d0
        bhs.s   .grey
        divu.w  #10,d0                          ; (the rest are 24 round the colour wheel, in tens)
        add.w   #9,d0
        and.l   #$FFFF,d0
.first: lea     dx_colours,a0
        move.b  (a0,d0.l),d0
        move.l  (sp)+,a0
        rts
.grey:  moveq   #7,d0
        move.l  (sp)+,a0
        rts

; The layers used → Draft's eight: first each to the one of its colour, if that is free; then those left to any
; that is, a layer drawn in several colours in its own; and when all are taken, with those of its colour
dx_to_layers:
        movem.l d0-d5/a0-a3,-(sp)
        moveq   #0,d5                           ; D5 the taken ones, a bit each
        moveq   #0,d4                           ; D4 which time: 0 layers' own colours, 1 others, 2 any
.time:  lea     dx_used,a3
        move.l  dx_nused,d3
        bra     .next
.each:  tst.w   DU_TO(a3)                       ; (DU_TO + 1 meanwhile)
        bne     .not
        moveq   #0,d0
        move.w  DU_COLOUR(a3),d0
        cmp.l   #2,d4
        beq.s   .any
        move.w  DU_OWN(a3),d1
        eor.w   #1,d1
        cmp.w   d1,d4
        bne     .not
        btst    d0,d5
        bne     .not
        bra.s   .take
.any:   tst.w   DU_OWN(a3)
        beq.s   .with
        moveq   #0,d1
.look:  btst    d1,d5
        beq.s   .free
        addq.l  #1,d1
        cmp.l   #LAYERS,d1
        blo.s   .look
.with:  addq.w  #1,d0                           ; with the others of its colour
        move.w  d0,DU_TO(a3)
        bra.s   .not
.free:  move.l  d1,d0
.take:  bset    d0,d5
        move.w  d0,DU_TO(a3)
        addq.w  #1,DU_TO(a3)
        move.l  DU_LAYER(a3),a2
        lea     layer_flags,a0
        move.w  DL_FLAGS(a2),(a0,d0.l*2)
        tst.w   DU_OWN(a3)                      ; its name, if it has one (0 is nobody's), and it is the first of it
        beq.s   .not
        move.l  DL_LEN(a2),d1
        beq.s   .not
        move.l  DL_NAME(a2),a1
        cmp.l   #1,d1
        bne.s   .name
        cmp.b   #'0',(a1)
        beq.s   .not
.name:  lea     dx_text,a0
        move.l  d1,dx_textn
        cmp.l   #DX_TEXT,d1
        bls.s   .fits
        move.l  #DX_TEXT,d1
        move.l  d1,dx_textn
        bra.s   .fits
.letter:
        move.b  (a1)+,(a0)+
.fits:  subq.l  #1,d1
        bpl.s   .letter
        moveq   #0,d1
        bsr     dx_letters
        jsr     layer_name                      ; (D0's → A0)
        bsr     dx_put_name
.not:   lea     DU_SIZE(a3),a3
.next:  subq.l  #1,d3
        bpl     .each
        addq.l  #1,d4
        cmp.l   #3,d4
        blo     .time
        lea     dx_used,a3
        move.l  dx_nused,d3
        bra.s   .dnext
.done:  subq.w  #1,DU_TO(a3)
        lea     DU_SIZE(a3),a3
.dnext: subq.l  #1,d3
        bpl.s   .done
        movem.l (sp)+,d0-d5/a0-a3
        rts

; The name in dx_out put at A0, LAYER_NAME bytes: whole letters only, and no / (a file's names have none)
dx_put_name:
        movem.l d0-d2/a0-a1,-(sp)
        lea     dx_out,a1
        tst.b   (a1)
        beq.s   .done
        moveq   #LAYER_NAME-1,d2
.letter:
        move.b  (a1),d0
        beq.s   .end
        moveq   #1,d1                           ; D1 how many bytes it is
        cmp.b   #$C0,d0
        blo.s   .long
        moveq   #2,d1
        cmp.b   #$E0,d0
        blo.s   .long
        moveq   #3,d1
        cmp.b   #$F0,d0
        blo.s   .long
        moveq   #4,d1
.long:  sub.l   d1,d2
        bmi.s   .end
.byte:  move.b  (a1)+,d0
        beq.s   .end
        cmp.b   #'/',d0
        beq.s   .dash
        cmp.b   #' ',d0
        bhs.s   .put
.dash:  moveq   #'-',d0
.put:   move.b  d0,(a0)+
        subq.l  #1,d1
        bne.s   .byte
        bra.s   .letter
.end:   clr.b   (a0)
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; ── What is drawn ────────────────────────────────────────────────────────────

; From the pair just read (a 0) to where the part, or the block, ends
dx_entities:
        movem.l d0-d7/a0-a3/a5-a6,-(sp)
.each:  tst.l   dx_code
        bmi     .out
        lea     dxn_endsec,a0
        bsr     dx_isval
        beq     .out
        lea     dxn_endblk,a0
        bsr     dx_isval
        beq     .out
        addq.l  #1,dx_work
        cmp.l   #DX_MUCH,dx_work
        bhi.s   .much
        bsr     dx_record
        tst.b   dx_had+60                       ; (not to be seen)
        beq.s   .seen
        tst.l   dx_num+(60*8)
        bne.s   .each
.seen:  tst.w   dx_depth                        ; (on a sheet of paper of its own, not in the drawing)
        bne.s   .here
        tst.l   dx_num+(67*8)
        bne.s   .each
.here:  tst.l   dx_nmarks                       ; (a hatching's line, which Draft makes by itself)
        beq.s   .drawn
        cmp.l   #DX_MARK,dx_marks
        beq.s   .each
.drawn: lea     dx_kinds,a2
.kind:  move.l  (a2)+,d0
        beq.s   .other
        move.l  d0,a0
        move.l  (a2)+,a3
        bsr     dx_iskind
        bne.s   .kind
        jsr     (a3)
        bra     .each
.other: addq.l  #1,dx_left
        bra     .each
.much:  addq.l  #1,dx_over
.out:   movem.l (sp)+,d0-d7/a0-a3/a5-a6
dx_nothing:
        rts

; Seen from above, if it lies in a plane of its own, as DXF says how one lies by which way is up from it (LINE,
; SPLINE and ELLIPSE are always where they say). One with its back up is mirrored
dx_ocs: tst.b   dx_had+DX_UP
        beq     .done
        fmove.d dx_num+(DX_UPX*8),fp4           ; FP4, FP5, FP6 up
        fmove.d dx_num+(DX_UPY*8),fp5
        fmove.d dx_num+(DX_UP*8),fp6
        fabs.x  fp4,fp0
        fabs.x  fp5,fp1
        fmove.x fp0,fp2
        fadd.x  fp1,fp2
        fcmp.d  tiny,fp2
        fbgt    .tilted
        ftst.x  fp6
        fbge    .done                           ; (as all else)
.tilted:
        fcmp.d  dx_64th,fp0                     ; its x: along y × up if it is nearly flat, else along z × up
        fbge    .steep
        fcmp.d  dx_64th,fp1
        fbge    .steep
        fmove.x fp6,fp0
        fmove.d zero,fp1
        fneg.x  fp4,fp2
        bra.s   .xway
.steep: fneg.x  fp5,fp0
        fmove.x fp4,fp1
        fmove.d zero,fp2
.xway:  fmove.x fp0,fp3
        fmul.x  fp3,fp3
        fmove.x fp1,fp7
        fmul.x  fp7,fp7
        fadd.x  fp7,fp3
        fmove.x fp2,fp7
        fmul.x  fp7,fp7
        fadd.x  fp7,fp3
        fsqrt.x fp3,fp3
        fcmp.d  tiny,fp3
        fble    .done
        fdiv.x  fp3,fp0
        fdiv.x  fp3,fp1
        fdiv.x  fp3,fp2
        fmove.d fp0,dx_q
        fmove.d fp1,dx_q+8
        fmove.x fp5,fp3                         ; its y: up × its x
        fmul.x  fp2,fp3
        fmul.x  fp6,fp1
        fsub.x  fp1,fp3
        fmove.d fp3,dx_q+16
        fmul.x  fp6,fp0
        fmul.x  fp4,fp2
        fsub.x  fp2,fp0
        fmove.d fp0,dx_q+24
        fmove.d dx_num+(38*8),fp3               ; how high it is there (an LWPOLYLINE's by itself)
        tst.b   dx_had+38
        bne.s   .high
        fmove.d dx_num+(30*8),fp3
.high:  fmove.x fp4,fp0
        fmul.x  fp3,fp0
        fmove.x fp5,fp1
        fmul.x  fp3,fp1
        bsr     dx_point
        fmove.d fp0,dx_q+32
        fmove.d fp1,dx_q+40
        fmove.d dx_q,fp0
        fmove.d dx_q+8,fp1
        bsr     dx_turn
        fmove.d fp0,dx_q
        fmove.d fp1,dx_q+8
        fmove.d dx_q+16,fp0
        fmove.d dx_q+24,fp1
        bsr     dx_turn
        fmove.d fp0,dx_mm+16
        fmove.d fp1,dx_mm+24
        movem.l d0-d3,-(sp)
        movem.l dx_q,d0-d3
        movem.l d0-d3,dx_mm
        movem.l dx_q+32,d0-d3
        movem.l d0-d3,dx_mm+32
        movem.l (sp)+,d0-d3
.done:  rts

; The place FP0, FP1 in the file → on the drawing (dx_turn: a way, not a place; FP2, FP3 used)
dx_point:
        bsr.s   dx_turn
        fadd.d  dx_mm+32,fp0
        fadd.d  dx_mm+40,fp1
        rts
dx_turn:
        fmove.x fp0,fp2
        fmul.d  dx_mm,fp2
        fmove.x fp1,fp3
        fmul.d  dx_mm+16,fp3
        fadd.x  fp3,fp2
        fmul.d  dx_mm+8,fp0
        fmul.d  dx_mm+24,fp1
        fadd.x  fp0,fp1
        fmove.x fp2,fp0
        rts

; The place of the codes D0 and D0 + 10 on the drawing → FP0, FP1
dx_place:
        move.l  a0,-(sp)
        lea     dx_num,a0
        fmove.d (a0,d0.l*8),fp0
        fmove.d 80(a0,d0.l*8),fp1
        bsr.s   dx_point
        move.l  (sp)+,a0
        rts

; The drawing goes as far as FP0, FP1
dx_reach:
        fcmp.d  dx_l,fp0
        fbge    .left
        fmove.d fp0,dx_l
.left:  fcmp.d  dx_r,fp0
        fble    .right
        fmove.d fp0,dx_r
.right: fcmp.d  dx_b,fp1
        fbge    .bottom
        fmove.d fp1,dx_b
.bottom:
        fcmp.d  dx_t,fp1
        fble    .top
        fmove.d fp1,dx_t
.top:   rts

; FP0, FP1 on the drawing → (A1)+, x and y as an item has them, moved to where the drawing is put (D0 used)
dx_at_item:
        fadd.d  dx_movex,fp0
        bsr.s   dx_long
        move.l  d0,(a1)+
        fadd.d  dx_movey,fp1
        fmove.x fp1,fp0
        bsr.s   dx_long
        move.l  d0,(a1)+
        rts
dx_long:
        fcmp.d  c_far,fp0                       ; a kilometre at most
        fble    .low
        move.l  #100000000,d0
        rts
.low:   fcmp.d  dx_near,fp0
        fbge    .in
        move.l  #-100000000,d0
        rts
.in:    fmove.l fp0,d0
        rts

; An item made ready: dx_it → A0, all 0 but its type D0
dx_begin:
        lea     dx_it+IT_SIZE,a0
        clr.l   -(a0)
        clr.l   -(a0)
        clr.l   -(a0)
        clr.l   -(a0)
        clr.l   -(a0)
        clr.l   -(a0)
        clr.l   -(a0)
        clr.l   -(a0)
        move.b  d0,IT_TYPE(a0)
        rts

; dx_it put among the items, as dx_look said
dx_put: movem.l d0/a0-a1,-(sp)
        move.l  count,d0
        cmp.l   #ITEMS_MAX,d0
        bhs.s   .full
        lea     dx_it,a0
        move.l  dx_on,a1
        move.b  DU_TO+1(a1),IT_LAYER(a0)
        move.b  dx_ownone+1,IT_GROUP(a0)
        tst.w   dx_group
        beq.s   .grouped
        move.b  dx_group+1,IT_GROUP(a0)
.grouped:
        cmp.b   #T_TEXT,IT_TYPE(a0)
        beq.s   .lined
        move.b  dx_style+1,IT_STYLE(a0)
        tst.w   dx_hatch
        beq.s   .lined
        move.b  dx_hatch+1,IT_HATCH(a0)
        move.b  dx_pattern+1,IT_PATTERN(a0)
.lined: move.l  items,a1
        lsl.l   #5,d0
        add.l   d0,a1
        moveq   #(IT_SIZE/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        addq.l  #1,count
        addq.l  #1,dx_made
        bra.s   .done
.full:  addq.l  #1,dx_over
.done:  movem.l (sp)+,d0/a0-a1
        rts

; A line from dx_ax, dx_ay to dx_bx, dx_by on the drawing
dx_edge:
        movem.l d0-d3/a0-a1,-(sp)
        cmp.w   #1,dx_pass
        bne.s   .make
        fmove.d dx_ax,fp0
        fmove.d dx_ay,fp1
        bsr     dx_reach
        fmove.d dx_bx,fp0
        fmove.d dx_by,fp1
        bsr     dx_reach
        addq.l  #1,dx_made
        bra.s   .done
.make:  moveq   #T_LINE,d0
        bsr     dx_begin
        lea     IT_X1(a0),a1
        fmove.d dx_ax,fp0
        fmove.d dx_ay,fp1
        bsr     dx_at_item
        fmove.d dx_bx,fp0
        fmove.d dx_by,fp1
        bsr     dx_at_item
        movem.l IT_X1(a0),d0-d3                 ; (a speck: nothing)
        cmp.l   d0,d2
        bne.s   .some
        cmp.l   d1,d3
        beq.s   .done
.some:  bsr     dx_put
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; The curve c + u · cos t + v · sin t (dx_cx … dx_vy, in the file's places), t from dx_t0 to dx_t1: a circle or an
; arc if it is round on the drawing, else lines
dx_curve:
        movem.l d0-d3/a0-a1,-(sp)
        fmove.d dx_cx,fp0
        fmove.d dx_cy,fp1
        bsr     dx_point
        fmove.d fp0,dx_cx
        fmove.d fp1,dx_cy
        fmove.d dx_ux,fp0
        fmove.d dx_uy,fp1
        bsr     dx_turn
        fmove.d fp0,dx_ux
        fmove.d fp1,dx_uy
        fmove.d dx_vx,fp0
        fmove.d dx_vy,fp1
        bsr     dx_turn
        fmove.d fp0,dx_vx
        fmove.d fp1,dx_vy
        fmul.x  fp0,fp0                         ; FP0 |v|², FP2 |u|², FP3 u · v
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fmove.d dx_ux,fp2
        fmove.x fp2,fp3
        fmul.d  dx_vx,fp3
        fmul.x  fp2,fp2
        fmove.d dx_uy,fp1
        fmove.x fp1,fp4
        fmul.d  dx_vy,fp4
        fadd.x  fp4,fp3
        fmul.x  fp1,fp1
        fadd.x  fp1,fp2
        fmove.x fp2,fp5                         ; FP5 how much is as good as nothing
        fmul.d  dx_round,fp5
        fmove.x fp2,fp1
        fsub.x  fp0,fp1
        fabs.x  fp1,fp1
        fcmp.x  fp5,fp1
        fbgt    .lines
        fabs.x  fp3,fp3
        fcmp.x  fp5,fp3
        fbgt    .lines
        fsqrt.x fp2,fp2
        fmove.d fp2,dx_rad
        fmove.d dx_t1,fp0
        fsub.d  dx_t0,fp0
        fcmp.d  dx_whole,fp0
        fblt    .arc
        cmp.w   #1,dx_pass
        bne.s   .circle
        fmove.d dx_cx,fp0
        fmove.d dx_cy,fp1
        fsub.d  dx_rad,fp0
        fsub.d  dx_rad,fp1
        bsr     dx_reach
        fmove.d dx_cx,fp0
        fmove.d dx_cy,fp1
        fadd.d  dx_rad,fp0
        fadd.d  dx_rad,fp1
        bsr     dx_reach
        addq.l  #1,dx_made
        bra     .done
.circle:
        moveq   #T_CIRCLE,d0
        bsr     dx_begin
        lea     IT_X1(a0),a1
        fmove.d dx_cx,fp0
        fmove.d dx_cy,fp1
        bsr     dx_at_item
        fmove.d dx_rad,fp0
        bsr     dx_long
        tst.l   d0
        ble     .done
        move.l  d0,(a1)
        bsr     dx_put
        bra     .done
.arc:   cmp.w   #1,dx_pass
        bne.s   .bent
        moveq   #16,d2                          ; how far it goes: by seventeen places on it
        moveq   #0,d1
.probe: bsr     .part
        bsr     dx_reach
        addq.l  #1,d1
        cmp.l   d2,d1
        bls.s   .probe
        addq.l  #1,dx_made
        bra     .done
.bent:  moveq   #T_ARC,d0                       ; its ends, and its middle
        bsr     dx_begin
        lea     IT_X1(a0),a1
        moveq   #2,d2
        moveq   #0,d1
        bsr     .part
        bsr     dx_at_item
        moveq   #2,d1
        bsr     .part
        bsr     dx_at_item
        moveq   #1,d1
        bsr     .part
        bsr     dx_at_item
        movem.l IT_X1(a0),d0-d3
        cmp.l   d0,d2
        bne.s   .some
        cmp.l   d1,d3
        beq.s   .done
.some:  bsr     dx_put
        bra.s   .done
.lines: fmove.d dx_t1,fp0                       ; 48 lines for all of the way round
        fsub.d  dx_t0,fp0
        fmul.d  dx_pieces,fp0
        fmove.l fp0,d2
        addq.l  #2,d2
        moveq   #0,d1
        bsr     .part
.next:  fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        addq.l  #1,d1
        bsr     .part
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        bsr     dx_edge
        fmove.d dx_bx,fp0
        fmove.d dx_by,fp1
        cmp.l   d2,d1
        blo.s   .next
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts
; The place D1 of D2 along it → FP0, FP1
.part:  fmove.d dx_t1,fp2
        fsub.d  dx_t0,fp2
        fmul.l  d1,fp2
        fdiv.l  d2,fp2
        fadd.d  dx_t0,fp2
        fcos.x  fp2,fp3
        fsin.x  fp2,fp4
        fmove.d dx_ux,fp0
        fmul.x  fp3,fp0
        fmove.d dx_vx,fp1
        fmul.x  fp4,fp1
        fadd.x  fp1,fp0
        fadd.d  dx_cx,fp0
        fmove.d dx_uy,fp1
        fmul.x  fp3,fp1
        fmul.d  dx_vy,fp4
        fadd.x  fp4,fp1
        fadd.d  dx_cy,fp1
        rts

; ── Each kind ────────────────────────────────────────────────────────────────

dx_line_of:
        bsr     dx_look
        moveq   #10,d0
        bsr     dx_place
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        moveq   #11,d0
        bsr     dx_place
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        bra     dx_edge

dx_circle_of:
        bsr     dx_look
        bsr     dx_ocs
        bsr     dx_round_of
        fmove.d zero,fp0
        fmove.d fp0,dx_t0
        fmove.d two_pi,fp0
        fmove.d fp0,dx_t1
        bra     dx_curve
dx_arc_of:
        bsr     dx_look
        bsr     dx_ocs
        bsr.s   dx_round_of
        fmove.d dx_num+(50*8),fp0
        fmul.d  dx_radian,fp0
        fmove.d dx_num+(51*8),fp1
        fmul.d  dx_radian,fp1
; t from FP0 on to FP1, round against the clock
dx_span:
        fsub.x  fp0,fp1                         ; FP1 how far: all the way round at most
        fmod.d  two_pi,fp0
        fmove.d fp0,dx_t0
        ftst.x  fp1
        fble    .turns
        fcmp.d  dx_round7,fp1
        fble    .after
.turns: fmod.d  two_pi,fp1
        ftst.x  fp1
        fbgt    .after
        fadd.d  two_pi,fp1
.after: fadd.x  fp0,fp1
        fmove.d fp1,dx_t1
        bra     dx_curve
; Round the place 10, 20 with the radius 40
dx_round_of:
        fmove.d dx_num+(10*8),fp0
        fmove.d fp0,dx_cx
        fmove.d dx_num+(20*8),fp0
        fmove.d fp0,dx_cy
        fmove.d dx_num+(40*8),fp0
        fmove.d fp0,dx_ux
        fmove.d fp0,dx_vy
        fmove.d zero,fp0
        fmove.d fp0,dx_uy
        fmove.d fp0,dx_vx
        rts

dx_ellipse_of:
        bsr     dx_look
        fmove.d dx_num+(10*8),fp0
        fmove.d fp0,dx_cx
        fmove.d dx_num+(20*8),fp0
        fmove.d fp0,dx_cy
        fmove.d dx_num+(40*8),fp2               ; (its lesser half as a part of its greater)
        tst.b   dx_had+DX_UP
        beq.s   .upright
        tst.w   dx_num+(DX_UP*8)
        bpl.s   .upright
        fneg.x  fp2,fp2
.upright:
        fmove.d dx_num+(11*8),fp0
        fmove.d fp0,dx_ux
        fmul.x  fp2,fp0
        fmove.d fp0,dx_vy
        fmove.d dx_num+(21*8),fp0
        fmove.d fp0,dx_uy
        fmul.x  fp2,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,dx_vx
        fmove.d dx_num+(41*8),fp0
        fmove.d dx_num+(42*8),fp1
        bra     dx_span

; Filled corners: only their edge. (A SOLID's last two are the other way round)
dx_solid_of:
        bsr     dx_look
        bsr     dx_ocs
        lea     dx_across,a1
        bra.s   dx_corners
dx_face_of:
        bsr     dx_look
        lea     dx_round4,a1
dx_corners:
        tst.b   dx_had+13                       ; (three: the last where the third is)
        bne.s   .four
        fmove.d dx_num+(12*8),fp0
        fmove.d fp0,dx_num+(13*8)
        fmove.d dx_num+(22*8),fp0
        fmove.d fp0,dx_num+(23*8)
.four:  moveq   #4-1,d1
.side:  moveq   #0,d0
        move.b  (a1)+,d0
        bsr     dx_place
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        moveq   #0,d0
        move.b  (a1),d0
        bsr     dx_place
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        bsr     dx_edge
        dbf     d1,.side
        rts

; What a block shows where it is put, as often as it is
dx_insert_of:
        bsr     dx_look
        bsr     dx_ocs
        bra.s   dx_insert
dx_dimension_of:                                ; (a measure: drawn in a block of its own, where it is)
        bsr     dx_look
        lea     dx_num,a0
        lea     dx_had,a1
        moveq   #DX_CODES-1,d0
.clear: clr.l   (a0)+
        clr.l   (a0)+
        clr.b   (a1)+
        dbf     d0,.clear
dx_insert:
        move.l  dx_str+(2*8),a1
        move.l  dx_str+(2*8)+4,d1
        move.l  dx_blocks,a2
        move.l  dx_nblocks,d2
        bra.s   .next
.each:  move.l  DB_NAME(a2),a0
        move.l  DB_LEN(a2),d0
        bsr     dx_same
        beq.s   .found
        lea     DB_SIZE(a2),a2
.next:  subq.l  #1,d2
        bpl.s   .each
.none:  addq.l  #1,dx_left
        rts
.found: cmp.w   #DX_DEEP,dx_depth
        bhs.s   .none
        lea     dx_num,a0
        fmove.d one,fp0                         ; as large as it is, if it does not say
        tst.b   dx_had+41
        bne.s   .wide
        fmove.d fp0,41*8(a0)
.wide:  tst.b   dx_had+42
        bne.s   .high
        fmove.d fp0,42*8(a0)
.high:  fmove.d 50*8(a0),fp0
        fmul.d  dx_radian,fp0
        fcos.x  fp0,fp6                         ; FP6, FP7 its turn
        fsin.x  fp0,fp7
        lea     dx_mm,a1                        ; dx_along: its own x on the drawing, dx_up its y
        fmove.d (a1),fp0
        fmul.x  fp6,fp0
        fmove.d 16(a1),fp1
        fmul.x  fp7,fp1
        fadd.x  fp1,fp0
        fmove.d fp0,dx_along
        fmove.d 8(a1),fp0
        fmul.x  fp6,fp0
        fmove.d 24(a1),fp1
        fmul.x  fp7,fp1
        fadd.x  fp1,fp0
        fmove.d fp0,dx_along+8
        fmove.d 16(a1),fp0
        fmul.x  fp6,fp0
        fmove.d (a1),fp1
        fmul.x  fp7,fp1
        fsub.x  fp1,fp0
        fmove.d fp0,dx_up
        fmove.d 24(a1),fp0
        fmul.x  fp6,fp0
        fmove.d 8(a1),fp1
        fmul.x  fp7,fp1
        fsub.x  fp1,fp0
        fmove.d fp0,dx_up+8
        fmove.d 10*8(a0),fp0
        fmove.d 20*8(a0),fp1
        bsr     dx_point
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        move.l  a4,-(sp)                        ; what is read now put by
        move.l  dx_code,-(sp)
        move.l  dx_val,-(sp)
        move.l  dx_len,-(sp)
        move.l  dx_par,-(sp)
        move.w  dx_par_colour,-(sp)
        move.w  dx_group,-(sp)
        lea     dx_m,a1
        moveq   #12-1,d0
.keep:  move.l  (a1)+,-(sp)
        dbf     d0,.keep
        move.l  dx_layer,dx_par
        move.w  dx_colour,dx_par_colour
        move.l  count,-(sp)
        cmp.w   #2,dx_pass                      ; what it is made of holds together
        bne.s   .together
        tst.w   dx_depth
        bne.s   .together
        move.w  dx_groups,dx_group
        beq.s   .together
        subq.w  #1,dx_groups
.together:
        fmove.d 70*8(a0),fp0                    ; D6 columns, D7 rows
        fmove.l fp0,d6
        tst.l   d6
        bgt.s   .columns
        moveq   #1,d6
.columns:
        fmove.d 71*8(a0),fp0
        fmove.l fp0,d7
        tst.l   d7
        bgt.s   .rows
        moveq   #1,d7
.rows:  fmove.d 44*8(a0),fp4                    ; how far apart they are: dx_stepx from column to column,
        fmove.d dx_along,fp0                    ; dx_stepy from row to row
        fmul.x  fp4,fp0
        fmove.d fp0,-(sp)
        fmove.d dx_along+8,fp0
        fmul.x  fp4,fp0
        fmove.d fp0,-(sp)
        fmove.d 45*8(a0),fp4
        fmove.d dx_up,fp0
        fmul.x  fp4,fp0
        fmove.d fp0,-(sp)
        fmove.d dx_up+8,fp0
        fmul.x  fp4,fp0
        fmove.d fp0,-(sp)
        ; the block's own matrix, its x and y as large as they are to be, its held place at dx_ax, dx_ay
        lea     dx_m,a1
        fmove.d 41*8(a0),fp4
        fmove.d dx_along,fp0
        fmul.x  fp4,fp0
        fmove.d fp0,(a1)
        fmove.d dx_along+8,fp1
        fmul.x  fp4,fp1
        fmove.d fp1,8(a1)
        fmove.d 42*8(a0),fp4
        fmove.d dx_up,fp2
        fmul.x  fp4,fp2
        fmove.d fp2,16(a1)
        fmove.d dx_up+8,fp3
        fmul.x  fp4,fp3
        fmove.d fp3,24(a1)
        fmul.d  DB_X(a2),fp0
        fmul.d  DB_Y(a2),fp2
        fadd.x  fp2,fp0
        fneg.x  fp0,fp0
        fadd.d  dx_ax,fp0
        fmove.d fp0,32(a1)
        fmul.d  DB_X(a2),fp1
        fmul.d  DB_Y(a2),fp3
        fadd.x  fp3,fp1
        fneg.x  fp1,fp1
        fadd.d  dx_ay,fp1
        fmove.d fp1,40(a1)
        addq.w  #1,dx_depth
.row:   fmove.d dx_m+32,fp0                     ; (where this row begins)
        fmove.d fp0,-(sp)
        fmove.d dx_m+40,fp0
        fmove.d fp0,-(sp)
        move.l  d6,d5
.column:
        cmp.l   #DX_MUCH,dx_work
        bhi.s   .rowed
        move.l  DB_AT(a2),a4
        bsr     dx_read
        bsr     dx_entities
        fmove.d dx_m+32,fp0
        fadd.d  40(sp),fp0
        fmove.d fp0,dx_m+32
        fmove.d dx_m+40,fp0
        fadd.d  32(sp),fp0
        fmove.d fp0,dx_m+40
        subq.l  #1,d5
        bne.s   .column
.rowed: fmove.d (sp)+,fp0
        fadd.d  8(sp),fp0                       ; (the other's 8 bytes, then the row's y)
        fmove.d fp0,dx_m+40
        fmove.d (sp)+,fp0
        fadd.d  8(sp),fp0
        fmove.d fp0,dx_m+32
        subq.l  #1,d7
        bne     .row
        lea     32(sp),sp
        subq.w  #1,dx_depth
        move.l  (sp)+,d0                        ; one thing alone needs no others
        cmp.w   #2,dx_pass
        bne.s   .back
        tst.w   dx_depth
        bne.s   .back
        move.l  count,d1
        sub.l   d0,d1
        cmp.l   #1,d1
        bne.s   .back
        lsl.l   #5,d0
        move.l  items,a0
        clr.b   IT_GROUP(a0,d0.l)
.back:  lea     dx_m+48,a1
        moveq   #12-1,d0
.mback: move.l  (sp)+,-(a1)
        dbf     d0,.mback
        move.w  (sp)+,dx_group
        move.w  (sp)+,dx_par_colour
        move.l  (sp)+,dx_par
        move.l  (sp)+,dx_len
        move.l  (sp)+,dx_val
        move.l  (sp)+,dx_code
        move.l  (sp)+,a4
        rts

; ── Polylines ────────────────────────────────────────────────────────────────

dx_lwpolyline_of:
        bsr     dx_look
        bsr     dx_ocs
        fmove.d dx_num+(70*8),fp0
        fmove.l fp0,d7
        and.l   #1,d7                           ; D7 1: from its last point to its first too
        bra     dx_poly
dx_leader_of:
        bsr     dx_look
        moveq   #0,d7
        bra     dx_poly

; The old kind: its points are things of their own after it, VERTEX, up to a SEQEND
dx_polyline_of:
        bsr     dx_look
        bsr     dx_ocs
        fmove.d dx_num+(70*8),fp0
        fmove.l fp0,d7
        clr.l   dx_nverts
        move.w  #1,dx_keepv
.vertex:
        tst.l   dx_code
        bmi.s   .all
        lea     dxn_vertex,a0
        bsr     dx_isval
        bne.s   .all
        bsr     dx_record
        fmove.d dx_num+(70*8),fp0               ; (a place a curve is only drawn towards)
        fmove.l fp0,d0
        btst    #4,d0
        beq.s   .vertex
        tst.l   dx_nverts
        beq.s   .vertex
        subq.l  #1,dx_nverts
        bra.s   .vertex
.all:   clr.w   dx_keepv
        move.l  d7,d0
        and.l   #$50,d0                         ; (a net of faces)
        bne.s   .net
        and.l   #1,d7
        bra.s   dx_poly
.net:   addq.l  #1,dx_left
        rts

; The points' lines and arcs, D7 1: all the way round
dx_poly:
        movem.l d0-d7/a0-a5,-(sp)
        move.l  dx_nverts,d6
        cmp.l   #2,d6
        blo     .out
        move.l  dx_verts,a5
        move.l  d6,d0                           ; the last where the first is: round, and not one more
        subq.l  #1,d0
        mulu.l  #DV_SIZE,d0
        lea     (a5,d0.l),a3
        cmp.l   #3,d6
        blo.s   .ends
        fmove.d DV_X(a5),fp0
        fcmp.d  DV_X(a3),fp0
        fbne    .ends
        fmove.d DV_Y(a5),fp0
        fcmp.d  DV_Y(a3),fp0
        fbne    .ends
        moveq   #1,d7
        subq.l  #1,d6
.ends:  tst.l   d7
        beq     .sides
        cmp.l   #2,d6                           ; two halves of a circle
        bne     .notround
        fmove.d DV_BULGE(a5),fp0
        fmove.d DV_BULGE+DV_SIZE(a5),fp1
        fcmp.x  fp0,fp1
        fbne    .sides
        fabs.x  fp0,fp0
        fsub.d  one,fp0
        fabs.x  fp0,fp0
        fcmp.d  tiny,fp0
        fbgt    .sides
        lea     DV_SIZE(a5),a3
        fmove.d DV_X(a5),fp0
        fadd.d  DV_X(a3),fp0
        fmul.d  half,fp0
        fmove.d fp0,dx_cx
        fsub.d  DV_X(a5),fp0
        fmove.d fp0,dx_ux
        fmove.d fp0,dx_vy
        fmove.d DV_Y(a5),fp0
        fadd.d  DV_Y(a3),fp0
        fmul.d  half,fp0
        fmove.d fp0,dx_cy
        fsub.d  DV_Y(a5),fp0
        fmove.d fp0,dx_uy
        fneg.x  fp0,fp0
        fmove.d fp0,dx_vx
        fmove.d zero,fp0
        fmove.d fp0,dx_t0
        fmove.d two_pi,fp0
        fmove.d fp0,dx_t1
        bsr     dx_curve
        bra     .out
.notround:
        cmp.l   #4,d6
        bne.s   .sides
        bsr     dx_rect
        beq     .out
.sides: subq.l  #1,d6
        add.l   d7,d6                           ; D6 its sides
.side:  lea     DV_SIZE(a5),a3
        cmp.l   #1,d6
        bne.s   .there
        tst.l   d7
        beq.s   .there
        move.l  dx_verts,a3
.there: bsr.s   dx_side
        lea     DV_SIZE(a5),a5
        subq.l  #1,d6
        bne.s   .side
.out:   movem.l (sp)+,d0-d7/a0-a5
        rts

; From the point A5 to the point A3
dx_side:
        movem.l a3/a5,-(sp)
        fmove.d DV_BULGE(a5),fp5
        fabs.x  fp5,fp6
        fcmp.d  dx_straight,fp6
        fbge    .bent
        fmove.d DV_X(a5),fp0
        fmove.d DV_Y(a5),fp1
        bsr     dx_point
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        fmove.d DV_X(a3),fp0
        fmove.d DV_Y(a3),fp1
        bsr     dx_point
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        bsr     dx_edge
        bra     .done
.bent:  ftst.x  fp5                             ; against the clock from the one to the other: or the other way
        fbge    .against
        exg     a3,a5
.against:
        fmove.x fp6,fp0                         ; FP0 how far beside the middle of the straight way its centre is,
        fmul.x  fp0,fp0                         ;   as a part of that way
        fmove.d one,fp1
        fsub.x  fp0,fp1
        fmove.x fp1,fp0
        fmul.d  c_quarter,fp0
        fdiv.x  fp6,fp0
        fmove.d DV_X(a3),fp2
        fsub.d  DV_X(a5),fp2
        fmove.d DV_Y(a3),fp3
        fsub.d  DV_Y(a5),fp3
        fmove.d DV_X(a5),fp1
        fadd.d  DV_X(a3),fp1
        fmul.d  half,fp1
        fmove.x fp3,fp4
        fmul.x  fp0,fp4
        fsub.x  fp4,fp1
        fmove.d fp1,dx_cx
        fmove.d DV_X(a5),fp4
        fsub.x  fp1,fp4
        fmove.d fp4,dx_ux
        fmove.d fp4,dx_vy
        fmove.d DV_Y(a5),fp1
        fadd.d  DV_Y(a3),fp1
        fmul.d  half,fp1
        fmul.x  fp0,fp2
        fadd.x  fp2,fp1
        fmove.d fp1,dx_cy
        fmove.d DV_Y(a5),fp4
        fsub.x  fp1,fp4
        fmove.d fp4,dx_uy
        fneg.x  fp4,fp4
        fmove.d fp4,dx_vx
        fmove.d zero,fp0
        fmove.d fp0,dx_t0
        fatan.x fp6,fp6
        fmul.d  dx_four,fp6
        fmove.d fp6,dx_t1
        bsr     dx_curve
.done:  movem.l (sp)+,a3/a5
        rts

; Are the four points a rectangle's, along the sheet's edges? → Z set: one put there
dx_rect:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  dx_verts,a0
        lea     dx_q,a1
        moveq   #4-1,d1
.point: fmove.d DV_BULGE(a0),fp0
        ftst.x  fp0
        fbne    .no
        fmove.d DV_X(a0),fp0
        fmove.d DV_Y(a0),fp1
        bsr     dx_point
        fmove.d fp0,(a1)+
        fmove.d fp1,(a1)+
        lea     DV_SIZE(a0),a0
        dbf     d1,.point
        lea     dx_q,a1
        lea     .upfirst,a2                     ; (which are to be the same: from 1 up, or from 1 along)
        bsr     .same
        beq.s   .is
        lea     .overfirst,a2
        bsr     .same
        bne     .no
.is:    cmp.w   #1,dx_pass
        bne.s   .make
        fmove.d dx_q,fp0
        fmove.d dx_q+8,fp1
        bsr     dx_reach
        fmove.d dx_q+32,fp0
        fmove.d dx_q+40,fp1
        bsr     dx_reach
        addq.l  #1,dx_made
        bra.s   .yes
.make:  moveq   #T_RECT,d0
        bsr     dx_begin
        lea     IT_X1(a0),a1
        fmove.d dx_q,fp0
        fmove.d dx_q+8,fp1
        bsr     dx_at_item
        fmove.d dx_q+32,fp0
        fmove.d dx_q+40,fp1
        bsr     dx_at_item
        move.l  IT_X1(a0),d0                    ; (flat: lines)
        cmp.l   IT_X2(a0),d0
        beq.s   .no
        move.l  IT_Y1(a0),d0
        cmp.l   IT_Y2(a0),d0
        beq.s   .no
        bsr     dx_put
.yes:   moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts
.same:  moveq   #4-1,d1
.pair:  moveq   #0,d0
        move.b  (a2)+,d0
        fmove.d (a1,d0.l*8),fp0
        move.b  (a2)+,d0
        fsub.d  (a1,d0.l*8),fp0
        fabs.x  fp0,fp0
        fcmp.d  c_quarter,fp0
        fbgt    .differ
        dbf     d1,.pair
        moveq   #0,d0
        rts
.differ:
        moveq   #1,d0
        rts
.upfirst:
        dc.b    0,2,3,5,4,6,7,1
.overfirst:
        dc.b    1,3,2,4,5,7,6,0
        even

; ── Splines ──────────────────────────────────────────────────────────────────

DX_DEGREE       equ     8                       ; (more: only from point to point)

; A spline: 4 to 32 lines from knot to knot, 128 if it can, each place on it found by de Boor's way
dx_spline_of:
        bsr     dx_look
        fmove.d dx_num+(71*8),fp0
        fmove.l fp0,d7                          ; D7 its degree
        move.l  dx_nverts,d6                    ; D6 its points
        tst.b   dx_had+10
        beq     .straight
        cmp.l   #1,d7
        blt     .straight
        cmp.l   #DX_DEGREE,d7
        bgt     .straight
        cmp.l   d6,d7
        bge     .straight
        move.l  d6,d0
        add.l   d7,d0
        addq.l  #1,d0
        cmp.l   dx_nknots,d0
        bhi     .straight
        move.l  d6,d0
        sub.l   d7,d0
        bsr     .pieces
        move.l  dx_knots,a2
        move.l  d7,d5                           ; D5 the knot it goes on from
        moveq   #0,d4                           ; D4 how far to the next, in D3 parts
        move.w  #0,dx_begun
.span:  fmove.d 8(a2,d5.l*8),fp0
        fsub.d  (a2,d5.l*8),fp0
        fcmp.d  dx_specks,fp0
        fble    .spanned
        moveq   #0,d4
        tst.w   dx_begun
        beq.s   .each
        moveq   #1,d4
.each:
        fmove.d 8(a2,d5.l*8),fp0
        fsub.d  (a2,d5.l*8),fp0
        fmul.l  d4,fp0
        fdiv.l  d3,fp0
        fadd.d  (a2,d5.l*8),fp0
        fmove.d fp0,dx_t0
        bsr     .boor
        bsr     dx_point
        tst.w   dx_begun
        beq.s   .first
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        bsr     dx_edge
        fmove.d dx_bx,fp0
        fmove.d dx_by,fp1
.first: move.w  #1,dx_begun
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        addq.l  #1,d4
        cmp.l   d3,d4
        bls.s   .each
.spanned:
        addq.l  #1,d5
        cmp.l   d6,d5
        blo     .span
        rts
.straight:
        moveq   #0,d7
        cmp.l   #3,d6
        blo     dx_poly
; Only the places it goes through: softly from each to the next, in the way its neighbours lie (Catmull and Rom's)
        move.l  d6,d0
        subq.l  #1,d0
        bsr     .pieces
        move.l  dx_verts,a2
        moveq   #1,d5                           ; D5 the one it goes to
        fmove.d DV_X(a2),fp0
        fmove.d DV_Y(a2),fp1
        bsr     dx_point
.soft:  moveq   #1,d4
.piece: fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        fmove.l d4,fp6
        fdiv.l  d3,fp6
        moveq   #DV_X,d2
        bsr.s   .between
        fmove.d fp0,dx_t0
        moveq   #DV_Y,d2
        bsr.s   .between
        fmove.x fp0,fp1
        fmove.d dx_t0,fp0
        bsr     dx_point
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        bsr     dx_edge
        fmove.d dx_bx,fp0
        fmove.d dx_by,fp1
        addq.l  #1,d4
        cmp.l   d3,d4
        bls.s   .piece
        addq.l  #1,d5
        cmp.l   d6,d5
        blo.s   .soft
        rts
; So many lines for each of its D0 parts → D3
.pieces:
        move.l  #128,d3
        divu.l  d0,d3
        cmp.l   #4,d3
        bhs.s   .most
        moveq   #4,d3
.most:  cmp.l   #32,d3
        bls.s   .pieced
        moveq   #32,d3
.pieced:
        rts
; FP6 of the way from the place D5 − 1 to the place D5, its x or y (D2) → FP0
.between:
        moveq   #-2,d1                          ; the four round it, the first and last twice
        lea     dx_boor,a1
.four:  move.l  d5,d0
        add.l   d1,d0
        bpl.s   .after
        moveq   #0,d0
.after: cmp.l   d6,d0
        blo.s   .there
        move.l  d6,d0
        subq.l  #1,d0
.there: mulu.l  #DV_SIZE,d0
        add.l   d2,d0
        fmove.d (a2,d0.l),fp0
        fmove.d fp0,(a1)+
        addq.l  #1,d1
        cmp.l   #1,d1
        ble.s   .four
        lea     dx_boor,a1                      ; ((−a + 3b − 3c + d) t³ + (2a − 5b + 4c − d) t² + (c − a) t) ÷ 2 + b
        fmove.d 8(a1),fp0
        fsub.d  16(a1),fp0
        fmul.d  three,fp0
        fsub.d  (a1),fp0
        fadd.d  24(a1),fp0
        fmul.x  fp6,fp0
        fmove.d 16(a1),fp2
        fmul.d  dx_four,fp2
        fadd.x  fp2,fp0
        fmove.d 8(a1),fp2
        fmul.d  dx_five,fp2
        fsub.x  fp2,fp0
        fmove.d (a1),fp2
        fadd.x  fp2,fp2
        fadd.x  fp2,fp0
        fsub.d  24(a1),fp0
        fmul.x  fp6,fp0
        fadd.d  16(a1),fp0
        fsub.d  (a1),fp0
        fmul.x  fp6,fp0
        fmul.d  half,fp0
        fadd.d  8(a1),fp0
        rts
; The place at dx_t0, between the knots D5 and D5 + 1 → FP0, FP1
.boor:  movem.l d0-d5/a0-a3,-(sp)
        lea     dx_boor,a1                      ; the points it is drawn by: x, y and weight, times the weight
        move.l  d5,d0
        sub.l   d7,d0                           ; D0 the first of them
        move.l  dx_verts,a0
        move.l  d0,d1
        mulu.l  #DV_SIZE,d1
        add.l   d1,a0
        move.l  dx_weights,a3
        moveq   #0,d1
.point: fmove.d one,fp2
        cmp.l   dx_nweights,d6
        bne.s   .even
        fmove.d (a3,d0.l*8),fp2
.even:  fmove.d DV_X(a0),fp0
        fmul.x  fp2,fp0
        fmove.d fp0,(a1)+
        fmove.d DV_Y(a0),fp0
        fmul.x  fp2,fp0
        fmove.d fp0,(a1)+
        fmove.d fp2,(a1)+
        lea     DV_SIZE(a0),a0
        addq.l  #1,d0
        addq.l  #1,d1
        cmp.l   d7,d1
        bls.s   .point
        moveq   #1,d3                           ; D3 which time
.time:  move.l  d7,d2                           ; D2 which of them, from the last
.one:   move.l  d2,d0                           ; FP2 how far from the knot D2 + D5 − D7 to the one that is
        add.l   d5,d0                           ;   D7 + 1 − D3 on
        sub.l   d7,d0
        lea     (a2,d0.l*8),a0
        move.l  d7,d1
        addq.l  #1,d1
        sub.l   d3,d1
        fmove.d dx_t0,fp2
        fsub.d  (a0),fp2
        fmove.d (a0,d1.l*8),fp3
        fsub.d  (a0),fp3
        fcmp.d  dx_specks,fp3
        fbgt    .apart
        fmove.d zero,fp2
        fmove.d one,fp3
.apart: fdiv.x  fp3,fp2
        move.l  d2,d0
        mulu.l  #24,d0
        lea     dx_boor,a1
        add.l   d0,a1
        moveq   #3-1,d1
.part:  fmove.d (a1),fp0
        fsub.d  -24(a1),fp0
        fmul.x  fp2,fp0
        fadd.d  -24(a1),fp0
        fmove.d fp0,(a1)+
        dbf     d1,.part
        subq.l  #1,d2
        cmp.l   d3,d2
        bhs.s   .one
        addq.l  #1,d3
        cmp.l   d7,d3
        bls     .time
        move.l  d7,d0
        mulu.l  #24,d0
        lea     dx_boor,a1
        add.l   d0,a1
        fmove.d 16(a1),fp2
        fmove.d (a1),fp0
        fdiv.x  fp2,fp0
        fmove.d 8(a1),fp1
        fdiv.x  fp2,fp1
        movem.l (sp)+,d0-d5/a0-a3
        rts

; ── Texts ────────────────────────────────────────────────────────────────────

dx_attrib_of:
        fmove.d dx_num+(70*8),fp0               ; (one that is not to be seen)
        fmove.l fp0,d0
        btst    #0,d0
        beq.s   dx_text_of
        rts
dx_text_of:
        bsr     dx_look
        bsr     dx_ocs
        moveq   #0,d1
        bsr     dx_letters
        bsr     dx_style_of
        fmove.d dx_num+(40*8),fp0
        fmove.d fp0,dx_th
        fmove.d dx_num+(72*8),fp0               ; where on it its place is: along …
        fmove.l fp0,d2
        fmove.d dx_num+(73*8),fp0               ; … and up
        fmove.l fp0,d3
        moveq   #10,d0
        move.l  d2,d1
        or.l    d3,d1
        beq.s   .placed
        tst.b   dx_had+11
        beq.s   .placed
        cmp.l   #3,d2                           ; (from its first place to its second: the first, that way)
        beq.s   .between
        cmp.l   #5,d2
        beq.s   .between
        moveq   #11,d0
.placed:
        bsr     .at
        fmove.d dx_num+(50*8),fp0
        fmul.d  dx_radian,fp0
        fcos.x  fp0,fp1
        fmove.d fp1,dx_tdx
        fsin.x  fp0,fp1
        fmove.d fp1,dx_tdy
.way:   cmp.l   #4,d2                           ; (4 its middle, both ways)
        bne.s   .along
        moveq   #1,d2
        moveq   #2,d3
.along: cmp.l   #2,d2
        bls.s   .up
        moveq   #0,d2
.up:    cmp.l   #3,d3
        bls.s   .is
        moveq   #0,d3
.is:    move.w  d2,dx_hor
        move.w  d3,dx_ver
        bra     dx_words
.between:
        moveq   #10,d0
        bsr     .at
        moveq   #0,d2
        moveq   #0,d3
        fmove.d dx_num+(11*8),fp0
        fsub.d  dx_num+(10*8),fp0
        fmove.d dx_num+(21*8),fp1
        fsub.d  dx_num+(20*8),fp1
        jsr     unit
        fmove.d fp0,dx_tdx
        fmove.d fp1,dx_tdy
        bra.s   .way
.at:    bsr     dx_place
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        rts

; Several lines, with signs for what they look like in between
dx_mtext_of:
        bsr     dx_look
        moveq   #1,d1
        bsr     dx_letters
        bsr     dx_style_of
        fmove.d dx_num+(40*8),fp0
        fmove.d fp0,dx_th
        ftst.x  fp0
        fbeq    .narrow
        fmove.d dx_num+(41*8),fp1               ; no wider than this
        ftst.x  fp1
        fble    .narrow
        fdiv.x  fp0,fp1
        fmul.d  dx_slack,fp1
        fcmp.d  c_flat,fp1
        fbgt    .narrow
        fmove.l fp1,d7
        bsr     dx_wrap
.narrow:
        moveq   #10,d0
        bsr     dx_place
        fmove.d fp0,dx_ax
        fmove.d fp1,dx_ay
        fmove.d dx_num+(50*8),fp0
        fmul.d  dx_radian,fp0
        fcos.x  fp0,fp1
        fmove.d fp1,dx_tdx
        fsin.x  fp0,fp1
        fmove.d fp1,dx_tdy
        tst.b   dx_had+11                       ; (or a way it goes)
        beq.s   .way
        fmove.d dx_num+(11*8),fp0
        fmove.d dx_num+(21*8),fp1
        jsr     unit
        fmove.d fp0,dx_tdx
        fmove.d fp1,dx_tdy
.way:   fmove.d dx_num+(71*8),fp0               ; its place: 1 its top left, 2 the top's middle … 9 bottom right
        fmove.l fp0,d0
        subq.l  #1,d0
        cmp.l   #8,d0
        bls.s   .known
        moveq   #0,d0
.known: divu.w  #3,d0
        moveq   #3,d1
        sub.w   d0,d1
        move.w  d1,dx_ver
        swap    d0
        move.w  d0,dx_hor
        bra     dx_words

; The font and the looks of what was just read → tx_font, dx_font, dx_looks
dx_style_of:
        movem.l d0-d3/a0-a2,-(sp)
        moveq   #0,d2
        moveq   #0,d3
        move.l  dx_str+(7*8),a1
        move.l  dx_str+(7*8)+4,d1
        beq.s   .slant
        move.l  dx_styles,a2
        move.l  dx_nstyles,-(sp)
        bra.s   .next
.each:  move.l  DS_NAME(a2),a0
        move.l  DS_LEN(a2),d0
        bsr     dx_same
        bne.s   .other
        move.w  DS_FONT(a2),d2
        move.w  DS_LOOK(a2),d3
        bra.s   .found
.other: lea     DS_SIZE(a2),a2
.next:  subq.l  #1,(sp)
        bpl.s   .each
.found: addq.l  #4,sp
.slant: fmove.d dx_num+(51*8),fp0
        fcmp.d  three,fp0
        fble    .upright
        or.w    #2,d3
.upright:
        move.w  d2,dx_font
        move.w  d3,dx_looks
        move.l  d2,d0
        move.l  d3,d1
        jsr     get_font
        move.l  a0,tx_font
        movem.l (sp)+,d0-d3/a0-a2
        rts

; What is in dx_out put on the drawing: from dx_ax, dx_ay in the way dx_tdx, dx_tdy, dx_th high
dx_words:
        movem.l d0-d7/a0-a6,-(sp)
        tst.b   dx_out
        beq     .out
        fmove.d dx_tdy,fp0                      ; its way up on the drawing tells how high it is there
        fneg.x  fp0,fp0
        fmove.d dx_tdx,fp1
        bsr     dx_turn
        fmove.d fp0,dx_upx
        fmove.d fp1,dx_upy
        fmul.x  fp0,fp0
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fsqrt.x fp0,fp0
        fmul.d  dx_th,fp0
        fcmp.d  c_quarter,fp0                   ; (a speck)
        fblt    .out
        fmove.d fp0,dx_th
        fmove.d dx_tdx,fp0
        fmove.d dx_tdy,fp1
        bsr     dx_turn
        jsr     unit
        fmove.x fp0,fp2                         ; seen in a mirror: letters are not; from its other end then
        fmul.d  dx_upy,fp2
        fmove.x fp1,fp3
        fmul.d  dx_upx,fp3
        fsub.x  fp3,fp2
        ftst.x  fp2
        fbge    .right
        fneg.x  fp0,fp0
        fneg.x  fp1,fp1
        moveq   #2,d0
        sub.w   dx_hor,d0
        move.w  d0,dx_hor
.right: fmove.d fp0,dx_tdx
        fmove.d fp1,dx_tdy
        fmove.x fp1,fp2                         ; its angle, in hundredths of a degree
        fmove.x fp0,fp1
        fmove.x fp2,fp0
        jsr     atan2
        fmul.d  c_radians,fp0
        fmove.l fp0,dx_angle
        fmove.d dx_th,fp0                       ; its size in tenths of a point on paper (the scale is not known the
        fdiv.d  c_capital,fp0                   ;   first time, and not needed)
        fdiv.d  c_unit,fp0
        moveq   #0,d0
        move.w  dx_scale,d0
        cmp.w   #2,dx_pass
        beq.s   .scaled
        moveq   #1,d0
.scaled:
        fdiv.l  d0,fp0
        fcmp.d  dx_sizes,fp0
        fble    .sized
        fmove.d dx_sizes,fp0
.sized: fmove.l fp0,d0
        tst.l   d0
        bgt.s   .size
        moveq   #1,d0
.size:  move.l  d0,dx_size
        fmove.d dx_th,fp0                       ; from line to line, as Draft has them
        fmul.d  dx_leading,fp0
        fmove.d fp0,dx_lead
        move.l  dx_lines,d7                     ; D7 its lines
        fmove.l d7,fp1
        fsub.d  one,fp1
        fmul.x  fp0,fp1
        fmove.d fp1,dx_down                     ; (from the first one to the last)
        moveq   #0,d0                           ; how far over its place the first one is
        move.w  dx_ver,d0
        fmove.d zero,fp2
        tst.w   d0
        beq.s   .first
        cmp.w   #1,d0
        beq.s   .bottom
        fmove.d dx_th,fp2
        fneg.x  fp2,fp2
        cmp.w   #3,d0
        beq.s   .first
        fsub.x  fp1,fp2
        fmul.d  half,fp2
        fadd.x  fp1,fp2
        bra.s   .first
.bottom:
        fmove.d dx_th,fp2
        fmul.d  c_third,fp2
        fadd.x  fp1,fp2
.first: fmove.d fp2,dx_over1
        cmp.w   #2,dx_hor                       ; one text, or (to the right, or too long for one) a line each
        beq     .lines
        cmp.l   #ED_MAX-8,dx_outn
        bhi     .lines
        lea     dx_out,a0
        bsr     dx_wide
        fmove.d fp0,dx_w
        cmp.w   #1,dx_pass
        bne.s   .one
        fmove.d dx_over1,fp1
        fmove.x fp1,fp2
        fsub.d  dx_down,fp1
        fadd.d  dx_th,fp2
        bsr     .box
        bra     .out
.one:   lea     dx_out,a0
        fmove.d dx_over1,fp1
        moveq   #S_THICK,d2
        tst.w   dx_hor
        beq.s   .left
        moveq   #S_MIDDLE,d2                    ; round its middle
        fadd.d  dx_th,fp1
        fmove.d dx_th,fp2
        fadd.d  dx_down,fp2
        fmul.d  half,fp2
        fsub.x  fp2,fp1
.left:  fmove.d zero,fp0
        bsr     .put
        bra     .out
.lines: lea     dx_out,a3
.line:  lea     dx_piece,a0                     ; a line of it
        move.w  #ED_MAX-8,d1
.letter:
        move.b  (a3)+,d0
        beq.s   .last
        cmp.b   #10,d0
        beq.s   .ended
        tst.w   d1
        beq.s   .letter
        subq.w  #1,d1
        move.b  d0,(a0)+
        bra.s   .letter
.last:  subq.l  #1,a3
.ended: clr.b   (a0)
        lea     dx_piece,a0
        tst.b   (a0)
        beq.s   .empty
        bsr     dx_wide
        fmove.d fp0,dx_w
        cmp.w   #1,dx_pass
        bne.s   .own
        fmove.d dx_over1,fp1
        fmove.x fp1,fp2
        fadd.d  dx_th,fp2
        bsr.s   .box
        bra.s   .empty
.own:   lea     dx_piece,a0
        fmove.d dx_w,fp0                        ; (half its width to the left for each step to the right)
        moveq   #0,d0
        move.w  dx_hor,d0
        fmul.l  d0,fp0
        fmul.d  half,fp0
        fneg.x  fp0,fp0
        fmove.d dx_over1,fp1
        moveq   #S_THICK,d2
        bsr     .put
.empty: fmove.d dx_over1,fp0
        fsub.d  dx_lead,fp0
        fmove.d fp0,dx_over1
        tst.b   (a3)
        bne     .line
.out:   movem.l (sp)+,d0-d7/a0-a6
        rts
; It goes from FP1 to FP2 up, and dx_w along
.box:   fmove.d fp1,dx_q
        fmove.d fp2,dx_q+8
        moveq   #0,d0
        move.w  dx_hor,d0
        fmove.d dx_w,fp0
        fmul.l  d0,fp0
        fmul.d  half,fp0
        fneg.x  fp0,fp0
        fmove.d fp0,dx_q+16
        fadd.d  dx_w,fp0
        fmove.d fp0,dx_q+24
        fmove.d dx_q+16,fp0
        fmove.d dx_q,fp1
        bsr.s   .reach
        fmove.d dx_q+16,fp0
        fmove.d dx_q+8,fp1
        bsr.s   .reach
        fmove.d dx_q+24,fp0
        fmove.d dx_q,fp1
        bsr.s   .reach
        fmove.d dx_q+24,fp0
        fmove.d dx_q+8,fp1
        addq.l  #1,dx_made
.reach: bsr.s   .spot
        bra     dx_reach
; FP0 along it and FP1 up from its place → FP0, FP1 on the drawing
.spot:  fmove.x fp0,fp2
        fmul.d  dx_tdx,fp2
        fmove.x fp1,fp3
        fmul.d  dx_tdy,fp3
        fsub.x  fp3,fp2
        fadd.d  dx_ax,fp2
        fmul.d  dx_tdy,fp0
        fmul.d  dx_tdx,fp1
        fadd.x  fp0,fp1
        fadd.d  dx_ay,fp1
        fmove.x fp2,fp0
        rts
; The text A0 there, its style D2
.put:   lea     ed_buf,a1
        moveq   #0,d0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        bsr.s   .spot
        fmove.d fp0,dx_bx
        fmove.d fp1,dx_by
        cmp.l   #ITEMS_MAX,count
        bhs.s   .full
        jsr     keep_text                       ; → D0 where among the texts
        bmi.s   .full
        move.l  d0,d1
        moveq   #T_TEXT,d0
        bsr     dx_begin
        move.b  d2,IT_STYLE(a0)
        lea     IT_X1(a0),a1
        fmove.d dx_bx,fp0
        fmove.d dx_by,fp1
        bsr     dx_at_item
        move.l  dx_size,(a1)+
        move.l  dx_angle,(a1)+
        move.l  d1,(a1)+
        move.w  dx_looks,(a1)+
        move.w  dx_font,(a1)
        bra     dx_put
.full:  addq.l  #1,dx_over
        rts

; How wide the text A0 is (its widest line), in the font and as high as it is → FP0
dx_wide:
        move.l  d0,-(sp)
        moveq   #0,d0
        tst.l   tx_font
        beq.s   .none
        jsr     text_units
.none:  fmove.l d0,fp0
        fmul.d  dx_th,fp0
        fdiv.d  c_capital,fp0
        move.l  (sp)+,d0
        rts

; dx_out's lines no wider than D7 thousandths of its size: the space before the word that is too much is a new line
dx_wrap:
        movem.l d0/d4/a2-a5,-(sp)
        tst.l   tx_font
        beq.s   .done
        lea     dx_out,a4
.line:  moveq   #0,d4                           ; D4 how wide so far, A3 the last space
        sub.l   a3,a3
.char:  move.l  a4,a5
        jsr     utf8
        tst.l   d0
        beq.s   .done
        cmp.l   #10,d0
        beq.s   .line
        cmp.l   #' ',d0
        bne.s   .letter
        move.l  a5,a3
.letter:
        jsr     find_letter
        beq.s   .char
        moveq   #0,d0
        move.w  2(a2),d0
        add.l   d0,d4
        cmp.l   d7,d4
        bls.s   .char
        cmp.l   #0,a3
        beq.s   .char                           ; (one word)
        move.b  #10,(a3)+
        addq.l  #1,dx_lines
        move.l  a3,a4
        bra.s   .line
.done:  movem.l (sp)+,d0/d4/a2-a5
        rts

; dx_text as Draft has its letters → dx_out: UTF-8, dx_outn bytes, dx_lines lines. Signs like %%d are what they
; stand for; D1 = 1: an MTEXT's, whose backslashes and braces say how it looks
dx_letters:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  d1,d6                           ; D6 which
        lea     dx_text,a1
        move.l  dx_textn,d1
        lea     dx_out,a2
        lea     dx_out+DX_TEXT-8,a3
.each:  subq.l  #1,d1
        bmi     .end
        moveq   #0,d0
        move.b  (a1)+,d0
        bmi     .high
        cmp.b   #' ',d0
        blo.s   .each
        cmp.b   #'%',d0
        beq     .percent
        cmp.b   #$5C,d0
        beq     .slash
        cmp.b   #'^',d0
        beq     .caret
        tst.l   d6
        beq.s   .put
        cmp.b   #'{',d0
        beq.s   .each
        cmp.b   #'}',d0
        beq.s   .each
.put:   bsr     .out
        bra.s   .each
.high:  move.l  d0,d2                           ; UTF-8, if what comes after it is; else the old Windows' letters
        moveq   #1,d3
        cmp.b   #$C2,d0
        blo.s   .old
        cmp.b   #$E0,d0
        blo.s   .looks
        moveq   #2,d3
        cmp.b   #$F0,d0
        blo.s   .looks
        moveq   #3,d3
        cmp.b   #$F5,d0
        bhs.s   .old
.looks: cmp.l   d3,d1
        blo.s   .old
        move.l  a1,a0
        move.l  d3,d4
.after: move.b  (a0)+,d5
        and.b   #$C0,d5
        cmp.b   #$80,d5
        bne.s   .old
        subq.l  #1,d4
        bne.s   .after
        bsr     .out
.copy:  subq.l  #1,d1
        move.b  (a1)+,d0
        bsr     .out
        subq.l  #1,d3
        bne.s   .copy
        bra     .each
.old:   move.l  d2,d0
        cmp.l   #$A0,d0
        bhs.s   .code
        moveq   #'?',d0
.code:  bsr     .letter
        bra     .each
.percent:                                       ; %%d a degree, %%c a diameter, %%p plus or minus, %%065 a letter
        cmp.l   #2,d1
        blo.s   .put
        cmp.b   #'%',(a1)
        bne.s   .put
        moveq   #0,d2
        move.b  1(a1),d2
        moveq   #'%',d0
        cmp.b   d0,d2
        beq.s   .signed
        cmp.b   #'0',d2
        blo     .put
        cmp.b   #'9',d2
        bls.s   .number
        or.b    #$20,d2
        move.l  #$B0,d0
        cmp.b   #'d',d2
        beq.s   .signed
        move.l  #$B1,d0
        cmp.b   #'p',d2
        beq.s   .signed
        move.l  #$D8,d0
        cmp.b   #'c',d2
        beq.s   .signed
        moveq   #0,d0                           ; (a line under it, over it, through it: not here)
        cmp.b   #'u',d2
        beq.s   .signed
        cmp.b   #'o',d2
        beq.s   .signed
        cmp.b   #'k',d2
        beq.s   .signed
        moveq   #'%',d0
        bra     .put
.signed:
        addq.l  #2,a1
        subq.l  #2,d1
        tst.l   d0
        beq     .each
        bra.s   .code
.number:
        addq.l  #1,a1
        subq.l  #1,d1
        moveq   #0,d0
        moveq   #3,d3
.digit: tst.l   d1
        beq     .code
        moveq   #0,d2
        move.b  (a1),d2
        sub.b   #'0',d2
        cmp.b   #9,d2
        bhi     .code
        mulu.w  #10,d0
        add.l   d2,d0
        addq.l  #1,a1
        subq.l  #1,d1
        subq.l  #1,d3
        bne.s   .digit
        bra     .code
.caret: tst.l   d1                              ; ^I and the like
        beq     .put
        move.b  (a1),d2
        cmp.b   #' ',d2
        beq.s   .careted
        moveq   #' ',d0
        cmp.b   #'I',d2
        beq.s   .careted
        moveq   #10,d0
        cmp.b   #'J',d2
        beq.s   .careted
        moveq   #0,d0
        cmp.b   #'M',d2
        beq.s   .careted
        moveq   #'^',d0
        bra     .put
.careted:
        addq.l  #1,a1
        subq.l  #1,d1
        tst.l   d0
        beq     .each
        bra     .put
.slash: tst.l   d1
        beq     .put
        move.b  (a1),d2
        cmp.b   #'U',d2                         ; \U+00E5 a letter by its number, in both kinds
        bne.s   .notcode
        cmp.l   #6,d1
        blo     .put
        cmp.b   #'+',1(a1)
        bne     .put
        addq.l  #2,a1
        subq.l  #6,d1
        moveq   #0,d0
        moveq   #4-1,d3
.hex:   moveq   #0,d2
        move.b  (a1)+,d2
        cmp.b   #'9',d2
        bls.s   .hexed
        and.b   #$DF,d2
        subq.b  #7,d2
.hexed: sub.b   #'0',d2
        and.l   #15,d2
        lsl.l   #4,d0
        or.l    d2,d0
        dbf     d3,.hex
        bra     .code
.notcode:
        tst.l   d6
        beq     .put
        addq.l  #1,a1
        subq.l  #1,d1
        moveq   #10,d0
        cmp.b   #'P',d2
        beq     .put
        cmp.b   #'X',d2
        beq     .put
        cmp.b   #'N',d2
        beq     .put
        moveq   #' ',d0
        cmp.b   #'~',d2
        beq     .put
        cmp.b   #'S',d2
        beq.s   .stack
        lea     dx_said,a0                      ; how it looks from here on, up to a ;
.which: move.b  (a0)+,d0
        beq.s   .notsaid
        cmp.b   d0,d2
        bne.s   .which
.skip:  subq.l  #1,d1
        bmi     .end
        cmp.b   #';',(a1)+
        bne.s   .skip
        bra     .each
.notsaid:
        lea     dx_flips,a0                     ; … and of one letter
.flip:  move.b  (a0)+,d0
        beq.s   .itself
        cmp.b   d0,d2
        bne.s   .flip
        bra     .each
.itself:
        moveq   #0,d0
        move.b  d2,d0
        bpl     .put
        subq.l  #1,a1
        addq.l  #1,d1
        bra     .each
.stack: subq.l  #1,d1                           ; \S1^2; one over the other: 1/2
        bmi     .end
        move.b  (a1)+,d0
        cmp.b   #';',d0
        beq     .each
        cmp.b   #'^',d0
        beq.s   .over
        cmp.b   #'#',d0
        bne.s   .stacked
.over:  moveq   #'/',d0
.stacked:
        bsr.s   .out
        bra.s   .stack
.end:   cmp.l   #dx_out,a2                      ; (empty lines at its end: none)
        beq.s   .none
        cmp.b   #10,-1(a2)
        beq.s   .less
        cmp.b   #' ',-1(a2)
        bne.s   .none
.less:  subq.l  #1,a2
        bra.s   .end
.none:  clr.b   (a2)
        move.l  a2,d0
        sub.l   #dx_out,d0
        move.l  d0,dx_outn
        moveq   #1,d0
        lea     dx_out,a0
.count: move.b  (a0)+,d1
        beq.s   .counted
        cmp.b   #10,d1
        bne.s   .count
        addq.l  #1,d0
        bra.s   .count
.counted:
        move.l  d0,dx_lines
        movem.l (sp)+,d0-d7/a0-a3
        rts
.out:   cmp.l   a3,a2
        bhs.s   .room
        move.b  d0,(a2)+
.room:  rts
; The letter of the code D0
.letter:
        cmp.l   #' ',d0
        blo.s   .room
        cmp.l   #$80,d0
        blo.s   .out
        cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,-(sp)
        lsr.l   #6,d0
        or.b    #$C0,d0
        bsr.s   .out
        bra.s   .low
.three: move.l  d0,-(sp)
        lsr.l   #8,d0
        lsr.l   #4,d0
        or.b    #$E0,d0
        bsr.s   .out
        move.l  (sp),d0
        lsr.l   #6,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        bsr.s   .out
.low:   move.l  (sp)+,d0
        and.b   #$3F,d0
        or.b    #$80,d0
        bra.s   .out

; ── Its sheet ────────────────────────────────────────────────────────────────

; Larger than the two kilometres Draft can have: ten, a hundred … times smaller
dx_smaller:
        move.l  a0,-(sp)
.each:  fmove.d dx_r,fp0
        fsub.d  dx_l,fp0
        fcmp.d  dx_two,fp0
        fbgt    .large
        fmove.d dx_t,fp0
        fsub.d  dx_b,fp0
        fcmp.d  dx_two,fp0
        fble    .done
.large: cmp.l   #100000000,dx_shrink            ; (nobody's)
        bhs.s   .done
        move.l  dx_shrink,d0
        mulu.l  #10,d0
        move.l  d0,dx_shrink
        lea     dx_l,a0
        moveq   #4-1,d0
.side:  fmove.d (a0),fp0
        fdiv.d  dx_ten,fp0
        fmove.d fp0,(a0)+
        dbf     d0,.side
        bra.s   .each
.done:  bsr     dx_root
        move.l  (sp)+,a0
        rts

; What was gone through (dx_l … dx_t) → dx_onsheet, dx_scale and dx_movex, dx_movey: where its file says its paper
; ends, if that is one of Draft's and all of it is there; else the largest scale it fits on an A4 or an A3 in, in
; its middle unless it is on it already
dx_sheet:
        movem.l d0-d7/a0-a2,-(sp)
        fmove.d zero,fp0
        fmove.d fp0,dx_movex
        fmove.d fp0,dx_movey
        fmove.d dx_r,fp4                        ; FP4, FP5 how large it is
        fsub.d  dx_l,fp4
        fmove.d dx_t,fp5
        fsub.d  dx_b,fp5
        cmp.b   #15,dx_limits+1
        bne     .choose
        lea     dx_scales,a1
.lscale:
        moveq   #0,d5
        move.w  (a1)+,d5
        beq     .choose
        moveq   #0,d6
.lsheet:
        bsr     .paper
        fmove.d dx_lim,fp0
        fmul.d  dx_m,fp0
        fmove.d zero,fp1
        bsr     .near
        bne.s   .notit
        fmove.d dx_lim+8,fp0
        fmul.d  dx_m,fp0
        bsr     .near
        bne.s   .notit
        fmove.d dx_lim+16,fp0
        fmul.d  dx_m,fp0
        fmove.x fp2,fp1
        bsr     .near
        bne.s   .notit
        fmove.d dx_lim+24,fp0
        fmul.d  dx_m,fp0
        fmove.x fp3,fp1
        bsr     .near
        bne.s   .notit
        tst.b   dx_limits                       ; (one Draft made: it stays where it is, on the sheet or not)
        bne     .found
        bsr     .on
        beq     .found
        bra.s   .choose
.notit: addq.l  #1,d6
        cmp.l   #4,d6
        blo     .lsheet
        bra     .lscale
.choose:
        lea     dx_scales,a1                    ; ten millimetres of paper free round it
.scale: moveq   #0,d5
        move.w  (a1)+,d5
        beq.s   .none
        lea     dx_lying,a2                     ; (first a sheet that lies as it does)
        fcmp.x  fp5,fp4
        fbge    .sheet
        lea     dx_standing,a2
.sheet: moveq   #0,d6
        move.b  (a2)+,d6
        bmi.s   .scale
        bsr     .paper
        fmove.l d5,fp0
        fmul.d  dx_free,fp0
        fsub.x  fp0,fp2
        fsub.x  fp0,fp3
        fcmp.x  fp2,fp4
        fbgt    .sheet
        fcmp.x  fp3,fp5
        fbgt    .sheet
        bra.s   .fits
.none:  move.l  #1000,d5                        ; (it goes past the sheet)
        moveq   #2,d6
.fits:  bsr     .paper
        bsr     .on
        beq.s   .found
        fsub.x  fp4,fp2                         ; its middle in the sheet's, by whole millimetres of paper
        fmul.d  half,fp2
        fsub.d  dx_l,fp2
        bsr.s   .whole
        fmove.d fp2,dx_movex
        fmove.x fp3,fp2
        fsub.x  fp5,fp2
        fmul.d  half,fp2
        fsub.d  dx_b,fp2
        bsr.s   .whole
        fmove.d fp2,dx_movey
.found: move.w  d5,dx_scale
        move.w  d6,dx_onsheet
        movem.l (sp)+,d0-d7/a0-a2
        rts
; FP2 by whole millimetres of paper (FP0, FP1 used)
.whole: move.l  d5,d0
        mulu.l  #UNIT,d0
        fmove.l d0,fp0
        fdiv.x  fp0,fp2
        fcmp.d  c_flat,fp2                      ; (so far away: where it is does not say anything)
        fbgt    .far
        fcmp.d  dx_farther,fp2
        fblt    .far
        fmove.l fp2,d0
        fmove.l d0,fp2
.far:   fmul.x  fp0,fp2
        rts
; Sheet D6 in the scale 1:D5 → FP2, FP3 (FP0 used)
.paper: lea     sheets,a0
        moveq   #0,d0
        move.w  (a0,d6.l*4),d0
        mulu.l  d5,d0
        mulu.l  #UNIT,d0
        fmove.l d0,fp2
        moveq   #0,d0
        move.w  2(a0,d6.l*4),d0
        mulu.l  d5,d0
        mulu.l  #UNIT,d0
        fmove.l d0,fp3
        rts
; Is all of it on the sheet FP2, FP3 where it is? → Z set
.on:    fmove.d dx_l,fp0
        fcmp.d  dx_hair,fp0
        fblt    .off
        fmove.d dx_b,fp0
        fcmp.d  dx_hair,fp0
        fblt    .off
        fcmp.d  dx_r,fp2
        fblt    .off
        fcmp.d  dx_t,fp3
        fblt    .off
        moveq   #0,d0
        rts
.off:   moveq   #1,d0
        rts
; Is FP0 as good as FP1? → Z set
.near:  fsub.x  fp1,fp0
        fabs.x  fp0,fp0
        fcmp.d  one,fp0
        fbgt    .off
        moveq   #0,d0
        rts

        data
        even
dx_ten:         dc.d    10.0
dx_four:        dc.d    4.0
dx_64th:        dc.d    0.015625
dx_five:        dc.d    5.0
dx_most:        dc.d    1000000000000000000.0
dx_near:        dc.d    -100000000.0
dx_farther:     dc.d    -1000000000.0
dx_two:         dc.d    200000000.0             ; (two kilometres)
dx_radian:      dc.d    0.0174532925199433
dx_whole:       dc.d    6.28318
dx_round7:      dc.d    6.284
dx_round:       dc.d    0.000001
dx_pieces:      dc.d    7.63943726841098        ; (48 for all of the way round)
dx_straight:    dc.d    0.00001
dx_specks:      dc.d    0.000000001
dx_slack:       dc.d    752.0                   ; (a capital's height, and a twentieth more)
dx_leading:     dc.d    1.67597765363128        ; (LEADING ÷ a capital's height)
dx_sizes:       dc.d    20000.0
dx_free:        dc.d    2000.0
dx_hair:        dc.d    -1.0
; a unit of the file's in hundredths of a millimetre: nobody says (millimetres), inches, feet, miles, millimetres,
; centimetres, metres, kilometres, millionths of an inch, thousandths, yards, ångströms, nanometres, micrometres,
; decimetres, tens and hundreds of metres
DX_UNITS        equ     17
dx_unit:        dc.d    100.0,2540.0,30480.0,160934400.0,100.0,1000.0,100000.0,100000000.0,0.00254,2.54,91440.0
                dc.d    0.00001,0.0001,0.1,10000.0,1000000.0,10000000.0
dx_scales:      dc.w    1,2,5,10,20,50,100,200,500,1000,0
dx_lying:       dc.b    0,1,2,3,-1
dx_standing:    dc.b    1,0,3,2,-1
dx_across:      dc.b    10,11,13,12,10
dx_round4:      dc.b    10,11,12,13,10
; AutoCAD's first ten colours (0 and 7 are the paper's other: black), then 24 round the wheel from red
dx_colours:     dc.b    0,1,4,3,6,2,5,0,7,7
                dc.b    1,1,4,4,4,3,3,3,3,3,3,6,6,6,2,2,2,2,5,5,5,5,1,1
        even
dx_kinds:       dc.l    dxn_line,dx_line_of,dxn_lwpolyline,dx_lwpolyline_of,dxn_polyline,dx_polyline_of
                dc.l    dxn_arc,dx_arc_of,dxn_circle,dx_circle_of,dxn_text,dx_text_of,dxn_mtext,dx_mtext_of
                dc.l    dxn_insert,dx_insert_of,dxn_dimension,dx_dimension_of,dxn_ellipse,dx_ellipse_of
                dc.l    dxn_spline,dx_spline_of,dxn_solid,dx_solid_of,dxn_trace,dx_solid_of,dxn_3dface,dx_face_of
                dc.l    dxn_attrib,dx_attrib_of,dxn_leader,dx_leader_of,dxn_arcdim,dx_dimension_of
                dc.l    dxn_seqend,dx_nothing,dxn_vertex,dx_nothing,dxn_attdef,dx_nothing
                dc.l    dxn_viewport,dx_nothing,dxn_point,dx_nothing,0
dxn_section:    dc.b    "SECTION",0
dxn_endsec:     dc.b    "ENDSEC",0
dxn_header:     dc.b    "HEADER",0
dxn_tables:     dc.b    "TABLES",0
dxn_blocks:     dc.b    "BLOCKS",0
dxn_entities:   dc.b    "ENTITIES",0
dxn_insunits:   dc.b    "$INSUNITS",0
dxn_limmin:     dc.b    "$LIMMIN",0
dxn_limmax:     dc.b    "$LIMMAX",0
dxn_layer:      dc.b    "LAYER",0
dxn_style:      dc.b    "STYLE",0
dxn_block:      dc.b    "BLOCK",0
dxn_endblk:     dc.b    "ENDBLK",0
dxn_line:       dc.b    "LINE",0
dxn_circle:     dc.b    "CIRCLE",0
dxn_arc:        dc.b    "ARC",0
dxn_ellipse:    dc.b    "ELLIPSE",0
dxn_polyline:   dc.b    "POLYLINE",0
dxn_lwpolyline: dc.b    "LWPOLYLINE",0
dxn_vertex:     dc.b    "VERTEX",0
dxn_seqend:     dc.b    "SEQEND",0
dxn_spline:     dc.b    "SPLINE",0
dxn_text:       dc.b    "TEXT",0
dxn_mtext:      dc.b    "MTEXT",0
dxn_attrib:     dc.b    "ATTRIB",0
dxn_attdef:     dc.b    "ATTDEF",0
dxn_insert:     dc.b    "INSERT",0
dxn_dimension:  dc.b    "DIMENSION",0
dxn_arcdim:     dc.b    "ARC_DIMENSION",0
dxn_solid:      dc.b    "SOLID",0
dxn_trace:      dc.b    "TRACE",0
dxn_3dface:     dc.b    "3DFACE",0
dxn_leader:     dc.b    "LEADER",0
dxn_viewport:   dc.b    "VIEWPORT",0
dxn_point:      dc.b    "POINT",0
dxn_nova:       dc.b    "NOVA68",0
dxn_zero:       dc.b    "0",0
dxn_by:         dc.b    "BYLAYER",0
dxn_cont:       dc.b    "CONT",0
dxn_cent:       dc.b    "CENT",0
dxn_dashdot:    dc.b    "DASHDOT",0
dxn_divide:     dc.b    "DIVIDE",0
dxn_phantom:    dc.b    "PHANTOM",0
dxn_chain:      dc.b    "CHAIN",0
dxn_bold:       dc.b    "BOLD",0
dxn_bd:         dc.b    "BD.",0
dxn_italic:     dc.b    "ITALIC",0
dxn_obliq:      dc.b    "OBLIQ",0
dxn_times:      dc.b    "TIMES",0
dxn_serif:      dc.b    "SERIF",0
dxn_sans:       dc.b    "SANS",0
dx_said:        dc.b    "fFHWQTCcpA",0
dx_flips:       dc.b    "LlOoKk",0
txt_dxf:        dc.b    "dxf",0
txt_dxfnot:     dc.b    "That is not a DXF as text, or it is damaged",0
txt_dxfbinary:  dc.b    "That DXF is a binary one: save it as text (ASCII) in the program it is from",0
txt_dxfroom:    dc.b    "There is not enough memory for so large a file",0
txt_dxfempty:   dc.b    "There is nothing in it that Draft can draw",0
txt_dxfsmall:   dc.b    ", ",0
txt_dxftimes:   dc.b    " times smaller (it is over two kilometres across)",0
txt_dxfmade:    dc.b    " lines and shapes",0
txt_dxfleft:    dc.b    ". Left out: ",0
txt_dxfkinds:   dc.b    " of kinds Draft does not have",0
txt_dxfover:    dc.b    " there was no room for (16000 at most)",0

        bss
        even
dx_file:        ds.l    1                       ; the file's bytes, and room to work in
dx_mem:         ds.l    1
dx_start:       ds.l    1
dx_end:         ds.l    1
dx_ents:        ds.l    1                       ; where what is drawn begins
dx_verts:       ds.l    1
dx_knots:       ds.l    1
dx_weights:     ds.l    1
dx_blocks:      ds.l    1
dx_layers:      ds.l    1
dx_styles:      ds.l    1
dx_nverts:      ds.l    1
dx_nknots:      ds.l    1
dx_nweights:    ds.l    1
dx_nblocks:     ds.l    1
dx_nlayers:     ds.l    1
dx_nstyles:     ds.l    1
dx_nused:       ds.l    1
dx_nmarks:      ds.l    1
dx_marks:       ds.l    4                       ; what Draft wrote with it: its line, its hatching, that one's
                                                ; pattern, its group
dx_shrink:      ds.l    1                       ; so many times smaller
dx_units:       ds.l    1
dx_made:        ds.l    1
dx_left:        ds.l    1
dx_over:        ds.l    1
dx_work:        ds.l    1
dx_code:        ds.l    1                       ; the pair just read
dx_val:         ds.l    1
dx_len:         ds.l    1
dx_here:        ds.l    1
dx_kind:        ds.l    1                       ; the thing just read (these three after each other: cleared as one)
dx_kindn:       ds.l    1
dx_num:         ds.l    DX_CODES*2
dx_had:         ds.b    DX_CODES
dx_str:         ds.l    20
dx_textn:       ds.l    1
dx_outn:        ds.l    1
dx_lines:       ds.l    1
dx_par:         ds.l    1                       ; the layer of the block it is in, 0 if it is in none
dx_layer:       ds.l    1
dx_on:          ds.l    1
dx_size:        ds.l    1
dx_angle:       ds.l    1
dx_it:          ds.b    IT_SIZE
dx_used:        ds.b    DX_USED*DU_SIZE
dx_tens:        ds.l    23*2
dx_lim:         ds.l    4*2
dx_m:           ds.l    6*2
dx_mm:          ds.l    6*2
dx_along:       ds.l    2*2
dx_up:          ds.l    2*2
dx_l:           ds.l    2
dx_b:           ds.l    2
dx_r:           ds.l    2
dx_t:           ds.l    2
dx_movex:       ds.l    2
dx_movey:       ds.l    2
dx_ax:          ds.l    2
dx_ay:          ds.l    2
dx_bx:          ds.l    2
dx_by:          ds.l    2
dx_cx:          ds.l    2
dx_cy:          ds.l    2
dx_ux:          ds.l    2
dx_uy:          ds.l    2
dx_vx:          ds.l    2
dx_vy:          ds.l    2
dx_t0:          ds.l    2
dx_t1:          ds.l    2
dx_rad:         ds.l    2
dx_q:           ds.l    4*4
dx_boor:        ds.l    (DX_DEGREE+1)*6
dx_th:          ds.l    2                       ; a text: how high, its way, its up,
dx_tdx:         ds.l    2
dx_tdy:         ds.l    2
dx_upx:         ds.l    2
dx_upy:         ds.l    2
dx_lead:        ds.l    2                       ; from line to line, from the first to the last,
dx_down:        ds.l    2
dx_over1:       ds.l    2                       ; how far over its place the one it is at is,
dx_w:           ds.l    2                       ; and how wide
dx_pass:        ds.w    1
dx_limits:      ds.w    1                       ; from Draft itself.b; which of the paper's ends it has said.b
dx_depth:       ds.w    1
dx_group:       ds.w    1
dx_groups:      ds.w    1
dx_keepv:       ds.w    1
dx_past:        ds.w    1
dx_ours:        ds.w    1
dx_curved:      ds.w    1
dx_begun:       ds.w    1
dx_colour:      ds.w    1
dx_par_colour:  ds.w    1
dx_style:       ds.w    1
dx_hatch:       ds.w    1
dx_pattern:     ds.w    1
dx_ownone:      ds.w    1
dx_hor:         ds.w    1
dx_ver:         ds.w    1
dx_font:        ds.w    1
dx_looks:       ds.w    1
dx_scale:       ds.w    1
dx_onsheet:     ds.w    1
offered:        ds.b    PATH                    ; a drawing without a file: the name it is offered to be saved by
dx_told:        ds.b    160
dx_text:        ds.b    DX_TEXT
dx_out:         ds.b    DX_TEXT
dx_piece:       ds.b    ED_MAX

        text
