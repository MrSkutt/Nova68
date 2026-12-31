; solid_doc.i — what Solid has in hand: its objects as a .n68m file's bytes in memory (an object's last long, 0
; in a file, is 1 when it is chosen), those before it for Undo, and files read and written.
;
; Every change makes the bytes anew: im_begin, im_copy for each object that stays, what is added at A1, and
; im_end, which shows them and puts them after the ones before.

HIST_N          equ     100                     ; so many back …
HIST_BYTES      equ     $1000000                ; … and at most so many bytes
OB_NV           equ     16                      ; an object: its name, its points.w, its faces.w, chosen.l
OB_NF           equ     18
OB_CHOSEN       equ     20
OB_HEAD         equ     24
PAL_N           equ     16

; ── What it was before ───────────────────────────────────────────────────────

hist_clear:
        jsr     part_drop                       ; (its faces and corners are nobody's then)
        movem.l d0/a0-a1,-(sp)
.each:  move.l  hist_n,d0
        beq.s   .none
        subq.l  #1,d0
        move.l  d0,hist_n
        lea     hist,a1
        move.l  (a1,d0.l*8),a0
        rom     ROM_MEMFREE
        bra.s   .each
.none:  clr.l   hist_i
        clr.l   hist_bytes
        clr.l   doc
        movem.l (sp)+,d0/a0-a1
        rts

; The bytes D0 (D1 of them) are the objects now. Those undone are gone, and the oldest if there are too many
hist_put:
        movem.l d0-d4/a0-a2,-(sp)
        move.l  d0,d3
        move.l  d1,d4
        lea     hist,a2
        tst.l   hist_n
        beq.s   .put
.redo:  move.l  hist_n,d0
        subq.l  #1,d0
        cmp.l   hist_i,d0
        ble.s   .room
        move.l  d0,hist_n
        move.l  4(a2,d0.l*8),d1
        sub.l   d1,hist_bytes
        move.l  (a2,d0.l*8),a0
        rom     ROM_MEMFREE
        bra.s   .redo
.room:  move.l  hist_n,d0
        beq.s   .put
        cmp.l   #HIST_N,d0
        bhs.s   .drop
        move.l  hist_bytes,d1
        add.l   d4,d1
        cmp.l   #HIST_BYTES,d1
        bls.s   .put
.drop:  move.l  4(a2),d1
        sub.l   d1,hist_bytes
        move.l  (a2),a0
        rom     ROM_MEMFREE
        subq.l  #1,hist_n
        move.l  hist_n,d0
        move.l  a2,a0
        bra.s   .next
.shift: move.l  8(a0),(a0)+
        move.l  8(a0),(a0)+
.next:  subq.l  #1,d0
        bpl.s   .shift
        bra.s   .room
.put:   move.l  hist_n,d0
        move.l  d0,hist_i
        move.l  d3,(a2,d0.l*8)
        move.l  d4,4(a2,d0.l*8)
        add.l   d4,hist_bytes
        addq.l  #1,hist_n
        move.l  d3,doc
        move.l  d4,doc_len
        movem.l (sp)+,d0-d4/a0-a2
        rts

undo:   tst.l   hist_i
        beq     nothing
        subq.l  #1,hist_i
        bra.s   hist_show
redo:   move.l  hist_i,d0
        addq.l  #1,d0
        cmp.l   hist_n,d0
        bhs     nothing
        move.l  d0,hist_i
hist_show:
        move.l  hist_i,d0
        lea     hist,a0
        move.l  (a0,d0.l*8),doc
        move.l  4(a0,d0.l*8),doc_len
        move.w  #1,modified
        bsr     show_doc
        bra     redraw
nothing:
        bsr     beep
        bra     none

; ── Shown ────────────────────────────────────────────────────────────────────

; The objects in hand read by mesh.s again
show_doc:
        movem.l d0/a0,-(sp)
        move.l  doc,a0
        tst.w   6(a0)
        beq.s   .empty
        move.l  doc_len,d0
        bsr     ms_open
        tst.l   d0
        beq.s   .shown
        bsr     say_error
        bra.s   .shown
.empty: bsr     ms_none
.shown: movem.l (sp)+,d0/a0
; … they are: what follows from them
shown:  jsr     scene_read
        jsr     sel_fit
        bsr     mark_chosen
        bsr     read_words
        bsr     read_palette
        bsr     ticks
        bsr     make_title
; Points have been moved: how far they reach is to be looked at
changed_points:
        move.w  #1,far_stale
        rts

; D0 = MSE_…: why not
say_error:
        movem.l d0/a0,-(sp)
        lea     errors,a0
        move.l  (a0,d0.l*4),msg
        bsr     beep
        movem.l (sp)+,d0/a0
        rts

; The faces of the objects chosen marked, so that their edges are seen
mark_chosen:
        movem.l d0-d3/d7/a0-a3,-(sp)
        tst.l   ms_mem
        beq.s   .done
        tst.w   part
        beq.s   .objects
        jsr     part_mark
        bra.s   .done
.objects:
        bsr     first_object                    ; → A2, D7
        lea     ms_objs,a3
        bra.s   .next
.object:
        move.l  MO_F(a3),d0
        move.l  ms_faces,a0
        lea     6(a0,d0.l*8),a0
        move.l  MO_NF(a3),d1
        tst.l   OB_CHOSEN(a2)
        beq.s   .plain
        bra.s   .mnext
.mark:  or.w    #MS_CHOSEN,(a0)
        addq.l  #8,a0
.mnext: subq.l  #1,d1
        bpl.s   .mark
        bra.s   .on
.clear: and.w   #$7FFF,(a0)
        addq.l  #8,a0
.plain: subq.l  #1,d1
        bpl.s   .clear
.on:    lea     MO_SIZE(a3),a3
        bsr     im_skip
.next:  dbf     d7,.object
.done:  movem.l (sp)+,d0-d3/d7/a0-a3
        rts

; What the status line says of it: its points, faces and objects
read_words:
        movem.l d0/a0-a1,-(sp)
        lea     words,a1
        tst.l   ms_mem
        bne.s   .some
        lea     txt_empty,a0
        bsr     append
        bra.s   .said
.some:  move.l  ms_nv,d0
        lea     txt_points,a0
        bsr.s   .part
        move.l  ms_nf,d0
        lea     txt_faces,a0
        bsr.s   .part
        move.l  ms_nobj,d0
        cmp.l   #1,d0
        bne.s   .many
        lea     ms_objs,a0                      ; (one: its name)
        bsr     append
        bra.s   .said
.many:  lea     txt_objects,a0
        bsr.s   .part
.said:  clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
        rts
.part:  bsr     put_num
        bra     append

; The sixteen colours to choose from (pal, pal_inks): the first of the objects' own, then others
read_palette:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  doc,a0
        lea     pal,a1
        moveq   #0,d6                           ; D6 how many there are
        moveq   #0,d7
        move.w  8(a0),d7
        lea     32(a0),a0
        bsr.s   .take
        lea     std_colours,a0
        moveq   #PAL_N,d7
        bsr.s   .take
        lea     pal,a1                          ; the one there is is always among them
        move.l  cur_rgb,d0
        moveq   #PAL_N-1,d7
.mine:  cmp.l   (a1)+,d0
        beq.s   .there
        dbf     d7,.mine
        move.l  d0,-(a1)
.there: lea     pal,a1
        lea     pal_inks,a2
        moveq   #PAL_N-1,d7
.ink:   move.l  (a1)+,d0
        moveq   #0,d3
        move.b  d0,d3
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        lsr.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        bsr     ms_nearest
        move.b  d0,(a2)+
        dbf     d7,.ink
        jsr     own_read
        movem.l (sp)+,d0-d7/a0-a4
        rts
.take:  bra.s   .tnext
.each:  cmp.w   #PAL_N,d6
        bhs.s   .full
        move.l  (a0)+,d0
        and.l   #$FFFFFF,d0
        lea     pal,a3
        move.l  d6,d1
        bra.s   .lnext
.look:  cmp.l   (a3)+,d0
        beq.s   .tnext                          ; (there already)
.lnext: dbf     d1,.look
        move.l  d0,(a1)+
        addq.w  #1,d6
.tnext: dbf     d7,.each
.full:  rts

; ── The objects made anew ────────────────────────────────────────────────────

; → A2 the first object, D7 how many there are
first_object:
        move.l  a0,-(sp)
        move.l  doc,a0
        moveq   #0,d7
        move.w  8(a0),d7
        lea     32(a0),a2
        lea     (a2,d7.l*4),a2
        moveq   #0,d7
        move.w  6(a0),d7
        move.l  (sp)+,a0
        rts

; The object A2's bytes → D0
object_size:
        move.l  d1,-(sp)
        moveq   #0,d0
        move.w  OB_NV(a2),d0
        mulu.l  #6,d0
        moveq   #0,d1
        move.w  OB_NF(a2),d1
        lsl.l   #3,d1
        add.l   d1,d0
        add.l   #OB_HEAD,d0
        move.l  (sp)+,d1
        rts
; A2 past its object (the flags are lost)
im_skip:
        move.l  d0,-(sp)
        bsr.s   object_size
        add.l   d0,a2
        move.l  (sp)+,d0
        rts

; Begun, with room for D1 bytes more and D2 (a colour, or −1) among its colours → D3 that one's number, A1
; where its first object goes, A2 the first there is and D7 how many; Z clear: no memory (said)
im_begin:
        movem.l d0-d2/d4-d5/a0,-(sp)
        move.l  d2,d4
        add.l   doc_len,d1
        addq.l  #8,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,im_mem
        beq.s   .none
        move.l  d0,a1
        move.l  doc,a0
        moveq   #0,d5
        move.w  8(a0),d5                        ; D5 its colours
        moveq   #7,d0
.head:  move.l  (a0)+,(a1)+
        dbf     d0,.head
        moveq   #-1,d3
        moveq   #0,d2
.colour:
        move.l  (a0)+,d0
        move.l  d0,(a1)+
        cmp.l   d4,d0
        bne.s   .other
        tst.l   d3
        bpl.s   .other
        move.l  d2,d3
.other: addq.l  #1,d2
        cmp.l   d5,d2
        blo.s   .colour
        tst.l   d4
        bmi.s   .has
        tst.l   d3
        bpl.s   .has
        move.l  #255,d3                         ; (no room for another: the last one)
        cmp.l   #256,d5
        bhs.s   .has
        move.l  d4,(a1)+
        move.l  d5,d3
        addq.l  #1,d5
        move.l  im_mem,a0
        move.w  d5,8(a0)
.has:   clr.l   im_objs
        bsr     first_object
        movem.l (sp)+,d0-d2/d4-d5/a0
        cmp.w   d0,d0
        rts
.none:  moveq   #MSE_MEMORY,d0
        bsr     say_error
        movem.l (sp)+,d0-d2/d4-d5/a0
        move.w  #0,ccr
        rts

; The object A2 after the others at A1, both moved on → A3 where it is there; Z clear if it is chosen
im_copy:
        move.l  d0,-(sp)
        move.l  a1,a3
        bsr     object_size
        lsr.l   #1,d0
.copy:  move.w  (a2)+,(a1)+
        subq.l  #1,d0
        bne.s   .copy
        addq.l  #1,im_objs
        move.l  (sp)+,d0
        tst.l   OB_CHOSEN(a3)
        rts

; Not after all
im_drop:
        movem.l d0/a0,-(sp)
        move.l  im_mem,a0
        rom     ROM_MEMFREE
        movem.l (sp)+,d0/a0
        rts

; Made, as far as A1: these are the objects now → Z set; clear: it could not be (said), and they are as before
im_end: movem.l d0-d1/a0-a1,-(sp)
        move.l  im_mem,a0
        move.l  im_objs,d1
        cmp.l   #MS_MAXOBJ,d1
        bhi.s   .many
        move.w  d1,6(a0)
        sub.l   a0,a1
        move.l  a1,d0
        tst.l   d1
        beq.s   .empty
        bsr     ms_open
        tst.l   d0
        beq.s   .put
        bsr     say_error
        bra.s   .drop
.empty: bsr     ms_none
.put:   move.l  im_mem,d0
        move.l  a1,d1
        bsr     hist_put
        move.w  #1,modified
        clr.w   untouched
        bsr     shown
        movem.l (sp)+,d0-d1/a0-a1
        cmp.w   d0,d0
        rts
.many:  move.l  #txt_many,msg
        bsr     beep
.drop:  bsr.s   im_drop
        movem.l (sp)+,d0-d1/a0-a1
        move.w  #0,ccr
        rts

; Shown as im_end would, but not kept: what is being drawn, as it will be
im_preview:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  im_mem,a0
        move.l  im_objs,d1
        cmp.l   #MS_MAXOBJ,d1
        bhi.s   .drop
        move.w  d1,6(a0)
        move.l  a1,d0
        sub.l   a0,d0
        bsr     ms_open
        bsr     changed_points
.drop:  bsr     im_drop
        movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Files ────────────────────────────────────────────────────────────────────

; Nothing: sixteen colours, no object, and a room 60 across
new_doc:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  #32+(PAL_N*4),d1
        moveq   #1,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq.s   .none
        bsr     hist_clear
        move.l  d0,a1
        move.l  #"N68M",(a1)
        move.w  #1,4(a1)
        move.w  #PAL_N,8(a1)
        lea     32(a1),a1
        lea     std_colours,a0
        moveq   #PAL_N-1,d2
.colour:
        move.l  (a0)+,(a1)+
        dbf     d2,.colour
        bsr     hist_put
        clr.b   keep
        clr.w   modified
        clr.w   foreign
        clr.w   untouched
        bsr     show_doc
        bsr     empty_room
.none:  movem.l (sp)+,d0-d2/a0-a2
        rts

; What mesh.s has just read from the bytes A0 (D0 of them) is in hand, and seen whole; what was there is gone.
; → D0 = 0, or MSE_MEMORY
take_doc:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a4
        move.l  d0,d1
        tst.w   ms_kind
        beq.s   .size
        move.l  ms_nobj,d1                      ; CAD-3D's: written as ours
        mulu.l  #OB_HEAD,d1
        move.l  ms_nv,d2
        mulu.l  #6,d2
        add.l   d2,d1
        move.l  ms_nf,d2
        lsl.l   #3,d2
        add.l   d2,d1
        add.l   #32+64,d1
.size:  moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d6
        beq     .full
        bsr     hist_clear
        move.l  d6,a1
        move.l  #"N68M",(a1)+
        move.w  #1,(a1)+
        move.w  ms_nobj+2,(a1)+
        move.w  ms_ncol+2,(a1)+
        lea     SCENE(a4),a0                    ; (our own: its light and the rest of the scene too)
        moveq   #(SCENE_SIZE/2)-1,d0
.scene: move.w  (a0)+,d1
        tst.w   ms_kind
        beq.s   .ours
        moveq   #0,d1
.ours:  move.w  d1,(a1)+
        dbf     d0,.scene
        move.w  ms_kind,foreign
        bne.s   .theirs
        lea     32(a4),a0
        move.l  ms_ncol,d0
.colour:
        move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .colour
        move.l  a0,a2
        move.l  ms_nobj,d7
.object:
        bsr     im_copy
        clr.l   OB_CHOSEN(a3)
        subq.l  #1,d7
        bne.s   .object
        bra     .made
.theirs:
        moveq   #0,d7
.rgb:   bsr     ms_rgb
        clr.b   (a1)+
        move.b  ms_r+1,(a1)+
        move.b  ms_g+1,(a1)+
        move.b  ms_b+1,(a1)+
        addq.l  #1,d7
        cmp.l   #16,d7
        bne.s   .rgb
        lea     ms_objs,a2
        move.l  ms_nobj,d7
.each:  move.l  a2,a0
        moveq   #3,d0
.name:  move.l  (a0)+,(a1)+
        dbf     d0,.name
        move.w  MO_NV+2(a2),(a1)+
        move.w  MO_NF+2(a2),(a1)+
        clr.l   (a1)+
        move.l  MO_V(a2),d5
        move.l  d5,d0
        mulu.l  #6,d0
        move.l  ms_verts,a0
        add.l   d0,a0
        move.l  MO_NV(a2),d0
        bra.s   .pnext
.point: move.l  (a0)+,(a1)+
        move.w  (a0)+,(a1)+
.pnext: subq.l  #1,d0
        bpl.s   .point
        move.l  MO_F(a2),d0
        move.l  ms_faces,a0
        lea     (a0,d0.l*8),a0
        move.l  MO_NF(a2),d0
        bra.s   .fnext
.face:  moveq   #2,d1
.corner:
        move.w  (a0)+,d2
        sub.w   d5,d2
        move.w  d2,(a1)+
        dbf     d1,.corner
        move.w  (a0)+,(a1)+
.fnext: subq.l  #1,d0
        bpl.s   .face
        lea     MO_SIZE(a2),a2
        subq.l  #1,d7
        bne.s   .each
.made:  move.l  a1,d1
        sub.l   d6,d1
        move.l  d6,d0
        bsr     hist_put
        clr.w   modified
        clr.w   untouched
        bsr     fit_views
        bsr     shown
        moveq   #0,d0
        bra.s   .done
.full:  tst.l   doc                             ; (what was there is there still)
        beq.s   .none
        bsr     show_doc
.none:  moveq   #MSE_MEMORY,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts

; The file A0 (a path from the drive's top) read → Z set; else what is there kept, msg says why
load:   movem.l d1-d5/a0-a3,-(sp)
        move.l  a0,a3
        moveq   #0,d4                           ; (its bytes' memory)
        moveq   #0,d1                           ; (to read)
        rom     ROM_OPEN
        move.l  d0,d5
        bmi     .unread
        move.l  d5,d1
        moveq   #0,d2
        moveq   #2,d3                           ; (from its end: how long)
        rom     ROM_SEEK
        move.l  d0,d3
        ble     .shut
        cmp.l   #FILE_MAX,d3
        bhi     .shut
        move.l  d3,-(sp)
        moveq   #0,d2
        moveq   #0,d3
        rom     ROM_SEEK
        move.l  (sp)+,d3
        move.l  d3,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        move.l  d0,d4
        beq     .full
        move.l  d5,d1
        move.l  d4,a0
        move.l  d3,d2
        rom     ROM_READ
        cmp.l   d0,d3
        bne     .shut
        move.l  d5,d1
        rom     ROM_CLOSE
        move.l  d4,a0
        move.l  d3,d0
        bsr     ms_open
        tst.l   d0
        bne.s   .read
        move.l  d4,a0
        move.l  d3,d0
        bsr     take_doc
.read:  move.l  d0,d3
        move.l  d4,a0
        rom     ROM_MEMFREE
        move.l  d3,d0
        bne.s   .say
        lea     keep,a1                         ; (another's path, or its own: the same)
        cmp.l   a1,a3
        beq.s   .path
        move.l  a3,a0
        moveq   #0,d1
        move.b  #PATH-2,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
.path:  clr.w   making
        clr.w   asking
        clr.l   msg
        bsr     make_title
        moveq   #0,d0
        bra.s   .done
.full:  move.l  d5,d1
        rom     ROM_CLOSE
        moveq   #MSE_MEMORY,d0
        bra.s   .say
.shut:  move.l  d5,d1
        rom     ROM_CLOSE
        tst.l   d4
        beq.s   .unread
        move.l  d4,a0
        rom     ROM_MEMFREE
.unread:
        moveq   #0,d0
.say:   bsr     say_error
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d5/a0-a3
        rts

; The objects in the file A0 → Z set if they were written
write_doc:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a6
        moveq   #0,d1
        moveq   #-1,d2
        bsr     im_begin                        ; (a copy, nothing in it chosen)
        bne.s   .none
        bra.s   .next
.each:  bsr     im_copy
        clr.l   OB_CHOSEN(a3)
.next:  dbf     d7,.each
        move.l  a1,d4
        sub.l   im_mem,d4                       ; D4 its bytes
        move.l  a6,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        move.l  d0,d3
        bmi.s   .fail
        move.l  d3,d1
        move.l  im_mem,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d0,d7
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0
        bmi.s   .fail
        cmp.l   d4,d7
        bne.s   .fail
        moveq   #0,d7
        bra.s   .free
.fail:  moveq   #1,d7
.free:  bsr     im_drop
        tst.l   d7
        beq.s   .done
.none:  move.l  #txt_notsaved,msg
        moveq   #1,d7
.done:  movem.l (sp)+,d1-d7/a0-a6               ; (the flags kept)
        rts

; Saved at A0, their file from then on → Z set if they were
save_doc:
        bsr     write_doc
        bne.s   .not
        movem.l a0-a1,-(sp)
        lea     keep,a1
        cmp.l   a0,a1
        beq.s   .same
        bsr     append
.same:  clr.w   modified
        clr.w   foreign
        move.l  #txt_saved,msg
        movem.l (sp)+,a0-a1
        cmp.w   d0,d0
.not:   rts

menu_new:
        bsr     thrown_away
        bne     redraw
        bsr     stop_making
        bsr     new_doc
        move.w  #1,four
        clr.w   big
        move.w  #P_FRONT,active
        clr.l   msg
        bsr     ticks
        bsr     make_title
        bra     redraw

menu_open:
        bsr     thrown_away
        bne     redraw
        bsr     stop_making
        moveq   #FS_OPEN,d0
        moveq   #M_OPEN,d1
        lea     keep,a0
        tst.b   (a0)
        bne.s   .from
        lea     txt_models,a0
.from:  lea     mesh_exts_dot,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

; Changes that would be lost asked about → Z set if they may be
thrown_away:
        tst.w   modified
        beq.s   .may
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Throw Away, 2 Cancel
        cmp.l   #1,d0
.may:   rts

; Has it a file to be saved in? One of CAD-3D's is not written over → Z clear if so
has_file:
        tst.w   foreign
        bne.s   .no
        tst.b   keep
        rts
.no:    cmp.w   d0,d0
        rts

menu_save:
        bsr     stop_making
        bsr.s   has_file
        beq.s   menu_saveas
        lea     keep,a0
        bsr     save_doc
        bra     saved
menu_saveas:
        bsr     stop_making
        bsr.s   ask_save_as
        bra     redraw
; The file sheet, with its name; CAD-3D's name with our ending
ask_save_as:
        lea     txt_untitled,a0
        tst.b   keep
        beq.s   .named
        lea     keep,a0
        tst.w   foreign
        beq.s   .named
        lea     line2,a1
        bsr     append
.dot:   cmp.b   #'.',-(a1)
        bne.s   .dot
        lea     mesh_save,a0
        bsr     append
        lea     line2,a0
.named: moveq   #FS_SAVE,d0
        moveq   #M_SAVEAS,d1
        lea     mesh_save,a1
        lea     txt_t_save,a2
        bra     fs_start

; The file sheet's file chosen (A0)
fs_chosen:
        cmp.w   #M_PICTURE,d1
        bne.s   .objects
        jsr     pic_write
        bsr     redraw
        or.l    #APP_RELOAD,d0
        rts
.objects:
        cmp.w   #M_BASIC,d1                     ; (or M_ASM)
        blo.s   .open
        jmp     program_write
.open:  cmp.w   #M_OPEN,d1
        bne.s   .save
        bsr     load
        bne     redraw
        bsr     first_view
        bsr     ticks
        bra     redraw
.save:  bsr     save_doc
saved:  bne     redraw
        tst.w   after_save
        beq.s   .stay
        clr.w   after_save
        moveq   #APP_CLOSE,d0
        rts
.stay:  bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; Its window's title: its file's name, * before it when there are changes to save
make_title:
        movem.l d0/a0-a2,-(sp)
        lea     keep,a0
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.found: lea     title,a1
        tst.w   modified
        beq.s   .plain
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
.plain: move.l  a2,a0
        tst.b   (a0)
        bne.s   .name
        lea     txt_title,a0
.name:  moveq   #58,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        movem.l (sp)+,d0/a0-a2
        rts
