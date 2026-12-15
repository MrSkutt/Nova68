; ════════════════════════════════════════════════════════════════════════
; New sources, and menu items' labels
; ════════════════════════════════════════════════════════════════════════

; A menu item's text A0 → line_buf, its name, and A1, the keys after its tab (or 0)
menu_label:
        movem.l d0/a0,-(sp)
        lea     line_buf,a1
.cp:    move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #9,d0
        beq.s   .keys
        move.b  d0,(a1)+
        bra.s   .cp
.end:   clr.b   (a1)
        sub.l   a1,a1
        bra.s   .done
.keys:  clr.b   (a1)
        move.l  a0,a1
        cmp.w   #MENUS,menu_open                ; (a menu at the pointer: without its keys)
        blo.s   .done
        sub.l   a1,a1
.done:  movem.l (sp)+,d0/a0
        rts

; A new source in the folder of the window in front (a folder's, or a text's own; the top
; without one): "untitled.bas" (D0 = ACT_NEWBAS) or "untitled.s", from a start that runs, or an
; empty form, "untitled.form" (ACT_NEWFORM), opened
new_source:
        movem.l d0-d4/a0-a3,-(sp)
        lea     tpl_bas,a2
        lea     ext_dotbas,a3
        cmp.w   #ACT_NEWBAS,d0
        beq.s   .kind
        lea     tpl_form,a2
        lea     ext_dotform,a3
        cmp.w   #ACT_NEWFORM,d0
        beq.s   .kind
        lea     tpl_asm,a2
        lea     ext_dots,a3
.kind:  lea     path_tmp,a1                     ; the folder
        clr.b   (a1)
        jsr     front
        bmi.s   .folder
        jsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .notfolder
        lea     W_PATH(a0),a0
        bsr     copy_str
        bra.s   .folder
.notfolder:
        cmp.w   #KIND_APP,W_KIND(a0)            ; an app's file (a text's): its folder
        bne.s   .folder
        bsr     app_doc
        beq.s   .folder
        bsr     copy_str
.cut:   cmp.l   #path_tmp,a1
        beq.s   .cutdone
        cmp.b   #'/',-1(a1)
        beq.s   .cutdone
        subq.l  #1,a1
        bra.s   .cut
.cutdone:
        clr.b   (a1)
.folder:
        moveq   #0,d3                           ; a free name: untitled, untitled 2 … (its
.name:  move.l  a3,a0                           ; program's too: a .bas and a .s apart)
        bsr.s   .path
        bsr.s   .exists
        bne.s   .taken
        lea     ext_dotn68,a0
        bsr.s   .path
        bsr.s   .exists
        beq.s   .chosen
.taken: addq.w  #1,d3
        cmp.w   #99,d3
        blo.s   .name
        bra     .cannot
.chosen:
        move.l  a3,a0
        bsr.s   .path
        bra.s   .free
; (the path, file_buf: the folder, the name with try D3's number, the extension A0)
.path:  move.l  a0,-(sp)
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     path_tmp,a0
        bsr     copy_str
        lea     txt_untitled_file,a0
        bsr     copy_str
        tst.w   d3
        beq.s   .first
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d3,d0
        addq.w  #1,d0
        bsr     put_number
.first: move.l  (sp)+,a0
        bra     copy_str
; (Z clear if file_buf is there)
.exists:
        lea     file_buf,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .none
        move.l  d0,d1
        rom     ROM_CLOSE
        moveq   #1,d0
        rts
.none:  moveq   #0,d0
        rts
.free:  lea     file_buf,a0                     ; written from its start
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .cannot
        move.l  d0,d4
        move.l  a2,a0
        move.l  #tpl_form_end-tpl_form,d2       ; (a form: so many bytes, zeros among them)
        cmp.l   #tpl_form,a2
        beq.s   .measured
        moveq   #0,d2
.len:   tst.b   (a0)+
        beq.s   .measured
        addq.l  #1,d2
        bra.s   .len
.measured:
        move.l  d4,d1
        move.l  a2,a0
        rom     ROM_WRITE
        move.l  d4,d1
        rom     ROM_CLOSE
        bsr     reload_folders
        lea     file_buf+1,a0                   ; opened: a form in the app for forms, a source
        moveq   #0,d3                           ; in the app for texts
        cmp.l   #tpl_form,a2
        bne.s   .text
        bsr     app_for
        bne.s   .cannot
        bsr     open_in_app
        bra.s   .done
.text:  bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

tpl_form:                                       ; an empty form, 240 × 160
        dc.b    "NFRM"
        dc.w    1,240,160,0
        dc.l    16
        dc.b    "Untitled",0
tpl_form_end:
        even
tpl_bas:
        dc.b    "; A new program: Alt+X runs it, Alt+A only builds it.",10
        dc.b    10
        dc.b    "PRINT ",34,"Hello from a new program!",34,10
        dc.b    "WAIT 3000",10
        dc.b    0
tpl_asm:
        dc.b    "; A new program: Alt+X runs it, Alt+A only builds it.",10
        dc.b    10
        dc.b    "        include ",34,"nova68.i",34,10
        dc.b    10
        dc.b    "        text",10
        dc.b    10
        dc.b    "start:  rom     ROM_CLS",10
        dc.b    "        lea     hello,a0",10
        dc.b    "        rom     ROM_PRINT",10
        dc.b    "        move.w  #3*60,count                     ; three seconds, then back",10
        dc.b    ".wait:  rom     ROM_WAITVBL",10
        dc.b    "        subq.w  #1,count",10
        dc.b    "        bne.s   .wait",10
        dc.b    "        moveq   #0,d0",10
        dc.b    "        rts",10
        dc.b    10
        dc.b    "        data",10
        dc.b    10
        dc.b    "hello:  dc.b    10,",34,"  Hello from a new program!",34,",10,0",10
        dc.b    10
        dc.b    "        bss",10
        dc.b    10
        dc.b    "count:  ds.w    1",10
        dc.b    0
        even
