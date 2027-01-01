; ════════════════════════════════════════════════════════════════════════
; Texts and tables
; ════════════════════════════════════════════════════════════════════════

menu_titles:                                    ; (the last four: those of the app in front, if it has them)
        dc.l    txt_m_novaos,txt_m_file,txt_m_new,txt_m_edit,txt_m_view,txt_m_apps,0,0,0,0
menu_items:
        dc.l    items_novaos,items_file,items_new,items_edit,items_view,apps_items,0,0,0,0
items_novaos:
        dc.w    ACT_ABOUT
        dc.l    txt_i_about
        dc.w    ACT_PANEL
        dc.l    txt_i_panel
        dc.w    ACT_SHORTCUTS
        dc.l    txt_i_shortcuts
        dc.w    ACT_SAVEDESK
        dc.l    txt_i_savedesk
        dc.w    0
        dc.l    0
        dc.w    ACT_EMPTY
        dc.l    txt_i_empty
        dc.w    0
        dc.l    0
        dc.w    ACT_LIST
        dc.l    txt_i_list
        dc.w    0
        dc.l    0
        dc.w    ACT_SHUTDOWN
        dc.l    txt_i_shutdown
        dc.w    -1
items_file:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_ASTEXT
        dc.l    txt_i_astext
        dc.w    ACT_BUILD
        dc.l    txt_i_build
        dc.w    ACT_CLOSE
        dc.l    txt_i_close
        dc.w    ACT_MINIMIZE
        dc.l    txt_i_minimize
        dc.w    0
        dc.l    0
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_DESKPIC
        dc.l    txt_i_deskpic
        dc.w    ACT_INPAINT
        dc.l    txt_i_inpaint
        dc.w    0
        dc.l    0
        dc.w    ACT_BACK
        dc.l    txt_i_back
        dc.w    ACT_FWD
        dc.l    txt_i_fwd
        dc.w    ACT_UP
        dc.l    txt_i_up
        dc.w    ACT_DRIVE
        dc.l    txt_i_drive
        dc.w    0
        dc.l    0
        dc.w    ACT_SHOWDISK                    ; (the disk in a real drive: realdisk.s)
        dc.l    txt_rd_show
        dc.w    ACT_READDISK
        dc.l    txt_rd_image
        dc.w    ACT_FORMATDISK
        dc.l    txt_rd_format
        dc.w    -1
items_new:                                      ; New: in the folder in front
        dc.w    ACT_NEWFOLDER
        dc.l    txt_n_folder
        dc.w    ACT_NEWFILE                     ; (a file of any name and kind)
        dc.l    txt_n_file
        dc.w    MENU_SUB                        ; (an empty disk's image, of a kind: a menu beside this one)
        dc.l    sub_disks
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWBAS
        dc.l    txt_n_bas
        dc.w    ACT_NEWASM
        dc.l    txt_n_asm
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWBASAPP                   ; (apps, and the form an app's window can be)
        dc.l    txt_n_basapp
        dc.w    ACT_NEWASMAPP
        dc.l    txt_n_asmapp
        dc.w    ACT_NEWFORM
        dc.l    txt_n_form
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWBASGAME                  ; (a game to start from)
        dc.l    txt_n_basgame
        dc.w    ACT_NEWASMGAME
        dc.l    txt_n_asmgame
        dc.w    -1
sub_disks:                                      ; New → Disk Image: the kinds of empty disks (HOST_DISKNEW)
        dc.l    txt_n_disk
        dc.w    ACT_BLANK0+DISK_PC720
        dc.l    txt_n_pc720
        dc.w    ACT_BLANK0+DISK_PC1440
        dc.l    txt_n_pc1440
        dc.w    ACT_BLANK0+DISK_ST720
        dc.l    txt_n_st720
        dc.w    ACT_BLANK0+DISK_AMIGA
        dc.l    txt_n_amiga
        dc.w    ACT_BLANK0+DISK_AMIGAFFS
        dc.l    txt_n_amigaffs
        dc.w    -1
items_edit:
        dc.w    ACT_UNDO
        dc.l    txt_i_undo
        dc.w    ACT_REDO
        dc.l    txt_i_redo
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    ACT_PASTE
        dc.l    txt_i_paste
        dc.w    0
        dc.l    0
        dc.w    ACT_SELALL
        dc.l    txt_i_selall
        dc.w    -1
items_view:
        dc.w    ACT_ICONS
        dc.l    txt_i_icons
        dc.w    ACT_LISTV
        dc.l    txt_i_listv
        dc.w    0
        dc.l    0
        dc.w    ACT_SORTNAME
        dc.l    txt_i_byname
        dc.w    ACT_SORTSIZE
        dc.l    txt_i_bysize
        dc.w    ACT_SORTDATE
        dc.l    txt_i_bydate
        dc.w    ACT_SORTREV
        dc.l    txt_i_reverse
        dc.w    0
        dc.l    0
        dc.w    ACT_REFRESH
        dc.l    txt_i_refresh
        dc.w    ACT_WHOLE
        dc.l    txt_i_whole
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWWIN
        dc.l    txt_i_newwin
        dc.w    -1

; Menus at the pointer (the right button, or Ctrl+click), without their keys
ctx_icons:                                      ; by the icon under the pointer
        dc.l    ctx_plain,ctx_folder,ctx_program,ctx_source,ctx_source,ctx_textfile,ctx_picture
        dc.l    ctx_plain,ctx_textfile,ctx_plain,ctx_plain
ctx_folder:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_FIND
        dc.l    txt_i_find
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_source:
        dc.w    ACT_ASTEXT
        dc.l    txt_i_astext
        dc.w    ACT_BUILD
        dc.l    txt_i_build
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_picture:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_INPAINT
        dc.l    txt_i_inpaint
        dc.w    ACT_DESKPIC
        dc.l    txt_i_deskpic
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_textfile:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_ASTEXT
        dc.l    txt_i_astext
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_program:                                    ; a program or an app (only a program is packed)
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_PACK
        dc.l    txt_i_pack
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_plain:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_RENAME
        dc.l    txt_i_rename
        dc.w    ACT_DUPLICATE
        dc.l    txt_i_duplicate
        dc.w    ACT_TRASH
        dc.l    txt_i_trash
        dc.w    0
        dc.l    0
        dc.w    ACT_CUT
        dc.l    txt_i_cut
        dc.w    ACT_COPY
        dc.l    txt_i_copy
        dc.w    -1
ctx_space:                                      ; a folder, where there is no icon
        dc.w    ACT_NEWFOLDER
        dc.l    txt_i_newfolder
        dc.w    ACT_NEWFILE
        dc.l    txt_i_newfile
        dc.w    MENU_SUB                        ; (what New makes from a template: a menu beside this
        dc.l    ctx_templates                   ;   one, which so has room on the smallest screen)
        dc.w    0
        dc.l    0
        dc.w    ACT_ICONS
        dc.l    txt_i_icons
        dc.w    ACT_LISTV
        dc.l    txt_i_listv
        dc.w    0
        dc.l    0
        dc.w    ACT_SORTNAME
        dc.l    txt_i_byname
        dc.w    ACT_SORTSIZE
        dc.l    txt_i_bysize
        dc.w    ACT_SORTDATE
        dc.l    txt_i_bydate
        dc.w    ACT_SORTREV
        dc.l    txt_i_reverse
        dc.w    0
        dc.l    0
        dc.w    ACT_UP
        dc.l    txt_i_up
        dc.w    ACT_FIND
        dc.l    txt_i_find
        dc.w    ACT_REFRESH
        dc.l    txt_i_refresh
        dc.w    0
        dc.l    0
        dc.w    ACT_PASTE
        dc.l    txt_i_paste
        dc.w    -1
ctx_templates:                                  ; the folder's New from Template: New's, after Folder and File
        dc.l    txt_i_template
        dc.w    ACT_NEWBAS
        dc.l    txt_n_bas
        dc.w    ACT_NEWASM
        dc.l    txt_n_asm
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWBASAPP
        dc.l    txt_n_basapp
        dc.w    ACT_NEWASMAPP
        dc.l    txt_n_asmapp
        dc.w    ACT_NEWFORM
        dc.l    txt_n_form
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWBASGAME
        dc.l    txt_n_basgame
        dc.w    ACT_NEWASMGAME
        dc.l    txt_n_asmgame
        dc.w    -1
ctx_window:                                     ; a window's title bar, and the other windows
        dc.w    ACT_CLOSE
        dc.l    txt_i_close
        dc.w    ACT_MINIMIZE
        dc.l    txt_i_minimize
        dc.w    -1
ctx_desk:                                       ; the desktop
        dc.w    ACT_PANEL
        dc.l    txt_i_panel
        dc.w    ACT_SAVEDESK
        dc.l    txt_i_savedesk
        dc.w    0
        dc.l    0
        dc.w    ACT_DRIVE
        dc.l    txt_i_drive
        dc.w    ACT_SHOWDISK
        dc.l    txt_rd_show
        dc.w    -1
ctx_drive:
        dc.w    ACT_OPENDESK
        dc.l    txt_i_open
        dc.w    ACT_INFO
        dc.l    txt_i_info
        dc.w    -1
ctx_dock:                                       ; the Dock's icons, by their kind
        dc.l    ctx_dockdrive,ctx_dockfav,ctx_dockwin,ctx_docktrash
ctx_dockdrive:
        dc.w    ACT_DOCKOPEN
        dc.l    txt_i_open
        dc.w    ACT_DOCKINFO
        dc.l    txt_i_info
        dc.w    -1
ctx_dockfav:
        dc.w    ACT_DOCKOPEN
        dc.l    txt_i_open
        dc.w    0
        dc.l    0
        dc.w    ACT_DOCKREMOVE
        dc.l    txt_i_remove
        dc.w    -1
ctx_dockwin:
        dc.w    ACT_DOCKOPEN
        dc.l    txt_i_open
        dc.w    ACT_DOCKCLOSE
        dc.l    txt_i_close
        dc.w    -1
ctx_docktrash:
        dc.w    ACT_DOCKOPEN
        dc.l    txt_i_open
        dc.w    ACT_DOCKINFO
        dc.l    txt_i_info
        dc.w    0
        dc.l    0
        dc.w    ACT_EMPTY
        dc.l    txt_i_empty
        dc.w    -1

about_lines:
        dc.l    txt_a1
        dc.w    1
        dc.l    txt_a2
        dc.w    0
        dc.l    txt_a3
        dc.w    0
        dc.l    about_build                     ; (the host's: HOST_BUILD)
        dc.w    0
        dc.l    0

; the extensions and their icons: "name",0, the icon
extensions:
        dc.b    "n68",0,I_APP
        dc.b    "app",0,I_APP
        dc.b    "bas",0,I_BAS
        dc.b    "s",0,I_SRC
        dc.b    "i",0,I_SRC
        dc.b    "asm",0,I_SRC
        dc.b    "py",0,I_SRC
        dc.b    "cs",0,I_SRC
        dc.b    "txt",0,I_TEXT
        dc.b    "md",0,I_TEXT
        dc.b    "cfg",0,I_TEXT
        dc.b    "png",0,I_PIC
        dc.b    "jpg",0,I_PIC
        dc.b    "n68i",0,I_PIC
        dc.b    "svg",0,I_PIC
        dc.b    "gif",0,I_PIC
        dc.b    "jpeg",0,I_PIC
        dc.b    "tif",0,I_PIC
        dc.b    "tiff",0,I_PIC
        dc.b    "tpa",0,I_PIC
        dc.b    "pi1",0,I_PIC
        dc.b    "pi2",0,I_PIC
        dc.b    "pi3",0,I_PIC
        dc.b    "pc1",0,I_PIC
        dc.b    "pc2",0,I_PIC
        dc.b    "pc3",0,I_PIC
        dc.b    "neo",0,I_PIC
        dc.b    "spu",0,I_PIC
        dc.b    "spc",0,I_PIC
        dc.b    "iff",0,I_PIC
        dc.b    "ilbm",0,I_PIC
        dc.b    "lbm",0,I_PIC
        dc.b    "img",0,I_PIC
        dc.b    "crg",0,I_PIC
        dc.b    "n68s",0,I_MUSIC
        dc.b    "amostrk",0,I_MUSIC
        dc.b    "amosinst",0,I_MUSIC
        dc.b    "wav",0,I_MUSIC
        dc.b    "mp3",0,I_MUSIC
        dc.b    "mod",0,I_MUSIC
        dc.b    "xm",0,I_MUSIC
        dc.b    "ym",0,I_MUSIC
        dc.b    "sid",0,I_MUSIC
        dc.b    "sndh",0,I_MUSIC
        dc.b    0

txt_m_novaos:   dc.b    "NovaOS",0
txt_m_file:     dc.b    "File",0
txt_i_about:    dc.b    "About NovaOS",0
txt_i_list:     dc.b    "Program List",0
txt_i_shutdown: dc.b    "Shut Down...",0
txt_i_open:     dc.b    "Open",0
txt_i_close:    dc.b    "Close Window",9,"Cmd+W",0
txt_i_minimize: dc.b    "Minimize",9,"Cmd+M",0
txt_i_remove:   dc.b    "Remove from Dock",0
txt_i_up:       dc.b    "Enclosing Folder",0
txt_i_find:     dc.b    "Find in Folder",0
txt_i_back:     dc.b    "Back",9,"Cmd+[",0
txt_i_fwd:      dc.b    "Forward",9,"Cmd+]",0
txt_i_drive:    dc.b    "Nova HD",0
txt_m_view:     dc.b    "View",0
txt_m_apps:     dc.b    "Apps",0
txt_m_new:      dc.b    "New",0
txt_n_folder:   dc.b    "Folder",9,"Shift+Cmd+N",0
txt_n_file:     dc.b    "File",0
txt_n_disk:     dc.b    "Disk Image",0
txt_n_pc720:    dc.b    "PC, 720 KB",0
txt_n_pc1440:   dc.b    "PC, 1.44 MB",0
txt_n_st720:    dc.b    "Atari ST, 720 KB",0
txt_n_amiga:    dc.b    "Amiga, 880 KB",0
txt_n_amigaffs: dc.b    "Amiga, 880 KB (FFS)",0
txt_nd_name:    dc.b    "Empty Disk",0
ext_nd_img:     dc.b    ".img",0
ext_nd_st:      dc.b    ".st",0
ext_nd_adf:     dc.b    ".adf",0
txt_n_bas:      dc.b    "Basic Program",0
txt_n_asm:      dc.b    "Assembler Source",0
txt_n_form:     dc.b    "Form",0
txt_n_basapp:   dc.b    "Basic App",0
txt_n_asmapp:   dc.b    "Assembler App",0
txt_n_basgame:  dc.b    "Basic Game",0
txt_n_asmgame:  dc.b    "Assembler Game",0
txt_noapps:     dc.b    "No apps in system/apps",0
txt_i_icons:    dc.b    "as Icons",0
txt_i_listv:    dc.b    "as List",0
txt_i_byname:   dc.b    "by Name",0
txt_i_bysize:   dc.b    "by Size",0
txt_i_bydate:   dc.b    "by Date Modified",0
txt_i_reverse:  dc.b    "Reverse Order",0
txt_i_newwin:   dc.b    "Folders in New Windows",0
txt_i_whole:    dc.b    "On the Whole Screen",9,"F",0
txt_i_refresh:  dc.b    "Refresh",9,"Cmd+U",0
txt_i_newfolder:
                dc.b    "New Folder",9,"Shift+Cmd+N",0
txt_i_info:     dc.b    "Info",9,"Cmd+I",0
txt_i_rename:   dc.b    "Rename",9,"F2",0
txt_i_duplicate:
                dc.b    "Duplicate",9,"Cmd+D",0
txt_i_pack:     dc.b    "Pack",0
txt_packed:     dc.b    "-packed.n68",0
txt_i_trash:    dc.b    "Move to Trash",9,"Cmd+Backspace",0
txt_m_edit:     dc.b    "Edit",0
txt_i_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_i_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_i_cut:      dc.b    "Cut",9,"Cmd+X",0
txt_i_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_i_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_i_selall:   dc.b    "Select All",9,"Cmd+A",0
txt_i_newfile:  dc.b    "New File",0
txt_i_template: dc.b    "New from Template",0
txt_untitled_file:
                dc.b    "untitled",0
ext_dotbas:     dc.b    ".bas",0
ext_dottxt:     dc.b    ".txt",0
ext_dots:       dc.b    ".s",0
ext_dotform:    dc.b    ".form",0
ext_dotn68:     dc.b    ".n68",0
txt_dotapp:     dc.b    ".app",0
txt_save:       dc.b    "Save",0
txt_i_empty:    dc.b    "Empty Trash",0
txt_i_astext:   dc.b    "Open as Text",0
txt_i_panel:    dc.b    "Control Panel",0
txt_i_shortcuts: dc.b   "Keyboard Shortcuts...",0
txt_i_deskpic:  dc.b    "Use as Desktop Picture",0
txt_i_inpaint:  dc.b    "Open in Paint",0
txt_p_desktop:  dc.b    "Desktop",0
txt_p_look:     dc.b    "Theme",0
txt_p_appearance: dc.b  "Appearance",0
txt_p_general:  dc.b    "General",0
txt_p_drives:   dc.b    "Drives",0
txt_p_dsound:   dc.b    "Drive Sounds",0
txt_p_dspeed:   dc.b    "Disk and CD Speed",0
txt_p_hspeed:   dc.b    "Hard Drive Speed",0
txt_p_dreal:    dc.b    "A Real Disk Is Read",0
txt_p_picture:  dc.b    "Picture",0
txt_p_drag:     dc.b    "Drag a picture here:",0
txt_p_drag2:    dc.b    "a PNG or a .n68i",0
txt_p_accent:   dc.b    "Accent Colour",0
txt_p_dclick:   dc.b    "Double-Click Speed",0
txt_p_tube:     dc.b    "Picture Tube",0
txt_p_monitor:  dc.b    "Monitor",0
txt_p_screen:   dc.b    "Screen",0
txt_p_dock:     dc.b    "Dock",0
txt_p_menus:    dc.b    "Menus",0
txt_s_look:     dc.b    "As the Theme",0
txt_s_shown:    dc.b    "Always Shown",0
txt_s_held:     dc.b    "Right Button",0
txt_s_always:   dc.b    "Always",0
txt_s_autohide: dc.b    "Auto-hide",0
txt_s_640:      dc.b    "640 x 360",0
txt_s_1280:     dc.b    "1280 x 720",0
txt_s_480:      dc.b    "640 x 480 (4:3)",0
txt_s_default:  dc.b    "Default",0
txt_s_off:      dc.b    "Off",0
txt_s_on:       dc.b    "On",0
txt_s_dfast:    dc.b    "Full Speed",0
txt_s_dslow:    dc.b    "As It Was",0
txt_s_dasked:   dc.b    "When Asked",0
txt_s_dputin:   dc.b    "When Put In",0
txt_s_standard: dc.b    "Standard",0
txt_s_subtle:   dc.b    "Subtle",0
txt_s_arcade:   dc.b    "Arcade",0
txt_s_oldtv:    dc.b    "Old TV",0
txt_s_sharp:    dc.b    "Sharp",0
txt_s_none:     dc.b    "None",0
txt_s_c64:      dc.b    "C64",0
txt_s_atari:    dc.b    "Atari",0
txt_s_tv:       dc.b    "TV",0
txt_s_vga:      dc.b    "VGA",0
txt_s_slow:     dc.b    "Slow",0
txt_s_medium:   dc.b    "Medium",0
txt_s_fast:     dc.b    "Fast",0
txt_left:       dc.b    "<",0
txt_right:      dc.b    ">",0
txt_i_build:    dc.b    "Build and Run",0
txt_build_title:
                dc.b    "Build Errors",0
txt_not_built:  dc.b    " could not be built",0
txt_show:       dc.b    "Show Line",0
ext_bas:        dc.b    "bas",0
ext_s:          dc.b    "s",0
txt_trash:      dc.b    "Trash",0
txt_trash_dir:  dc.b    ".trash/",0
txt_trash_top:  dc.b    "/.trash/",0
txt_untitled:   dc.b    "untitled folder",0
txt_untitled_app:
                dc.b    "untitled app",0
txt_untitled_game:
                dc.b    "untitled game",0
tpl_prgbas:     dc.b    "/system/templates/Basic Program.bas",0  ; New's templates
tpl_prgasm:     dc.b    "/system/templates/Assembler Source.s",0
tpl_prgform:    dc.b    "/system/templates/Form.form",0
tpl_basapp:     dc.b    "/system/templates/Basic App.bas",0
tpl_basform:    dc.b    "/system/templates/Basic App.form",0
tpl_asmapp:     dc.b    "/system/templates/Assembler App.s",0
tpl_basgame:    dc.b    "/system/templates/Basic Game.bas",0
tpl_asmgame:    dc.b    "/system/templates/Assembler Game.s",0
; New Game's pictures, copied beside it as they are: Basic's PNGs, the assembler's .n68i
                even
game_pics_bas:  dc.l    tplg_ship_png,tplg_star_png,tplg_rock_png,tplg_boom_png,0
game_pics_asm:  dc.l    tplg_ship_n68i,tplg_star_n68i,tplg_rock_n68i,tplg_boom_n68i,0
tplg_ship_png:  dc.b    "/system/templates/Game/ship_W16_H16_B2.png",0
tplg_star_png:  dc.b    "/system/templates/Game/star_W16_H16_B4.png",0
tplg_rock_png:  dc.b    "/system/templates/Game/rock_W16_H16_B1.png",0
tplg_boom_png:  dc.b    "/system/templates/Game/boom_W16_H16_B4.png",0
tplg_ship_n68i: dc.b    "/system/templates/Game/ship.n68i",0
tplg_star_n68i: dc.b    "/system/templates/Game/star.n68i",0
tplg_rock_n68i: dc.b    "/system/templates/Game/rock.n68i",0
tplg_boom_n68i: dc.b    "/system/templates/Game/boom.n68i",0
                even
txt_name_mark:  dc.b    "{name}",0                               ; (where the app's name goes in them)
txt_copy:       dc.b    " copy",0
txt_blank:      dc.b    0
txt_empty_title:
                dc.b    "Empty Trash",0
txt_ask1:       dc.b    "Empty the Trash?",0
txt_ask2:       dc.b    "What is in it is erased for good.",0
txt_cancel:     dc.b    "Cancel",0
txt_h_name:     dc.b    "Name",0
txt_h_size:     dc.b    "Size",0
txt_h_date:     dc.b    "Modified",0
txt_date_room:  dc.b    "0000-00-00 00:00",0    ; (the widest a date and a size are)
txt_size_room:  dc.b    "0000 KB",0
txt_dashes:     dc.b    "--",0
ext_png:        dc.b    "png",0
ext_app:        dc.b    "app",0
day_names:      dc.b    "SunMonTueWedThuFriSat"
month_names:    dc.b    "JanFebMarAprMayJunJulAugSepOctNovDec"
        even
ext_n68:        dc.b    "n68",0
txt_textname:   dc.b    "a.txt",0               ; (its app opens texts)
ext_n68i:       dc.b    "n68i",0
old_pics:       dc.b    "pi1",0,"pi2",0,"pi3",0,"pc1",0,"pc2",0,"pc3",0,"neo",0,"spu",0,"spc",0  ; (HOST_PICREAD's)
                dc.b    "iff",0,"ilbm",0,"lbm",0,"img",0,"crg",0,"gif",0,"jpg",0,"jpeg",0,"tif",0,"tiff",0,"tpa",0,0
ext_n68s:       dc.b    "n68s",0
apps_dir:       dc.b    "system/apps/",0        ; the apps that open files (APP_TYPES)
txt_subarrow:   dc.b    ">",0
repeat_keys:    dc.b    KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_BACKSPACE,KEY_DELETE,$2B,$4B,$4E,0
txt_k_develop:  dc.b    "Development",0         ; the Apps menu's kinds (APPF_KIND 1–8)
txt_k_graphics: dc.b    "Graphics",0
txt_k_music:    dc.b    "Music",0
txt_k_internet: dc.b    "Internet",0
txt_k_games:    dc.b    "Games",0
txt_k_tools:    dc.b    "Tools",0
txt_k_office:   dc.b    "Office",0
txt_k_system:   dc.b    "System",0
txt_k_basic:    dc.b    "Basic Apps",0
txt_k_basicprg: dc.b    "Basic Programs",0
txt_k_demos:    dc.b    "Demos",0
txt_k_asm:      dc.b    "Assembler Programs",0
ex_basic_dir:   dc.b    "examples/basic/",0     ; Basic's programs
ex_apps_dir:    dc.b    "examples/apps/",0      ; Basic's apps, a folder each
txt_demos_file: dc.b    "/examples/demos.txt",0 ; the demos the Apps menu lists
        even
kind_titles:    dc.l    txt_k_develop,txt_k_graphics,txt_k_music,txt_k_internet,txt_k_games
                dc.l    txt_k_tools,txt_k_system,txt_k_office,txt_k_basic,txt_k_basicprg,txt_k_demos
                dc.l    txt_k_asm
kind_order:     dc.b    1,2,3,4,5,8,6,7,9,10,12,11 ; (the order they are listed in: Office after Games)
                even
find_app_path:  dc.b    "system/apps/find.app",0
txt_drive:      dc.b    "Nova HD",0
txt_about_title:
                dc.b    "About NovaOS",0
txt_a1:         dc.b    "NovaOS 0.3",0
txt_a2:         dc.b    "A desktop for Nova 68",0
txt_a3:         dc.b    "68040 - 128 MB",0
txt_ok:         dc.b    "OK",0
txt_cfg:        dc.b    "novaos.cfg",0
mixer_path:     dc.b    "system/apps/mixer.app",0
shortcuts_path: dc.b    "system/apps/shortcuts.app",0
paint_path:     dc.b    "system/apps/paint.app",0
txt_mute:       dc.b    "Mute",0
txt_mixer:      dc.b    "Mixer...",0
txt_desktop:    dc.b    "desktop.inf",0
txt_i_savedesk: dc.b    "Save Desktop",0
empty:          dc.b    0
        even
