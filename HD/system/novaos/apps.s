; ════════════════════════════════════════════════════════════════════════
; Apps: programs (.app) in a window of their own, which NovaOS calls with what happens to it
; ════════════════════════════════════════════════════════════════════════

; The Apps menu's items made, as the folders are now: the apps in system/apps/ (each its title,
; APP_TITLE, when its file has it, else its file's name without .app, with a capital), in submenus
; by their kind (APPF_KIND); then Basic Apps, the
; app in each of /examples/apps/'s folders named as it (notes/notes.app), Basic Programs, those in
; /examples/basic/ (chosen, built if they must be and run), and the programs /examples/demos.txt lists:
; the games that take the whole screen (in Games, after the apps), Assembler Programs and Demos
read_apps:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d3                           ; the apps found
        lea     apps_dir,a3                     ; system/apps/: each one's kind from its header
        lea     ext_app,a2
        moveq   #-1,d5
        bsr     scan_apps
        moveq   #0,d6                           ; examples/apps/: each folder's app, Basic's
.folder:
        move.l  #ex_apps_dir,HOST+HOST_ARG0
        move.l  d6,HOST+HOST_ARG1
        move.l  #types_info,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .demos
        addq.l  #1,d6
        cmp.l   #-1,types_info                  ; (a folder)
        bne.s   .folder
        lea     ex_apps_dir,a0
        lea     app_dir,a1
        bsr     copy_str
        lea     types_info+8,a0
        bsr     copy_str
        cmp.b   #'/',-1(a1)
        beq.s   .slash
        move.b  #'/',(a1)+
        clr.b   (a1)
.slash: lea     app_name,a1                     ; its app: named as the folder (notes/notes.app)
        lea     types_info+8,a0
        bsr     copy_str
        cmp.b   #'/',-1(a1)
        bne.s   .noslash
        subq.l  #1,a1
.noslash:
        lea     txt_dotapp,a0
        bsr     copy_str
        lea     app_found,a1
        move.b  #'/',(a1)+
        lea     app_dir,a0
        bsr     copy_str
        lea     app_name,a0
        bsr     copy_str
        lea     app_found,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .folder
        move.l  d0,d1
        rom     ROM_CLOSE
        lea     app_dir,a3
        lea     app_name,a0
        sub.l   a4,a4
        moveq   #KIND_BASIC,d5
        bsr     add_app
        bra     .folder
.demos: lea     ex_basic_dir,a3                 ; examples/basic/: Basic's programs (.bas)
        lea     ext_bas,a2
        moveq   #KIND_BASICPRG,d5
        bsr     scan_apps
        bsr     read_demos
        lea     apps_items,a2
        tst.w   d3                              ; none: an item that says so
        bne.s   .some
        move.w  #ACT_NOAPPS,(a2)+
        move.l  #txt_noapps,(a2)+
        bra     .end
.some:  clr.w   kind_at                         ; each kind with apps: a submenu of them
.kind:  moveq   #0,d0
        move.w  kind_at,d0
        lea     kind_order,a1
        moveq   #0,d4
        move.b  (a1,d0.w),d4
        lea     kind_menus,a1
        move.w  d4,d0
        mulu.w  #KIND_MENU,d0
        add.l   d0,a1
        move.l  a1,a0
        move.w  d4,d0
        subq.w  #1,d0
        lsl.w   #2,d0
        lea     kind_titles,a1
        move.l  (a1,d0.w),(a0)+                 ; its title
        moveq   #0,d1
        moveq   #0,d2                           ; (how many in it)
.app:   cmp.w   d3,d1
        bhs.s   .kinded
        lea     apps_kinds,a1
        cmp.b   (a1,d1.w),d4
        bne.s   .other
        bsr     app_item                        ; app D1 at A0
        addq.w  #1,d2
.other: addq.w  #1,d1
        bra.s   .app
.kinded:
        move.w  #-1,(a0)
        tst.w   d2
        beq.s   .nokind
        cmp.w   #KIND_BASIC,d4                  ; (Basic's and the demos: after a line)
        bne.s   .sub
        cmp.l   #apps_items,a2
        beq.s   .sub
        clr.w   (a2)+
        clr.l   (a2)+
.sub:   move.w  #MENU_SUB,(a2)+
        lea     kind_menus,a1
        move.w  d4,d0
        mulu.w  #KIND_MENU,d0
        add.l   d0,a1
        move.l  a1,(a2)+
.nokind:
        addq.w  #1,kind_at
        cmp.w   #KINDS_ALL,kind_at
        blo     .kind
        moveq   #0,d1                           ; those of no kind: after them, a line between
        moveq   #0,d2
.loose: cmp.w   d3,d1
        bhs.s   .end
        lea     apps_kinds,a1
        tst.b   (a1,d1.w)
        bne.s   .nextloose
        tst.w   d2
        bne.s   .item
        cmp.l   #apps_items,a2                  ; (a line, if there are submenus above)
        beq.s   .item
        clr.w   (a2)+
        clr.l   (a2)+
.item:  move.l  a2,a0
        bsr     app_item
        move.l  a0,a2
        addq.w  #1,d2
.nextloose:
        addq.w  #1,d1
        bra.s   .loose
.end:   move.w  #-1,(a2)
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The files in the folder A3 (from the drive's top, ending with /) whose extension is A2's listed,
; of kind D5 (−1: as each one's header says); D3 the apps listed so far, on
scan_apps:
        movem.l d0/d4/a0,-(sp)
        moveq   #0,d4                           ; the entry
.entry: move.l  a3,HOST+HOST_ARG0
        move.l  d4,HOST+HOST_ARG1
        move.l  #types_info,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        addq.l  #1,d4
        cmp.l   #-1,types_info                  ; a folder: not an app
        beq.s   .entry
        lea     types_info+8,a0
        move.l  a2,a1
        bsr     has_ext
        bne.s   .entry
        sub.l   a4,a4                           ; (its name from its file's)
        bsr     add_app
        bra.s   .entry
.done:  movem.l (sp)+,d0/d4/a0
        rts

; The file A0 in the folder A3 (from the drive's top, ending with /) listed as app D3, named A4
; (0: its file's name without its extension, with a capital), of kind D5 (−1: its header's);
; D3 one more
add_app:
        movem.l d0-d2/a0-a2,-(sp)
        cmp.w   #APPS_MAX,d3
        bhs     .done
        move.l  a0,a2
        move.w  d3,d0                           ; its file …
        mulu.w  #32,d0
        lea     apps_files,a1
        add.l   d0,a1
        moveq   #30,d1
.file:  move.b  (a0)+,(a1)+
        dbeq    d1,.file
        clr.b   (a1)
        move.w  d3,d0                           ; … its folder …
        mulu.w  #64,d0
        lea     apps_dirs,a1
        add.l   d0,a1
        move.l  a3,a0
        moveq   #62,d1
.dir:   move.b  (a0)+,(a1)+
        dbeq    d1,.dir
        clr.b   (a1)
        move.w  d3,d0                           ; … and its name
        mulu.w  #32,d0
        lea     apps_names,a1
        add.l   d0,a1
        move.l  a1,d2
        move.l  a4,a0
        cmp.l   #0,a0
        bne.s   .given
        move.l  a2,a0
.given: moveq   #26,d1
.name:  move.b  (a0)+,(a1)+
        dbeq    d1,.name
        clr.b   (a1)
        cmp.l   #0,a4
        bne.s   .named
        move.l  d2,a1                           ; (from its file: without what is after its last .)
        sub.l   a0,a0
.dot:   move.b  (a1)+,d1
        beq.s   .cut
        cmp.b   #'.',d1
        bne.s   .dot
        lea     -1(a1),a0
        bra.s   .dot
.cut:   cmp.l   #0,a0
        beq.s   .capital
        clr.b   (a0)
.capital:
        move.l  d2,a1
        move.b  (a1),d1
        cmp.b   #'a',d1
        blo.s   .named
        cmp.b   #'z',d1
        bhi.s   .named
        sub.b   #32,(a1)
.named: move.l  d5,d0                           ; its kind
        bpl.s   .kind
        lea     app_found,a1                    ; (its header's: from its path)
        move.b  #'/',(a1)+
        move.l  a3,a0
        bsr     copy_str
        move.l  a2,a0
        bsr     copy_str
        lea     app_found,a0
        bsr     app_kind
        move.l  d2,a1                           ; its title, if its file has it
        jsr     app_title                       ; (far: app_names.s)
.kind:  lea     apps_kinds,a1
        move.b  d0,(a1,d3.w)
        addq.w  #1,d3
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; /examples/demos.txt's programs listed, of the kind Demos: a line each, "Name=/its/path.n68"
; (or only the path: its file's name), # a note; after a line "[Games]", or another kind's title, those
; of that kind; D3 the apps listed so far, on
read_demos:
        movem.l d0-d2/d5/a0-a4,-(sp)
        lea     txt_demos_file,a0
        lea     demos_buf,a1
        move.l  #DEMOS_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .done
        lea     demos_buf,a2
        clr.b   (a2,d0.l)
        moveq   #KIND_DEMOS,d5
.line:  tst.b   (a2)                            ; A2: a line's start
        beq     .done
        move.l  a2,a0                           ; its end: a 0 there
.end:   move.b  (a0),d0
        beq.s   .ended
        cmp.b   #10,d0
        beq.s   .ended
        cmp.b   #13,d0
        beq.s   .ended
        addq.l  #1,a0
        bra.s   .end
.ended: move.b  (a0),d1
        clr.b   (a0)+
        tst.b   d1
        bne.s   .next
        subq.l  #1,a0                           ; (the text's end: stays there)
.next:  move.l  a0,-(sp)                        ; (the next line's start)
        cmp.b   #'#',(a2)
        beq     .skip
        cmp.b   #'[',(a2)
        bne.s   .program
        bsr     demos_kind                      ; → D5
        bra     .skip
.program:
        sub.l   a4,a4                           ; Name= before the path?
        move.l  a2,a0
.eq:    move.b  (a0)+,d0
        beq.s   .path
        cmp.b   #'=',d0
        bne.s   .eq
        clr.b   -1(a0)
        move.l  a2,a4
        move.l  a0,a2
.path:  cmp.b   #' ',(a2)                       ; (spaces before it)
        bne.s   .slash
        addq.l  #1,a2
        bra.s   .path
.slash: cmp.b   #'/',(a2)
        bne.s   .split
        addq.l  #1,a2
.split: tst.b   (a2)                            ; its folder (to its last /) and its file
        beq.s   .skip
        lea     app_dir,a1
        move.l  a2,a0
        move.l  a1,a3                           ; (after the last / copied)
.cp:    move.b  (a0)+,d0
        move.b  d0,(a1)+
        beq.s   .cut
        cmp.b   #'/',d0
        bne.s   .cp
        move.l  a1,a3
        move.l  a0,a2
        bra.s   .cp
.cut:   clr.b   (a3)
        lea     app_dir,a3
        move.l  a2,a0
        bsr     add_app
.skip:  move.l  (sp)+,a2
        bra     .line
.done:  movem.l (sp)+,d0-d2/d5/a0-a4
        rts

; A2 "[a kind's title]" → D5 its kind (one that is none: Demos)
demos_kind:
        movem.l d0/a0-a3,-(sp)
        lea     kind_titles,a3
        moveq   #1,d5
.kind:  move.l  (a3)+,a0
        lea     1(a2),a1
.char:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   (a1)+,d0
        beq.s   .char
.next:  addq.w  #1,d5
        cmp.w   #KINDS_ALL,d5
        bls.s   .kind
        moveq   #KIND_DEMOS,d5
        bra.s   .done
.end:   cmp.b   #']',(a1)
        bne.s   .next
.done:  movem.l (sp)+,d0/a0-a3
        rts

; App D1 of the Apps menu as an item at A0 (A0 after it)
app_item:
        move.l  d0,-(sp)
        move.w  d1,d0
        add.w   #ACT_APP0,d0
        move.w  d0,(a0)+
        move.w  d1,d0
        mulu.w  #32,d0
        add.l   #apps_names,d0
        move.l  d0,(a0)+
        move.l  (sp)+,d0
        rts

; → D0: the kind of the app A0 (its path from the drive's top, with /), APPF_KIND's 1–8, 0 none
app_kind:
        movem.l d1-d4/a0-a1,-(sp)
        moveq   #0,d3
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d4
        move.l  d4,d1
        lea     app_peek,a0
        moveq   #28+APP_FLAGS+4,d2              ; its header, and the app's
        rom     ROM_READ
        cmp.l   d2,d0
        bne.s   .close
        cmp.w   #$601A,app_peek
        bne.s   .close
        cmp.l   #"NAPP",app_peek+28
        bne.s   .close
        move.l  app_peek+28+APP_FLAGS,d3
        lsr.l   #8,d3
        and.l   #15,d3
        cmp.l   #KINDS,d3
        bls.s   .close
        moveq   #0,d3
.close: move.l  d4,d1
        rom     ROM_CLOSE
.done:  move.l  d3,d0
        movem.l (sp)+,d1-d4/a0-a1
        rts

; The app D0 of the Apps menu: an app's window in front, if it is open, or opened; a program run
open_listed_app:
        movem.l d0-d1/a0-a1/a3,-(sp)
        lea     run_path,a1                     ; its folder and its file
        move.w  d0,d1
        mulu.w  #64,d1
        lea     apps_dirs,a0
        add.l   d1,a0
        bsr     copy_str
        mulu.w  #32,d0
        lea     apps_files,a0
        add.l   d0,a0
        bsr     copy_str
        lea     run_path,a0
        lea     ext_app,a1
        bsr     has_ext
        beq.s   .app
        jsr     open_path                       ; (not an app: as a double-click opens it)
        bra.s   .done
.app:   lea     run_path,a0
        bsr     find_app                        ; → D0
        bmi.s   .open
        bsr     to_front
        bra.s   .done
.open:  lea     run_path,a0
        bsr     open_app
.done:  movem.l (sp)+,d0-d1/a0-a1/a3
        rts

; NovaOS switched on to open an app (the host's start-up program is an .app, as the editor runs one):
; it opened, unless it is open already
boot_app:
        movem.l d0/a0-a1/a3,-(sp)
        tst.l   entry_kind                      ; (only when switched on, not after a program)
        bne.s   .done
        move.l  #run_path,HOST+HOST_ARG0
        move.l  #PATH_MAX,HOST+HOST_ARG1
        move.l  #HOST_BOOTPATH,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .done
        lea     run_path,a0
        cmp.b   #'/',(a0)
        bne.s   .path
        addq.l  #1,a0
.path:  lea     ext_app,a1
        bsr     has_ext
        bne.s   .done
        move.l  a0,-(sp)
        bsr     find_app
        move.l  (sp)+,a0
        tst.l   d0
        bpl.s   .done
        bsr     open_app
.done:  movem.l (sp)+,d0/a0-a1/a3
        rts

; The host asks for an app to be opened again (HOST_APPRELOAD: the editor's Run, the app rebuilt).
; Open: told that NovaOS makes way (EV_LEAVE: what must be saved, saved), what it keeps (APP_KEEP)
; and where its window is kept, its windows closed without asking; then it is loaded again, from
; its file as it is now, in the same place, and opened as NovaOS starting again opens it (EV_OPEN,
; D1 = 1, what it kept given back). Not open: opened
check_reload:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  #reload_path,HOST+HOST_ARG0
        move.l  #PATH_MAX,HOST+HOST_ARG1
        move.l  #HOST_APPRELOAD,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble     .done
        lea     reload_path,a0                  ; (from the drive's top, no / first)
        cmp.b   #'/',(a0)
        bne.s   .path
        addq.l  #1,a0
.path:  move.l  a0,a2
        clr.w   reload_place
        clr.w   reload_keep
        bsr     find_app                        ; → D0 its window (A3), or −1
        tst.l   d0
        bmi.s   .open
        move.l  d0,d4
        moveq   #EV_LEAVE,d0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        bsr     app_event
        move.l  W_APP(a3),a0                    ; what it keeps
        move.l  APP_KEEP(a0),a0
        cmp.l   #0,a0
        beq.s   .place
        lea     keep_tmp,a1
        moveq   #APP_KEEPSIZE/4-1,d0
.keep:  move.l  (a0)+,(a1)+
        dbf     d0,.keep
        move.w  #1,reload_keep
.place: move.w  W_X(a3),reload_x                ; where it is
        move.w  W_Y(a3),reload_y
        move.w  W_W(a3),reload_w
        move.w  W_H(a3),reload_h
        move.w  #1,reload_place
        move.w  #1,app_told                     ; closed without asking (its other windows too)
        move.l  d4,d0
        bsr     close_window
.open:  move.l  a2,a0
        bsr     open_app
        clr.w   reload_place
        clr.w   reload_keep
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; Opens the app A0 (from the drive's top) in a window of its own: in the middle of the screen, or,
; one that is sized, cascaded as folders are → app_opened = its number, or −1
open_app:
        movem.l d0-d2/a0-a3,-(sp)
        move.w  #-1,app_opened
        move.l  a0,a2
        moveq   #KIND_APP,d1
        bsr     new_window                      ; (its path A2)
        bmi     .nowindow
        clr.w   open_why
        bsr     load_app
        bne     .cannot
        bsr     app_flags                       ; sized: cascaded, within the screen
        btst    #0,d0
        beq.s   .middle
        move.w  zcount,d1
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #64,d1
        move.w  d1,W_X(a3)
        mulu.w  #22,d2
        add.w   #MENU_H+30,d2
        move.w  d2,W_Y(a3)
        bsr     fit_window                      ; (as wide as the screen at most)
        move.w  scr_w,d1                        ; too wide where it would be: moved left, its size kept
        sub.w   W_W(a3),d1
        cmp.w   W_X(a3),d1
        bge.s   .fitw
        move.w  d1,W_X(a3)
.fitw:  bsr     usable_bottom
        sub.w   W_Y(a3),d0
        cmp.w   W_H(a3),d0
        bge.s   .placed
        move.w  d0,W_H(a3)
        bra.s   .placed
.middle:
        move.w  scr_w,d1
        sub.w   W_W(a3),d1
        asr.w   #1,d1
        move.w  d1,W_X(a3)
        move.w  scr_h,d1
        sub.w   W_H(a3),d1
        asr.w   #1,d1
        add.w   #MENU_H/2,d1
        move.w  d1,W_Y(a3)
        bsr     usable_bottom                   ; (above the Dock, unless it hides, as far as it goes)
        sub.w   W_H(a3),d0
        cmp.w   W_Y(a3),d0
        bge.s   .placed
        cmp.w   #MENU_H,d0
        bge.s   .up
        moveq   #MENU_H,d0
.up:    move.w  d0,W_Y(a3)
.placed:
        tst.w   reload_place                    ; opened again (the host's reload): where it was, its size
        beq.s   .where                          ; too if it is sized
        move.w  reload_x,W_X(a3)
        move.w  reload_y,W_Y(a3)
        bsr     app_flags
        btst    #0,d0
        beq.s   .where
        move.w  reload_w,W_W(a3)
        move.w  reload_h,W_H(a3)
        bsr     fit_window
.where: bsr     my_number
        move.l  d7,d0                           ; (its number, for push_front)
        move.w  d0,app_opened
        move.w  #1,W_FLAGS(a3)
        move.l  a3,unopened                     ; (in front, drawn without its app: EV_OPEN first)
        bsr     push_front
        clr.l   unopened
        moveq   #0,d1
        tst.w   reload_keep                     ; opened again: given back what it kept, as when NovaOS
        beq.s   .fresh                          ; starts again with it (D1 = 1)
        bsr     put_keep
        moveq   #1,d1
.fresh: moveq   #EV_OPEN,d0
        move.l  #nos_info,d2                    ; (NovaOS's information)
        moveq   #0,d3
        bsr     app_event
        btst    #10,d0                          ; (another size asked for: APP_RESIZE)
        beq.s   .sized
        bsr     app_resize
.sized: move.l  a3,a0
        bsr     render_window
        st      dirty
        bra.s   .done
.nowindow:
        move.w  #2,open_why
.cannot:
        move.w  open_why,d0                     ; no room in memory (1) or no window left (2): said in a
        beq.s   .beep                           ; box, when the main loop comes to it (cannot.s)
        jsr     cannot_note
        bra.s   .done
.beep:  bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a3
        rts

; Window A3's app (W_PATH) loaded into a room of its own, as large as it takes → Z set if it is
; there; the window its size then: its contents and its frame
load_app:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     first_window
        clr.l   W_APPLEN(a3)                    ; (a room it had before: free, its blocks too)
        bsr     blk_free_all
        lea     app_path,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
        bsr     copy_str
        bsr     app_needs                       ; → D1
        bmi.s   .no
        bsr     app_room                        ; → A1
        bmi.s   .noroom
        move.l  a1,W_APP(a3)
        lea     app_path,a0
        rom     ROM_LOADAT
        tst.l   d0
        bmi.s   .no
        move.l  W_APP(a3),a0
        cmp.l   #"NAPP",APP_MAGIC(a0)
        bne.s   .no
        move.l  #app_path,HOST+HOST_ARG0        ; where it is, told to the host (the editor's debugger)
        move.l  a0,HOST+HOST_ARG1
        move.l  #HOST_APPLOADED,HOST+HOST_CMD
        move.l  d1,W_APPLEN(a3)
        move.w  APP_W(a0),d0
        addq.w  #2,d0
        move.w  d0,W_W(a3)
        move.w  APP_H(a0),d0
        add.w   #TITLE_H+1,d0
        move.w  d0,W_H(a3)
        cmp.w   d0,d0
        bra.s   .done
.noroom:
        move.w  #1,open_why                     ; (no room for it in the memory: open_app says so)
.no:    clr.l   W_APPLEN(a3)
        moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The program app_path → D1 = the room it needs: its text, data and BSS, its relocations read
; after them (less than its file), and the memory it asks for (APP_MEMORY) (N set if it is not
; a program)
app_needs:
        movem.l d0/d2-d4/a0,-(sp)
        lea     app_path,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d4                           ; the handle
        move.l  d4,d1
        lea     app_peek,a0
        moveq   #48,d2                          ; (its header, and an app's)
        rom     ROM_READ
        move.l  d4,d1
        moveq   #0,d2
        moveq   #SEEK_END,d3
        rom     ROM_SEEK                        ; → its length
        move.l  d0,d2
        move.l  d4,d1
        rom     ROM_CLOSE
        moveq   #-1,d1
        cmp.w   #$601A,app_peek
        bne.s   .done
        tst.l   d2
        bmi.s   .done
        move.l  app_peek+2,d1                   ; text, data, BSS
        add.l   app_peek+6,d1
        add.l   app_peek+10,d1
        add.l   d2,d1                           ; and the file
        cmp.l   #"NAPP",app_peek+28             ; an app: the memory it asks for after them
        bne.s   .round
        move.l  app_peek+28+APP_MEMORY,d2
        cmp.l   app_pool,d2
        bls.s   .add
        move.l  app_pool,d2                     ; (more than there is: it cannot be opened)
.add:   add.l   d2,d1
.round:
        add.l   #31,d1
        and.b   #$F0,d1
.done:  movem.l (sp)+,d0/d2-d4/a0
        tst.l   d1
        rts

; → A1 = a room of D1 bytes among the apps' (app_pool) where nothing else is (window A3's own room
; not counted) (N set if there is none): the lowest there is
app_room:
        movem.l d0/d2-d4,-(sp)
        move.l  app_mem,a1
.try:   move.l  a1,d2                           ; its end
        add.l   d1,d2
        move.l  app_mem,d3
        add.l   app_pool,d3
        cmp.l   d3,d2
        bhi.s   .none
        bsr     pool_taken                      ; on another's: after it
        beq.s   .found
        add.l   #15,d4
        and.b   #$F0,d4
        move.l  d4,a1
        bra.s   .try
.found: moveq   #0,d0                           ; (N clear)
        bra.s   .done
.none:  moveq   #-1,d0                          ; (N set)
.done:  movem.l (sp)+,d0/d2-d4                  ; (the flags kept)
        rts

; → A1 = a block of D1 bytes (on 16) among the apps' where nothing else is (N set if there is none):
; the highest there is, so that the apps' rooms below keep together
pool_top:
        movem.l d0/d2-d4,-(sp)
        move.l  app_mem,d2                      ; its end
        add.l   app_pool,d2
        and.b   #$F0,d2
.try:   move.l  d2,a1
        sub.l   d1,a1
        cmp.l   app_mem,a1
        blt.s   .none
        bsr     pool_taken                      ; on another's: under it
        beq.s   .found
        move.l  d3,d2
        and.b   #$F0,d2
        bra.s   .try
.found: moveq   #0,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d0/d2-d4
        rts

; → D0 = the most there is in one block among the apps' (on 16)
pool_most:
        movem.l d1-d6/a1,-(sp)
        moveq   #0,d0
        moveq   #-1,d6                          ; from the pool's start, then from each one's end
        move.l  app_mem,a1
.from:  move.l  a1,d2                           ; (in one: no gap there)
        add.l   #16,d2
        bsr     pool_taken
        bne.s   .next
        move.l  app_mem,d2                      ; up to the nearest above it, or the pool's end
        add.l   app_pool,d2
        and.b   #$F0,d2
        moveq   #0,d5
.near:  bsr     occupant
        beq.s   .far
        cmp.l   a1,d3
        blo.s   .far
        cmp.l   d2,d3
        bhs.s   .far
        move.l  d3,d2
.far:   addq.w  #1,d5
        move.w  blk_count,d4
        add.w   #MAX_WIN,d4
        cmp.w   d4,d5
        blo.s   .near
        sub.l   a1,d2
        cmp.l   d0,d2
        ble.s   .next
        move.l  d2,d0
.next:  addq.w  #1,d6
        move.w  blk_count,d4
        add.w   #MAX_WIN,d4
        cmp.w   d4,d6
        bhs.s   .done
        move.w  d6,d5
        bsr     occupant
        beq.s   .next
        add.l   #15,d4
        and.b   #$F0,d4
        move.l  d4,a1
        bra.s   .from
.done:  and.b   #$F0,d0
        movem.l (sp)+,d1-d6/a1
        rts

; Is anything in A1 … D2 (not included) among the apps'? → Z clear if so: D3 its start, D4 its end
pool_taken:
        move.l  d5,-(sp)
        moveq   #0,d5
.each:  bsr.s   occupant
        beq.s   .next
        cmp.l   a1,d4                           ; its end after the start …
        bls.s   .next
        cmp.l   d2,d3                           ; … its start before the end: on it
        bhs.s   .next
        move.l  (sp)+,d5
        tst.l   d4                              ; (Z clear: never 0)
        rts
.next:  addq.w  #1,d5
        move.w  blk_count,d3
        add.w   #MAX_WIN,d3
        cmp.w   d3,d5
        blo.s   .each
        move.l  (sp)+,d5
        moveq   #0,d4                           ; (Z set)
        rts

; What is among the apps': D5 = 0 … MAX_WIN−1 window D5's app's room (window A3's not), then the
; blocks MemAlloc gave → D3 its start, D4 its end, Z set if it is nothing
occupant:
        move.l  a0,-(sp)
        cmp.w   #MAX_WIN,d5
        bhs.s   .block
        move.w  d5,d3
        mulu.w  #W_SIZE,d3
        lea     wins,a0
        add.l   d3,a0
        tst.w   W_FLAGS(a0)
        beq.s   .none
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .none
        tst.w   W_SUB(a0)                       ; (its first window's: the room)
        bne.s   .none
        cmp.l   a0,a3
        beq.s   .none
        move.l  W_APP(a0),d3
        move.l  W_APPLEN(a0),d4
        beq.s   .out                            ; (Z set)
        add.l   d3,d4                           ; (Z clear: never 0)
.out:   move.l  (sp)+,a0                        ; (the flags kept)
        rts
.block: move.w  d5,d3
        sub.w   #MAX_WIN,d3
        cmp.w   blk_count,d3
        bhs.s   .none
        mulu.w  #BLK_SIZE,d3
        lea     blks,a0
        add.l   d3,a0
        move.l  BLK_ADDR(a0),d3
        move.l  BLK_LEN(a0),d4
        add.l   d3,d4
        bra.s   .out
.none:  moveq   #0,d4
        bra.s   .out

; MemAlloc and MemFree for the apps (MemHook): D0 = 0 a block of D1 bytes (−1: → D0 the most there
; is in one) among the apps' memory, D2 bit 0 cleared → D0 its address or 0; D0 = 1 block A0 freed
; → D0 = 0 or −1. An app's blocks are its window's, freed when the window closes
nos_mem:
        movem.l d1-d7/a0-a6,-(sp)
        sub.l   a3,a3                           ; (every app's room taken, the caller's too)
        tst.l   d0
        bne.s   .free
        cmp.l   #-1,d1
        bne.s   .size
        bsr     pool_most
        bra     .out
.size:  add.l   #15,d1
        and.b   #$F0,d1
        tst.l   d1
        bne.s   .some
        moveq   #16,d1
.some:  cmp.w   #MAX_BLK,blk_count
        bhs.s   .no
        bsr     pool_top                        ; → A1
        bmi.s   .no
        move.w  blk_count,d0                    ; its window's
        mulu.w  #BLK_SIZE,d0
        lea     blks,a0
        add.l   d0,a0
        move.l  a1,BLK_ADDR(a0)
        move.l  d1,BLK_LEN(a0)
        move.l  calling,BLK_OWNER(a0)
        addq.w  #1,blk_count
        btst    #0,d2
        beq.s   .given
        move.l  a1,a0                           ; cleared
        move.l  d1,d0
        lsr.l   #4,d0
        bra.s   .ct
.clear: clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
.ct:    subq.l  #1,d0
        bpl.s   .clear
.given: move.l  a1,d0
        bra.s   .out
.no:    moveq   #0,d0
        bra.s   .out
.free:  lea     blks,a1
        move.w  blk_count,d1
        bra.s   .next
.find:  cmp.l   BLK_ADDR(a1),a0
        beq.s   .found
        lea     BLK_SIZE(a1),a1
.next:  dbf     d1,.find
        moveq   #-1,d0
        bra.s   .out
.found: bsr.s   blk_drop
        moveq   #0,d0
.out:   movem.l (sp)+,d1-d7/a0-a6
        rts

; The block at A1 in blks out of it: the last in its place
blk_drop:
        movem.l d0/a0,-(sp)
        subq.w  #1,blk_count
        move.w  blk_count,d0
        mulu.w  #BLK_SIZE,d0
        lea     blks,a0
        add.l   d0,a0
        move.l  BLK_ADDR(a0),BLK_ADDR(a1)
        move.l  BLK_LEN(a0),BLK_LEN(a1)
        move.l  BLK_OWNER(a0),BLK_OWNER(a1)
        movem.l (sp)+,d0/a0
        rts

; → D0: the bytes in window A3's blocks (MemAlloc)
blk_bytes:
        movem.l d1/a1,-(sp)
        moveq   #0,d0
        lea     blks,a1
        move.w  blk_count,d1
        bra.s   .next
.each:  cmp.l   BLK_OWNER(a1),a3
        bne.s   .other
        add.l   BLK_LEN(a1),d0
.other: lea     BLK_SIZE(a1),a1
.next:  dbf     d1,.each
        movem.l (sp)+,d1/a1
        rts

; Window A3's blocks (MemAlloc) freed: its app's gone
blk_free_all:
        movem.l d0/a1,-(sp)
        lea     blks,a1
        moveq   #0,d0
.each:  cmp.w   blk_count,d0
        bhs.s   .done
        cmp.l   BLK_OWNER(a1),a3
        bne.s   .next
        bsr.s   blk_drop                        ; (the last now here: looked at again)
        bra.s   .each
.next:  addq.w  #1,d0
        lea     BLK_SIZE(a1),a1
        bra.s   .each
.done:  movem.l (sp)+,d0/a1
        rts

; Window A3's app called: D0 = what happened (EV_…), D1, D2, D3 its values → D0 = its answer
; (APP_…), app_a0 its A0. What it draws, it draws on its contents (the ROM's canvas: inside the
; window's frame, under its title bar), 0, 0 their top left
app_event:
        movem.l d1-d7/a0-a6,-(sp)
        bsr     app_canvas
        move.l  d0,d4
        bsr     beam_clock                      ; (the time it takes: its window's)
        move.l  d0,-(sp)
        move.l  d4,d0
        moveq   #0,d4                           ; D4: the window's number in its app (0 its first)
        move.w  W_SUB(a3),d4
        move.l  W_APP(a3),a0
        move.l  APP_EVENT(a0),a1
        move.l  calling,-(sp)
        move.l  W_MAIN(a3),calling              ; (its alerts and memory are its app's)
        jsr     (a1)
        move.l  (sp)+,calling
        move.l  a0,app_a0
        move.l  a1,app_a1
        move.l  d0,d4
        bsr     beam_clock
        sub.l   (sp)+,d0
        move.l  40(sp),a3                       ; (its window: A3 as it was, saved above; the time
        move.l  W_MAIN(a3),a3                   ; its app's, in its first window)
        add.l   d0,W_CPU(a3)
        move.l  d4,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; The ROM's canvas: window A3's inside, under its title bar
app_canvas:
        movem.l d0-d3/a0,-(sp)
        move.l  W_BUF(a3),a0
        moveq   #0,d0
        move.w  W_W(a3),d0
        mulu.w  #TITLE_H,d0
        add.l   d0,a0
        addq.l  #1,a0
        moveq   #0,d1
        move.w  W_W(a3),d1
        move.l  d1,d2
        subq.l  #2,d2
        moveq   #0,d3
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d0-d3/a0
        rts

; An app's alert (ROM_ALERT, through AlertHook: A0 = the ROM's layout of it) in a window of its own,
; in the middle of the screen, its app's name its title. The app waits: NovaOS only follows the
; pointer and draws until it is answered (a click on a button, Return the default, Esc the last)
; → D0 = the button. Its app's canvas as it was after, the click the alert's.
nos_alert:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a0,a2                           ; the layout
        lea     txt_m_novaos,a1                 ; the title: the app's name (NovaOS's own: its)
        move.l  calling,d0
        beq.s   .titled
        move.l  d0,a3
        move.l  W_APP(a3),a1
        move.l  APP_TITLE(a1),a1
.titled:
        move.l  a1,alert_title
        clr.w   alert_pressed
        moveq   #ALERT_APP,d1
        move.w  AL_W(a2),d2
        addq.w  #2,d2
        move.w  AL_H(a2),d3
        add.w   #TITLE_H+1,d3
        bsr     new_alert                       ; (in front, any other alert closed)
        bsr     front
        bmi     .none
        bsr     win_ptr
        move.l  a0,a4                           ; its window
        bsr     render_window
        st      dirty
.drain: tst.l   INP+INP_KEY                     ; (keys pressed before it: not its answer)
        bne.s   .drain
        moveq   #1,d6                           ; the mouse's button: let go first
        moveq   #0,d7                           ; the answer
.loop:  rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     mouse_place
        jsr     power_poll                      ; (the power button: kept for the main loop)
.chars: tst.l   INP+INP_CHAR                    ; (typed: not the app's)
        bne.s   .chars
.key:   move.l  INP+INP_KEY,d0
        beq.s   .mouse
        bpl.s   .key                            ; (let go: no matter)
        and.l   #$FFFF,d0
        moveq   #1,d7
        cmp.w   #KEY_RETURN,d0
        beq     .answered
        cmp.w   #KEY_ENTER,d0
        beq     .answered
        move.w  AL_COUNT(a2),d7
        cmp.w   #KEY_ESC,d0
        beq     .answered
        moveq   #0,d7
        bra.s   .key
.mouse: move.w  mouse_x,d1                      ; the pointer in the alert's box
        sub.w   W_X(a4),d1
        subq.w  #1,d1
        move.w  mouse_y,d2
        sub.w   W_Y(a4),d2
        sub.w   #TITLE_H,d2
        btst    #0,INP+INP_MOUSE_BTN+1
        beq.s   .up
        tst.w   d6
        bne.s   .shown                          ; (held: the press was before)
        moveq   #1,d6
        tst.w   d2                              ; its close button, in the title bar: as Esc, the last
        bpl.s   .inbox
        cmp.w   #26,d1
        bhs.s   .inbox
        move.w  AL_COUNT(a2),d7
        bra     .answered
.inbox: rom     ROM_ALERTHIT
        move.w  d0,alert_pressed
        beq.s   .shown
        bsr.s   .redraw
        bra.s   .shown
.up:    tst.w   d6
        beq.s   .shown
        moveq   #0,d6
        tst.w   alert_pressed
        beq.s   .shown
        rom     ROM_ALERTHIT                    ; let go over it: its answer
        move.w  d0,d7
        cmp.w   alert_pressed,d0
        beq.s   .answered
        moveq   #0,d7
        clr.w   alert_pressed                   ; (elsewhere: not pressed after all)
        bsr.s   .redraw
.shown: tst.w   dirty
        beq.s   .still
        clr.w   dirty
        bsr     compose
.still: jsr     draw_pointer
        bra     .loop
.redraw:
        move.l  a4,a0
        bsr     render_window
        st      dirty
        rts
.answered:
        move.l  a3,-(sp)                        ; closed, the screen without it
        move.l  a4,a3
        bsr     win_num
        bsr     close_window
        move.l  (sp)+,a3
        clr.w   dirty
        bsr     compose
        jsr     draw_pointer
        jsr     let_go                          ; (the click was the alert's)
.none:  move.l  calling,d0                      ; the app's canvas as it was
        beq.s   .out
        move.l  d0,a3
        bsr     app_canvas
.out:   moveq   #0,d0
        move.w  d7,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; An app's own windows (ROM_APPWINDOW, ROM_APPWINCLOSE through AppWinHook), of the app being called:
; D0 = 0: its window D1 (1–15) opened, its contents D2 × D3, in the middle of its first, A0 its title
; (the app's text, read each time it is drawn; 0 its name), D4 = 1 the app's other windows wait while
; it is open (modal); in front if it is open. D0 = 1: its window D1 closed, without asking it (0: all
; of them, the app ends). → D0 = 0, or −1. Drawn or closed after the call (app_windows)
nos_appwin:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  calling,d5
        beq     .no
        move.l  d5,a1                           ; the app's first window
        move.l  d1,d6                           ; the number
        cmp.l   #15,d6
        bhi     .no
        tst.l   d0
        bne     .close
        tst.l   d6                              ; (0: the app's first, in front)
        bne.s   .own
        move.w  #1,W_FRESH(a1)
        moveq   #0,d0
        bra     .out
.own:   bsr     .find                           ; open already: in front, as it is asked now
        bne     .new
        move.l  a0,W_SUBTITLE(a3)
        cmp.w   #2,W_FRESH(a3)                  ; (not shown yet: it will be, new)
        beq     .sized
        move.w  #1,W_FRESH(a3)
        bra     .sized
.new:   move.l  a0,-(sp)
        lea     W_PATH(a1),a2
        move.l  d1,-(sp)
        moveq   #KIND_APP,d1
        bsr     new_window                      ; → D0, A3
        move.l  (sp)+,d1
        move.l  (sp)+,a0
        tst.l   d0
        bmi     .no
        move.l  d0,d7
        move.l  W_APP(a1),W_APP(a3)             ; its app's, in its app's room
        move.l  W_APPLEN(a1),W_APPLEN(a3)
        move.w  d6,W_SUB(a3)
        move.l  a1,W_MAIN(a3)
        move.l  a0,W_SUBTITLE(a3)
        clr.l   W_CPU(a3)
        clr.l   W_TSUM(a3)
        clr.w   W_MINI(a3)
        move.w  W_W(a1),d0                      ; in the middle of its app's first window
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   W_X(a1),d0
        move.w  d0,W_X(a3)
        move.w  W_H(a1),d0
        sub.w   d3,d0
        sub.w   #TITLE_H,d0
        asr.w   #1,d0
        add.w   W_Y(a1),d0
        cmp.w   #MENU_H,d0
        bge.s   .top
        moveq   #MENU_H,d0
.top:   move.w  d0,W_Y(a3)
        move.w  #1,W_FLAGS(a3)
        move.w  #2,W_FRESH(a3)                  ; (in front, drawn, after the call)
.sized: move.w  d4,W_MODAL(a3)
        move.w  d2,d0                           ; its size, on the screen
        swap    d0
        move.w  d3,d0
        move.l  d0,app_a1
        bsr     app_resize
        st      dirty
        moveq   #0,d0
        bra     .out
.close: tst.l   d6                              ; all of them: its first closed
        bne.s   .later
        move.w  #1,W_SHUT(a1)
        moveq   #0,d0
        bra     .out
.later: bsr     .find
        bne     .no
        move.w  #1,W_SHUT(a3)
        moveq   #0,d0
        bra     .out
.no:    moveq   #-1,d0
.out:   movem.l (sp)+,d1-d7/a0-a6
        rts
; The app A1's window D6 → A3, D7 its number (Z set), or Z clear if it has none
.find:  move.l  a0,-(sp)
        lea     wins,a3
        moveq   #0,d7
.each:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        cmp.l   W_MAIN(a3),a1
        bne.s   .next
        cmp.w   W_SUB(a3),d6
        bne.s   .next
        tst.w   W_SHUT(a3)
        bne.s   .next
        move.l  (sp)+,a0
        cmp.w   d0,d0                           ; (Z set)
        rts
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d7
        cmp.w   #MAX_WIN,d7
        blo.s   .each
        move.l  (sp)+,a0
        moveq   #1,d7                           ; (Z clear)
        rts

; The windows apps opened (W_FRESH 2: in front now, drawn; 1: open already, in front again, drawn
; as it is now) or closed (W_SHUT: closed now, the app not asked) as they were called
app_windows:
        movem.l d0-d1/a0/a3,-(sp)
        lea     wins,a3
        moveq   #0,d1
.each:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        tst.w   W_SHUT(a3)
        beq.s   .fresh
        clr.w   W_SHUT(a3)
        move.w  #1,app_told
        move.l  d1,d0
        bsr     close_window
        st      dirty
        bra.s   .next
.fresh: move.w  W_FRESH(a3),d0
        beq.s   .next
        clr.w   W_FRESH(a3)
        cmp.w   #2,d0
        bne.s   .front
        move.l  d1,d0                           ; new: in front of the others, drawn
        bsr     push_front
        bra.s   .next
.front: move.l  d1,d0                           ; open already: in front, drawn as it is now
        bsr     to_front
        move.l  a3,a0
        bsr     render_window
        st      dirty
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d1
        cmp.w   #MAX_WIN,d1
        blo.s   .each
        movem.l (sp)+,d0-d1/a0/a3
        rts

; The mouse's place on the screen → mouse_x, mouse_y (on it)
mouse_place:
        movem.l d0-d1/a0,-(sp)
        lea     INP,a0
        move.w  INP_MOUSE_X(a0),d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   scr_w,d0
        blt.s   .x1
        move.w  scr_w,d0
        subq.w  #1,d0
.x1:    move.w  INP_MOUSE_Y(a0),d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    cmp.w   scr_h,d1
        blt.s   .y1
        move.w  scr_h,d1
        subq.w  #1,d1
.y1:    move.w  d0,mouse_x
        move.w  d1,mouse_y
        movem.l (sp)+,d0-d1/a0
        rts

; Its answer D0 for window A3: the folders read again, a file opened, a program run, closed, or
; drawn again
app_answer:
        movem.l d0-d1/d7/a0,-(sp)
        move.l  app_a0,-(sp)                    ; (a menu's items, kept while it is drawn again)
        btst    #4,d0                           ; (files changed: the folders read again)
        beq.s   .same
        bsr     reload_folders
.same:  btst    #5,d0                           ; (a file opened as a double-click opens it)
        beq.s   .noopen
        bsr     app_open
.noopen:
        btst    #6,d0                           ; (a file opened as text)
        beq.s   .noedit
        bsr     app_edit
.noedit:
        btst    #8,d0                           ; (a window brought to the front)
        beq.s   .nofront
        bsr     app_front
.nofront:
        btst    #7,d0                           ; (a window closed, as its close button closes it)
        beq.s   .noquit
        bsr     app_quit
.noquit:
        btst    #10,d0                          ; (its window another size: drawn whole)
        beq.s   .nosize
        tst.w   W_FLAGS(a3)
        beq.s   .nosize
        bsr     app_resize
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bclr    #0,d0                           ; (no need to draw it again)
.nosize:
        btst    #3,d0
        beq.s   .norun
        bsr     app_run
        bra.s   .done
.norun: btst    #13,d0                          ; (its window off the screen, or there again)
        beq.s   .nohide
        bsr     app_hide
.nohide:
        btst    #14,d0
        beq.s   .noshow
        bsr     app_show
.noshow:
        btst    #1,d0
        beq.s   .open
        bsr     my_number
        move.l  d7,d0
        bsr     close_window
        bra.s   .done
.open:  btst    #12,d0                          ; (all its app's windows drawn again)
        beq.s   .one
        bsr     redraw_all
        bra.s   .done
.one:   btst    #0,d0
        beq.s   .done
        tst.w   W_FLAGS(a3)                     ; (its window still there)
        beq.s   .done
        bsr     redraw_app
        st      dirty
.done:  move.l  (sp)+,app_a0
        btst    #11,d0                          ; (a menu at the pointer, over what it drew: APP_POPUP)
        beq.s   .out
        tst.w   W_FLAGS(a3)
        beq.s   .out
        bsr     app_popup
.out:   movem.l (sp)+,d0-d1/d7/a0
        rts

; The menu an app asked for (APP_POPUP, app_a0 its items, as its menu's) opened at the pointer: an
; item chosen is given to it (EV_MENU)
app_popup:
        movem.l d0,-(sp)
        tst.w   menu_open                       ; (one open: shut first)
        bmi.s   .open
        moveq   #-1,d0
        bsr     open_menu
.open:  move.l  app_a0,ctx_items
        move.w  mouse_x,ctx_at_x
        move.w  mouse_y,ctx_at_y
        clr.w   ctx_flip
        clr.w   ctx_minw
        clr.w   ctx_held
        move.w  #1,ctx_app
        moveq   #MENUS,d0
        bsr     open_menu
        st      dirty
        movem.l (sp)+,d0
        rts

; App window A3 pressed with the right button, or a Ctrl+click, at D0, D1 (from the window's top
; left), D6 which: EV_PRESS with MOD_RIGHT; a menu it asks for (APP_POPUP) held as the button is
app_rpress:
        movem.l d0-d3,-(sp)
        moveq   #15,d3
        and.w   INP+INP_MODS,d3
        or.w    #MOD_RIGHT,d3
        subq.w  #1,d0                           ; in its contents
        sub.w   #TITLE_H,d1
        ext.l   d0
        ext.l   d1
        move.l  d1,d2
        move.l  d0,d1
        moveq   #EV_PRESS,d0
        bsr     app_event
        bsr     app_answer
        cmp.w   #MENUS,menu_open
        bne.s   .done
        tst.w   ctx_app
        beq.s   .done
        move.w  d6,ctx_held
        move.w  mouse_x,ctx_px
        move.w  mouse_y,ctx_py
.done:  movem.l (sp)+,d0-d3
        rts

; App window A3 off the screen and not in the Dock (APP_HIDE): the one behind it is in front
app_hide:
        movem.l d0/d7/a0,-(sp)
        tst.w   W_FLAGS(a3)
        beq.s   .done
        tst.w   W_MINI(a3)                      ; (in the Dock already, or hidden)
        bne.s   .done
        bsr     my_number
        move.l  d7,d0
        jsr     unlist
        move.w  #HIDDEN,W_MINI(a3)
        bsr     front                           ; the one now in front, drawn as such
        bmi.s   .drawn
        bsr     win_ptr
        bsr     render_window
.drawn: st      dirty
.done:  movem.l (sp)+,d0/d7/a0
        rts

; … and there again, in front (APP_SHOW)
app_show:
        movem.l d0/d7,-(sp)
        tst.w   W_FLAGS(a3)
        beq.s   .done
        cmp.w   #HIDDEN,W_MINI(a3)
        bne.s   .done
        clr.w   W_MINI(a3)
        bsr     my_number
        move.l  d7,d0
        bsr     push_front
.done:  movem.l (sp)+,d0/d7
        rts

; Each window of window A3's app drawn again (APP_REDRAWALL)
redraw_all:
        movem.l d0/a1/a3,-(sp)
        move.l  W_MAIN(a3),a1
        lea     wins,a3
        moveq   #MAX_WIN-1,d0
.each:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        cmp.l   W_MAIN(a3),a1
        bne.s   .next
        tst.w   W_FRESH(a3)                     ; (not drawn yet: it is, next)
        bne.s   .next
        bsr     redraw_app
.next:  lea     W_SIZE(a3),a3
        dbf     d0,.each
        st      dirty
        movem.l (sp)+,d0/a1/a3
        rts

; App window A3's contents the size it asked for (APP_RESIZE, app_a1: the width in its upper word,
; the height in its lower), as large as the screen has room for, its place moved so that all of it
; is on the screen; not drawn
app_resize:
        movem.l d0-d1,-(sp)
        move.l  app_a1,d0
        swap    d0
        addq.w  #2,d0                           ; its frame's width
        cmp.w   scr_w,d0
        ble.s   .fitw
        move.w  scr_w,d0
.fitw:  move.w  d0,W_W(a3)
        move.l  app_a1,d0
        add.w   #TITLE_H+1,d0                   ; its title bar, its edge
        bsr     usable_bottom_d1
        sub.w   #MENU_H,d1
        cmp.w   d1,d0
        ble.s   .fith
        move.w  d1,d0
.fith:  move.w  d0,W_H(a3)
        move.w  scr_w,d0                        ; on the screen: as far left …
        sub.w   W_W(a3),d0
        cmp.w   W_X(a3),d0
        bge.s   .fitx
        move.w  d0,W_X(a3)
.fitx:  bsr     usable_bottom_d1                ; … and up as it must
        sub.w   W_H(a3),d1
        cmp.w   W_Y(a3),d1
        bge.s   .fity
        cmp.w   #MENU_H,d1
        bge.s   .up
        moveq   #MENU_H,d1
.up:    move.w  d1,W_Y(a3)
.fity:  clr.w   W_ZOOMED(a3)
        movem.l (sp)+,d0-d1
        rts
usable_bottom_d1:
        move.l  d0,-(sp)
        bsr     usable_bottom
        move.w  d0,d1
        move.l  (sp)+,d0
        rts

; App window A3 drawn again as it asked (APP_REDRAW): its contents only, the frame and the title
; bar as they are, unless its title changed
redraw_app:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     window_title
        bsr     title_sum
        cmp.l   W_TSUM(a3),d0
        beq.s   .same
        move.l  a3,a0
        bsr     render_window
        bra.s   .done
.same:  bsr     blt_wait
        move.l  W_BUF(a3),a0
        move.w  W_W(a3),d0
        move.w  W_W(a3),d1
        move.w  W_H(a3),d2
        bsr     use_canvas
        bsr     render_app
        bsr     app_flags                       ; (one that is sized: its corner)
        btst    #0,d0
        beq.s   .done
        bsr     draw_grip
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The title A0 summed → D0 (whether it changed)
title_sum:
        move.l  a0,-(sp)
        moveq   #0,d0
.ch:    rol.l   #5,d0
        add.b   (a0),d0
        tst.b   (a0)+
        bne.s   .ch
        move.l  (sp)+,a0
        rts

; The program an app asked for (APP_RUN, app_a0 its path) run: a source built first and run, an
; app opened, a program started
app_run:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     app_named
        bsr     is_source
        bne.s   .program
        bsr     build_run
        bra.s   .done
.program:
        lea     ext_app,a1
        bsr     has_ext
        bne.s   .launch
        bsr     open_app
        bra.s   .done
.launch:
        bsr     launch
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Window app_a0 (its number) → D0, Z set if it is open
app_window:
        move.l  a0,-(sp)
        move.l  app_a0,d0
        cmp.l   #MAX_WIN,d0
        bhs.s   .no
        bsr     win_ptr
        tst.w   W_FLAGS(a0)
        beq.s   .no
        move.l  (sp)+,a0
        cmp.w   d0,d0
        rts
.no:    move.l  (sp)+,a0
        moveq   #1,d0                           ; (Z clear)
        rts

; The window an app named (APP_FRONT, app_a0 its number) brought to the front
app_front:
        movem.l d0/a0,-(sp)
        bsr     app_window
        bne.s   .done
        bsr     to_front
.done:  movem.l (sp)+,d0/a0
        rts

; The window an app named (APP_QUIT, app_a0 its number) closed as its close button closes it
app_quit:
        movem.l d0/a0,-(sp)
        bsr     app_window
        bne.s   .done
        bsr     ask_close
.done:  movem.l (sp)+,d0/a0
        rts

; The path an app named (app_a0) into run_path, from the drive's top (without its /) → A0, A1 its end
app_named:
        move.l  app_a0,a0
        cmp.b   #'/',(a0)
        bne.s   .copy
        addq.l  #1,a0
.copy:  lea     run_path,a1
        move.l  d0,-(sp)
        move.w  #PATH_ROOM-2,d0                 ; (no more than there is room for)
.byte:  move.b  (a0)+,(a1)+
        dbeq    d0,.byte
        beq.s   .end
        addq.l  #1,a1
.end:   clr.b   -(a1)
        move.l  (sp)+,d0
        lea     run_path,a0
        rts

; The file or folder an app named (APP_OPEN, app_a0) opened as a double-click opens it: a folder
; in a window of its own (the drive's top for "/")
app_open:
        movem.l d0-d3/a0-a3,-(sp)
        bsr     app_named
        tst.b   (a0)
        bne.s   .path
        jsr     open_window
        bra.s   .done
.path:  jsr     open_path
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; The file an app named (APP_EDIT, app_a0) opened as text, in the app for texts (with APP_LINE at
; line app_a1)
app_edit:
        movem.l d0-d3/a0-a3,-(sp)
        bsr     app_named
        moveq   #0,d3
        move.l  (sp),d1                         ; (the answer)
        btst    #9,d1
        beq.s   .open
        move.l  app_a1,d3
.open:  jsr     is_picture                      ; (a picture: in Paint)
        beq.s   .paint
        jsr     open_text
        bra.s   .done
.paint: lea     paint_path,a1
        moveq   #0,d3
        jsr     open_in_app
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts
