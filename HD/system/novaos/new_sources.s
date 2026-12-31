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
; empty form, "untitled.form" (ACT_NEWFORM), opened. Each is made from its template in
; /system/templates (Basic Program.bas, Assembler Source.s, Form.form)
new_source:
        movem.l d0-d5/a0-a3,-(sp)
        moveq   #0,d5                           ; (D5: 1 a form, made as it is)
        lea     tpl_prgbas,a2
        lea     ext_dotbas,a3
        cmp.w   #ACT_NEWBAS,d0
        beq.s   .kind
        moveq   #1,d5
        lea     tpl_prgform,a2
        lea     ext_dotform,a3
        cmp.w   #ACT_NEWFORM,d0
        beq.s   .kind
        moveq   #0,d5
        lea     tpl_prgasm,a2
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
.free:  move.l  d5,d2                           ; written from its template
        bsr     tpl_write
        bne.s   .cannot
        bsr     reload_folders
        lea     file_buf+1,a0                   ; opened: a form in the app for forms, a source
        moveq   #0,d3                           ; in the app for texts
        tst.l   d5
        beq.s   .text
        bsr     app_for
        bne.s   .cannot
        bsr     open_in_app
        bra.s   .done
.text:  bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d5/a0-a3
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

; A new game, in a folder of its own in the folder in front ("untitled game", "untitled game 2" …),
; its source opened in the editor: D0 = ACT_NEWBASGAME, in Basic, or ACT_NEWASMGAME, in assembler.
; Its source is named as its folder, made from /system/templates (Basic Game.bas, Assembler Game.s,
; each {name} the game's), and its pictures are copied beside it as they are, from
; /system/templates/Game (Basic's PNGs, the assembler's .n68i). It runs as it is: Alt+X builds it
; and runs it (the editor's New Game makes the same, from there too)
new_game:
        movem.l d0-d5/a0-a4,-(sp)
        move.w  d0,d5
        bsr     front_dir
        lea     dst_dir,a1
        move.b  #'/',(a1)+
        lea     path_tmp,a0
        bsr     copy_str
        lea     txt_untitled_game,a0
        moveq   #HOST_MKDIR,d1
        moveq   #1,d2                           ; ("untitled game", "untitled game 2" …)
        moveq   #1,d3
        bsr     try_names                       ; → op_name its name, dst_buf its path
        tst.l   d0
        bne.s   .cannot
        lea     game_pics_bas,a4                ; its pictures …
        cmp.w   #ACT_NEWBASGAME,d5
        beq.s   .pic
        lea     game_pics_asm,a4
.pic:   move.l  (a4)+,d0
        beq.s   .source
        move.l  d0,a2
        bsr     game_pic
        bne.s   .cannot
        bra.s   .pic
.source:
        lea     ext_dotbas,a0                   ; … and its source, last (in file_buf, to open)
        lea     tpl_basgame,a2
        cmp.w   #ACT_NEWBASGAME,d5
        beq.s   .write
        lea     ext_dots,a0
        lea     tpl_asmgame,a2
.write: moveq   #0,d2
        bsr     app_file
        bne.s   .cannot
        bsr     reload_folders
        lea     file_buf+1,a0                   ; the source, in the app for texts
        moveq   #0,d3
        bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d5/a0-a4
        rts

; The new game's picture A2 (its template's path) in its folder (dst_buf), named as the template is
; → Z set if it was
game_pic:
        movem.l d0-d2/a0-a1,-(sp)
        lea     file_buf,a1
        lea     dst_buf,a0
        bsr     copy_str
        move.b  #'/',(a1)+
        move.l  a2,a0                           ; its name: after the template's last /
        move.l  a2,d0
.scan:  move.b  (a0)+,d1
        beq.s   .named
        cmp.b   #'/',d1
        bne.s   .scan
        move.l  a0,d0
        bra.s   .scan
.named: move.l  d0,a0
        bsr     copy_str
        moveq   #1,d2                           ; (as it is)
        bsr     tpl_write
        movem.l (sp)+,d0-d2/a0-a1               ; (movem keeps the flags)
        rts

; The new app's file A0 (its extension) in its folder, named as it (dst_buf, op_name) → file_buf,
; made from the template A2 (D2 ≠ 0: as it is) → Z set if it was
app_file:
        movem.l a0-a1,-(sp)
        move.l  a0,-(sp)
        lea     file_buf,a1
        lea     dst_buf,a0
        bsr     copy_str
        move.b  #'/',(a1)+
        lea     op_name,a0
        bsr     copy_str
        move.l  (sp)+,a0
        bsr     copy_str
        movem.l (sp)+,a0-a1
        bra     tpl_write

; The file file_buf made from the template A2 (its path, in /system/templates): as it is (D2 ≠ 0),
; or a text in which each {name} is the new file's name without its extension (an app's: its
; folder's) → Z set if it was
tpl_write:
        movem.l d0-d4/a0-a3,-(sp)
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
        bmi     .no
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
        lea     file_buf,a0                     ; … the name in its place: after the last /,
        move.l  a0,a1                           ; up to the last . after that
.slash: move.b  (a1)+,d0
        beq.s   .named
        cmp.b   #'/',d0
        bne.s   .slash
        move.l  a1,a0
        bra.s   .slash
.named: subq.l  #1,a1                           ; (its 0)
        move.l  a1,d2
.dot:   cmp.l   a0,a1
        beq.s   .stem
        cmp.b   #'.',-(a1)
        bne.s   .dot
        move.l  a1,d2
.stem:  sub.l   a0,d2
        move.l  d4,d1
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

; Z set if the open menu's item D5 can be chosen now. An app's items always can (its menu, and one
; it asked for at the pointer), and a submenu; NovaOS's own when what they work on is there
item_enabled:
        cmp.w   #MENU_SUB,d5
        beq.s   .yes
        cmp.w   #APP_SLOT,menu_open
        blo.s   enabled
        cmp.w   #MENUS,menu_open
        blo.s   .yes
        tst.w   ctx_app
        beq.s   enabled
.yes:   cmp.w   d5,d5
        rts

; Z set if NovaOS's item D5 (ACT_…) can be chosen now: a file chosen in the folder in front for
; what is done to a file, a folder to go back to, something to paste, a window to close … as
; do_action has it, where the others beep or do nothing. Those that cannot are drawn dim
; (render_menu) and are not under the pointer (menu_item_at)
enabled:
        movem.l d0-d2/a0/a3,-(sp)
        moveq   #0,d2                           ; D2: 1 a window in front, 2 a folder, 4 with a file
        jsr     front                           ; chosen, 8 an app
        bmi.s   .known
        jsr     win_ptr
        move.l  a0,a3
        moveq   #1,d2
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .notapp
        addq.w  #8,d2
.notapp:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .known
        addq.w  #2,d2
        tst.w   W_SEL(a3)
        bmi.s   .known
        addq.w  #4,d2
.known: cmp.w   #ACT_WHOLE,d5                   ; a picture in front
        bne.s   .notwhole
        btst    #0,d2
        beq     .no
        cmp.w   #KIND_PICTURE,W_KIND(a3)
        bra     .done
.notwhole:
        cmp.w   #ACT_CLOSE,d5                   ; a window in front
        beq     .window
        cmp.w   #ACT_MINIMIZE,d5
        beq     .window
        cmp.w   #ACT_OPEN,d5                    ; a file chosen (Open: or the drive, the Trash)
        bne.s   .notopen
        btst    #2,d2
        bne     .yes
        btst    #0,d2
        bne     .no
        tst.w   desk_sel
        bne     .yes
        bra     .no
.notopen:
        cmp.w   #ACT_RENAME,d5
        beq     .chosen
        cmp.w   #ACT_DUPLICATE,d5
        beq     .chosen
        cmp.w   #ACT_PACK,d5
        beq     .chosen
        cmp.w   #ACT_INSERT,d5
        beq     .chosen
        cmp.w   #ACT_INFO,d5                    ; (Info: or the drive, chosen on the desktop)
        bne.s   .notinfo
        tst.w   desk_sel
        bne     .yes
        bra     .chosen
.notinfo:
        cmp.w   #ACT_TRASH,d5                   ; (not what is in the Trash already)
        bne.s   .nottrash
        btst    #2,d2
        beq     .no
        jsr     is_trash
        beq     .no
        bra     .yes
.nottrash:
        cmp.w   #ACT_ASTEXT,d5                  ; a file, not a folder
        beq.s   .kind
        cmp.w   #ACT_BUILD,d5                   ; a source
        beq.s   .kind
        cmp.w   #ACT_INPAINT,d5                 ; a picture
        beq.s   .kind
        cmp.w   #ACT_DESKPIC,d5
        bne.s   .notkind
.kind:  btst    #2,d2
        beq     .no
        move.w  W_SEL(a3),d0
        jsr     entry_name                      ; → A0
        cmp.w   #ACT_BUILD,d5
        bne.s   .notbuild
        jsr     is_source
        bra     .done
.notbuild:
        jsr     icon_of                         ; → D0
        cmp.w   #ACT_ASTEXT,d5
        beq.s   .astext
        cmp.w   #I_PIC,d0                       ; (Use as Desktop Picture, Open in Paint)
        bra     .done
.astext:
        cmp.w   #I_FOLDER,d0
        beq     .no
        bra     .yes
.notkind:
        cmp.w   #ACT_UP,d5                      ; a folder to go up to …
        bne.s   .notup
        btst    #1,d2
        beq     .no
.up:    tst.b   W_PATH(a3)
        bne     .yes
        bra     .no
.notup: cmp.w   #ACT_BACK,d5                    ; … back to (or up to: Back goes up with nothing
        bne.s   .notback                        ; before it) …
        btst    #1,d2
        beq     .no
        tst.w   W_HN(a3)
        beq.s   .up
        tst.w   W_HI(a3)
        beq.s   .up
        bra     .yes
.notback:
        cmp.w   #ACT_FWD,d5                     ; … and forward to
        bne.s   .notfwd
        btst    #1,d2
        beq     .no
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   W_HN(a3),d0
        blo     .yes
        bra     .no
.notfwd:
        cmp.w   #ACT_NEWFOLDER,d5               ; a folder in front
        beq.s   .folder
        cmp.w   #ACT_NEWFILE,d5
        beq.s   .folder
        cmp.w   #ACT_REFRESH,d5
        beq.s   .folder
        cmp.w   #ACT_ICONS,d5
        beq.s   .folder
        cmp.w   #ACT_LISTV,d5
        beq.s   .folder
        cmp.w   #ACT_SORTNAME,d5
        blo.s   .notfolder
        cmp.w   #ACT_SORTREV,d5
        bhi.s   .notfolder
.folder:
        btst    #1,d2
        bne     .yes
        bra     .no
.notfolder:
        cmp.w   #ACT_UNDO,d5                    ; the Edit menu: an app's keys (it knows), or the
        blo.s   .notedit                        ; folder's files
        cmp.w   #ACT_SELALL,d5
        bhi.s   .notedit
        btst    #3,d2
        bne.s   .yes
        btst    #1,d2
        beq.s   .no
        cmp.w   #ACT_CUT,d5
        blo.s   .no                             ; (Undo, Redo: none for files)
        cmp.w   #ACT_COPY,d5
        bls.s   .chosen
        cmp.w   #ACT_PASTE,d5
        bne.s   .all
        tst.w   fclip_has
        bne.s   .yes
        bra.s   .no
.all:   tst.w   W_COUNT(a3)
        bne.s   .yes
        bra.s   .no
.notedit:
        cmp.w   #ACT_EMPTY,d5                   ; something in the Trash
        bne.s   .notempty
        tst.w   trash_full
        bne.s   .yes
        bra.s   .no
.notempty:
        cmp.w   #ACT_NOAPPS,d5                  ; (the Apps menu with none: what it says)
        beq.s   .no
        bra.s   .yes
.chosen:
        btst    #2,d2
        bne.s   .yes
        bra.s   .no
.window:
        btst    #0,d2
        beq.s   .no
.yes:   cmp.w   d0,d0                           ; (Z set)
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d2/a0/a3
        rts
