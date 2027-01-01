; Info: what the files or folders chosen in the window in front are (the right button's menu on one,
; File → Info, Cmd+I), or the drive or the Trash (their menus), in a window of its own that stays till
; it is closed: its icon, its name and its kind, then its size (a folder: how many things are in it,
; and the size of all of it), a picture's width and height, when it was changed and where it is.
; What it says is what was so when it was opened: its lines are kept in the window's own room
; (W_HIST, which only a folder needs), its name after them, and its icon in W_VIEW.
; At the end of the code with Print's sheet and Shut Down: what is before it stays within a bsr's reach.

INFO_APP        equ     11                      ; (an app's kind: after the icons')
INFO_NAME       equ     512                     ; in W_HIST: its lines first, its name here
INFO_PATH       equ     768                     ; … and an app's path ("/apps/Paint.app"), for its own icon
INFO_X          equ     14                      ; its margin
INFO_HEAD       equ     52                      ; the icon and the name: so high, then a line
INFO_ROW        equ     15
INFO_TEXT       equ     56                      ; the name's place, right of the icon

; Window A3's chosen entries told about; a beep if none is chosen
file_info:
        movem.l d0/d5-d7,-(sp)
        tst.w   W_SEL(a3)
        bmi.s   .cannot
        moveq   #0,d7
        moveq   #0,d6                           ; how many are chosen, and the first of them
        moveq   #-1,d5
.count: cmp.w   W_COUNT(a3),d7
        bhs.s   .counted
        jsr     is_chosen
        bne.s   .not
        addq.w  #1,d6
        tst.w   d5
        bpl.s   .not
        move.w  d7,d5
.not:   addq.w  #1,d7
        bra.s   .count
.counted:
        tst.w   d6
        beq.s   .cannot
        cmp.w   #1,d6
        bhi.s   .many
        move.w  d5,d0
        bsr     info_one
        bra.s   .done
.many:  bsr     info_many
        bra.s   .done
.cannot:
        jsr     beep
.done:  movem.l (sp)+,d0/d5-d7
        rts

; The action D0, if it is Info for the drive or the Trash: the drive chosen on the desktop (ACT_INFO),
; or the Dock's icon its menu was for (ACT_DOCKINFO) → Z set: it was, and is done
info_other:
        movem.l d0-d1/a0,-(sp)
        cmp.w   #ACT_INFO,d0
        bne.s   .dock
        move.w  desk_sel,d0
        beq.s   .no
        cmp.w   #DESK_DISK,d0                   ; (a disk: none for it)
        bhs.s   .yes
        bra.s   .tell
.dock:  cmp.w   #ACT_DOCKINFO,d0
        bne.s   .no
        move.w  dock_sel,d1
        bmi.s   .yes
        lea     dock_kind,a0
        move.b  (a0,d1.w),d1
        moveq   #1,d0                           ; (its kinds: 0 the drive, 3 the Trash)
        tst.b   d1
        beq.s   .tell
        moveq   #2,d0
        cmp.b   #3,d1
        bne.s   .yes
.tell:  bsr     info_place
.yes:   movem.l (sp)+,d0-d1/a0
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d1/a0
        cmp.w   #-1,d0                          ; (no action is −1: Z clear)
        rts

; The drive (D0 = 1) or the Trash (2) told about
info_place:
        movem.l d0-d4/a0-a2,-(sp)
        lea     txt_info_top,a0
        lea     txt_drive,a2
        moveq   #I_DRIVE,d3
        cmp.w   #2,d0
        bne.s   .set
        jsr     make_trash
        lea     txt_trash_top,a0
        lea     txt_trash,a2
        moveq   #I_TRASH,d3
        add.w   trash_full,d3
.set:   lea     src_buf,a1
        jsr     copy_str
        move.w  d3,info_kind
        move.l  a2,a0
        lea     name_buf,a1
        jsr     copy_str
        lea     info_text,a1
        lea     txt_info_kind,a0
        jsr     copy_str
        lsl.w   #2,d3
        lea     info_kinds,a0
        move.l  (a0,d3.w),a0
        jsr     copy_str
        move.b  #10,(a1)+
        bsr     info_holds
        cmp.w   #I_DRIVE,info_kind
        bne.s   .told
        bsr     info_free
.told:  clr.b   (a1)
        lea     name_buf,a2
        bsr     info_open
        movem.l (sp)+,d0-d4/a0-a2
        rts

; On a line of its own at A1: "Free: 32.1 GB of 460.4 GB", the room on the disk the drive is kept on;
; nothing where the host does not tell (in a browser)
info_free:
        movem.l d0-d1/a0,-(sp)
        move.l  #info_buf,HOST+HOST_ARG0
        move.l  #HOST_DRIVEFREE,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bne.s   .none
        move.b  #10,(a1)+
        lea     txt_info_free,a0
        jsr     copy_str
        move.l  info_buf,d1
        bsr     info_kb
        lea     txt_info_of,a0
        jsr     copy_str
        move.l  info_buf+4,d1
        bsr     info_kb
.none:  movem.l (sp)+,d0-d1/a0
        rts

; D1 kilobytes at A1: as a file's size under a gigabyte ("12 KB", "3.4 MB"), else in gigabytes
info_kb:
        move.l  d0,-(sp)
        cmp.l   #1024*1024,d1
        bhs.s   .gb
        move.l  d1,d0
        moveq   #10,d1
        lsl.l   d1,d0
        jsr     format_size
        bsr     info_toend
        bra.s   .done
.gb:    bsr     info_gb
.done:  move.l  (sp)+,d0
        rts

; Several of window A3's entries chosen (D6 of them): how many files and folders, and the size of all
info_many:
        movem.l d0-d7/a0-a2,-(sp)
        lea     info_sum,a0                     ; bytes (two longs), files (those in the folders too),
        clr.l   (a0)+                           ; folders chosen.w, and whether more was there than counted
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        moveq   #0,d7
.each:  cmp.w   W_COUNT(a3),d7
        bhs     .summed
        jsr     is_chosen
        bne     .next
        move.w  d7,d0
        jsr     entry_source                    ; → src_buf, D3 = 1 a folder
        jsr     entry_name                      ; → A0 (its size before it)
        moveq   #0,d1
        tst.w   d3
        bne.s   .dir
        addq.l  #1,info_sum+8
        move.l  -8(a0),d0
        bra.s   .add
.dir:   addq.w  #1,info_sum+12
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #info_buf,HOST+HOST_ARG1
        move.l  #HOST_DIRSIZE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .next
        beq.s   .whole
        st      info_sum+14
.whole: move.l  info_buf,d0
        add.l   d0,info_sum+8
        move.l  info_buf+8,d0
        cmp.l   #$7FFFFFFF,d0
        bne.s   .add
        move.l  info_buf+12,d0                  ; (2 GB or more: its kilobytes, as bytes in two longs)
        move.l  d0,d1
        moveq   #22,d2
        lsr.l   d2,d1
        moveq   #10,d2
        lsl.l   d2,d0
.add:   add.l   d0,info_sum+4
        move.l  info_sum,d2
        addx.l  d1,d2
        move.l  d2,info_sum
.next:  addq.w  #1,d7
        bra     .each
.summed:
        lea     name_buf,a1                     ; its name: "3 items"
        moveq   #0,d0
        move.w  d6,d0
        jsr     put_number
        lea     txt_info_items,a0
        jsr     copy_str
        lea     info_text,a1                    ; its kind: "2 files, 1 folder"
        lea     txt_info_kind,a0
        jsr     copy_str
        moveq   #0,d4
        move.w  info_sum+12,d4
        moveq   #0,d0
        move.w  d6,d0
        sub.l   d4,d0
        beq.s   .nofiles
        jsr     put_number
        lea     txt_info_nfiles,a0
        cmp.l   #1,d0
        bne.s   .files
        lea     txt_info_nfile,a0
.files: jsr     copy_str
        tst.l   d4
        beq.s   .kinded
        move.b  #',',(a1)+
        move.b  #' ',(a1)+
.nofiles:
        move.l  d4,d0
        jsr     put_number
        lea     txt_info_nfolders,a0
        cmp.l   #1,d0
        bne.s   .dirs
        lea     txt_info_nfolder,a0
.dirs:  jsr     copy_str
.kinded:
        move.b  #10,(a1)+
        lea     txt_info_size,a0
        jsr     copy_str
        tst.b   info_sum+14
        beq.s   .all
        lea     txt_info_over,a0
        jsr     copy_str
.all:   move.l  info_sum,d1
        move.l  info_sum+4,d0
        tst.l   d1
        bne.s   .large
        tst.l   d0
        bmi.s   .large
        jsr     format_size
        bsr     info_toend
        bra.s   .sized
.large: moveq   #22,d2                          ; (its kilobytes)
        lsl.l   d2,d1
        moveq   #10,d2
        lsr.l   d2,d0
        or.l    d0,d1
        bsr     info_gb
.sized: tst.l   d4                              ; with folders: the files in them too
        beq.s   .where
        move.l  info_sum+8,d0
        bsr     info_files
.where: move.b  #10,(a1)+
        bsr     info_where
        move.w  #I_FOLDER,info_kind
        cmp.w   info_sum+12,d6                  ; (folders only: a folder's icon; else a file's)
        beq.s   .open
        move.w  #I_FILE,info_kind
.open:  lea     name_buf,a2
        bsr     info_open
        movem.l (sp)+,d0-d7/a0-a2
        rts

; " (N files)" at A1, for D0 of them
info_files:
        move.l  a0,-(sp)
        move.b  #' ',(a1)+
        move.b  #'(',(a1)+
        jsr     put_number
        lea     txt_info_files,a0
        cmp.l   #1,d0
        bne.s   .several
        lea     txt_info_file,a0
.several:
        jsr     copy_str
        move.l  (sp)+,a0
        rts

; D1 kilobytes at A1 as gigabytes and a tenth: "3.4 GB"
info_gb:
        movem.l d0-d2/a0,-(sp)
        moveq   #20,d2
        move.l  d1,d0
        lsr.l   d2,d0
        jsr     put_number
        and.l   #$FFFFF,d1
        mulu.l  #10,d1
        lsr.l   d2,d1
        move.b  #'.',(a1)+
        add.b   #'0',d1
        move.b  d1,(a1)+
        lea     txt_info_gb,a0
        jsr     copy_str
        movem.l (sp)+,d0-d2/a0
        rts

; "Where: " and window A3's folder at A1, without the / at its end; ended with a 0
info_where:
        movem.l d0/d4/a0,-(sp)
        lea     txt_info_where,a0
        jsr     copy_str
        move.l  a1,d4
        jsr     win_dir                         ; "/" and the folder it is in
        cmp.b   #'/',-1(a1)
        bne.s   .where
        move.l  a1,d0
        sub.l   d4,d0
        subq.l  #1,d0
        beq.s   .where                          ; (the drive's top: "/")
        clr.b   -(a1)
.where: clr.b   (a1)
        movem.l (sp)+,d0/d4/a0
        rts

; A1 to the end of what was written at it
info_toend:
        tst.b   (a1)+
        bne.s   info_toend
        subq.l  #1,a1
        rts

; The folder in src_buf: "Contains: 3 items", and on a line of its own the size of all that is in
; it, in its folders too, at A1 (no line's end after it)
info_holds:
        movem.l d0-d2/d4/a0,-(sp)
        lea     txt_info_holds,a0
        jsr     copy_str
        moveq   #0,d4
.count: move.l  #src_buf,HOST+HOST_ARG0
        move.l  d4,HOST+HOST_ARG1
        move.l  #info_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .counted
        addq.l  #1,d4
        cmp.l   #9999,d4
        blo.s   .count
.counted:
        move.l  d4,d0
        jsr     put_number
        lea     txt_info_items,a0
        subq.l  #1,d4
        bne.s   .many
        lea     txt_info_item,a0
.many:  jsr     copy_str
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #info_buf,HOST+HOST_ARG1
        move.l  #HOST_DIRSIZE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d4
        bmi.s   .done
        move.b  #10,(a1)+
        lea     txt_info_size,a0
        jsr     copy_str
        tst.l   d4
        beq.s   .all
        lea     txt_info_over,a0
        jsr     copy_str
.all:   move.l  info_buf+8,d0
        cmp.l   #$7FFFFFFF,d0
        beq.s   .large
        jsr     format_size
        bsr     info_toend
        bra.s   .files
.large: move.l  info_buf+12,d1
        bsr     info_gb
.files: move.l  info_buf,d0
        bsr     info_files
.done:  clr.b   (a1)
        movem.l (sp)+,d0-d2/d4/a0
        rts

; Entry D0 of window A3 told about
info_one:
        movem.l d0-d4/a0-a2,-(sp)
        jsr     entry_source                    ; → src_buf its path, name_buf its name, D3 = 1 a folder
        jsr     entry_name                      ; → A0 (its size and its time before it)
        move.l  a0,a2
        lea     info_text,a1
        lea     txt_info_kind,a0
        jsr     copy_str
        move.l  a2,a0                           ; its kind: by its icon (a program, .n68, or an app)
        jsr     icon_of
        and.w   #15,d0
        cmp.w   #I_APP,d0
        bne.s   .kind
        move.l  a1,-(sp)
        move.l  a2,a0
        lea     ext_n68,a1
        jsr     has_ext
        move.l  (sp)+,a1
        beq.s   .program
        moveq   #INFO_APP,d0
        bra.s   .kind
.program:
        moveq   #I_APP,d0
.kind:  move.w  d0,info_kind
        lsl.w   #2,d0
        lea     info_kinds,a0
        move.l  (a0,d0.w),a0
        jsr     copy_str
        move.b  #10,(a1)+
        tst.w   d3
        bne.s   .folder
        lea     txt_info_size,a0                ; a file: its size, and in bytes where that says more
        jsr     copy_str
        move.l  -8(a2),d0
        jsr     format_size
        bsr     info_toend
        cmp.l   #1024,d0
        blo.s   .picture
        move.b  #' ',(a1)+
        move.b  #'(',(a1)+
        jsr     put_number
        lea     txt_info_bytes,a0
        jsr     copy_str
.picture:
        bsr     picture_dims                    ; a picture: how large
        beq.s   .when
        move.b  #10,(a1)+
        lea     txt_info_dims,a0
        jsr     copy_str
        jsr     put_number
        lea     txt_info_by,a0
        jsr     copy_str
        move.l  d1,d0
        jsr     put_number
        bra.s   .when
.folder:
        bsr     info_holds
.when:  move.b  #10,(a1)+
        lea     txt_info_changed,a0
        jsr     copy_str
        move.l  -4(a2),d0
        jsr     format_date
        bsr     info_toend
        move.b  #10,(a1)+
        bsr     info_where
        lea     name_buf,a2
        move.w  #1,info_single
        bsr     info_open
        movem.l (sp)+,d0-d4/a0-a2
        rts

; A window opened for what info_text says of the thing named A2, its icon info_kind; a beep if no
; window is free
info_open:
        movem.l d0-d7/a0-a3,-(sp)
        jsr     free_window
        bmi     .none
        move.l  d0,d7
        jsr     win_ptr
        move.l  a0,a3
        move.w  #1,W_FLAGS(a3)
        move.w  #KIND_INFO,W_KIND(a3)
        move.w  info_kind,W_VIEW(a3)
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_COUNT(a3)
        clr.l   W_SCROLL(a3)
        clr.l   W_CONTENT(a3)
        lea     W_HIST+INFO_NAME(a3),a1         ; its name, whole …
        move.l  a2,a0
        jsr     copy_str
        lea     W_HIST+INFO_PATH(a3),a1         ; (a file or a folder: where it is, for an app's own icon
        clr.b   (a1)                            ; and for another name; "" for the drive, the Trash, several)
        tst.w   info_single
        beq.s   .named
        clr.w   info_single
        lea     src_buf,a0
        jsr     copy_str
.named:
        bsr     info_title                      ; … and in its title
        lea     info_text,a0                    ; its lines
        lea     W_HIST(a3),a1
        jsr     copy_str
        bsr     info_measure                    ; → D4 the labels' width, D5 the widest value, D6 the lines
        move.w  d4,d2
        add.w   d5,d2
        add.w   #INFO_X*2+10,d2
        lea     W_HIST+INFO_NAME(a3),a0
        moveq   #1,d3
        jsr     text_width
        add.w   #INFO_TEXT+INFO_X,d0
        cmp.w   d2,d0
        ble.s   .w1
        move.w  d0,d2
.w1:    lea     W_PATH(a3),a0                   ; (room for its title between the bar's buttons)
        jsr     text_width
        add.w   #110,d0
        cmp.w   d2,d0
        ble.s   .w2
        move.w  d0,d2
.w2:    cmp.w   #230,d2
        bge.s   .w3
        move.w  #230,d2
.w3:    move.w  scr_w,d0
        sub.w   #16,d0
        cmp.w   d0,d2
        ble.s   .w4
        move.w  d0,d2
.w4:    move.w  d2,W_W(a3)
        mulu.w  #INFO_ROW,d6
        add.w   #TITLE_H+INFO_HEAD+10+8,d6
        move.w  d6,W_H(a3)
        move.w  d7,d1                           ; in the middle, each a little from the one before
        and.w   #3,d1
        mulu.w  #18,d1
        sub.w   #27,d1
        move.w  scr_w,d0
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   d1,d0
        move.w  d0,W_X(a3)
        move.w  scr_h,d0
        sub.w   d6,d0
        asr.w   #1,d0
        add.w   d1,d0
        move.w  d0,W_Y(a3)
        jsr     fit_window
        move.l  d7,d0
        jsr     push_front
        bra.s   .done
.none:  jsr     beep
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Info window A3's title from the name A2: "notes.txt Info" (a long one cut, not in the middle of a letter)
info_title:
        movem.l d0/a0-a1,-(sp)
        lea     W_PATH(a3),a1                   ; … and in its title: "notes.txt Info" (a long one cut,
        move.l  a2,a0                           ; not in the middle of a letter)
        moveq   #47,d0
.title: move.b  (a0)+,(a1)+
        dbeq    d0,.title
        bne.s   .cut
        subq.l  #1,a1
        bra.s   .titled
.cut:   move.b  (a0),d0                         ; (what comes next is the rest of a letter: that letter out)
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .titled
.utf:   move.b  -(a1),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .utf
.titled:
        lea     txt_info_title,a0
        jsr     copy_str
        movem.l (sp)+,d0/a0-a1
        rts

; A press at D0, D1 in Info window A3 (number D7): on the name of a file or a folder, the name is edited
; there, all of it chosen, as in a folder (Return keeps it, Esc forgets it)
info_press:
        movem.l d0-d2/a0-a2,-(sp)
        tst.b   W_HIST+INFO_PATH(a3)
        beq     .done
        cmp.w   #INFO_TEXT-4,d0
        blt     .done
        cmp.w   #TITLE_H+8,d1
        blt     .done
        cmp.w   #TITLE_H+12+FONT_H+4,d1
        bge     .done
        tst.w   edit_win
        bpl     .done
        bsr     info_last                       ; → A2 its name in its path ("notes.txt", "letters/")
        move.l  a2,a0
        moveq   #-1,d2
.len:   addq.w  #1,d2
        tst.b   (a0)+
        bne.s   .len
        cmp.w   #60,d2                          ; (as long as a name edited may be)
        bhs     .done
        move.l  a2,a0
        lea     edit_old,a1
        jsr     copy_str
        move.l  a2,a0
        lea     edit_buf,a1
        jsr     put_name
        move.l  a1,d0
        sub.l   #edit_buf,d0
        move.w  d0,edit_len
        move.w  d0,edit_cur
        move.w  #1,edit_all
        clr.w   edit_blink
        move.l  frame,edit_t0
        clr.l   edit_pending
        move.w  #-1,edit_entry
        move.w  d7,edit_win
        move.l  a3,a0
        jsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The last part of Info window A3's path → A2: a file's name, or a folder's with its /
info_last:
        move.l  a0,-(sp)
        lea     W_HIST+INFO_PATH(a3),a0
        move.l  a0,a2
.part:  tst.b   (a0)
        beq.s   .found
        cmp.b   #'/',(a0)+
        bne.s   .part
        tst.b   (a0)                            ; (a / at the end is the folder's own)
        beq.s   .found
        move.l  a0,a2
        bra.s   .part
.found: move.l  (sp)+,a0
        rts

; The name edited in Info window A3 ends (stop_edit's): D0 = 1 the file or folder gets it, 0 it is forgotten.
; Renamed, the window says so, windows on it follow it, and the folders are read again
info_renamed:
        movem.l d0-d3/a0-a2,-(sp)
        tst.w   d0
        beq     .redraw
        tst.w   edit_len                        ; no name, or a hidden one: not taken
        beq     .bad
        cmp.b   #'.',edit_buf
        beq     .bad
        lea     edit_old,a0                     ; as it was: nothing to do
        lea     name_buf,a1
        jsr     put_name
        lea     name_buf,a0
        lea     edit_buf,a1
        jsr     same_text
        beq     .redraw
        lea     W_HIST+INFO_PATH(a3),a0         ; from where it is, to the same folder under the new name
        lea     src_buf,a1
        jsr     copy_str
        moveq   #0,d3                           ; a folder?
        cmp.b   #'/',-1(a1)
        bne.s   .paths
        moveq   #1,d3
.paths: bsr     info_last                       ; → A2
        lea     W_HIST+INFO_PATH(a3),a0
        lea     dst_buf,a1
.dir:   cmp.l   a2,a0
        bhs.s   .dired
        move.b  (a0)+,(a1)+
        bra.s   .dir
.dired: lea     edit_buf,a0
        jsr     copy_str
        move.l  #src_buf,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  #HOST_RENAME,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bne.s   .bad
        jsr     followed                        ; (a folder: dst_buf gets its /)
        lea     dst_buf,a0
        lea     W_HIST+INFO_PATH(a3),a1
        jsr     copy_str
        lea     edit_buf,a0
        lea     W_HIST+INFO_NAME(a3),a1
        jsr     copy_str
        lea     W_HIST+INFO_NAME(a3),a2
        bsr     info_title
        jsr     reload_folders
        bra.s   .redraw
.bad:   jsr     beep
.redraw:
        move.l  a3,a0
        jsr     render_window
        st      dirty
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Window A3's lines after the first (its kind) → D4 the widest label, D5 the widest value, D6 how many
info_measure:
        movem.l d0-d1/d3/a0/a2,-(sp)
        moveq   #0,d4
        moveq   #0,d5
        moveq   #0,d6
        moveq   #0,d3
        lea     W_HIST(a3),a2
        bsr     info_label
        bsr     info_value
.line:  tst.b   d1
        beq.s   .done
        addq.w  #1,d6
        bsr     info_label
        lea     info_line,a0
        jsr     text_width
        cmp.w   d4,d0
        ble.s   .label
        move.w  d0,d4
.label: bsr     info_value
        lea     info_line,a0
        jsr     text_width
        cmp.w   d5,d0
        ble.s   .line
        move.w  d0,d5
        bra.s   .line
.done:  movem.l (sp)+,d0-d1/d3/a0/a2
        rts

; The line at A2: its label, to its colon, into info_line; A2 left at what it says. D0 is not kept
info_label:
        move.l  a1,-(sp)
        lea     info_line,a1
.copy:  move.b  (a2)+,d0
        beq.s   .ended
        move.b  d0,(a1)+
        cmp.b   #':',d0
        bne.s   .copy
        cmp.b   #' ',(a2)
        bne.s   .done
        addq.l  #1,a2
        bra.s   .done
.ended: subq.l  #1,a2
.done:  clr.b   (a1)
        move.l  (sp)+,a1
        rts

; … and what it says, to the line's end, into info_line; A2 left at the next line → D1 = 0 if it was the last
info_value:
        move.l  a1,-(sp)
        lea     info_line,a1
.copy:  move.b  (a2)+,d1
        beq.s   .last
        cmp.b   #10,d1
        beq.s   .done
        move.b  d1,(a1)+
        bra.s   .copy
.last:  subq.l  #1,a2
.done:  clr.b   (a1)
        move.l  (sp)+,a1
        rts

; Window A3, an Info window, drawn on its picture: the icon, the name and the kind, a line, then the
; labels in a column and what they say in another
render_info:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        jsr     set_clip
        bsr     info_measure                    ; → D4 the labels' width
        move.w  d4,d6
        moveq   #0,d0
        move.w  W_VIEW(a3),d0
        cmp.w   #INFO_APP,d0
        blo.s   .icon
        lea     W_HIST+INFO_PATH(a3),a0         ; an app: its own icon, if it has one
        lea     icon_path,a1
        jsr     copy_str
        jsr     app_icon                        ; → A0
        bpl.s   .own
        moveq   #I_APP,d0
.icon:  lsl.l   #8,d0
        lsl.l   #2,d0
        lea     icons,a0
        add.l   d0,a0
.own:
        moveq   #INFO_X,d0
        moveq   #TITLE_H+10,d1
        moveq   #32,d2
        moveq   #32,d3
        jsr     draw_pic
        jsr     win_num                         ; its name; being edited: in a box
        cmp.w   edit_win,d0
        bne.s   .name
        moveq   #INFO_TEXT,d0
        moveq   #TITLE_H+12,d1
        moveq   #0,d2
        jsr     draw_edit
        bra.s   .named
.name:  lea     W_HIST+INFO_NAME(a3),a0
        moveq   #INFO_TEXT,d0
        moveq   #TITLE_H+12,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
.named:
        lea     W_HIST(a3),a2                   ; the first line: its kind, under its name
        bsr     info_label
        bsr     info_value
        move.b  d1,d7
        lea     info_line,a0
        moveq   #INFO_TEXT,d0
        moveq   #TITLE_H+27,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
        moveq   #INFO_X,d0
        moveq   #TITLE_H+INFO_HEAD,d1
        move.w  W_W(a3),d2
        sub.w   #INFO_X*2,d2
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        jsr     fill_rect
        moveq   #TITLE_H+INFO_HEAD+10,d5
.line:  tst.b   d7
        beq.s   .done
        bsr     info_label
        lea     info_line,a0
        moveq   #INFO_X,d0
        move.w  d5,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
        bsr     info_value
        move.b  d1,d7
        lea     info_line,a0
        moveq   #INFO_X+10,d0
        add.w   d6,d0
        move.w  d5,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        jsr     draw_text
        add.w   #INFO_ROW,d5
        bra.s   .line
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The picture A2 (its name; its path in src_buf): its width → D0, its height → D1; Z set: it is not one, or not to be read
picture_dims:
        move.l  a0,-(sp)
        move.l  a2,a0
        jsr     is_picture
        bne   .no
        lea     info_buf,a0
        clr.l   (a0)
        move.l  #src_buf,HOST+HOST_ARG0         ; one of the old computers': the host makes a PNG of it, its start is enough
        move.l  a0,HOST+HOST_ARG1
        move.l  #32,HOST+HOST_ARG2
        clr.l   HOST+HOST_ARG3
        move.l  #HOST_PICREAD,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bpl.s   .read
        cmp.l   #ERR_NOT_PICTURE,HOST+HOST_RESULT
        bne.s   .no
        clr.l   HOST+HOST_ARG1                  ; … another: its own start
        move.l  #HOST_OPEN,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d1
        bmi.s   .no
        move.l  d1,HOST+HOST_ARG0
        move.l  a0,HOST+HOST_ARG1
        move.l  #32,HOST+HOST_ARG2
        move.l  #HOST_READ,HOST+HOST_CMD
        move.l  d1,HOST+HOST_ARG0
        move.l  #HOST_CLOSE,HOST+HOST_CMD
.read:  moveq   #0,d0
        moveq   #0,d1
        cmp.l   #"N68I",(a0)
        beq.s   .n68i
        cmp.l   #$89504E47,(a0)
        bne.s   .no
        move.l  16(a0),d0
        move.l  20(a0),d1
        bra.s   .done
.n68i:  move.w  IMG_W(a0),d0
        move.w  IMG_H(a0),d1
        bra.s   .done
.no:    moveq   #0,d0
.done:  move.l  (sp)+,a0
        tst.l   d0
        rts

txt_info_kind:  dc.b    "Kind: ",0
txt_info_size:  dc.b    "Size: ",0
txt_info_bytes: dc.b    " bytes)",0
txt_info_holds: dc.b    "Contains: ",0
txt_info_items: dc.b    " items",0
txt_info_dims:  dc.b    "Dimensions: ",0
txt_info_by:    dc.b    " x ",0
txt_info_over:  dc.b    "over ",0
txt_info_gb:    dc.b    " GB",0
txt_info_files: dc.b    " files)",0
txt_info_file:  dc.b    " file)",0
txt_info_item:  dc.b    " item",0
txt_info_nfiles: dc.b   " files",0
txt_info_nfile: dc.b    " file",0
txt_info_nfolders: dc.b " folders",0
txt_info_nfolder: dc.b  " folder",0
txt_info_title: dc.b    " Info",0
txt_info_top:   dc.b    "/",0
txt_info_free:  dc.b    "Free: ",0
txt_info_of:    dc.b    " of ",0
txt_info_changed:
                dc.b    "Modified: ",0
txt_info_where: dc.b    "Where: ",0
txt_ik_drive:   dc.b    "Drive",0
txt_ik_folder:  dc.b    "Folder",0
txt_ik_program: dc.b    "Program",0
txt_ik_app:     dc.b    "App",0
txt_ik_bas:     dc.b    "Basic program",0
txt_ik_src:     dc.b    "Source",0
txt_ik_text:    dc.b    "Text",0
txt_ik_pic:     dc.b    "Picture",0
txt_ik_music:   dc.b    "Music",0
txt_ik_file:    dc.b    "File",0
txt_ik_trash:   dc.b    "Trash",0
        even
info_kinds:                                     ; by the icon (I_DRIVE … I_TRASHFULL), then an app
        dc.l    txt_ik_drive,txt_ik_folder,txt_ik_program,txt_ik_bas,txt_ik_src,txt_ik_text
        dc.l    txt_ik_pic,txt_ik_music,txt_ik_file,txt_ik_trash,txt_ik_trash,txt_ik_app
