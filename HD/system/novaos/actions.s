; ════════════════════════════════════════════════════════════════════════
; What things do
; ════════════════════════════════════════════════════════════════════════

; Action D0 (ACT_…)
do_action:
        movem.l d0-d3/a0/a3,-(sp)
        cmp.w   #ACT_MUTE,d0                    ; the volume's: all of it muted, or heard again
        bne.s   .notmute
        eor.l   #MIX_MUTED,AUD+AUD_GLOBAL+AUD_MIX_MASTER_FLAGS
        bsr     render_bar
        st      dirty
        bra     .done
.notmute:
        lea     mixer_path,a0
        cmp.w   #ACT_MIXER,d0                   ; the mixer, an app
        beq.s   .oneapp
        lea     shortcuts_path,a0
        cmp.w   #ACT_SHORTCUTS,d0               ; and Keyboard Shortcuts
        bne.s   .notmixer
.oneapp:
        bsr     find_app                        ; → D0: its window in front, if it is open
        bmi.s   .openone
        bsr     to_front
        bra     .done
.openone:
        bsr     open_app
        bra     .done
.notmixer:
        cmp.w   #ACT_APP0,d0                    ; the Apps menu's: an app
        blo.s   .notapp
        cmp.w   #ACT_APP0+APPS_MAX,d0
        bhs.s   .notapp
        sub.w   #ACT_APP0,d0
        bsr     open_listed_app
        bra     .done
.notapp:
        cmp.w   #ACT_EMPTY,d0
        bne.s   .notempty
        bsr     open_alert
        bra     .done
.notempty:
        cmp.w   #ACT_PANEL,d0
        bne.s   .notpanel
        bsr     open_panel
        bra     .done
.notpanel:
        cmp.w   #ACT_SAVEDESK,d0                ; Save Desktop
        bne.s   .notsavedesk
        bsr     save_desktop
        bra     .done
.notsavedesk:
        cmp.w   #ACT_WRITEDISK,d0               ; what was changed on the real disk shown, written to it: in its
        bne.s   .notkept                        ; icon's menu (in a window's it is an image that is written)
        cmp.l   #ctx_real,ctx_items
        bne.s   .notkept
        jsr     write_changes
        bra     .done
.notkept:
        cmp.w   #ACT_SHOWDISK,d0                ; the disk in a real drive shown in drive A
        bne.s   .notshown
        jsr     show_disk
        bra     .done
.notshown:
        cmp.w   #ACT_READDISK,d0                ; … or read into an image, and that put in drive A
        bne.s   .notreal
        jsr     read_disk
        bra     .done
.notreal:
        cmp.w   #ACT_FORMATDISK,d0              ; … or formatted: an empty disk written to it
        bne.s   .notformat
        jsr     format_disk
        bra     .done
.notformat:
        cmp.w   #ACT_IMAGEDISK,d0               ; the real disk that is shown: an image made of it
        bne.s   .notimaged
        jsr     image_disk
        bra     .done
.notimaged:
        cmp.w   #ACT_EJECT,d0                   ; the disk taken out of drive A
        bne.s   .noteject
        jsr     eject_disk
        bra     .done
.noteject:
        cmp.w   #ACT_OPENDESK,d0                ; the drive or the Trash, chosen on the desktop
        bne.s   .notopendesk
        move.w  desk_sel,d0
        beq     .done
        bsr     open_desk
        bra     .done
.notopendesk:
        cmp.w   #ACT_DOCKOPEN,d0                ; the Dock's menus: its icon opened
        bne.s   .notdockopen
        move.w  dock_sel,d0
        bsr     dock_open
        bra     .done
.notdockopen:
        cmp.w   #ACT_DOCKREMOVE,d0              ; a favourite taken out of it
        bne.s   .notdockrem
        bsr     dock_remove
        bra     .done
.notdockrem:
        cmp.w   #ACT_DOCKCLOSE,d0               ; a window put away there closed
        bne.s   .notdockclose
        moveq   #0,d0
        move.w  dock_sel,d0
        bmi     .done
        lea     dock_kind,a0
        cmp.b   #2,(a0,d0.w)
        bne     .done
        lea     dock_ref,a0
        move.b  (a0,d0.w),d0
        bsr     ask_close
        bra     .done
.notdockclose:
        cmp.w   #ACT_MINIMIZE,d0                ; the window in front into the Dock
        bne.s   .notmin
        bsr     front
        bmi     .done
        bsr     minimize
        bra     .done
.notmin:
        cmp.w   #ACT_TUBE0,d0                   ; the Control Panel's lists: a tube, a monitor
        blo.s   .notpanellist
        cmp.w   #ACT_MON0+MONITORS,d0
        bhs.s   .notpanellist
        bsr     panel_choice
        bra     .done
.notpanellist:
        cmp.w   #ACT_LOOK0,d0                   ; … and a look
        blo.s   .notlooklist
        cmp.w   #ACT_LOOK0+LOOKS_MAX,d0
        bhs.s   .notlooklist
        bsr     panel_choice
        bra     .done
.notlooklist:
        cmp.w   #ACT_BACK,d0                    ; back and forward in the folder in front
        blo.s   .notway
        cmp.w   #ACT_FWD,d0
        bhi.s   .notway
        move.w  d0,d2
        bsr     front
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .done
        cmp.w   #ACT_FWD,d2
        beq.s   .forward
        bsr     go_back
        bra     .done
.forward:
        bsr     go_fwd
        bra     .done
.notway:
        cmp.w   #ACT_CUT,d0                     ; Cut, Copy, Paste, Select All with a folder in front: files
        blo.s   .notfiles
        cmp.w   #ACT_SELALL,d0
        bhi.s   .notfiles
        move.w  d0,d2
        bsr     front
        bmi.s   .notfolder
        bsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .notfolder
        move.l  a0,a3
        move.w  d2,d0
        bsr     file_clip
        bra     .done
.notfolder:
        move.w  d2,d0
.notfiles:
        cmp.w   #ACT_NEWBASAPP,d0               ; a new app, in a folder of its own
        beq.s   .newapp
        cmp.w   #ACT_NEWASMAPP,d0
        bne.s   .notnewapp
.newapp:
        bsr     new_app
        bra     .done
.notnewapp:
        cmp.w   #ACT_NEWBASGAME,d0              ; a new game, in a folder of its own
        beq.s   .newgame
        cmp.w   #ACT_NEWASMGAME,d0
        bne.s   .notnewgame
.newgame:
        bsr     new_game
        bra     .done
.notnewgame:
        cmp.w   #ACT_NEWBAS,d0                  ; a new source, in the folder in front
        blo.s   .notnewsrc
        cmp.w   #ACT_NEWFORM,d0
        bhi.s   .notnewsrc
        bsr     new_source
        bra     .done
.notnewsrc:
        cmp.w   #ACT_UNDO,d0                    ; the Edit menu with an app in front: its keys
        blo.s   .notedit
        cmp.w   #ACT_SELALL,d0
        bhi.s   .notedit
        bsr     edit_to_app
        bra     .done
.notedit:
        cmp.w   #ACT_ABOUT,d0
        bne.s   .notabout
        bsr     open_about
        bra     .done
.notabout:
        cmp.w   #ACT_SHUTDOWN,d0
        bne.s   .notshut
        jsr     shut_ask
        bra     .done
.notshut:
        cmp.w   #ACT_LIST,d0
        bne.s   .notlist
        bsr     leave_apps                      ; the ROM's program list (the apps told first)
        bsr     save_cfg
        jsr     power_leave
        sub.l   a0,a0
        rom     ROM_SETVBLHOOK
        moveq   #0,d1
        rom     ROM_EXIT
        bra     .done
.notlist:
        cmp.w   #ACT_DRIVE,d0
        bne.s   .notdrive
        lea     empty,a0
        bsr     open_window
        bra     .done
.notdrive:
        cmp.w   #ACT_NEWWIN,d0                  ; the setting: folders in new windows or not, kept
        bne.s   .notnew
        eor.w   #1,new_windows
        bsr     save_cfg
        bra     .done
.notnew:
        cmp.w   #ACT_REFRESH,d0
        bne.s   .notrefresh
        jsr     refresh_folders
        bra     .done
.notrefresh:
        cmp.w   #ACT_WHOLE,d0
        bne.s   .notwhole
        jsr     whole_picture
        bra     .done
.notwhole:
        jsr     info_other                      ; Info for the drive or the Trash
        beq     .done
        move.w  d0,d2
        bsr     front
        bmi     .nowin
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #ACT_SORTNAME,d2                ; the front folder in another order
        blo.s   .notsort
        cmp.w   #ACT_SORTREV,d2
        bhi.s   .notsort
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .done
        move.w  W_SORT(a3),d0                   ; the other way round
        eor.w   #SORT_REVERSE,d0
        cmp.w   #ACT_SORTREV,d2
        beq.s   .sorted
        move.w  d2,d0                           ; by name, size or date, the right way round
        sub.w   #ACT_SORTNAME,d0
.sorted:
        bsr     sort_folder
        bra     .done
.notsort:
        cmp.w   #ACT_ICONS,d2                   ; the front folder as icons or as a list
        beq.s   .view
        cmp.w   #ACT_LISTV,d2
        bne.s   .notview
.view:  cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .done
        moveq   #0,d0
        cmp.w   #ACT_LISTV,d2
        bne.s   .setview
        moveq   #1,d0
.setview:
        cmp.w   W_VIEW(a3),d0
        beq     .done
        move.w  d0,W_VIEW(a3)
        st      cfg_dirty
        clr.l   W_SCROLL(a3)
        bsr     show_entry
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notview:
        cmp.w   #ACT_CLOSE,d2
        bne.s   .notclose
        bsr     ask_close
        bra     .done
.notclose:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .cannot
        cmp.w   #ACT_NEWFOLDER,d2
        bne.s   .notmk
        bsr     new_folder
        bra     .done
.notmk: cmp.w   #ACT_NEWFILE,d2
        bne.s   .notmkfile
        bsr     new_file
        bra     .done
.notmkfile:
        cmp.w   #ACT_BLANK0,d2                  ; New → Disk Image: an empty disk of that kind
        blo.s   .notblank
        cmp.w   #ACT_BLANK0+DISK_KINDS,d2
        bhs.s   .notblank
        move.w  d2,d0
        sub.w   #ACT_BLANK0,d0
        bsr     new_disk
        bra     .done
.notblank:
        cmp.w   #ACT_FIND,d2                    ; Find, in the folder chosen or in this one
        bne.s   .notfind
        bsr     find_in
        bra     .done
.notfind:
        cmp.w   #ACT_RENAME,d2
        bne.s   .notren
        move.w  W_SEL(a3),d0
        bmi     .cannot
        bsr     show_entry
        bsr     start_edit
        bra     .done
.notren:
        cmp.w   #ACT_DUPLICATE,d2
        bne.s   .notdup
        bsr     duplicate
        bra     .done
.notdup:
        cmp.w   #ACT_PACK,d2
        bne.s   .notpack
        bsr     pack_program
        bra     .done
.notpack:
        cmp.w   #ACT_INSERT,d2                  ; a disk's image into drive A
        bne.s   .notinsert
        jsr     insert_disk
        bra     .done
.notinsert:
        cmp.w   #ACT_WRITEDISK,d2               ; … or written to the disk in the real drive
        bne.s   .notwrite
        jsr     write_disk
        bra     .done
.notwrite:
        cmp.w   #ACT_INFO,d2                    ; what it is, in a box
        bne.s   .notinfo
        jsr     file_info
        bra     .done
.notinfo:
        cmp.w   #ACT_TRASH,d2
        bne.s   .nottr
        bsr     to_trash
        bra     .done
.nottr: cmp.w   #ACT_ASTEXT,d2                  ; any file as text
        bne.s   .notastext
        move.w  W_SEL(a3),d0
        bmi     .cannot
        bsr     entry_path                      ; → A0, D1 its icon
        cmp.w   #I_FOLDER,d1
        beq     .cannot
        moveq   #0,d3
        bsr     open_text
        bra     .done
.notastext:
        cmp.w   #ACT_BUILD,d2                   ; a source, Basic or assembler, built and run
        bne.s   .notbuild
        move.w  W_SEL(a3),d0
        bmi     .cannot
        bsr     entry_path
        bsr     is_source
        bne     .cannot
        bsr     build_run
        bra     .done
.notbuild:
        cmp.w   #ACT_DESKPIC,d2                 ; a picture on the desktop
        bne.s   .notdesk
        move.w  W_SEL(a3),d0
        bmi     .cannot
        bsr     entry_path
        bsr     set_desk_pic
        bra     .done
.notdesk:
        cmp.w   #ACT_INPAINT,d2                 ; a picture in Paint, to be changed (a double-click
        bne.s   .notpaint                       ; shows it)
        move.w  W_SEL(a3),d0
        bmi     .cannot
        bsr     entry_path                      ; → A0, D1 its icon
        cmp.w   #I_PIC,d1
        bne     .cannot
        lea     paint_path,a1
        moveq   #0,d3
        jsr     open_in_app
        bra     .done
.notpaint:
        cmp.w   #ACT_UP,d2
        bne.s   .notup
        bsr     go_up
        bra.s   .done
.notup: cmp.w   #ACT_OPEN,d2
        bne.s   .done
        move.w  W_SEL(a3),d0
        bmi.s   .done
        bsr     open_entry
        bra.s   .done
.nowin: cmp.w   #ACT_OPEN,d2                    ; no window: the drive or the Trash, if chosen
        bne.s   .cannot
        move.w  desk_sel,d0
        beq.s   .done
        bsr     open_desk
        bra.s   .done
.cannot:
        cmp.w   #ACT_NEWFOLDER,d2               ; the file actions need a folder in front
        blo.s   .done
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Entry D0 of window A3 opened: a folder in a window, a program started, other files not yet
open_entry:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  W_ENT(a3),a2
        mulu.w  #ENTRY,d0
        lea     8(a2,d0.l),a2                   ; its name
        lea     path_buf,a1                     ; its path: the window's, then its name
        lea     W_PATH(a3),a0
.dir:   move.b  (a0)+,(a1)+
        bne.s   .dir
        subq.l  #1,a1
        move.l  a2,a0
.name:  move.b  (a0)+,(a1)+
        bne.s   .name
        move.l  a2,a0
        bsr     icon_of
        cmp.w   #I_FOLDER,d0
        bne.s   .notfolder
        move.w  new_windows,d1                  ; a new window, or this one; Cmd, Ctrl or Alt: the other
        move.w  INP+INP_MODS,d0
        and.w   #INP_CTRL_KEY|INP_GUI|INP_ALT,d0
        beq.s   .asset
        eor.w   #1,d1
.asset: lea     path_buf,a0
        tst.w   d1
        beq.s   .here
        bsr     open_window
        bra     .done
.here:  bsr     go_into
        bra     .done
.notfolder:
        bsr     open_file
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; The file path_buf opened as a double-click opens it: D0 its icon, A2 its name
open_file:
        movem.l d0-d1/d3/a0-a2,-(sp)
        cmp.w   #I_APP,d0
        bne.s   .other
        move.l  a2,a0                           ; an app (.app): in a window; a program: run
        lea     ext_app,a1
        bsr     has_ext
        beq.s   .isapp
        lea     path_buf,a0                     ; (a .n68 that is an app: built before apps were .app)
        bsr     is_app_file
        bne.s   .launch
.isapp: lea     path_buf,a0
        bsr     open_app
        bra     .done
.launch:
        lea     path_buf,a0
        bsr     launch
        bra     .done
.other: move.l  a2,a0                           ; an app's kind of file (its APP_TYPES): opened
        bsr     app_for                         ; with that app
        bne.s   .builtin
        lea     path_buf,a0
        moveq   #0,d3
        bsr     open_in_app
        bra     .done
.builtin:
        move.l  a2,a0                           ; Basic or assembler: built, if it has to be, and
        bsr     is_source                       ; run; with Cmd, Ctrl or Alt, shown as text
        bne.s   .notbas
        move.w  INP+INP_MODS,d1
        and.w   #INP_CTRL_KEY|INP_GUI|INP_ALT,d1
        bne     .text
        lea     path_buf,a0
        bsr     build_run
        bra     .done
.notbas:
        cmp.w   #I_PIC,d0                       ; a picture: PNG, .n68i, the ST's or the Amiga's
        bne.s   .notpic
        bsr     is_picture
        bne.s   .cannot
.pic:   lea     path_buf,a0
        bsr     open_picture
        bra.s   .done
.notpic:
        cmp.w   #I_MUSIC,d0                     ; a song with no app to play it (the player gone)
        beq.s   .cannot
.text:  lea     path_buf,a0                     ; the rest as text: the app for texts
        moveq   #0,d3
        bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d1/d3/a0-a2
        rts

; The file or folder A0 (from the drive's top) opened as a double-click opens it, a folder in a
; window of its own (the Dock's favourites)
open_path:
        movem.l d0-d1/a0-a2,-(sp)
        lea     path_buf,a1
        bsr     copy_str
        lea     path_buf,a0
        bsr     icon_of
        cmp.w   #I_FOLDER,d0
        bne.s   .file
        lea     path_buf,a0
        bsr     open_window
        bra.s   .done
.file:  lea     path_buf,a2                     ; its name: after the last /
        move.l  a2,a0
.part:  move.b  (a0)+,d1
        beq.s   .named
        cmp.b   #'/',d1
        bne.s   .part
        move.l  a0,a2
        bra.s   .part
.named: move.l  a2,a0
        bsr     icon_of
        bsr     open_file
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; Window A3 shows the folder above its own
go_up:  st      cfg_dirty
        movem.l d0/a0-a1,-(sp)
        lea     W_PATH(a3),a0
        tst.b   (a0)
        beq.s   .done
        tst.w   W_HN(a3)                        ; (on its way: where it was, if it has none yet)
        bne.s   .onway
        bsr     hist_start
.onway: bsr     cut_path
        bsr     hist_push
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Window A3's folder (W_PATH, not the drive's top) cut to the folder it is in
cut_path:
        movem.l a0-a1,-(sp)
        lea     W_PATH(a3),a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #2,a1                           ; the last /
.back:  cmp.l   a0,a1
        beq.s   .cut
        cmp.b   #'/',-1(a1)
        beq.s   .cut
        subq.l  #1,a1
        bra.s   .back
.cut:   clr.b   (a1)
        movem.l (sp)+,a0-a1
        rts

; Starts the program A0 (a path from the drive's top): the windows kept, the busy pointer shown
launch: movem.l d0-d1/a0,-(sp)
        bsr     leave_apps                      ; (the apps told first: changes saved)
        bsr     save_cfg
        move.w  #1,busy
        bsr     draw_pointer
        rom     ROM_WAITVBL
        jsr     power_leave
        sub.l   a0,a0                           ; (NovaOS's code is gone when the next one is loaded)
        rom     ROM_SETVBLHOOK
        movem.l (sp),d0-d1/a0
        rom     ROM_RUN                         ; returns only if it cannot
        lea     pointer_vbl,a0
        rom     ROM_SETVBLHOOK
        clr.w   busy
        bsr     beep
        movem.l (sp)+,d0-d1/a0
        rts

; A short sound: something cannot be done
beep:   movem.l d0/a0,-(sp)
        lea     AUD+(31*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  #64<<16,AUD_PITCH(a0)
        move.l  #30<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #180<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #60<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts
