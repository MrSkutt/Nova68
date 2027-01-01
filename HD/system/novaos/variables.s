        bss
CFG_SIZE        equ     (8+12+2+LOOK_NAME+MIX_CFG+PATH_MAX+2+((DOCK_FAVS-1)*PATH_MAX)+(MAX_WIN*(CFG_WIN+2+APP_KEEPSIZE)))
frame:      ds.l    1
heap:       ds.l    1
sec_start:  ds.l    1                           ; the clock as this second started …
idle_start: ds.l    1                           ; … and IDLE_COUNT
nos_info:   ds.b    NI_LIST+(MAX_WIN*WI_SIZE)   ; NovaOS's information for apps (NI_…)
nos_pics:   ds.b    MAX_WIN*NP_SIZE             ; … and its windows' pictures (NP_…)
        even
app_mem:    ds.l    1                           ; the apps' rooms …
app_pool:   ds.l    1                           ; … and their size: all the RAM NovaOS does not take
app_path:   ds.b    PATH_ROOM
app_peek:   ds.l    18                          ; a program's header and the app's to its flags
app_title_buf: ds.b  28                          ; an app's title, read from its file
doc_path:   ds.b    PATH_ROOM                  ; a file given to an app (EV_FILE)
app_found:  ds.b    PATH_ROOM
app_a1:     ds.l    1                           ; an app's A1 as it answered (APP_LINE's line)
run_path:   ds.b    PATH_ROOM                  ; the program an app asked to be run (APP_RUN)
keep_tmp:   ds.b    APP_KEEPSIZE                ; what an app kept, from novaos.cfg
app_a0:     ds.l    1                           ; an app's A0 after its event routine
bar_app:    ds.l    1                           ; the menu of the app in front in the bar, or 0
bar_menus:  ds.w    1                           ; the menus in the bar: NovaOS's 6, and the app's
bar_w:      ds.w    1                           ; the screen's width they were laid out for
bar_folded: ds.w    1                           ; no room for the app's menus: those after its first are in it, as submenus
app_nmenus: ds.w    1                           ; the menus the app in front has
app_first:  ds.l    1                           ; its first menu's items, as its own
fold_items: ds.b    ((FOLD_MAX+1+APP_MENUS)*6)+2 ; … and with the others after them (bar_folded)
app_opened: ds.w    1                           ; the window open_app opened, or −1                  ; the app that opens a file ("/system/apps/…")
types_info: ds.b    ENTRY                       ; (an entry of system/apps/)
apps_items: ds.b    (APPS_MAX+KINDS_ALL+3)*6+2  ; the Apps menu's items: action.w, text.l; −1 after
apps_kinds: ds.b    APPS_MAX                    ; each app's kind (APPF_KIND), 0 none
KIND_MENU   equ     4+(APPS_MAX*6)+2
kind_at:    ds.w    1                           ; (the kind listed: its place in kind_order)
kind_menus: ds.b    (KINDS_ALL+1)*KIND_MENU         ; a submenu for each kind: its title, its apps
        even
sub_buf:    ds.l    1                           ; a submenu open beside the menu: drawn here …
sub_items:  ds.l    1                           ; … its items …
menu_list:  ds.l    1                           ; (while it is drawn or looked at: its items)
TYPE_MAX    equ     32
REP_DELAY   equ     24                          ; a key held: again after so many frames …
REP_EVERY   equ     2                           ; … then every so many
rep_key:    ds.w    1                           ; the key held that repeats (0 none) …
rep_t:      ds.w    1                           ; … its frames held …
rep_due:    ds.w    1                           ; … and pressed again this frame
key_held:   ds.w    1                           ; (its first byte) Ctrl, Shift, Alt, Cmd, left and right, as the
                                                ;   keys taken so far say …
key_mods:   ds.w    1                           ; … MOD_…, when the last one was pressed
type_time:  ds.l    1                           ; a name's start typed in a folder: when last …
type_len:   ds.w    1                           ; … and what
type_buf:   ds.b    TYPE_MAX
sub_open:   ds.w    1                           ; … the menu's item it is for (−1 none) …
sub_left:   ds.w    1                           ; … its place and size …
sub_top:    ds.w    1
sub_mw:     ds.w    1
sub_mh:     ds.w    1
sub_hover:  ds.w    1                           ; … and its item under the pointer
apps_files: ds.b    APPS_MAX*32                 ; its apps' files …
apps_names: ds.b    APPS_MAX*32                 ; … their names, as it shows them …
apps_dirs:  ds.b    APPS_MAX*64                 ; … and their folders, from the drive's top (with /)
app_dir:    ds.b    PATH_ROOM                  ; (a folder looked in for them …
app_name:   ds.b    40                          ; … and its app's name)
demos_buf:  ds.b    DEMOS_MAX                   ; (/examples/demos.txt)
icon_path:  ds.b    PATH_ROOM                  ; (an app whose icon is wanted: "/…")
ic_kind:    ds.b    ICONS_KEPT                  ; apps' icons kept: 0 none here, 1 an app without one, 2 its icon …
ic_next:    ds.w    1                           ; … the place the next goes …
ic_paths:   ds.b    ICONS_KEPT*PATH_ROOM        ; … whose …
ic_pics:    ds.b    ICONS_KEPT*ICON_BYTES       ; … and the icons
types_buf:  ds.b    TYPES_MAX+2                 ; an app's kinds of file (APP_TYPES)
tpl_buf:    ds.b    TPL_MAX+2                   ; a template read (New App)
        even
heap_start: ds.l    1                           ; where the heap starts, when NovaOS starts again
start_sp:   ds.l    1
entry_kind: ds.l    1
entry_code: ds.l    1
scr_size:   ds.l    1
screens:    ds.l    2
desk_buf:   ds.l    1
bar_buf:    ds.l    1
menu_buf:   ds.l    1
cv_buf:     ds.l    1
cv_screen:  ds.l    1
click_time: ds.l    1
press_turn: ds.l    1                           ; the loop's turn (frame) the button was last pressed in
repeat_at:  ds.l    1
edit_pending:
            ds.l    1                           ; a slow second click on a name: renamed at this frame
edit_t0:    ds.l    1                           ; the edit's last change: its cursor shows from then
double_time:
            ds.l    1
desk_pic_buf:
            ds.l    1                           ; the desktop's picture, its pixels
click_target:
            ds.l    1
scr_w:      ds.w    1
scr_h:      ds.w    1
back:       ds.w    1
dirty:      ds.w    1
cv_stride:  ds.w    1
clip_x0:    ds.w    1
clip_y0:    ds.w    1
clip_x1:    ds.w    1
clip_y1:    ds.w    1
calling:    ds.l    1                           ; the window whose app is being called (app_event)
blk_count:  ds.w    1                           ; the apps' blocks (MemAlloc) …
blks:       ds.b    MAX_BLK*BLK_SIZE            ; … in no order
alert_title: ds.l   1                           ; an app's alert: its title (its app's name) …
alert_pressed: ds.w 1                           ; … and its button held down (0 none)
ps_answer:  ds.l    1                           ; Print's sheet: where the app wants what is chosen, or 0 (the printer's) …
ps_cfg:     ds.l    1                           ; … the printer as it was set (HOST_PRNPAPER) …
ps_count:   ds.w    1                           ; … the pages there are (0: not known), the one shown (0: none) …
ps_shown:   ds.w    1
ps_printer: ds.w    1                           ; … what is chosen: 0 nine pins, 1 24 pins, 2 a laser printer,
ps_pages:   ds.w    1                           ;   0 all its pages, 1 the one shown, 2 from … to,
ps_from:    ds.w    1
ps_to:      ds.w    1
ps_copies:  ds.w    1
ps_paper:   ds.w    1                           ;   the pins' paper (HOST_PRNPAPER's), the page lying (1) or upright,
ps_land:    ds.w    1
ps_preview: ds.w    1                           ;   only looked at (its first byte)
ps_pressed: ds.w    1                           ; … its button held down (1 Print, 2 Cancel, 3 Preview), the mouse's button held
ps_held:    ds.w    1
ps_drop:    ds.w    1                           ; … the printers' list down, its row under the pointer (−1: none)
ps_hover:   ds.w    1
power_pending: ds.w 1                           ; the machine's power button was pressed (power.s): to be asked about
ps_buf:     ds.b    16
mouse_x:    ds.w    1
mouse_y:    ds.w    1
buttons:    ds.w    1
rbutton:    ds.w    1                           ; the right button, as it was
rmenu:      ds.w    1                           ; the button the menus are held out with (as ctx_held's), or 0,
rpress_x:   ds.w    1                           ; where it was pressed,
rpress_y:   ds.w    1
rgone:      ds.w    1                           ; and 1: no click any more (moved, or an app had it)
ctx_held:   ds.w    1                           ; a menu at the pointer opened by a button held: 2 the right, 1 Ctrl+click
ctx_px:     ds.w    1                           ; … and where the pointer was as it went down (let go
ctx_py:     ds.w    1                           ;   there, the menu stays: no item is chosen)
ctx_items:  ds.l    1                           ; its items
reload_path: ds.b   PATH_MAX                    ; an app the host asks to open again (HOST_APPRELOAD) …
reload_place: ds.w  1                           ; … its window's place to keep …
reload_keep: ds.w   1                           ; … and what it kept (in keep_tmp)
reload_x:   ds.w    1
reload_y:   ds.w    1
reload_w:   ds.w    1
reload_h:   ds.w    1
        even
unopened:   ds.l    1                           ; the app window being opened: drawn without it until EV_OPEN
ctx_app:    ds.w    1                           ; its items an app's (APP_POPUP): given to it
hist_tmp:   ds.b    PATH_MAX                    ; (a folder window's path, kept a moment)
fclip_has:  ds.w    1                           ; a file cut or copied, to be pasted:
fclip_move: ds.w    1                           ; (1 cut: moved)
drag_list:  ds.w    1                           ; the files dragged: how many, and each
            ds.b    FL_MAX*FL_ITEM
band_last:  ds.l    1                           ; the band: the pointer when it was drawn last
band_x:     ds.w    1                           ; where it was pressed (y in all the contents)
band_y:     ds.w    1
band_box:   ds.w    4                           ; left, top, right, bottom
cut_buf:    ds.b    PATH_MAX*2                  ; an entry's path, to find it among those cut
        even
sort_tmp:   ds.b    ENTRY                       ; an entry being put in its place (sort_entries)
clip_list:  ds.w    1                           ; the files cut or copied
            ds.b    FL_MAX*FL_ITEM
ctx_at_x:   ds.w    1                           ; where it opens: at the pointer, or under a box
ctx_at_y:   ds.w    1
ctx_flip:   ds.w    1                           ; (the box's height, to be above it instead)
ctx_minw:   ds.w    1                           ; as wide as the box, at least
drop_items: ds.w    3*LOOKS_MAX+1               ; a list's items, made (the looks' is the longest)
menu_left:  ds.w    1                           ; where the open menu is
menu_top:   ds.w    1
drag:       ds.w    1
drag_win:   ds.w    1
drag_dx:    ds.w    1
drag_dy:    ds.w    1
desk_sel:   ds.w    1
menu_open:  ds.w    1
menu_hover: ds.w    1
menu_mw:    ds.w    1
menu_mh:    ds.w    1
menu_x:     ds.w    MENUS
menu_end:   ds.w    1                           ; where the last menu's name ends, lit
list_size:  ds.w    1
list_date:  ds.w    1
list_room:  ds.w    1                           ; the room a size takes, in the look's letters
clock:      ds.w    1
busy:       ds.w    1
spin:       ds.w    1                           ; frames the busy pointer has turned
spin_pics:  ds.b    4*256                       ; it in four ways (spin_make)
waited:     ds.w    1                           ; frames since the pointer was drawn (pointer_vbl)
trash_full: ds.w    1
theme:      ds.w    1                           ; the Control Panel's settings: the desktop's colours
                                                ; (THEMES: the look's own),
accent:     ds.w    1                           ; the accent, the double-click (0 slow – 2 fast),
dclick:     ds.w    1                           ; the picture tube (0 the user's, 1 off, 2– a look)
tube:       ds.w    1                           ; and the monitor (0 the user's, 1 none, 2– one)
monitor:    ds.w    1
menu_way:   ds.w    1                           ; the menus: 0 the look's way, 1 always shown, 2 held
screen:     ds.w    1                           ; the screen's size: 0 640 × 360, 1 1280 × 720, 2 640 × 480
desk_has:   ds.w    1                           ; the desktop's picture: read, its size,
desk_pw:    ds.w    1
desk_ph:    ds.w    1
desk_tiled: ds.w    1                           ; small: tiled; or as large as covers the screen,
cov_w:      ds.w    1                           ; cut off as much at the left and the top
cov_h:      ds.w    1
cov_x:      ds.w    1
cov_y:      ds.w    1
panel_lit:  ds.w    1                           ; a picture dragged over the Control Panel's desktop
panel_tab:  ds.w    1                           ; the Control Panel's tab: 0 Appearance, 1 General, 2 Drives
look_count: ds.w    1                           ; the looks in system/themes …
look_shape:                                     ; … and its shapes (looks.s: look_shapes):
look_frame: ds.w    1                           ; the corners round (0) or square (1),
look_bar:   ds.w    1                           ; a title bar flat (0), raised (1), lined (2), dotted (3) or
                                                ;   striped (4),
look_buttons: ds.w  1                           ; its buttons dots (0), boxes (1), keys (2) or keys at the
                                                ;   right (3),
look_words: ds.w    1                           ; its name in the middle (0) or at the left (1),
look_shadow: ds.w   1                           ; shadows (0), none (1) or a line (2),
look_accent: ds.w   1                           ; an accent of its own (1–8) or not (0),
look_menus: ds.w    1                           ; the menus always shown (0), or held with the right button (1),
look_signs: ds.w    1                           ; what is on the boxes: squares (0), crosses (1), arrows (2) or
                                                ;   frames (3),
look_controls: ds.w 1                           ; the controls' corners round (0), square (1), or raised (2),
look_icons: ds.w    1                           ; the icons NovaOS's own (0) or a set's (1 bench, 2 sixteen),
look_pointer: ds.w  1                           ; and the pointer as well
look_desk:  ds.b    6                           ; the desktop's colours it brings: top, bottom
look_desks: ds.w    1                           ; (1: it does)
theme_was:  ds.w    1                           ; the desktop's colours and the accent before a look's own
accent_was: ds.w    1
look_mix:   ds.w    1                           ; (the one chosen's accent light: a percent)
look_ptrs:  ds.l    LOOKS_MAX                   ; … each one's name …
looks:      ds.b    LOOKS_MAX*LOOK_NAME         ; … the names, in the alphabet's order
look_name:  ds.b    LOOK_NAME                   ; the look chosen (a setting)
look_word:  ds.b    LOOK_WORD                   ; a role's name, read from its file
look_path:  ds.b    64
look_info:  ds.b    ENTRY                       ; (an entry of system/themes/)
        even
look_buf:   ds.b    LOOK_FILE_MAX               ; its file
look_font:  ds.b    LOOK_FONT                   ; the font it names (system/fonts/…n68f), or ""
            even
gui_font:   ds.b    GUI_FONT_MAX                ; that font, for the ROM's GuiFont
        even
desk_hover: ds.w    1                           ; a dragged icon over the drive (1) or the Trash (2)
drag_entry: ds.w    1
dragging:   ds.w    1
press_x:    ds.w    1
press_y:    ds.w    1
drop_win:   ds.w    1                           ; a folder a dragged icon would go into: lit
drop_entry: ds.w    1
edit_win:   ds.w    1                           ; the window whose entry's name is edited, −1 = none
edit_entry: ds.w    1
edit_len:   ds.w    1                           ; its bytes
edit_cur:   ds.w    1                           ; the cursor, a byte
edit_all:   ds.w    1                           ; all of it chosen: typing replaces it
edit_kind:  ds.w    1                           ; … and its kind + 1 (an Amiga's is named as its file when that is named)
edit_tail:  ds.l    1                           ; an ending the name keeps if it is typed without it (a new disk's image), 0 = none
edit_blink: ds.w    1
edit_box:   ds.w    4                           ; where its box is, in the window
edit_pend_win:
            ds.w    1
edit_pend_entry:
            ds.w    1
png_file:   ds.l    1
pic_cols:   ds.w    2048
new_windows:
            ds.w    1                           ; 0: a folder opens in its window, 1: in a new one
zcount:     ds.w    1
mini_count: ds.w    1                           ; the windows put away in the Dock …
mini_order: ds.b    MAX_WIN                     ; … in the order they went there
dock_buf:   ds.l    1                           ; the Dock drawn, the name over it
dock_favs:  ds.w    1                           ; its favourites after the drive …
dock_paths: ds.b    (DOCK_FAVS-1)*PATH_MAX      ; … their paths
dock_n:     ds.w    1                           ; its icons laid out
dock_nfav:  ds.w    1                           ; (those before the line)
dock_kind:  ds.b    DOCK_ITEMS                  ; 0 the drive, 1 a favourite, 2 a window, 3 the Trash
dock_ref:   ds.b    DOCK_ITEMS                  ; the favourite's number, the window's
dock_ix:    ds.w    DOCK_ITEMS                  ; each one's room: its left
dock_x:     ds.w    1                           ; the Dock's left, width, and each icon's room
dock_w:     ds.w    1
dock_slot:  ds.w    1
dock_hover: ds.w    1                           ; its icon pointed at, −1
dock_press: ds.w    1                           ; pressed, −1
dock_moved: ds.w    1                           ; the one pressed moved to another place
fav_tmp:    ds.b    PATH_MAX                    ; (a favourite's path, being moved)
dock_sel:   ds.w    1                           ; the one its menu is for
dock_lit:   ds.w    1                           ; a dragged icon over its Trash (1) or over it (2)
dock_hide:  ds.w    1                           ; it hides until the pointer is at the screen's bottom
dock_off:   ds.w    1                           ; how far down it is now: 0 out, DOCK_HIDDEN away
dock_menu:  ds.w    1                           ; the menu open is its
anim_win:   ds.w    1                           ; a window on its way into it or out of it, −1
anim_frame: ds.w    1
anim_out:   ds.w    1                           ; 1 out of it
anim_from:  ds.w    4                           ; x, y, w, h
anim_to:    ds.w    4
anim_now:   ds.w    4
dock_namebuf: ds.b  64
thumbs:     ds.b    MAX_WIN*DOCK_ICON*DOCK_ICON ; the windows' small pictures, 32 × 32 each
zorder:     ds.b    MAX_WIN
vol_x:      ds.w    1                           ; the speaker in the menu bar
vol_open:   ds.w    1                           ; its menu is the one open
mix_seen:   ds.b    MIX_CFG                     ; the mixer as novaos.cfg has it …
mix_now:    ds.b    MIX_CFG                     ; … and as it is
cfg_dirty:  ds.b    1                           ; the windows changed since novaos.cfg was written
clock_text: ds.b    24                          ; "Sat 13 Dec  15:27"
clock_date: ds.b    6                           ; year.w, month.b, day.b, weekday.b (HOST_TIME)
line_buf:   ds.b    64
title_buf:  ds.b    64
path_buf:   ds.b    PATH_MAX*2
src_buf:    ds.b    PATH_MAX*2                  ; file operations: the path from …
dst_buf:    ds.b    PATH_MAX*2                  ; … the path to …
dst_dir:    ds.b    PATH_MAX*2                  ; … in this folder
drop_name:  ds.b    ENTRY                       ; the folder files are dropped into, its name
        even
app_told:   ds.w    1                           ; the app whose window closes was asked (EV_CLOSE)
path_tmp:   ds.b    PATH_MAX*2
op_name:    ds.b    80                          ; the name it got
name_buf:   ds.b    80
watch_win:  ds.w    1                           ; the folder window looked at last (refresh.s) …
kept_marks: ds.l    MAX_ENTRIES                 ; … and the names of those chosen in one read again, summed
sel_name:   ds.b    80
edit_buf:   ds.b    64
edit_old:   ds.b    64
info_buf:   ds.b    ENTRY
info_text:  ds.b    400                         ; Info's lines
info_line:  ds.b    400                         ; … one of them, or a part of it, measured or drawn
        even
info_sum:   ds.l    4                           ; several chosen: their bytes, files and folders (info_many)
list_x:     ds.w    1                           ; a list's contents: their left …
list_w:     ds.w    1                           ; … and their width
icons_kept: ds.w    1                           ; the icons and the pointer as made are kept (1) …
icons_now:  ds.w    1                           ; … the set that is in their place now, 0 none …
pointer_now: ds.w   1                           ; … and the pointer's
pointer_made: ds.b  P_POINTER_W*P_POINTER_H     ; … the pointer as made …
icons_made: ds.b    ICONS*(1024+256)            ; … and the icons, large and small
disk_in:    ds.w    3                           ; a disk is in drive A, in the CD's, a hard disk's image is mounted
                                                ; (its folder is there)
disk_snd:   ds.w    1                           ; the frames the recording heard now has left, 0 none
disk_turn:  ds.w    1                           ; the recording of the drive reading that was heard last
disk_queue: ds.b    4                           ; those that wait (DISK_…), 0 after them
disk_set:   ds.b    1                           ; the Control Panel's Drives: bit 0 the drives are not heard,
            ds.b    1                           ; bit 1 a disk's and a CD's are as slow as they were, bit 2 the hard drive,
                                                ; bit 3 a real drive is watched: a disk put in it is read
disk_why:   ds.w    1                           ; a disk could not be read (1; 2 a hard disk's image), or there is no
                                                ; room for it (3, 4); 5 and on: a real disk's (realdisk.s): said by
                                                ; the main loop (disk_sound)
cp_real:    ds.w    1                           ; the copy's box tells of a real disk being read (realdisk.s)
rd_state:   ds.l    5                           ; … as HOST_FLOPPYSTEP tells it: track, tracks, bad sectors, kind, why
rd_text:    ds.b    160                         ; what is said of it afterwards
rd_real:    ds.w    1                           ; drive A's disk is the one in the real drive: 1 shown as it is, 2 by its image
rd_list:    ds.w    1                           ; only its list of files is being read (Show Real Disk)
rd_watch:   ds.w    1                           ; the host has been told to watch the real drive
rd_later:   ds.w    1                           ; what was changed on the real disk shown is not asked about by itself (Later, or it could not be written)
rd_seen:    ds.w    1                           ; … it has been seen changed once: asked about the next time
rd_out:     ds.w    1                           ; … and the disk has left its drive with that not written (said once)
disk_stat:  ds.l    2                           ; HOST_DISKSAVE's: the kilobytes what is on drive A's disk takes, and those it has
disk_say:   ds.b    240                         ; a box's text, made (how much more than the disk holds)
disk_src:   ds.b    PATH_MAX*2                  ; the image going in, while the disk before it is asked about
disk_own:   ds.w    2                           ; drive A's disk has an icon of its own (an Amiga's): its width and
disk_pic:   ds.b    DICON_W*DICON_H             ; height (0: none), and its picture in NovaOS's colours
dicon_w:    ds.w    1                           ; desk_icon: its picture's width …
dicon_h:    ds.w    1                           ; … and height
cp_all:     ds.l    2                           ; the copies at hand (copying.s): their files and bytes in all …
cp_done:    ds.l    2                           ; … and those of the copies made
cp_plan:    ds.l    4                           ; HOST_COPYSTART's answer: what there is to copy
cp_now:     ds.l    4                           ; HOST_COPYSTEP's: files done, in all, bytes done, in all
cp_shown:   ds.l    2                           ; what the box shows: how far, and the file
cp_win:     ds.w    1                           ; the box's window and one more, 0 none
cp_stop:    ds.w    1                           ; stopped: those that are left are not copied
cp_slow:    ds.w    1                           ; as slow as the drive was: 1 drive A, 2 the CD, 3 the hard drive; 0 at full speed
cp_held:    ds.w    1                           ; the mouse's button was down the frame before
cp_fast:    ds.w    1                           ; Full Speed was pressed: the copies left are not slowed
cp_name:    ds.b    64                          ; the file at hand
cp_text:    ds.b    96                          ; a line of the box
disk_clip:  ds.b    DISK_ROOM                   ; the recording heard
was_win:    ds.l    1                           ; keep_marks: the window whose choice is kept, 0 none
was_scroll: ds.l    1                           ; … how far it was scrolled
was_marks:  ds.b    MAX_ENTRIES/8               ; … a bit for each entry that was chosen
was_count:  ds.w    1                           ; … and how many it had
info_kind:  ds.w    1                           ; … and the icon of what is told about
info_single: ds.w   1                           ; info_open: it is one file or folder, its path in src_buf
open_why:   ds.w    1                           ; why an app was not opened: 1 no room in memory, 2 no window (0 another reason)
cannot_why: ds.w    1                           ; … kept for the box the main loop shows (cannot.s), 0 none …
cannot_title: ds.b  64                          ; … and its title: the app's file, "cannot be opened"
utf_buf:    ds.b    4
grad4:      ds.b    4
desk_pic:   ds.b    PATH_MAX                    ; the desktop's picture, from the drive's top
build_src:  ds.b    PATH_ROOM                   ; the source built last (from the drive's top)
        even
build_msg:  ds.b    HOST_BUILD_SIZE             ; its errors: the line.l, then the text
file_buf:   ds.b    PATH_ROOM
about_build:
            ds.b    64                          ; the host's build, as the About box shows it
        even
wins:       ds.b    MAX_WIN*W_SIZE
cfg_buf:    ds.b    CFG_SIZE
        even
list:       ds.l    (720*10)+1                  ; five colours a line, up to 720 lines
