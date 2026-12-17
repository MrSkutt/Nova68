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
.kind:  bsr     front_dir                       ; the folder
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

; The folder of the window in front → path_tmp, from the drive's top, ending with / ("": the top):
; a folder window's, or the folder of an app's file (a text's)
front_dir:
        movem.l d0-d1/a0-a1,-(sp)
        lea     path_tmp,a1
        clr.b   (a1)
        jsr     front
        bmi.s   .done
        jsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .notfolder
        lea     W_PATH(a0),a0
        bsr     copy_str
        bra.s   .done
.notfolder:
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .done
        bsr     app_doc
        beq.s   .done
        bsr     copy_str
.cut:   cmp.l   #path_tmp,a1
        beq.s   .cutdone
        cmp.b   #'/',-1(a1)
        beq.s   .cutdone
        subq.l  #1,a1
        bra.s   .cut
.cutdone:
        clr.b   (a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A new app, in a folder of its own in the folder in front ("untitled app", "untitled app 2" …),
; its source opened in the editor: D0 = ACT_NEWBASAPP, a Basic program with APP and its form, or
; ACT_NEWASMAPP, an app in assembler. Each runs as it is: Alt+X builds it, an .app beside it, and
; opens it. Its files are named as its folder, made from those in /system/templates (the editor's
; New App makes them from there too)
new_app:
        movem.l d0-d5/a0-a3,-(sp)
        move.w  d0,d5
        bsr     front_dir
        lea     dst_dir,a1
        move.b  #'/',(a1)+
        lea     path_tmp,a0
        bsr     copy_str
        lea     txt_untitled_app,a0
        moveq   #HOST_MKDIR,d1
        moveq   #1,d2                           ; ("untitled app", "untitled app 2" …)
        moveq   #1,d3
        bsr     try_names                       ; → op_name its name, dst_buf its path
        tst.l   d0
        bne.s   .cannot
        cmp.w   #ACT_NEWBASAPP,d5
        bne.s   .asm
        lea     ext_dotform,a0                  ; Basic: its form …
        lea     tpl_basform,a2
        moveq   #1,d2
        bsr     app_file
        bne.s   .cannot
        lea     ext_dotbas,a0                   ; … and its program
        lea     tpl_basapp,a2
        bra.s   .source
.asm:   lea     ext_dots,a0
        lea     tpl_asmapp,a2
.source:
        moveq   #0,d2
        bsr     app_file
        bne.s   .cannot
        bsr     reload_folders
        lea     file_buf+1,a0                   ; the source, in the app for texts
        moveq   #0,d3
        bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d5/a0-a3
        rts

; The new app's file A0 (its extension) in its folder, named as it (dst_buf, op_name) → file_buf,
; made from the template A2 (its path): as it is (D2 ≠ 0), or a text in which each {name} is the
; app's name (D2 = 0) → Z set if it was
app_file:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  a0,-(sp)
        lea     file_buf,a1
        lea     dst_buf,a0
        bsr     copy_str
        move.b  #'/',(a1)+
        lea     op_name,a0
        bsr     copy_str
        move.l  (sp)+,a0
        bsr     copy_str
        move.l  d2,d3
        move.l  a2,a0                           ; the template read
        lea     tpl_buf,a1
        move.l  #TPL_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .no
        lea     tpl_buf,a2
        clr.b   (a2,d0.l)                       ; (a text ends there)
        move.l  d0,d2
        lea     file_buf,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d4                           ; (the handle)
        tst.l   d3
        beq.s   .part
        move.l  a2,a0                           ; as it is: all at once
        move.l  d4,d1
        rom     ROM_WRITE
        bra.s   .close
.part:  move.l  a2,a0                           ; a text: to a {name} or its end …
.scan:  tst.b   (a2)
        beq.s   .end
        lea     txt_name_mark,a3
        move.l  a2,a1
.same:  move.b  (a3)+,d0
        beq.s   .mark
        cmp.b   (a1)+,d0
        beq.s   .same
        addq.l  #1,a2
        bra.s   .scan
.mark:  bsr.s   .piece
        move.l  a1,-(sp)                        ; (after it)
        lea     op_name,a0                      ; … the app's name in its place
        moveq   #0,d2
.len:   tst.b   (a0,d2.l)
        beq.s   .name
        addq.l  #1,d2
        bra.s   .len
.name:  move.l  d4,d1
        rom     ROM_WRITE
        move.l  (sp)+,a2
        bra.s   .part
.end:   bsr.s   .piece
.close: move.l  d4,d1
        rom     ROM_CLOSE
        movem.l (sp)+,d0-d4/a0-a3
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,d0-d4/a0-a3
        andi.b  #$FB,ccr                        ; (Z clear)
        rts
; (from A0 to A2)
.piece: move.l  a2,d2
        sub.l   a0,d2
        beq.s   .none
        move.l  d4,d1
        rom     ROM_WRITE
.none:  rts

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
