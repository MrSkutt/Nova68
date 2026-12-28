; Info: what the file or folder chosen in the window in front is, in a box (the right button's menu
; on it, File → Info, Cmd+I): its name the box's title, then its kind, its size (a folder: how many
; things are in it), when it was changed and where it is. The box is an alert, NovaOS's as the others.
; At the end of the code with Print's sheet and Shut Down: what is before it stays within a bsr's reach.

INFO_APP        equ     11                      ; (an app's kind: after the icons')

; Window A3's chosen entry told about; a beep if none is chosen
file_info:
        movem.l d0-d4/a0-a2,-(sp)
        move.w  W_SEL(a3),d0
        bmi     .cannot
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
.kind:  lsl.w   #2,d0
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
        bsr     .toend
        cmp.l   #1024,d0
        blo.s   .when
        move.b  #' ',(a1)+
        move.b  #'(',(a1)+
        jsr     put_number
        lea     txt_info_bytes,a0
        jsr     copy_str
        bra.s   .when
.folder:
        lea     txt_info_holds,a0               ; a folder: how many things are in it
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
.when:  move.b  #10,(a1)+
        lea     txt_info_changed,a0
        jsr     copy_str
        move.l  -4(a2),d0
        jsr     format_date
        bsr     .toend
        move.b  #10,(a1)+
        lea     txt_info_where,a0
        jsr     copy_str
        move.l  a1,d4
        jsr     win_dir                         ; "/" and the folder it is in, without the / at its end
        cmp.b   #'/',-1(a1)
        bne.s   .where
        move.l  a1,d0
        sub.l   d4,d0
        subq.l  #1,d0
        beq.s   .where                          ; (the drive's top: "/")
        clr.b   -(a1)
.where: clr.b   (a1)
        lea     info_text,a0
        sub.l   a1,a1                           ; (OK)
        lea     name_buf,a2                     ; its name the box's title
        moveq   #ALERT_INFO,d1
        rom     ROM_ALERT
        bra.s   .done
.cannot:
        jsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts
.toend: tst.b   (a1)+                           ; A1 to the end of what was written at it
        bne.s   .toend
        subq.l  #1,a1
        rts

txt_info_kind:  dc.b    "Kind: ",0
txt_info_size:  dc.b    "Size: ",0
txt_info_bytes: dc.b    " bytes)",0
txt_info_holds: dc.b    "Contains: ",0
txt_info_items: dc.b    " items",0
txt_info_item:  dc.b    " item",0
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
