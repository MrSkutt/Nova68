; ════════════════════════════════════════════════════════════════════════
; Files: new folders, names, copies, and the Trash
; ════════════════════════════════════════════════════════════════════════

; Z set if window A3 shows the Trash
is_trash:
        movem.l a0-a1,-(sp)
        lea     W_PATH(a3),a0
        lea     txt_trash_dir,a1
        bsr     same_text
        movem.l (sp)+,a0-a1
        rts

; Window A3 → D0, its number
win_num:
        move.l  a3,d0
        sub.l   #wins,d0
        divu.w  #W_SIZE,d0
        and.l   #$FFFF,d0
        rts

; "/" and window A3's folder into A1, left at its end
win_dir:
        move.l  a0,-(sp)
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
        bsr     copy_str
        move.l  (sp)+,a0
        rts

; The text A0 into A1: A1 left at its end (its 0), A0 after it
copy_str:
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        subq.l  #1,a1
        rts

; Entry D0 of window A3 → A0, its name ("name", or "name/" for a folder)
entry_name:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.w  #ENTRY,d0
        move.l  W_ENT(a3),a0
        lea     8(a0,d0.l),a0
        move.l  (sp)+,d0
        rts

; The name A0 into A1 without a folder's /, A1 left at its end
put_name:
        move.l  a0,-(sp)
        bsr     copy_str
        cmp.b   #'/',-1(a1)
        bne.s   .done
        clr.b   -(a1)
.done:  move.l  (sp)+,a0
        rts

; Entry D0 of window A3: its path into src_buf, its name without a / into name_buf → D3 = 1 if a folder
entry_source:
        movem.l d0/a0-a1,-(sp)
        bsr     entry_name
        lea     src_buf,a1
        bsr     win_dir
        move.l  a0,-(sp)
        bsr     copy_str
        moveq   #0,d3
        cmp.b   #'/',-1(a1)
        bne.s   .file
        moveq   #1,d3
.file:  move.l  (sp)+,a0
        lea     name_buf,a1
        bsr     put_name
        movem.l (sp)+,d0/a0-a1
        rts

; The Trash's folder made, if it is not there yet
make_trash:
        move.l  #txt_trash_top,HOST+HOST_ARG0
        move.l  #HOST_MKDIR,HOST+HOST_CMD
        rts

; The Trash's window opened
open_trash:
        move.l  a0,-(sp)
        bsr     make_trash
        lea     txt_trash_dir,a0
        bsr     open_window
        move.l  (sp)+,a0
        rts

; Whether anything is in the Trash: its icon full or empty
check_trash:
        movem.l d0,-(sp)
        move.l  #txt_trash_dir,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        move.l  #info_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        sgt     d0
        and.w   #1,d0
        cmp.w   trash_full,d0
        beq.s   .same
        move.w  d0,trash_full
        bsr     render_dock
        st      dirty
.same:  movem.l (sp)+,d0
        rts

; The name A0 (without a /; D3 = 1 if a folder) tried in the folder dst_dir, then others until one
; is free. D1 = the host's command (HOST_RENAME or HOST_COPY, from src_buf; or HOST_MKDIR; after a copy or
; several the caller calls copy_done: its box away), D2 = how
; the names go on (0: "a.png", "a copy.png", "a copy 2.png" …; 1: "a", "a 2", "a 3" …; 2: as 0, from
; "a copy") → D0 = the host's result, op_name the name it got, dst_buf its path
try_names:
        movem.l d1-d7/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d6                           ; where its extension starts, if it has one
        tst.w   d3
        bne.s   .noext
        lea     1(a2),a0                        ; (a first . is not one)
.dot:   move.b  (a0)+,d0
        beq.s   .noext
        cmp.b   #'.',d0
        bne.s   .dot
        lea     -1(a0),a1
        move.l  a1,d6
        bra.s   .dot
.noext: moveq   #0,d7                           ; the try
        cmp.w   #2,d2
        bne.s   .try
        moveq   #1,d7
.try:   lea     op_name,a1
        move.l  a2,a0
.stem:  cmp.l   a0,d6
        beq.s   .stemmed
        move.b  (a0)+,(a1)+
        bne.s   .stem
        subq.l  #1,a1
.stemmed:
        tst.w   d7
        beq.s   .ext
        cmp.w   #1,d2
        beq.s   .number
        lea     txt_copy,a0
        bsr     copy_str
        cmp.w   #1,d7
        beq.s   .ext
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d7,d0
        bsr     put_number
        bra.s   .ext
.number:
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d7,d0
        addq.w  #1,d0
        bsr     put_number
.ext:   tst.l   d6
        beq.s   .named
        move.l  d6,a0
        bsr     copy_str
.named: clr.b   (a1)
        lea     dst_buf,a1                      ; its path: the folder, then the name
        lea     dst_dir,a0
        bsr     copy_str
        lea     op_name,a0
        bsr     copy_str
        lea     src_buf,a0
        cmp.w   #HOST_MKDIR,d1
        bne.s   .two
        lea     dst_buf,a0
.two:   cmp.l   #HOST_COPY,d1                   ; a copy: a step each frame, with its box if it takes a
        bne.s   .cmd                            ; while (copying.s)
        jsr     copy_run
        bra.s   .asked
.cmd:   move.l  a0,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  d1,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
.asked: cmp.l   #ERR_EXISTS,d0
        bne.s   .done
        addq.w  #1,d7
        cmp.w   #100,d7
        blo     .try
.done:  movem.l (sp)+,d1-d7/a0-a2
        rts

; Every folder window read again, each keeping its choice by name; one whose folder is gone closes
; Every folder window drawn again, as it is
render_folders:
        movem.l d0/a0,-(sp)
        moveq   #MAX_WIN-1,d0
.win:   bsr     win_ptr
        tst.w   W_FLAGS(a0)
        beq.s   .next
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .next
        bsr     render_window
.next:  dbf     d0,.win
        st      dirty
        movem.l (sp)+,d0/a0
        rts

reload_folders:
        movem.l d0-d2/a0-a3,-(sp)
        moveq   #0,d2
.win:   move.l  d2,d0
        bsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .next
        lea     sel_name,a1                     ; its choice's name
        clr.b   (a1)
        move.w  W_SEL(a3),d0
        bmi.s   .read
        bsr     entry_name
        bsr     copy_str
.read:  move.l  a3,a0
        bsr     load_folder
        bpl.s   .there
        move.l  d2,d0
        bsr     close_window
        bra.s   .next
.there: lea     sel_name,a0
        bsr     find_entry
        move.w  d0,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
.next:  addq.w  #1,d2
        cmp.w   #MAX_WIN,d2
        blo.s   .win
        bsr     check_trash
        st      dirty
        movem.l (sp)+,d0-d2/a0-a3
        rts

; The entry of window A3 named A0 (as listed: a folder with its /) → D0, or −1
find_entry:
        movem.l d1/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d1
.entry: cmp.w   W_COUNT(a3),d1
        bhs.s   .none
        move.l  d1,d0
        bsr     entry_name
        move.l  a2,a1
        bsr     same_text
        beq.s   .found
        addq.w  #1,d1
        bra.s   .entry
.none:  moveq   #-1,d1
.found: move.l  d1,d0
        movem.l (sp)+,d1/a0-a2
        rts

; In window A3, the entry named op_name (D3 = 1: a folder) chosen and shown
select_made:
        movem.l d0/a0-a1,-(sp)
        lea     op_name,a0
        lea     sel_name,a1
        bsr     copy_str
        tst.w   d3
        beq.s   .file
        move.b  #'/',(a1)+
        clr.b   (a1)
.file:  lea     sel_name,a0
        bsr     find_entry
        move.w  d0,W_SEL(a3)
        bsr     show_entry
        move.l  a3,a0
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0/a0-a1
        rts

; The folder window on the path A0 (from the drive's top) → A3, or 0 (Z set)
find_folder_win:
        movem.l d0/a1,-(sp)
        lea     wins,a3
        moveq   #MAX_WIN-1,d0
.win:   tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .next
        lea     W_PATH(a3),a1
        bsr     same_text
        beq.s   .found
.next:  lea     W_SIZE(a3),a3
        dbf     d0,.win
        sub.l   a3,a3
.found: cmp.l   #0,a3
        movem.l (sp)+,d0/a1
        rts

; After a move from src_buf to dst_buf (D3 = 1: a folder), the windows on it follow it
followed:
        movem.l a0-a1,-(sp)
        tst.w   d3
        beq.s   .file
        lea     dst_buf,a1                      ; a folder's path ends with /
.end:   tst.b   (a1)+
        bne.s   .end
        move.b  #'/',-1(a1)
        clr.b   (a1)
.file:  lea     src_buf+1,a0
        lea     dst_buf+1,a1
        bsr     move_paths
        movem.l (sp)+,a0-a1
        rts

; Windows on what moved follow it: a path that starts with the folder A0 (ending with /), or is the
; file A0, starts with A1 instead (paths from the drive's top); a folder window's way too
move_paths:
        movem.l d0-d3/a0-a4,-(sp)
        move.l  a0,a2
        move.l  a1,a4
        lea     wins,a3
        moveq   #MAX_WIN-1,d2
.win:   tst.w   W_FLAGS(a3)
        beq.s   .next
        lea     W_PATH(a3),a0
        bsr     move_path
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .next
        lea     W_HIST(a3),a0
        move.w  W_HN(a3),d3
        bra.s   .way
.each:  bsr     move_path
        lea     PATH_MAX(a0),a0
.way:   dbf     d3,.each
.next:  lea     W_SIZE(a3),a3
        dbf     d2,.win
        movem.l (sp)+,d0-d3/a0-a4
        rts

; The path A0 (PATH_MAX bytes): if it starts with the folder A2 (ending with /), or is the file A2,
; that part A4 instead
move_path:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  a2,a1
.cmp:   move.b  (a1)+,d0
        beq.s   .start
        cmp.b   (a0)+,d0
        beq.s   .cmp
        bra.s   .done
.start: cmp.b   #'/',-2(a1)                     ; a folder: anything in it
        beq.s   .moved
        tst.b   (a0)                            ; a file: only itself
        bne.s   .done
.moved: move.l  a0,d1                           ; the rest of its path
        lea     path_tmp,a1
        move.l  a4,a0
        bsr     copy_str
        move.l  d1,a0
        bsr     copy_str
        move.l  a1,d0
        sub.l   #path_tmp,d0
        cmp.l   #PATH_MAX-1,d0
        bhs.s   .done                           ; too long: left as it was
        lea     path_tmp,a0
        move.l  8(sp),a1                        ; (A0 as it was given)
        bsr     copy_str
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A new folder in window A3's, chosen, its name to be typed
new_folder:
        movem.l d0-d3/a0-a1,-(sp)
        lea     dst_dir,a1
        bsr     win_dir
        lea     txt_untitled,a0
        moveq   #HOST_MKDIR,d1
        moveq   #1,d2
        moveq   #1,d3
        bsr     try_names
        tst.l   d0
        bne.s   .cannot
        bsr     reload_folders
        bsr     select_made
        move.w  W_SEL(a3),d0
        bsr     start_edit
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; A new, empty file in window A3's ("untitled.txt", "untitled 2.txt" …), chosen, its name to be typed:
; any name, with any extension
new_file:
        movem.l d0-d3/d7/a0-a1,-(sp)
        moveq   #0,d7                           ; the try
.try:   lea     op_name,a1
        lea     txt_untitled_file,a0
        bsr     copy_str
        tst.w   d7
        beq.s   .ext
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d7,d0
        addq.w  #1,d0
        bsr     put_number
.ext:   lea     ext_dottxt,a0
        bsr     copy_str
        lea     dst_buf,a1                      ; its path: the folder, then the name
        bsr     win_dir
        lea     op_name,a0
        bsr     copy_str
        lea     dst_buf,a0                      ; a file of that name: the next
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .free
        move.l  d0,d1
        rom     ROM_CLOSE
        bra.s   .next
.free:  lea     dst_buf,a0                      ; made (a folder of that name, and it is not: the next)
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bpl.s   .made
.next:  addq.w  #1,d7
        cmp.w   #100,d7
        blo     .try
        bsr     beep                            ; (the drive takes none)
        bra.s   .done
.made:  move.l  d0,d1
        rom     ROM_CLOSE
        bsr     reload_folders
        moveq   #0,d3
        bsr     select_made
        move.w  W_SEL(a3),d0
        bsr     start_edit
.done:  movem.l (sp)+,d0-d3/d7/a0-a1
        rts

; A new, empty disk's image of the kind D0 (DISK_…: the host formats it, HOST_DISKNEW) in window A3's ("Empty
; Disk.img", "Empty Disk 2.img" …, ending as its kind does), chosen, its name to be typed: the ending, which says
; what it is, is kept if the name is typed without it. Insert Disk puts it in drive A
new_disk:
        movem.l d0-d3/d6-d7/a0-a2,-(sp)
        move.w  d0,d6                           ; its kind
        moveq   #0,d7                           ; the try
.try:   lea     op_name,a1
        lea     txt_nd_name,a0
        bsr     copy_str
        tst.w   d7
        beq.s   .ext
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d7,d0
        addq.w  #1,d0
        bsr     put_number
.ext:   lea     ext_nd_img,a0                   ; a PC's ends .img, an Atari ST's .st, an Amiga's .adf
        cmp.w   #DISK_ST720,d6
        blo.s   .ending
        lea     ext_nd_st,a0
        beq.s   .ending
        lea     ext_nd_adf,a0
.ending:
        move.l  a0,a2
        bsr     copy_str
        lea     dst_buf,a1                      ; its path: the folder, then the name
        bsr     win_dir
        lea     op_name,a0
        bsr     copy_str
        move.l  #dst_buf,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  d6,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_DISKNEW,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        beq.s   .made
        cmp.l   #ERR_EXISTS,d0                  ; (that name is taken: the next)
        bne.s   .cannot
        addq.w  #1,d7
        cmp.w   #100,d7
        blo     .try
.cannot:
        bsr     beep
        bra.s   .done
.made:  bsr     reload_folders
        moveq   #0,d3
        bsr     select_made
        move.w  W_SEL(a3),d0
        bsr     start_edit
        move.l  a2,edit_tail
        addq.w  #1,d6
        move.w  d6,edit_kind
.done:  movem.l (sp)+,d0-d3/d6-d7/a0-a2
        rts

; Window A3's chosen entry copied beside it ("… copy"), and the copy chosen
duplicate:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  W_SEL(a3),d0
        bmi.s   .cannot
        bsr     entry_source                    ; → src_buf, name_buf, D3
        lea     dst_dir,a1
        bsr     win_dir
        lea     name_buf,a0
        moveq   #HOST_COPY,d1
        moveq   #2,d2
        bsr     try_names
        move.w  cp_stop,d1                      ; (stopped: no beep)
        jsr     copy_done
        tst.l   d0
        bne.s   .failed
        bsr     reload_folders
        bsr     select_made
        bra.s   .done
.failed:
        tst.w   d1
        bne.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; Window A3's chosen program (.n68) packed beside it as "…-packed.n68" (HOST_PACK), and that chosen; a beep if it
; is not a program, or would not get smaller
pack_program:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  W_SEL(a3),d0
        bmi.s   .cannot
        bsr     entry_source                    ; → src_buf (its whole path), name_buf, D3
        lea     name_buf,a0
        lea     ext_n68,a1
        bsr     has_ext
        bne.s   .cannot
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #HOST_PACK,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .cannot
        move.w  W_SEL(a3),d0                    ; its name, with -packed before the .n68
        bsr     entry_name
        lea     op_name,a1
        bsr     copy_str
        subq.l  #4,a1
        lea     txt_packed,a0
        bsr     copy_str
        moveq   #0,d3
        bsr     reload_folders
        bsr     select_made
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; Cut, Copy or Paste (D0) of files in folder window A3. Cut and Copy keep its chosen file or folder in
; mind, to be moved or copied; Paste puts it into this folder: copied (as "… copy" if the name is
; taken), or moved, windows on it going with it, and then forgotten. A folder never into itself.
file_clip:
        movem.l d0-d3/d7/a0-a1,-(sp)
        cmp.w   #ACT_PASTE,d0
        beq.s   .paste
        cmp.w   #ACT_SELALL,d0                  ; Select All: every file in it
        bne.s   .clip
        tst.w   W_COUNT(a3)
        beq     .done
        clr.w   W_SEL(a3)
        moveq   #0,d0
        move.w  W_COUNT(a3),d1
        subq.w  #1,d1
        bsr     mark_range
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.clip:  move.w  d0,d2
        tst.w   W_SEL(a3)
        bmi     .cannot
        moveq   #-1,d0                          ; all those chosen
        lea     clip_list,a1
        bsr     gather
        moveq   #0,d0
        cmp.w   #ACT_CUT,d2
        bne.s   .kept
        moveq   #1,d0
.kept:  move.w  d0,fclip_move
        move.w  #1,fclip_has
        bsr     render_folders                  ; (those cut faded, those before no longer)
        bra     .done
.paste: tst.w   fclip_has
        beq     .cannot
        tst.w   fclip_move                      ; copied: counted first, for the box that tells how far
        bne.s   .planned
        lea     clip_list,a1
        jsr     copy_plan
.planned:
        moveq   #0,d7
.each:  cmp.w   clip_list,d7
        bhs     .pasted
        move.w  d7,d0
        lea     clip_list,a1
        bsr     take                            ; → src_buf, name_buf, D3
        addq.w  #1,d7
        lea     dst_dir,a1                      ; to this folder
        bsr     win_dir
        tst.w   d3                              ; a folder: not into itself
        beq.s   .notinside
        lea     src_buf,a0
        lea     dst_dir,a1
.prefix:
        move.b  (a0)+,d0
        beq     .inside
        cmp.b   (a1)+,d0
        beq.s   .prefix
.notinside:
        moveq   #HOST_COPY,d1
        moveq   #0,d2
        tst.w   fclip_move
        beq.s   .go
        lea     src_buf,a0                      ; moved where it is already: nothing
        lea     path_tmp,a1
        bsr     copy_str
        subq.l  #1,a1                           ; (a folder's / at the end: not where it is)
.cut:   cmp.l   #path_tmp,a1
        bls.s   .cutdone
        cmp.b   #'/',-1(a1)
        beq.s   .cutdone
        subq.l  #1,a1
        bra.s   .cut
.cutdone:
        clr.b   (a1)
        lea     path_tmp,a0
        lea     dst_dir,a1
        bsr     same_text
        beq     .each
        moveq   #HOST_RENAME,d1
.go:    lea     name_buf,a0
        bsr     try_names                       ; → D0
        tst.l   d0
        bne.s   .inside
        cmp.w   #HOST_RENAME,d1
        bne.s   .copied
        bsr     followed                        ; windows on what moved go with it
.copied:
        bsr     reload_folders
        bsr     select_made
        bra     .each
.inside:
        tst.w   cp_stop                         ; (stopped: the others not either, and no beep)
        bne     .each
        bsr     beep                            ; (that one not: the others go on)
        bra     .each
.pasted:
        jsr     copy_done                       ; (the box away)
        tst.w   fclip_move                      ; moved: done; copied: again, if wanted
        beq.s   .done
        clr.w   fclip_has
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/d7/a0-a1
        rts

; Window A3's chosen entry moved to the Trash, and the one that takes its place chosen
to_trash:
        movem.l d0-d4/d7/a0-a1,-(sp)
        bsr     is_trash
        beq.s   .cannot
        move.w  W_SEL(a3),d4
        bmi.s   .cannot
        moveq   #-1,d0                          ; all those chosen
        lea     drag_list,a1
        bsr     gather
        bsr     make_trash
        moveq   #0,d7
.each:  cmp.w   drag_list,d7
        bhs.s   .moved
        move.w  d7,d0
        lea     drag_list,a1
        bsr     take                            ; → src_buf, name_buf, D3
        addq.w  #1,d7
        lea     dst_dir,a1
        lea     txt_trash_top,a0
        bsr     copy_str
        lea     name_buf,a0
        moveq   #HOST_RENAME,d1
        moveq   #1,d2
        bsr     try_names
        tst.l   d0
        bne.s   .each                           ; (one that cannot be moved: the others are)
        bsr     followed                        ; windows on it go with it into the Trash
        bra.s   .each
.moved: bsr     reload_folders
        move.w  W_COUNT(a3),d0
        cmp.w   d0,d4
        blo.s   .keep
        move.w  d0,d4
        subq.w  #1,d4
.keep:  move.w  d4,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d4/d7/a0-a1
        rts

; ── A name edited where it is ─────────────────────────────────────────────

; The name of entry D0 of window A3 edited, all of it chosen
start_edit:
        movem.l d0/a0-a1,-(sp)
        tst.w   d0
        bmi.s   .done
        move.w  d0,edit_entry
        bsr     entry_name
        lea     edit_old,a1
        bsr     copy_str
        bsr     entry_name
        lea     edit_buf,a1
        bsr     put_name
        move.l  a1,d0
        sub.l   #edit_buf,d0
        move.w  d0,edit_len
        move.w  d0,edit_cur
        move.w  #1,edit_all
        clr.l   edit_tail
        clr.w   edit_kind
        clr.w   edit_blink
        move.l  frame,edit_t0
        clr.l   edit_pending
        bsr     win_num
        move.w  d0,edit_win
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The editing ends: D0 = 1 keeps the new name (the entry renamed), 0 forgets it
stop_edit:
        movem.l d0-d3/a0-a3,-(sp)
        move.w  d0,d2
        move.w  edit_win,d0
        bmi     .done
        move.w  #-1,edit_win
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_INFO,W_KIND(a3)           ; (in an Info window: its own)
        bne.s   .entry
        move.w  d2,d0
        jsr     info_renamed
        bra     .done
.entry: tst.w   d2
        beq     .redraw
        tst.w   edit_len                        ; no name, or a hidden one: not taken
        beq     .bad
        cmp.b   #'.',edit_buf
        beq     .bad
        bsr     keep_tail                       ; (a new disk's image: the ending that says what it is)
        lea     edit_old,a0                     ; as it was: nothing to do
        lea     name_buf,a1
        bsr     put_name
        lea     name_buf,a0
        lea     edit_buf,a1
        bsr     same_text
        beq     .redraw
        moveq   #0,d3                           ; a folder?
        lea     edit_old,a0
.end:   tst.b   (a0)+
        bne.s   .end
        cmp.b   #'/',-2(a0)
        bne.s   .paths
        moveq   #1,d3
.paths: lea     src_buf,a1
        bsr     win_dir
        lea     edit_old,a0
        bsr     copy_str
        lea     dst_buf,a1
        bsr     win_dir
        lea     edit_buf,a0
        bsr     copy_str
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  #HOST_RENAME,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bne.s   .bad
        moveq   #0,d0                           ; a new Amiga disk's image, named: the disk on it is named so too
        move.w  edit_kind,d0                    ;   (the host makes the empty disk anew, under its new name)
        clr.w   edit_kind
        cmp.w   #DISK_AMIGA+1,d0
        blo.s   .named
        add.w   #DISK_AGAIN-1,d0
        move.l  #dst_buf,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_DISKNEW,HOST+HOST_CMD
.named: lea     edit_buf,a0                     ; chosen by its new name
        lea     op_name,a1
        bsr     copy_str
        bsr     followed
        bsr     reload_folders
        bsr     select_made
        bra.s   .done
.bad:   bsr     beep
.redraw:
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; The name typed keeps the ending edit_tail (".img" …: a new disk's image is known by it), put after it if it
; was typed without it and there is room
keep_tail:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  edit_tail,d1
        beq.s   .done
        clr.l   edit_tail
        move.l  d1,a2                           ; the ending, with its .
        lea     edit_buf,a0
        move.w  edit_len,d0
        clr.b   (a0,d0.w)
        lea     1(a2),a1
        bsr     has_ext                         ; typed with it: as it is
        beq.s   .done
        move.l  a2,a0
        moveq   #-1,d0
.len:   addq.w  #1,d0
        tst.b   (a0)+
        bne.s   .len
        add.w   edit_len,d0                     ; room for it?
        cmp.w   #EDIT_MAX,d0
        bhi.s   .done
        lea     edit_buf,a1
        add.w   edit_len,a1
        move.w  d0,edit_len
        move.l  a2,a0
        bsr     copy_str
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; Z set if entry D7 of window A3 is the one whose name is edited
editing:
        movem.l d0/a0,-(sp)
        move.w  edit_win,d0
        bmi.s   .no
        bsr     win_ptr
        cmp.l   a0,a3
        bne.s   .out
        cmp.w   edit_entry,d7
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0/a0
        rts

; The name being edited, in a box: D0 = its x (D2 = 1: its centre), D1 = its letters' top
draw_edit:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d1,d7                           ; the letters' top
        move.w  d0,d5
        lea     edit_buf,a0
        moveq   #0,d3
        bsr     text_width
        move.w  d0,d6                           ; how wide
        move.w  d5,d0
        tst.w   d2
        beq.s   .left
        move.w  d6,d4
        asr.w   #1,d4
        sub.w   d4,d0
.left:  move.w  d0,d5                           ; the letters' left
        subq.w  #4,d0                           ; the box: an accent frame, white inside
        move.w  d7,d1
        subq.w  #3,d1
        move.w  d6,d2
        add.w   #9,d2
        moveq   #FONT_H+5,d3
        movem.w d0-d3,edit_box
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        tst.w   edit_all                        ; all of it chosen: on the light accent
        beq.s   .letters
        move.w  d5,d0
        subq.w  #1,d0
        move.w  d7,d1
        subq.w  #1,d1
        move.w  d6,d2
        addq.w  #2,d2
        moveq   #FONT_H+1,d3
        moveq   #C_ACCENTLIGHT,d4
        bsr     fill_rect
.letters:
        lea     edit_buf,a0
        move.w  d5,d0
        move.w  d7,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        bsr     draw_text
        tst.w   edit_all                        ; the cursor, blinking
        bne.s   .done
        tst.w   edit_blink
        bne.s   .done
        lea     edit_buf,a0                     ; after the letters before it
        lea     line_buf,a1
        move.w  edit_cur,d0
        bra.s   .cpgo
.cp:    move.b  (a0)+,(a1)+
.cpgo:  dbf     d0,.cp
        clr.b   (a1)
        lea     line_buf,a0
        moveq   #0,d3
        bsr     text_width
        add.w   d5,d0
        move.w  d7,d1
        subq.w  #1,d1
        moveq   #1,d2
        moveq   #FONT_H+1,d3
        moveq   #C_TEXT,d4
        bsr     fill_rect
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Z set if the pointer is in the box of the name being edited
in_edit_box:
        movem.l d0-d1/a0,-(sp)
        bsr     window_at
        bmi.s   .no
        cmp.w   edit_win,d0
        bne.s   .out
        bsr     win_ptr
        move.w  mouse_x,d0
        sub.w   W_X(a0),d0
        sub.w   edit_box,d0
        bmi.s   .no
        cmp.w   edit_box+4,d0
        bge.s   .no
        move.w  mouse_y,d1
        sub.w   W_Y(a0),d1
        sub.w   edit_box+2,d1
        bmi.s   .no
        cmp.w   edit_box+6,d1
        bge.s   .no
        cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d1/a0
        rts

; Z set if the pointer is on the name of entry D6 of window A3
on_name:
        movem.l d0-d7,-(sp)
        move.w  d6,d7
        move.w  mouse_x,d5
        sub.w   W_X(a3),d5
        move.w  mouse_y,d4
        sub.w   W_Y(a3),d4
        bsr     cell_place                      ; → D0, D1: its cell's top left
        tst.w   W_VIEW(a3)
        bne.s   .list
        sub.w   d1,d4                           ; icons: the line under the icon
        cmp.w   #35,d4
        blt.s   .no
        cmp.w   #52,d4
        bge.s   .no
        bra.s   .yes
.list:  sub.w   d0,d5                           ; a list: the names' column
        cmp.w   #26,d5
        blt.s   .no
        add.w   d0,d5
        move.w  list_size,d0
        sub.w   #40,d0
        cmp.w   d0,d5
        bge.s   .no
.yes:   cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d7
        rts

; Each frame: a slow second click's renaming begins, and the cursor blinks
update_edit:
        movem.l d0/a0/a3,-(sp)
        tst.l   edit_pending
        beq.s   .blink
        move.l  frame,d0
        cmp.l   edit_pending,d0
        blo.s   .blink
        clr.l   edit_pending
        tst.w   buttons                         ; still held: a drag, not this
        bne.s   .blink
        tst.w   edit_win
        bpl.s   .blink
        move.w  edit_pend_win,d0
        bsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq.s   .blink
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .blink
        move.w  edit_pend_entry,d0
        cmp.w   W_SEL(a3),d0
        bne.s   .blink
        bsr     start_edit
.blink: move.w  edit_win,d0
        bmi.s   .done
        move.l  frame,d0
        sub.l   edit_t0,d0
        lsr.l   #5,d0
        and.w   #1,d0
        cmp.w   edit_blink,d0
        beq.s   .done
        move.w  d0,edit_blink
        move.w  edit_win,d0
        bsr     win_ptr
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0/a3
        rts

; The keys while a name is edited: letters typed, the arrows, Home and End, Backspace and Delete;
; Return keeps the name, Esc forgets it
edit_keys:
        movem.l d0-d3/a0-a1,-(sp)
        moveq   #0,d3                           ; changed?
.chars: move.l  INP+INP_CHAR,d0
        beq.s   .keys
        cmp.l   #32,d0
        blo.s   .chars
        cmp.l   #127,d0
        beq.s   .chars
        cmp.l   #'/',d0
        beq.s   .chars
        cmp.l   #92,d0                          ; (a backslash)
        beq.s   .chars
        cmp.l   #':',d0
        beq.s   .chars
        bsr     edit_insert
        moveq   #1,d3
        bra.s   .chars
.keys:  bsr     next_key
        beq     .done
        bpl.s   .keys                           ; let go of
        and.l   #$FFFF,d0
        move.w  key_mods,d1
        and.w   #INP_CTRL_KEY|INP_GUI,d1
        bne.s   .keys                           ; with Cmd or Ctrl: nothing
        cmp.w   #KEY_RETURN,d0
        beq.s   .keep
        cmp.w   #KEY_ENTER,d0
        bne.s   .notret
.keep:  moveq   #1,d0
        bsr     stop_edit
        bra     .out
.notret:
        cmp.w   #KEY_ESC,d0
        bne.s   .notesc
        moveq   #0,d0
        bsr     stop_edit
        bra     .out
.notesc:
        moveq   #1,d3
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notbs
        bsr     edit_back
        bra.s   .keys
.notbs: cmp.w   #KEY_DELETE,d0
        bne.s   .notdel
        bsr     edit_delete
        bra.s   .keys
.notdel:
        cmp.w   #KEY_LEFT,d0
        bne.s   .notleft
        bsr     edit_left
        bra.s   .keys
.notleft:
        cmp.w   #KEY_RIGHT,d0
        bne.s   .notright
        bsr     edit_right
        bra     .keys
.notright:
        cmp.w   #KEY_HOME,d0
        bne.s   .nothome
        clr.w   edit_cur
        clr.w   edit_all
        bra     .keys
.nothome:
        cmp.w   #KEY_END,d0
        bne     .keys
        move.w  edit_len,edit_cur
        clr.w   edit_all
        bra     .keys
.done:  tst.w   d3
        beq.s   .out
        move.l  frame,edit_t0                   ; changed: drawn again, the cursor showing
        clr.w   edit_blink
        move.w  edit_win,d0
        bmi.s   .out
        bsr     win_ptr
        bsr     render_window
        st      dirty
.out:   movem.l (sp)+,d0-d3/a0-a1
        rts

; The letter D0 (Unicode) typed at the cursor, as UTF-8
edit_insert:
        movem.l d0-d2/a0-a1,-(sp)
        lea     utf_buf,a0
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .made
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a0)+
        bra.s   .last1
.three: cmp.l   #$10000,d0
        bhs.s   .four
        move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        or.b    #$E0,d1
        move.b  d1,(a0)+
        bra.s   .last2
.four:  move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #8,d1
        lsr.l   #2,d1
        or.b    #$F0,d1
        move.b  d1,(a0)+
        move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a0)+
.last2: move.l  d0,d1
        lsr.l   #6,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a0)+
.last1: move.b  d0,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a0)+
.made:  move.l  a0,d2
        sub.l   #utf_buf,d2                     ; its bytes
        tst.w   edit_all                        ; all of it chosen: replaced
        beq.s   .room
        bsr     edit_none
.room:  move.w  edit_len,d1
        add.w   d2,d1
        cmp.w   #EDIT_MAX,d1
        bhi.s   .full
        lea     edit_buf,a1                     ; what is after the cursor moved on
        add.w   edit_len,a1
        move.w  edit_len,d1
        sub.w   edit_cur,d1
.up:    move.b  (a1),(a1,d2.w)
        subq.l  #1,a1
        dbf     d1,.up
        lea     edit_buf,a0
        add.w   edit_cur,a0
        lea     utf_buf,a1
        move.w  d2,d1
        subq.w  #1,d1
.put:   move.b  (a1)+,(a0)+
        dbf     d1,.put
        add.w   d2,edit_len
        add.w   d2,edit_cur
        bra.s   .done
.full:  bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; Nothing left of the name
edit_none:
        clr.w   edit_len
        clr.w   edit_cur
        clr.w   edit_all
        clr.b   edit_buf
        rts

; The name's bytes D0 to D1 taken out, the cursor at D0
edit_cut:
        movem.l d0-d2/a0-a1,-(sp)
        lea     edit_buf,a0
        lea     (a0,d1.w),a1
        add.w   d0,a0
        move.w  edit_len,d2
        sub.w   d1,d2                           ; what is after them, and the 0
.down:  move.b  (a1)+,(a0)+
        dbf     d2,.down
        move.w  d1,d2
        sub.w   d0,d2
        sub.w   d2,edit_len
        move.w  d0,edit_cur
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Backspace: the letter before the cursor gone (all of it, if all is chosen)
edit_back:
        movem.l d0-d1,-(sp)
        tst.w   edit_all
        beq.s   .one
        bsr     edit_none
        bra.s   .done
.one:   move.w  edit_cur,d1
        beq.s   .done
        move.w  d1,d0
        bsr     utf_back
        bsr     edit_cut
.done:  movem.l (sp)+,d0-d1
        rts

; Delete: the letter after the cursor gone (all of it, if all is chosen)
edit_delete:
        movem.l d0-d1,-(sp)
        tst.w   edit_all
        beq.s   .one
        bsr     edit_none
        bra.s   .done
.one:   move.w  edit_cur,d0
        cmp.w   edit_len,d0
        bhs.s   .done
        move.w  d0,d1
        bsr     utf_next
        bsr     edit_cut
.done:  movem.l (sp)+,d0-d1
        rts

edit_left:
        move.l  d0,-(sp)
        tst.w   edit_all
        beq.s   .one
        clr.w   edit_all
        clr.w   edit_cur
        bra.s   .done
.one:   move.w  edit_cur,d0
        beq.s   .done
        bsr     utf_back
        move.w  d0,edit_cur
.done:  move.l  (sp)+,d0
        rts

edit_right:
        move.l  d1,-(sp)
        tst.w   edit_all
        beq.s   .one
        clr.w   edit_all
        move.w  edit_len,edit_cur
        bra.s   .done
.one:   move.w  edit_cur,d1
        cmp.w   edit_len,d1
        bhs.s   .done
        bsr     utf_next
        move.w  d1,edit_cur
.done:  move.l  (sp)+,d1
        rts

; D0 (a byte of the name, after its first) → where the letter before it starts
utf_back:
        movem.l d1/a0,-(sp)
        lea     edit_buf,a0
.back:  subq.w  #1,d0
        beq.s   .done
        move.b  (a0,d0.w),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1                         ; inside a letter: further back
        beq.s   .back
.done:  movem.l (sp)+,d1/a0
        rts

; D1 (a byte of the name, before its end) → after the letter that starts there
utf_next:
        movem.l d0/a0,-(sp)
        lea     edit_buf,a0
.next:  addq.w  #1,d1
        cmp.w   edit_len,d1
        bhs.s   .done
        move.b  (a0,d1.w),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .next
.done:  movem.l (sp)+,d0/a0
        rts

; ── Icons dragged ─────────────────────────────────────────────────────────

; Z set if entry D7 of window A3 is the folder a dragged icon would go into
is_drop:
        movem.l d0/a0,-(sp)
        move.w  drop_win,d0
        bmi.s   .no
        bsr     win_ptr
        cmp.l   a0,a3
        bne.s   .out
        cmp.w   drop_entry,d7
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0/a0
        rts

; Where a dragged icon would go → D0 = 0 nowhere, 1 into window D1's folder, 2 into the folder that
; is entry D2 of window D1, 3 the drive's top, 4 the Trash, 5 the Control Panel's desktop picture
drop_target:
        movem.l d3/a0/a3,-(sp)
        bsr     dock_item_at                    ; the Dock: its Trash 4, anywhere else on it 6
        tst.w   d1
        beq.s   .notdock
        moveq   #6,d1
        tst.w   d0
        bmi.s   .indock
        lea     dock_kind,a0
        cmp.b   #3,(a0,d0.w)
        bne.s   .indock
        moveq   #4,d1
.indock:
        move.l  d1,d0
        bra     .done
.notdock:
        bsr     window_at
        bmi     .desk
        move.l  d0,d1
        bsr     win_ptr
        move.l  a0,a3
        moveq   #0,d0
        cmp.w   #KIND_PANEL,W_KIND(a3)          ; the Control Panel's little desktop
        bne.s   .notpanel
        bsr     on_well
        bne.s   .done
        moveq   #5,d0
        bra.s   .done
.notpanel:
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app's window: given to it (7)
        bne.s   .notapp
        moveq   #7,d0
        bra.s   .done
.notapp:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  mouse_y,d3
        sub.w   W_Y(a3),d3
        cmp.w   #TITLE_H,d3
        blt.s   .window
        move.l  d1,-(sp)
        move.w  d3,d1
        bsr     entry_at
        move.l  (sp)+,d1
        move.w  d0,d2
        bmi.s   .window
        cmp.w   drag_win,d1                     ; itself: nowhere
        bne.s   .other
        cmp.w   drag_entry,d2
        beq.s   .window
.other: move.w  d2,d0
        bsr     entry_name
        bsr     icon_of
        cmp.w   #I_FOLDER,d0
        bne.s   .window
        moveq   #2,d0
        bra.s   .done
.window:
        moveq   #1,d0
        cmp.w   drag_win,d1                     ; its own window: nowhere
        bne.s   .done
        moveq   #0,d0
        bra.s   .done
.desk:  jsr     desk_at                         ; (too far for a branch)
        tst.w   d0
        beq.s   .done
        addq.w  #2,d0
.done:  movem.l (sp)+,d3/a0/a3
        rts

; An entry held down: once the pointer moves, its icon goes with it, and where it would go is lit
icon_held:
        movem.l d0-d4/a0/a3,-(sp)
        tst.w   dragging
        bne.s   .moving
        move.w  mouse_x,d0
        sub.w   press_x,d0
        bpl.s   .ax
        neg.w   d0
.ax:    move.w  mouse_y,d1
        sub.w   press_y,d1
        bpl.s   .ay
        neg.w   d1
.ay:    add.w   d1,d0
        cmp.w   #4,d0
        blo     .done
        move.w  #1,dragging
        clr.l   edit_pending
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  drag_entry,d0
        bsr     entry_name
        lea     W_PATH(a3),a1
        bsr     file_icon
        move.l  a0,d0
        lea     VID+VID_SPRITE+(SPR_DRAG*VID_SPRITE_SIZE),a0
        move.l  d0,SPR_IMAGE(a0)
        move.l  #(32<<16)|32,SPR_W(a0)
        move.w  #100,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.moving:
        lea     VID+VID_SPRITE+(SPR_DRAG*VID_SPRITE_SIZE),a0
        move.w  mouse_x,d0
        sub.w   #16,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  mouse_y,d0
        sub.w   #16,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        bsr     drop_target                     ; → D0, D1, D2
        moveq   #0,d3                           ; the desktop's drive lit
        cmp.w   #3,d0
        bne.s   .nodesk
        moveq   #1,d3
.nodesk:
        cmp.w   desk_hover,d3
        beq.s   .samedesk
        move.w  d3,desk_hover
        jsr     render_desktop
        st      dirty
.samedesk:
        moveq   #0,d3                           ; the Dock lit: its Trash 1, itself 2
        cmp.w   #4,d0
        bne.s   .nodtrash
        moveq   #1,d3
.nodtrash:
        cmp.w   #6,d0
        bne.s   .nodock
        moveq   #2,d3
.nodock:
        cmp.w   dock_lit,d3
        beq.s   .samedock
        move.w  d3,dock_lit
        bsr     render_dock
        st      dirty
.samedock:
        moveq   #0,d3                           ; the Control Panel's little desktop lit
        cmp.w   #5,d0
        bne.s   .nowell
        moveq   #1,d3
.nowell:
        cmp.w   panel_lit,d3
        beq.s   .samewell
        move.w  d3,panel_lit
        bsr     render_panels
.samewell:
        moveq   #-1,d3                          ; a folder in a window lit
        cmp.w   #2,d0
        bne.s   .nofold
        move.w  d1,d3
.nofold:
        cmp.w   drop_win,d3
        bne.s   .change
        tst.w   d3
        bmi.s   .done
        cmp.w   drop_entry,d2
        beq.s   .done
.change:
        move.w  drop_win,d4                     ; the one lit before, and now this one
        move.w  d3,drop_win
        move.w  d2,drop_entry
        move.w  d4,d0
        bmi.s   .newlit
        bsr     win_ptr
        bsr     render_window
.newlit:
        move.w  d3,d0
        bmi.s   .lit
        bsr     win_ptr
        bsr     render_window
.lit:   st      dirty
.done:  movem.l (sp)+,d0-d4/a0/a3
        rts

; A dragged icon let go: copied where it went, or moved (with Cmd or Ctrl held, into the Trash, or
; out of it)
drop_icon:
        movem.l d0-d7/a0-a3,-(sp)
        lea     VID+VID_SPRITE+(SPR_DRAG*VID_SPRITE_SIZE),a0
        clr.w   SPR_CTRL(a0)
        clr.w   dragging
        bsr     drop_target                     ; → D0, D1, D2
        move.w  d0,d4
        move.w  d1,d5
        move.w  d2,d6
        move.w  drop_win,d0                     ; nothing lit any more
        move.w  #-1,drop_win
        tst.w   d0
        bmi.s   .unlit
        bsr     win_ptr
        bsr     render_window
.unlit: tst.w   desk_hover
        beq.s   .undesk
        clr.w   desk_hover
        jsr     render_desktop
.undesk:
        tst.w   panel_lit
        beq.s   .unpanel
        clr.w   panel_lit
        bsr     render_panels
.unpanel:
        tst.w   dock_lit
        beq.s   .undock
        clr.w   dock_lit
        bsr     render_dock
.undock:
        st      dirty
        tst.w   d4
        beq     .done
        cmp.w   #7,d4                           ; onto an app's window: given to it, the one
        bne.s   .notplayer                      ; pressed, or all those chosen if it is one of them
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  drag_entry,d7
        cmp.w   W_COUNT(a3),d7
        bhs     .done
        bsr     is_chosen
        bne.s   .lone
        moveq   #0,d7
.give:  cmp.w   W_COUNT(a3),d7
        bhs     .done
        bsr     is_chosen
        bne.s   .notgiven
        move.w  d7,d0
        bsr     entry_path                      ; → A0
        move.w  d5,d0
        bsr     app_drop
.notgiven:
        addq.w  #1,d7
        bra.s   .give
.lone:  move.w  d7,d0
        bsr     entry_path
        move.w  d5,d0
        bsr     app_drop
        bra     .done
.notplayer:
        cmp.w   #6,d4                           ; onto the Dock: kept there
        bne.s   .notdock
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  drag_entry,d0
        cmp.w   W_COUNT(a3),d0
        bhs     .done
        bsr     entry_path                      ; → A0
        bsr     dock_add
        bra     .done
.notdock:
        cmp.w   #5,d4                           ; onto the Control Panel: the desktop's picture
        bne.s   .notwell
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  drag_entry,d0
        bsr     entry_path
        bsr     set_desk_pic
        bra     .done
.notwell:
        move.w  drag_win,d0                     ; what was dragged: the one pressed, or all those
        bsr     win_ptr                         ; chosen if it is one of them
        move.l  a0,a3
        move.w  drag_entry,d0
        cmp.w   W_COUNT(a3),d0
        bhs     .done
        lea     drag_list,a1
        bsr     gather
        cmp.w   #2,d4                           ; into a folder: its name, now (a folder moved
        bne.s   .named                          ; before it changes where it is in its window)
        move.l  a3,-(sp)
        moveq   #0,d0
        move.w  d5,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  d6,d0
        bsr     entry_name
        lea     drop_name,a1
        bsr     copy_str
        move.l  (sp)+,a3
.named: lea     drag_list,a1                    ; counted first, for the box that tells how far
        jsr     copy_plan
        moveq   #0,d7
.each:  cmp.w   drag_list,d7
        bhs     .dropped
        move.w  drag_win,d0                     ; (its window: A3 again)
        bsr     win_ptr
        move.l  a0,a3
        move.w  d7,d0
        lea     drag_list,a1
        bsr     take                            ; → src_buf, name_buf, D3
        addq.w  #1,d7
        lea     dst_dir,a1                      ; where it goes
        cmp.w   #4,d4
        bne.s   .nottrash
        bsr     make_trash
        lea     txt_trash_top,a0
        bsr     copy_str
        bra.s   .where
.nottrash:
        cmp.w   #3,d4
        bne.s   .inwin
        move.b  #'/',(a1)+
        clr.b   (a1)
        bra.s   .where
.inwin: move.l  a3,-(sp)
        moveq   #0,d0
        move.w  d5,d0
        bsr     win_ptr
        move.l  a0,a3
        bsr     win_dir
        cmp.w   #2,d4                           ; into a folder in it
        bne.s   .wdir
        lea     drop_name,a0
        bsr     copy_str
.wdir:  move.l  (sp)+,a3
.where: lea     path_tmp,a1                     ; where it is already: nothing
        bsr     win_dir
        lea     path_tmp,a0
        lea     dst_dir,a1
        bsr     same_text
        beq     .each
        moveq   #HOST_COPY,d1                   ; moved into or out of the Trash, or with Cmd or
        moveq   #0,d2                           ; Ctrl held; otherwise copied
        lea     dst_dir,a0
        lea     txt_trash_top,a1
        bsr     same_text
        beq.s   .move
        bsr     is_trash
        beq.s   .move
        move.w  INP+INP_MODS,d0
        and.w   #INP_CTRL_KEY|INP_GUI,d0
        beq.s   .go
.move:  moveq   #HOST_RENAME,d1
        moveq   #1,d2
.go:    lea     name_buf,a0
        bsr     try_names
        tst.l   d0
        bne.s   .cannot
        cmp.w   #HOST_RENAME,d1
        bne.s   .copied
        bsr     followed
.copied:
        bsr     reload_folders
        lea     dst_dir+1,a0                    ; chosen where it went, if that folder shows
        bsr     find_folder_win
        beq     .each
        bsr     select_made
        bra     .each
.cannot:
        tst.w   cp_stop                         ; (stopped: the others not either, and no beep)
        bne     .each
        bsr     beep
        bra     .each
.dropped:
        jsr     copy_done                       ; (the box away)
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; ── Empty Trash: asked first ──────────────────────────────────────────────

; The question, in the middle of the screen (an empty Trash: a beep)
open_alert:
        movem.l d0-d3/a0-a1,-(sp)
        bsr     check_trash
        tst.w   trash_full
        beq.s   .cannot
        moveq   #ALERT_TRASH,d1
        move.w  #ALERT_W,d2
        moveq   #ALERT_H,d3
        bsr     new_alert
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; A source's errors (build_src, build_msg), with Show Line and OK
open_errors:
        movem.l d1-d3,-(sp)
        moveq   #ALERT_BUILD,d1
        move.w  #ERRORS_W,d2
        move.w  #ERRORS_H,d3
        bsr     new_alert
        movem.l (sp)+,d1-d3
        rts

; An alert of kind D1, D2 × D3, in the middle of the screen, instead of any other
new_alert:
        movem.l d0-d3/a0-a1,-(sp)
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   #KIND_ALERT,W_KIND(a1)
        bne.s   .next
        bsr     close_window
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi.s   .done
        bsr     win_ptr
        move.w  #1,W_FLAGS(a0)
        move.w  #KIND_ALERT,W_KIND(a0)
        move.w  d1,W_VIEW(a0)
        clr.b   W_PATH(a0)
        move.w  d2,W_W(a0)
        move.w  d3,W_H(a0)
        move.w  scr_w,d1
        sub.w   d2,d1
        asr.w   #1,d1
        move.w  d1,W_X(a0)
        move.w  scr_h,d1
        sub.w   d3,d1
        asr.w   #1,d1
        move.w  d1,W_Y(a0)
        clr.w   W_PRESSED(a0)
        clr.w   W_ZPRESSED(a0)
        clr.w   W_BPRESSED(a0)
        clr.w   W_ZOOMED(a0)
        clr.w   W_COUNT(a0)
        bsr     push_front
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; The alert drawn: Empty Trash's question (the full Trash, what it asks), or a build's errors (the
; source, what went wrong), and its buttons
render_alert:
        movem.l d0-d7/a0-a2,-(sp)
        cmp.w   #ALERT_PRINT,W_VIEW(a3)         ; Print's sheet
        bne.s   .notprint
        jsr     ps_draw
        movem.l (sp)+,d0-d7/a0-a2
        rts
.notprint:
        cmp.w   #ALERT_COPY,W_VIEW(a3)          ; a copy's box
        bne.s   .notcopy
        jsr     cp_draw
        movem.l (sp)+,d0-d7/a0-a2
        rts
.notcopy:
        cmp.w   #ALERT_APP,W_VIEW(a3)
        bne.s   .ours
        bsr     app_canvas                      ; an app's: the ROM's alert, on its window's inside
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  alert_pressed,d3
        moveq   #1,d4                           ; (no edge: the window has one)
        rom     ROM_ALERTDRAW
        movem.l (sp)+,d0-d7/a0-a2
        rts
.ours:  moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        jsr     set_clip
        cmp.w   #ALERT_BUILD,W_VIEW(a3)
        beq     .build
        lea     icons+(I_TRASHFULL*1024),a0
        moveq   #22,d0
        moveq   #TITLE_H+14,d1
        moveq   #32,d2
        moveq   #32,d3
        jsr     draw_pic
        lea     txt_ask1,a0
        moveq   #70,d0
        moveq   #TITLE_H+16,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        lea     txt_ask2,a0
        moveq   #70,d0
        moveq   #TITLE_H+32,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
.buttons:
        moveq   #0,d5                           ; Cancel or Show Line, plain
        bsr     alert_button
        moveq   #1,d5                           ; Empty Trash or OK, on the accent
        bsr     alert_button
        movem.l (sp)+,d0-d7/a0-a2
        rts
.build: lea     build_src,a0                    ; the source's icon
        bsr     icon_of
        mulu.w  #1024,d0
        lea     icons,a0
        add.l   d0,a0
        moveq   #22,d0
        moveq   #TITLE_H+14,d1
        moveq   #32,d2
        moveq   #32,d3
        jsr     draw_pic
        lea     build_src,a0                    ; "name could not be built"
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .named
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.named: move.l  a2,a0
        lea     path_tmp,a1
        bsr     copy_str
        lea     txt_not_built,a0
        bsr     copy_str
        lea     path_tmp,a0
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #70+16,d0
        moveq   #1,d3
        jsr     fit_text
        lea     line_buf,a0
        moveq   #70,d0
        moveq   #TITLE_H+16,d1
        moveq   #C_TEXT,d2
        jsr     draw_text
        lea     build_msg+4,a2                  ; the errors, a line each, as many as there is room for
        moveq   #TITLE_H+34,d7
        moveq   #3,d6
.error: tst.b   (a2)
        beq     .buttons
        lea     path_tmp,a1
.cut:   move.b  (a2)+,d0
        beq.s   .cutend
        cmp.b   #10,d0
        beq.s   .cutnl
        move.b  d0,(a1)+
        bra.s   .cut
.cutend:
        subq.l  #1,a2                           ; (stays on the 0)
.cutnl: clr.b   (a1)
        lea     path_tmp,a0
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #70+16,d0
        moveq   #0,d3
        jsr     fit_text
        lea     line_buf,a0
        moveq   #70,d0
        move.w  d7,d1
        moveq   #C_TEXTDIM,d2
        jsr     draw_text
        add.w   #14,d7
        subq.w  #1,d6
        bne.s   .error
        bra     .buttons

; Button D5 of the alert (0 Cancel or Show Line, 1 Empty Trash or OK) → D0–D3, its place in the window
alert_place:
        move.l  d4,-(sp)
        move.w  W_H(a3),d1
        sub.w   #34,d1
        moveq   #22,d3
        moveq   #110,d4                         ; the right one's width
        cmp.w   #ALERT_BUILD,W_VIEW(a3)
        bne.s   .wide
        moveq   #80,d4
.wide:  move.w  W_W(a3),d0
        sub.w   #16,d0
        sub.w   d4,d0
        move.w  d4,d2
        tst.w   d5
        bne.s   .done
        sub.w   #10+90,d0
        moveq   #90,d2
.done:  move.l  (sp)+,d4
        rts

; Button D5 of the question drawn (1: the default, on the accent)
alert_button:
        movem.l d0-d3/a0,-(sp)
        bsr     alert_place
        lea     txt_cancel,a0
        cmp.w   #ALERT_BUILD,W_VIEW(a3)
        bne.s   .trash
        lea     txt_show,a0
        tst.w   d5
        beq.s   .label
        lea     txt_ok,a0
        bra.s   .label
.trash: tst.w   d5
        beq.s   .label
        lea     txt_empty_title,a0
.label: jsr     draw_button
        movem.l (sp)+,d0-d3/a0
        rts

; A click at D0, D1 in the question (window A3): Cancel closes it, Empty Trash empties the Trash
alert_press:
        movem.l d0-d7,-(sp)
        move.w  d0,d6                           ; the click
        move.w  d1,d7
        moveq   #1,d5
.button:
        bsr     alert_place
        move.w  d6,d4
        sub.w   d0,d4
        bmi.s   .next
        cmp.w   d2,d4
        bge.s   .next
        move.w  d7,d4
        sub.w   d1,d4
        bmi.s   .next
        cmp.w   d3,d4
        bge.s   .next
        move.w  d5,d0
        bsr     alert_answer
        bra.s   .done
.next:  dbf     d5,.button
.done:  movem.l (sp)+,d0-d7
        rts

; The alert (A3) answered, and closed: D0 = 1 empties the Trash, or is OK; 0 does not empty it,
; or shows the line of the build's first error
alert_answer:
        movem.l d0-d1,-(sp)
        move.w  d0,d1
        move.w  W_VIEW(a3),-(sp)
        bsr     win_num
        bsr     close_window
        move.w  (sp)+,d0
        cmp.w   #ALERT_BUILD,d0
        beq.s   .build
        tst.w   d1
        beq.s   .done
        bsr     empty_trash
        bra.s   .done
.build: tst.w   d1
        bne.s   .done
        bsr     show_error
.done:  movem.l (sp)+,d0-d1
        rts

; Return or Esc while the question is in front: its answer → Z set if it was one (D0 the key)
alert_keys:
        movem.l d0-d1/a0/a3,-(sp)
        move.w  d0,d1
        bsr     front
        bmi.s   .no
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_ALERT,W_KIND(a3)
        bne.s   .no
        moveq   #1,d0
        cmp.w   #KEY_RETURN,d1
        beq.s   .answer
        cmp.w   #KEY_ENTER,d1
        beq.s   .answer
        moveq   #0,d0
        cmp.w   #KEY_ESC,d1
        bne.s   .no
        cmp.w   #ALERT_BUILD,W_VIEW(a3)         ; (a build's errors: Esc is OK)
        bne.s   .answer
        moveq   #1,d0
.answer:
        bsr     alert_answer
        moveq   #0,d0                           ; (Z)
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d1/a0/a3
        rts

; Everything in the Trash erased for good
empty_trash:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #0,d2                           ; (what cannot be erased is passed by)
.next:  move.l  #txt_trash_dir,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  #info_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .done
        lea     src_buf,a1
        lea     txt_trash_top,a0
        bsr     copy_str
        lea     info_buf+8,a0
        bsr     copy_str
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #HOST_DELETE,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        beq.s   .next
        addq.l  #1,d2
        bra.s   .next
.done:  bsr     reload_folders
        movem.l (sp)+,d0-d2/a0-a1
        rts
