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
; opens it. Its files are named as its folder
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
        lea     tpl_app_form,a2
        move.l  #tpl_app_form_end-tpl_app_form,d2
        bsr     app_file
        bne.s   .cannot
        lea     ext_dotbas,a0                   ; … and its program
        lea     tpl_app_bas,a2
        bra.s   .source
.asm:   lea     ext_dots,a0
        lea     tpl_app_asm,a2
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
; written from A2: D2 bytes, or (D2 = 0) a text to its 0 in which each byte 1 is the app's name
; → Z set if it was
app_file:
        movem.l d0-d4/a0-a2,-(sp)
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
        lea     file_buf,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d4                           ; (the handle)
        move.l  d3,d2
        beq.s   .part
        move.l  a2,a0                           ; so many bytes: all at once
        move.l  d4,d1
        rom     ROM_WRITE
        bra.s   .close
.part:  move.l  a2,a0                           ; a text: to a 1 or its end …
.scan:  move.b  (a2)+,d0
        beq.s   .end
        cmp.b   #1,d0
        bne.s   .scan
        bsr.s   .piece
        lea     op_name,a0                      ; … the 1 the app's name
        moveq   #0,d2
.len:   tst.b   (a0,d2.l)
        beq.s   .name
        addq.l  #1,d2
        bra.s   .len
.name:  move.l  d4,d1
        rom     ROM_WRITE
        bra.s   .part
.end:   bsr.s   .piece
.close: move.l  d4,d1
        rom     ROM_CLOSE
        movem.l (sp)+,d0-d4/a0-a2
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,d0-d4/a0-a2
        andi.b  #$FB,ccr                        ; (Z clear)
        rts
; (from A0 to the byte before A2)
.piece: move.l  a2,d2
        subq.l  #1,d2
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
tpl_app_form:                                   ; a new Basic app's window: a message, a button
        dc.b    "NFRM"
        dc.w    1,240,96,2
        dc.l    taf_title-tpl_app_form
        dc.b    FK_LABEL,FF_BOLD|FF_CENTRE
        dc.w    1,16,24,208,12
        dc.l    taf_hello-tpl_app_form,taf_message-tpl_app_form
        dc.b    FK_BUTTON,FF_BOLD
        dc.w    2,80,52,80,22
        dc.l    taf_press-tpl_app_form,taf_button-tpl_app_form
taf_hello:      dc.b    "Hello from a new app!",0
taf_message:    dc.b    "Message",0
taf_press:      dc.b    "Press Me",0
taf_button:     dc.b    "Hello",0
taf_title:      dc.b    "Untitled App",0
tpl_app_form_end:
        even
tpl_app_bas:                                    ; (each 1: the app's name)
        dc.b    "; A new app in Basic: Alt+X builds it and opens it, a window of its own in NovaOS (a",10
        dc.b    "; double-click on ",1,".bas does too).",10
        dc.b    ";",10
        dc.b    "; Its window is its form, ",1,".form beside it: a double-click on that opens the form",10
        dc.b    "; designer, which places the controls and names them. Each control with a name is a",10
        dc.b    "; constant, ID_ and its name (ID_MESSAGE, ID_HELLO), and a press on a button calls PROC",10
        dc.b    "; and its name and _Click, where its code goes. CONTROL TEXT changes what a control",10
        dc.b    "; shows, CONTROL(id) is its value (a box ticked, a slider from 0 to 1000). What is",10
        dc.b    "; before the first PROC runs when the window opens. The manual's Apps tells the rest.",10
        dc.b    10
        dc.b    "APP ",34,1,".form",34,10
        dc.b    10
        dc.b    "N% = 0",10
        dc.b    10
        dc.b    "PROC Hello_Click",10
        dc.b    "  N% = N% + 1",10
        dc.b    "  CONTROL TEXT ID_MESSAGE, ",34,"Presses: ",34," & N%",10
        dc.b    "END PROC",10
        dc.b    0
tpl_app_asm:
        dc.b    "; A new app in assembler: Alt+X builds it (",1,".app, beside it) and opens it, a window",10
        dc.b    "; of its own in NovaOS.",10
        dc.b    ";",10
        dc.b    "; NovaOS loads it into a room of its own and calls its event routine with what happens:",10
        dc.b    "; D0 the event (EV_...), D1 to D3 its values. Its window opened, its contents to be",10
        dc.b    "; drawn, a press in them, a key, a frame gone, its menu chosen, the window closed. It",10
        dc.b    "; answers in D0: 0, or APP_REDRAW to be drawn again (APP_... in nova68.i). The ROM",10
        dc.b    "; draws for it (ROM_GFX...) and draws its controls (ROM_GUI...). The manual's Apps",10
        dc.b    "; tells the rest.",10
        dc.b    10
        dc.b    "        include ",34,"nova68.i",34,10
        dc.b    10
        dc.b    "W               equ     240                     ; its contents' size",10
        dc.b    "H               equ     96",10
        dc.b    "BTN_X           equ     80                      ; its button",10
        dc.b    "BTN_Y           equ     52",10
        dc.b    "BTN_W           equ     80",10
        dc.b    "BTN_H           equ     22",10
        dc.b    "C_WHITE         equ     2                       ; NovaOS's colours (its theme's): the ground",10
        dc.b    "C_TEXT          equ     7                       ; and text",10
        dc.b    10
        dc.b    "        text",10
        dc.b    10
        dc.b    "; The header NovaOS reads",10
        dc.b    "        dc.l    ",34,"NAPP",34,10
        dc.b    "        dc.l    event                           ; its event routine",10
        dc.b    "        dc.w    W,H",10
        dc.b    "        dc.l    title",10
        dc.b    "        dc.l    0                               ; memory it wants after its BSS: none",10
        dc.b    "        dc.l    0                               ; the kinds of file it opens: none",10
        dc.b    "        dc.l    0                               ; its icon: NovaOS's for apps",10
        dc.b    "        dc.l    menu                            ; its menu, after NovaOS's",10
        dc.b    "        dc.l    0                               ; nothing kept for it",10
        dc.b    "        dc.l    0                               ; APPF_... (APPF_SIZE: sized), APPK_... (where in Apps)",10
        dc.b    10
        dc.b    "; D0 = what happened, D1, D2, D3 its values -> D0 = the answer",10
        dc.b    "event:  cmp.l   #EV_DRAW,d0",10
        dc.b    "        beq.s   draw",10
        dc.b    "        cmp.l   #EV_PRESS,d0",10
        dc.b    "        beq.s   press",10
        dc.b    "        cmp.l   #EV_MENU,d0",10
        dc.b    "        beq.s   chosen",10
        dc.b    "        moveq   #0,d0                           ; the rest: nothing to do",10
        dc.b    "        rts",10
        dc.b    10
        dc.b    "; Its contents drawn: the ground, the message in the middle, the button",10
        dc.b    "draw:   bsr     make_message",10
        dc.b    "        moveq   #0,d1",10
        dc.b    "        moveq   #0,d2",10
        dc.b    "        move.l  #W,d3",10
        dc.b    "        moveq   #H,d4",10
        dc.b    "        moveq   #C_WHITE,d5",10
        dc.b    "        rom     ROM_GFXFILL",10
        dc.b    "        lea     message,a0                      ; its width, to put it in the middle",10
        dc.b    "        moveq   #STYLE_BOLD,d1",10
        dc.b    "        rom     ROM_GFXTEXTW",10
        dc.b    "        move.l  #W,d1",10
        dc.b    "        sub.l   d0,d1",10
        dc.b    "        asr.l   #1,d1",10
        dc.b    "        moveq   #24,d2",10
        dc.b    "        moveq   #C_TEXT,d3",10
        dc.b    "        moveq   #STYLE_BOLD,d4",10
        dc.b    "        lea     message,a0",10
        dc.b    "        rom     ROM_GFXTEXT",10
        dc.b    "        lea     txt_button,a0",10
        dc.b    "        moveq   #BTN_X,d1",10
        dc.b    "        moveq   #BTN_Y,d2",10
        dc.b    "        moveq   #BTN_W,d3",10
        dc.b    "        moveq   #BTN_H,d4",10
        dc.b    "        moveq   #1,d5                           ; (the default)",10
        dc.b    "        rom     ROM_GUIBUTTON",10
        dc.b    "        moveq   #0,d0",10
        dc.b    "        rts",10
        dc.b    10
        dc.b    "; A press, D1, D2 where: on the button, one more",10
        dc.b    "press:  move.l  d1,d5",10
        dc.b    "        move.l  d2,d6",10
        dc.b    "        moveq   #BTN_X,d1",10
        dc.b    "        moveq   #BTN_Y,d2",10
        dc.b    "        moveq   #BTN_W,d3",10
        dc.b    "        moveq   #BTN_H,d4",10
        dc.b    "        rom     ROM_GUIHIT                      ; -> D0 = 1 in it",10
        dc.b    "        tst.l   d0",10
        dc.b    "        beq.s   .none",10
        dc.b    "        addq.l  #1,presses",10
        dc.b    "        moveq   #APP_REDRAW,d0",10
        dc.b    "        rts",10
        dc.b    ".none:  moveq   #0,d0",10
        dc.b    "        rts",10
        dc.b    10
        dc.b    "; Its menu, D1 = the item's id: Start Again",10
        dc.b    "chosen: clr.l   presses",10
        dc.b    "        moveq   #APP_REDRAW,d0",10
        dc.b    "        rts",10
        dc.b    10
        dc.b    "; The message: hello, or how many presses",10
        dc.b    "make_message:",10
        dc.b    "        lea     message,a1",10
        dc.b    "        lea     txt_hello,a0",10
        dc.b    "        move.l  presses,d0",10
        dc.b    "        beq.s   .copy",10
        dc.b    "        lea     txt_presses,a0",10
        dc.b    ".copy:  move.b  (a0)+,(a1)+",10
        dc.b    "        bne.s   .copy",10
        dc.b    "        tst.l   d0",10
        dc.b    "        beq.s   .done",10
        dc.b    "        subq.l  #1,a1                           ; the number after it, its digits",10
        dc.b    "        lea     digits+12,a0                    ; made from the last",10
        dc.b    "        clr.b   -(a0)",10
        dc.b    ".digit: divul.l #10,d1:d0                       ; (D0 / 10, what is left in D1)",10
        dc.b    "        add.b   #'0',d1",10
        dc.b    "        move.b  d1,-(a0)",10
        dc.b    "        tst.l   d0",10
        dc.b    "        bne.s   .digit",10
        dc.b    ".num:   move.b  (a0)+,(a1)+",10
        dc.b    "        bne.s   .num",10
        dc.b    ".done:  rts",10
        dc.b    10
        dc.b    "        data",10
        dc.b    10
        dc.b    "menu:   dc.l    txt_menu                        ; its title, then an id and a text for each",10
        dc.b    "        dc.w    1                               ; item (0, 0: a line), -1 after the last",10
        dc.b    "        dc.l    txt_again",10
        dc.b    "        dc.w    -1",10
        dc.b    10
        dc.b    "title:          dc.b    ",34,"Untitled App",34,",0",10
        dc.b    "txt_menu:       dc.b    ",34,"App",34,",0",10
        dc.b    "txt_again:      dc.b    ",34,"Start Again",34,",0",10
        dc.b    "txt_hello:      dc.b    ",34,"Hello from a new app!",34,",0",10
        dc.b    "txt_presses:    dc.b    ",34,"Presses: ",34,",0",10
        dc.b    "txt_button:     dc.b    ",34,"Press Me",34,",0",10
        dc.b    10
        dc.b    "        bss",10
        dc.b    10
        dc.b    "presses:        ds.l    1",10
        dc.b    "message:        ds.b    32",10
        dc.b    "digits:         ds.b    12",10
        dc.b    0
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
