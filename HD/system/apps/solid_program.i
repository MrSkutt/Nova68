; Solid → Make a Program: a program in Basic or assembler that shows the objects, turning, as an example to go on from
; (included by solid.s). It is written where the file sheet says, and the objects beside it as an .n68m of the same
; name: saved there, if that is the file they are in, or else a copy. The programs are solid_program_bas.txt and
; solid_program_s.txt, a % in them where the name goes; OBJECT in Basic and sdk/solid.i draw.

; The sheet, for a program of the kind D1 (M_BASIC, M_ASM), named as the objects are
program_ask:
        movem.l d0-d1/a0-a2,-(sp)
        lea     prog_name,a0
        tst.b   keep
        beq.s   .named
        lea     keep,a0
        lea     line2,a1
        jsr     append
        bsr.s   no_ending
        lea     line2,a0
.named: lea     prog_bas,a1
        cmp.w   #M_BASIC,d1
        beq.s   .kind
        lea     prog_asm,a1
.kind:  lea     txt_t_program,a2
        moveq   #FS_SAVE,d0
        jsr     fs_start
        movem.l (sp)+,d0-d1/a0-a2
        jmp     redraw

; The path that ends at A1 without its ending, if it has one: A1 is where it was
no_ending:
        move.l  a1,-(sp)
.back:  cmp.b   #'/',-(a1)
        beq.s   .none
        cmp.b   #'.',(a1)
        bne.s   .back
        clr.b   (a1)
        addq.l  #4,sp
        rts
.none:  move.l  (sp)+,a1
        rts

; The file chosen (A0) for the kind D1
program_write:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a6
        move.w  d1,d7
        lea     line2,a1                        ; the objects' file beside it …
        jsr     append
        bsr.s   no_ending
        lea     mesh_save,a0
        jsr     append
        jsr     has_file                        ; … is the one they are in,
        beq.s   .copy
        lea     keep,a0
        bsr     same_path
        bne.s   .copy
        lea     keep,a0
        jsr     save_doc
        bne     .fail
        jsr     make_title
        bra.s   .program
.copy:  lea     line2,a0                        ; or a copy: over another only if one may
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .free
        move.l  d0,d1
        rom     ROM_CLOSE
        lea     line2,a0
        bsr     its_name
        lea     line,a1
        lea     txt_overwrite,a0
        jsr     append
        move.l  a2,a0
        jsr     append
        lea     line,a0
        lea     txt_overwrite_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Replace, 2 Cancel
        cmp.l   #1,d0
        bne     .out
.free:  lea     line2,a0
        jsr     write_doc
        bne     .fail
.program:
        lea     line2,a0                        ; its name alone, for the program
        bsr     its_name
        move.l  a2,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        bsr     no_ending
        move.l  a6,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        move.l  d0,d6
        bmi.s   .fail
        lea     prog_bas_text,a3
        lea     prog_bas_end,a4
        cmp.w   #M_BASIC,d7
        beq.s   .piece
        lea     prog_asm_text,a3
        lea     prog_asm_end,a4
.piece: move.l  a3,a0                           ; as far as the next %, and the name
.look:  cmp.l   a4,a3
        bhs.s   .put
        cmp.b   #'%',(a3)+
        bne.s   .look
        subq.l  #1,a3
.put:   move.l  a3,d2
        sub.l   a0,d2
        bsr.s   .write
        cmp.l   a4,a3
        bhs.s   .whole
        addq.l  #1,a3
        move.l  a2,a0
        moveq   #-1,d2
.len:   addq.l  #1,d2
        tst.b   (a0,d2.l)
        bne.s   .len
        bsr.s   .write
        bra.s   .piece
.whole: move.l  d6,d1
        rom     ROM_CLOSE
        tst.l   d0
        bmi.s   .fail
        move.l  #txt_program_made,msg
        bra.s   .out
.half:  addq.l  #4,sp                           ; (from .write)
        move.l  d6,d1
        rom     ROM_CLOSE
.fail:  move.l  #txt_notsaved,msg
.out:   jsr     redraw
        movem.l (sp)+,d1-d7/a0-a6
        or.l    #APP_RELOAD,d0
        rts
.write: move.l  d6,d1                           ; D2 bytes at A0
        rom     ROM_WRITE
        cmp.l   d2,d0
        bne.s   .half
        rts

; The path A0's last part → A2
its_name:
        move.l  a0,a2
.look:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .look
        move.l  a0,a2
        bra.s   .look
.found: rts

; Are the paths A0 and line2 the same, large letters as small? → Z set if they are
same_path:
        lea     line2,a1
.each:  move.b  (a0)+,d0
        move.b  (a1)+,d1
        bsr.s   .small
        exg     d0,d1
        bsr.s   .small
        cmp.b   d0,d1
        bne.s   .out
        tst.b   d0
        bne.s   .each
.out:   rts
.small: cmp.b   #'A',d0
        blo.s   .it
        cmp.b   #'Z',d0
        bhi.s   .it
        add.b   #32,d0
.it:    rts

        data
prog_bas:       dc.b    ".bas",0,0
prog_asm:       dc.b    ".s",0,0
prog_name:      dc.b    "/object",0
txt_t_program:  dc.b    "Make a Program",0
txt_program:    dc.b    "Make a Program",0
txt_m_basic:    dc.b    "In Basic...",0
txt_m_asm:      dc.b    "In Assembler...",0
txt_program_made: dc.b  "The program is written, and the objects beside it",0
txt_overwrite:  dc.b    "Replace the objects already there in ",0
txt_overwrite_buttons: dc.b "Replace|Cancel",0
prog_bas_text:  incbin  "solid_program_bas.txt"
prog_bas_end:
prog_asm_text:  incbin  "solid_program_s.txt"
prog_asm_end:
        even
        text
