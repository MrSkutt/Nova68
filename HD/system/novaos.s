; NovaOS: a desktop for Nova 68, in 68040 assembler.
;
; The ROM starts it when the machine starts without a program (hold Shift for the ROM's
; program list). A menu bar with a clock, the drive on the desktop, and windows onto its
; folders: they are dragged by their title bars, sized from their bottom right corner,
; scrolled with the wheel, brought to the front with a click and closed with the red
; button. A double-click opens a folder, a Basic program or an assembler source (built into a
; program beside it by the host's BUILD, if that is older, and run; its errors shown, and the
; line they are on; with Cmd, Ctrl or Alt, shown as text), a text (includes, notes) in a window
; that shows it with its lines numbered, a picture (PNG, read by png.s, or .n68i),
; a song (.n68s) in a little player, or starts a program: the ROM
; runs it (ROM_RUN), and when it ends, starts NovaOS again, which finds its windows as they
; were (novaos.cfg). The green button, or a double-click on the title bar, makes a window as
; large as the screen and back; View shows a folder as icons or as a list with sizes and dates.
;
; How it is drawn: each window keeps its own picture in memory, drawn by the CPU when what
; is in it changes. The screen is put together by the blitter whenever something moves:
; the desktop, then each window from the back to the front with its shadow, then the menu
; bar and an open menu, into the screen not shown, which is shown at the next frame. The
; desktop's colour (0) and the shadows' (1) are set on every line by the line list, a
; gradient that costs nothing. The pointer is a sprite.
;
; Files: New has Folder and File (an empty file, its name and extension typed: file_ops.s); File has
; Rename (or F2, or a slow second click on a chosen name), Duplicate
; and Move to Trash. An icon dragged to another folder is copied there (with Cmd/Ctrl held: moved),
; and dragged to the Trash, moved there. The Trash is the hidden folder .trash at the drive's top,
; emptied for good by Empty Trash in the NovaOS menu, after asking.
;
; Texts open in the editor, an app (system/apps/editor.s), a window for each file. File's New Basic
; Program and New Assembler Source make sources that run, in the folder in front.
;
; Apps (system/apps/, see the manual's Apps) run in NovaOS's windows: NovaOS calls them with what
; happens (EV_…), shows their menu in the menu bar while they are in front, gives them the Edit
; menu as keys, keeps what they ask it to keep in novaos.cfg, and runs the programs they ask for.
;
; Save Desktop (in the NovaOS menu) keeps the windows as they are in desktop.inf, as on the Atari:
; switched on, or after a hard reset (Shift+F12), NovaOS opens them so. After a reset (F12) or a
; program, the windows are as they were last (novaos.cfg, which also keeps the settings).
;
; The Control Panel (in the NovaOS menu) sets the desktop's colours and a picture on it (dragged
; onto its little desktop, or File's Use as Desktop Picture), the accent colour, how quick a
; double-click is, the picture tube and monitor the host shows, and the screen's size, kept in
; novaos.cfg.
;
; The keys: Return opens what is chosen, Backspace goes up a folder, the arrows choose,
; Cmd/Ctrl+W closes the front window, Cmd+Shift+N makes a folder, Cmd+D duplicates,
; Cmd+Backspace moves to the Trash, F2 renames, Esc closes a menu.
;
; The screen's size is the Control Panel's: 640 × 360, 1280 × 720 or 640 × 480. Everything is
; laid out from the video chip's size; a new size starts NovaOS again, its windows kept.
;
;
; The source: this file has NovaOS's sizes, its start and its main loop; the rest is in
; system/novaos/, a file for each part (memory, compose, canvas, desktop, menus, windows, apps,
; mouse, keys, actions, file_ops, dock, panel, config …), included below in the order they are
; assembled in, as if they were one file. The data and its pictures (incbin) stay here, so that
; their paths are the same for every assembler.
;
; Build:  python3 tools/assets/system/make_assets.py   (the pictures, already made)
;         rmac -p -m68040 -i../../sdk -o novaos.n68 novaos.s

        include "nova68.i"
        include "assets.i"

MENU_H          equ     19                      ; the menu bar
TITLE_H         equ     22                      ; a window's title bar
SB_W            equ     10                      ; its scroll bar
GRIP            equ     14                      ; the corner that sizes it
MIN_W           equ     180
MIN_H           equ     110
CELL_W          equ     84                      ; an icon and its name in a window
CELL_H          equ     62
MAX_WIN         equ     12
MAX_BLK         equ     256                     ; the apps' blocks (MemAlloc)
BLK_ADDR        equ     0                       ; L  a block: where it is …
BLK_LEN         equ     4                       ; L  … its size …
BLK_OWNER       equ     8                       ; L  … and its window (0: none)
BLK_SIZE        equ     12
MAX_ENTRIES     equ     1024                    ; (HVSC has folders of hundreds)
ENTRY           equ     64                      ; as HOST_DIRINFO writes it: size.l, time.l, name
PATH_ROOM       equ     256                     ; … room for a folder's path and a name in it
PATH_MAX        equ     128
HIST_MAX        equ     8                       ; a folder window's way, back and forward
FL_MAX          equ     256                     ; a list of files (dragged, cut or copied): files …
FL_NAME         equ     (PATH_MAX*2)            ; … each its path (as src_buf has it), its name …
FL_DIR          equ     (FL_NAME+80)            ; … and whether it is a folder
FL_ITEM         equ     (FL_DIR+2)
DOUBLE          equ     28                      ; frames between the clicks of a double-click
MENU_BUF_W      equ     256
MENU_BUF_H      equ     512                     ; (File's is taller than 256)
ITEM_H          equ     17
SEP_H           equ     7
SPR_POINTER     equ     255
SPR_DRAG        equ     254                     ; an icon being dragged
EDIT_MAX        equ     50                      ; a name's bytes, at most
ALERT_W         equ     330                     ; Empty Trash's question
ALERT_H         equ     122
ERRORS_W        equ     440                     ; a build's errors
ERRORS_H        equ     140
ALERT_TRASH     equ     0                       ; an alert's kind, in W_VIEW
ALERT_BUILD     equ     1
ALERT_APP       equ     2                       ; an app's (ROM_ALERT): the ROM's layout, drawn by the ROM
ALERT_PRINT     equ     3                       ; Print's sheet (ROM_PRINTASK: printsheet.s)
ALERT_COPY      equ     4                       ; a copy that takes a while: how far it is (copying.s)
HOST_BUILD_SIZE equ     256                     ; BUILD's buffer
DRIVE_W         equ     64                      ; the drive's place on the desktop
DICON_W         equ     DRIVE_W                 ; a disk's own icon on the desktop: no larger than this
DICON_H         equ     40
DOCK_ICON       equ     32                      ; the Dock: an icon
DOCK_SLOT       equ     40                      ; an icon's room (less when there are many)
DOCK_H          equ     42                      ; its height
DOCK_GAP        equ     3                       ; below it, to the screen's bottom
DOCK_LABEL      equ     20                      ; above it, room for the name of an icon pointed at
DOCK_SEP        equ     13                      ; the line between the favourites and the rest
DOCK_FAVS       equ     8                       ; favourites, the drive's included
DOCK_ITEMS      equ     (DOCK_FAVS+MAX_WIN+2)        ; (the Trash, and one more: even)
DOCK_BUF_H      equ     (DOCK_LABEL+DOCK_H)
DOCK_HIDDEN     equ     (DOCK_H+DOCK_GAP)       ; how far down it is when it hides
DOCK_STEP       equ     9                       ; lines a frame, out or away
ANIM_FRAMES     equ     12                      ; a window on its way into the Dock or out of it

; a window
W_FLAGS         equ     0                       ; W  1 = in use
W_KIND          equ     2                       ; W  KIND_…
W_X             equ     4
W_Y             equ     6
W_W             equ     8
W_H             equ     10
W_CONTENT       equ     12                      ; L  the height of all its contents, pixels
W_SEL           equ     46                      ; W  the chosen entry, −1 = none
W_COUNT         equ     16                      ; W  the entries

W_COLS          equ     20
W_PRESSED       equ     22                      ; W  its close button held down
W_BUF           equ     24                      ; L  its picture, W_W a line
W_ENT           equ     28                      ; L  its entries
W_VIEW          equ     32                      ; W  a folder: 0 as icons, 1 as a list
W_ZOOMED        equ     34                      ; W  as large as the screen (its size before in W_SAVE)
W_SAVE          equ     36                      ; 4 × W  x, y, w, h before it was zoomed
W_ZPRESSED      equ     44                      ; W  its zoom button held down
W_BPRESSED      equ     18                      ; W  its back button held down
W_TEXT          equ     48                      ; L  a picture's pixels (TEXT_MAX)
W_TEXTLEN       equ     56                      ; L  its size
W_SCROLL        equ     60                      ; L  how far its contents are scrolled, pixels
W_PATH          equ     64                      ; the folder from the drive's top ("" or "asm/demo/"), or the file
W_MINI          equ     (64+PATH_MAX)           ; W  put away in the Dock: 1; HIDDEN: not there either
HIDDEN          equ     2
W_MPRESSED      equ     (W_MINI+2)              ; W  its minimize button held down
W_FPRESSED      equ     (W_MINI+4)              ; W  its forward button held down
W_HN            equ     (W_MINI+6)              ; W  a folder's way: the folders on it …
W_HI            equ     (W_MINI+8)              ; W  … and which of them it shows
W_HIST          equ     (W_MINI+10)             ; HIST_MAX × PATH_MAX: their paths
W_MARK          equ     (W_MINI+10+(HIST_MAX*PATH_MAX))    ; MAX_ENTRIES bits: chosen too, with W_SEL
W_APP           equ     (W_MARK+(MAX_ENTRIES/8))   ; L  an app's window: where its app is (its header) …
W_APPLEN        equ     (W_APP+4)               ; L  … and its room's size (0: none)
W_CPU           equ     (W_APP+8)               ; L  the time its app took this second (the clock's)
W_TSUM          equ     (W_APP+12)              ; L  its title as last drawn, summed (title_sum)
W_SUB           equ     (W_APP+16)              ; W  an app's window: its number in its app (0 its first) …
W_MODAL         equ     (W_APP+18)              ; W  … the app's other windows wait while it is open …
W_MAIN          equ     (W_APP+20)              ; L  … its app's first window (its own, for the first) …
W_SUBTITLE      equ     (W_APP+24)              ; L  … a later one's title (the app's text), or 0 …
W_FRESH         equ     (W_APP+28)              ; W  … opened while its app was called: drawn next …
W_SHUT          equ     (W_APP+30)              ; W  … closed by its app: closed next
W_SORT          equ     (W_APP+32)              ; W  a folder's order: SORT_NAME, SORT_SIZE, SORT_DATE
W_STAMP         equ     (W_APP+34)              ; L  a folder: what was in it when it was read (HOST_DIRSTAMP)
W_SIZE          equ     (W_APP+38)
SORT_NAME       equ     0                       ; by name (the drive's order, A first), folders first
SORT_SIZE       equ     1                       ; the largest first (the folders by name), folders first
SORT_DATE       equ     2                       ; the newest first, folders first
SORT_REVERSE    equ     4                       ; (with one of them) the other way round
KIND_FOLDER     equ     1
KIND_ABOUT      equ     2
KIND_TEXT       equ     3                       ; (texts before the editor was an app: gone)
KIND_PICTURE    equ     4
KIND_MUSIC      equ     5                       ; (the player before it was an app: gone)
KIND_ALERT      equ     6                       ; Empty Trash: asked first
KIND_PANEL      equ     7                       ; the Control Panel
KIND_INFO       equ     13                      ; Info: what a file, a folder, the drive or the Trash is (info.s)
KIND_APP        equ     8                       ; an app (.app): a program NovaOS calls, in this window
ICONS_KEPT      equ     16                      ; apps' icons kept, read from their files (ic_…)
ICON_BYTES      equ     (1024+256)              ; each: 32 × 32, then 16 × 16
TYPES_MAX       equ     128                     ; an app's kinds of file (APP_TYPES): their bytes, at most
TPL_MAX         equ     65536                   ; a template New makes a file from, at most (Assembler Game.s: 30 KB)
STACK_ROOM      equ     $100000                 ; the stack's, at the end of the RAM (the apps' rooms below it)
PANEL_W         equ     420
PANEL_H         equ     264                     ; (above the Dock, on 640 × 360 too)
TAB_X           equ     62                      ; its places: the tabs, Appearance, General and Drives
TAB_Y           equ     30
TAB_W           equ     100
LOOK_Y          equ     64                      ; Appearance: the look and the accent …
ACCENT_STEP     equ     22
DESK_Y          equ     112                     ; … the desktop's colours …
SWATCH_Y        equ     128
WELL_X          equ     90                      ; … and its picture
WELL_Y          equ     168
WELL_W          equ     112
WELL_H          equ     63
NONE_Y          equ     200
ROW2_Y          equ     64                      ; General: the double-click and the Dock …
ROW3_Y          equ     114                     ; … the picture tube and the monitor (a heading nearer
ROW5_Y          equ     214                     ; … and how the menus are opened
ROW4_Y          equ     164                     ; its own control than the one above it) … the screen
RIGHT_X         equ     230
SEG_W           equ     60
STEP_W          equ     180
THEMES          equ     6
TUBES           equ     7
MONITORS        equ     6
SCREENS         equ     3                       ; 640 × 360, 1280 × 720, 640 × 480
SCREEN_SEG      equ     100                     ; (room for "640 x 480 (4:3)")
DOCK_SEG        equ     60
MENU_SEG        equ     100
DRIVE_SEG       equ     110                     ; Drives: heard or not, as fast as can be or as they were
MENU_WAYS       equ     3                       ; as the look has it, always shown, held with the right button
LOOKS_MAX       equ     18                      ; the looks (system/themes/*.theme) listed, at most
LOOK_NAME       equ     24                      ; a look's name, at most (with its 0)
LOOK_FILE_MAX   equ     4096                    ; its file, at most
LOOK_FONT       equ     32                      ; the name of the font it names, at most
GUI_FONT_MAX    equ     6144                    ; that font's file, at most (224 letters of 10 rows, 2 bytes a row)
LOOK_WORD       equ     16                      ; a role's name in it, at most
LOOK_MIX        equ     24                      ; the accent's light: so many percent of it (Light's)
PIC_FILE_MAX    equ     $200000                 ; a picture's file, at most
PIC_RAW_MAX     equ     $800000                 ; and unpacked
PIC_FIT         equ     (1280<<4)|(1024<<18)    ; the most one the host makes a PNG of may be, across and down (HOST_PICREAD)
TEXT_MAX        equ     $100000                 ; a picture's pixels, at most (and the desktop's)
LINE_H          equ     11                      ; (a scroll bar's page: less a line)
KEY_I           equ     $0C                     ; (Cmd+I: Info. Apps name it themselves, so not in nova68.i)
KEY_HOME        equ     $4A                     ; keys a name's editing uses beyond nova68.i's
KEY_END         equ     $4D
LIST_HEAD       equ     18                      ; the list's header
LIST_ROW        equ     18

; dragging
DRAG_NONE       equ     0
DRAG_MOVE       equ     1
DRAG_SIZE       equ     2
DRAG_CLOSE      equ     3
DRAG_ZOOM       equ     4
DRAG_BACK       equ     5
DRAG_THUMB      equ     6                       ; a scroll bar's thumb
DRAG_PAGE       equ     7                       ; a scroll bar above or below its thumb, held
DRAG_ICON       equ     8                       ; an entry pressed: dragged once it moves
DRAG_APP        equ     9                       ; pressed in an app's contents: EV_DRAG while held
DRAG_MIN        equ     10                      ; the minimize button
DRAG_DOCK       equ     11                      ; an icon in the Dock
DRAG_FWD        equ     12                      ; the forward button
DRAG_BAND       equ     13                      ; a band dragged in a folder: those in it chosen

; the menus' actions
ACT_ABOUT       equ     1
ACT_LIST        equ     2
ACT_OPEN        equ     3
ACT_CLOSE       equ     4
ACT_UP          equ     5
ACT_DRIVE       equ     6
ACT_ICONS       equ     7
ACT_LISTV       equ     8
ACT_NEWWIN      equ     9
ACT_NEWFOLDER   equ     10
ACT_RENAME      equ     11
ACT_DUPLICATE   equ     12
ACT_TRASH       equ     13
ACT_EMPTY       equ     14
ACT_ASTEXT      equ     15
ACT_BUILD       equ     16
ACT_PANEL       equ     17
ACT_DESKPIC     equ     18
ACT_NEWBASAPP   equ     19                      ; a new app, a folder of its own: in Basic …
ACT_NEWASMAPP   equ     20                      ; … or in assembler
ACT_NEWBASGAME  equ     21                      ; a new game, a folder of its own: in Basic …
ACT_NEWASMGAME  equ     22                      ; … or in assembler
ACT_PACK        equ     23                      ; a program packed beside it (HOST_PACK)
ACT_NEWFILE     equ     24                      ; a new, empty file in the folder in front, its name to be typed
ACT_UNDO        equ     25                      ; the Edit menu's
ACT_REDO        equ     26
ACT_CUT         equ     27
ACT_COPY        equ     28
ACT_PASTE       equ     29
ACT_SELALL      equ     30
ACT_NEWBAS      equ     31                      ; new sources
ACT_NEWASM      equ     32
ACT_NEWFORM     equ     33                      ; a new form, in the form designer
ACT_SAVEDESK    equ     34
ACT_OPENDESK    equ     35                      ; (a menu at the pointer's) the drive or the Trash opened
ACT_DOCKOPEN    equ     36                      ; (the Dock's menus) its icon opened
ACT_DOCKREMOVE  equ     37                      ; a favourite taken out of it
ACT_DOCKCLOSE   equ     38                      ; a window put away there closed
ACT_MINIMIZE    equ     39                      ; the window in front put away into the Dock
ACT_TUBE0       equ     40                      ; the Control Panel's lists: a picture tube …
ACT_MON0        equ     (ACT_TUBE0+TUBES)       ; … and a monitor
ACT_BACK        equ     (ACT_MON0+MONITORS)     ; back and forward in the folder in front
ACT_FWD         equ     (ACT_BACK+1)
ACT_FIND        equ     (ACT_FWD+1)             ; (a menu at the pointer's) Find, in a folder
ACT_SORTNAME    equ     (ACT_FIND+1)            ; the folder in front by name, size or date
ACT_SORTSIZE    equ     (ACT_FIND+2)
ACT_SORTDATE    equ     (ACT_FIND+3)
ACT_SORTREV     equ     (ACT_FIND+4)            ; … or in its order the other way round
ACT_LOOK0       equ     60                      ; the Control Panel's list of looks (LOOKS_MAX)
ACT_WRITEDISK   equ     83                      ; a disk's image written to the disk in a real drive (realdisk.s)
ACT_FORMATDISK  equ     84                      ; … or an empty disk of a kind: the disk formatted
ACT_BLANK0      equ     78                      ; New → Disk Image: an empty disk's image, ACT_BLANK0 + its kind (DISK_KINDS)
ACT_VOLUME      equ     $3F00                   ; the volume's menu: its slider (the master's fader): a number
                                                ; no app gives an item of its own menus, which look the same …
ACT_MUTE        equ     91                      ; … all of it muted …
ACT_MIXER       equ     92                      ; … and the mixer opened
DISK_ROOM       equ     64000                   ; the disk drive's recordings: the longest, at most (bytes)
ACT_INSERT      equ     88                      ; a disk's image put in its drive (disks.s)
ACT_EJECT       equ     89                      ; the disk taken out
ACT_IMAGEDISK   equ     85                      ; the real disk shown in drive A read into an image, all of it
ACT_READDISK    equ     87                      ; the disk in a real drive read into an image (realdisk.s)
ACT_SHOWDISK    equ     86                      ; … or shown in drive A as it is, its files read when they are used
ACT_DOCKINFO    equ     90                      ; (the Dock's menus) Info for the drive or the Trash
ACT_INFO        equ     94                      ; what the file or folder chosen is, in a box (info.s)
ACT_INPAINT     equ     95                      ; the picture chosen opened in Paint, to be changed
ACT_REFRESH     equ     96                      ; the folders shown read again
ACT_WHOLE       equ     97                      ; the picture in front on the whole screen, in all its colours
ACT_SHORTCUTS   equ     98                      ; the keys of every program (an app)
ACT_SHUTDOWN    equ     93                      ; Shut Down, asked about first (power.s)
DRAG_VOLUME     equ     14                      ; the volume's slider held
VOL_W           equ     16                      ; the speaker in the menu bar
VOL_MENU_W      equ     170                     ; its menu
MIX_CFG         equ     (8+(MIX_STRIPS*8))       ; the mixer in novaos.cfg: the master's, then each strip's fader and flags
BACK_X          equ     64                      ; the back button in a folder window's title bar

; what the menu bar holds
MENUS           equ     10                      ; NovaOS's six, and those of the app in front
APPS_MENU       equ     5                       ; Apps: those in system/apps, read as it opens
APP_SLOT        equ     6                       ; (the app's first: there when bar_menus is over 6)
APP_MENUS       equ     4                       ; the menus an app has in the bar, at most
FOLD_MAX        equ     64                      ; the items of its first menu kept when the others are folded into it
APP_GAP         equ     16                      ; the room between NovaOS's menus and the app's
APPS_MAX        equ     128                     ; the apps the Apps menu lists, at most
KINDS           equ     8                       ; the kinds it sorts them into (APPF_KIND: 1–8) …
KIND_BASIC      equ     9                       ; … and Basic's apps (/examples/apps/) …
KIND_BASICPRG   equ     10                      ; … Basic's programs (/examples/basic/) …
KIND_DEMOS      equ     11                      ; … and the demos (/examples/demos.txt, which may put …
KIND_ASM        equ     12                      ; … programs in the other kinds too: [Games], [Assembler Programs])
KINDS_ALL       equ     12
DEMOS_MAX       equ     8192                    ; demos.txt, at most
ACT_NOAPPS      equ     99                      ; (its item when there are none)
ACT_APP0        equ     100                     ; its items: an app opened

        text
start:  move.l  d0,entry_kind                   ; how the last program ended, if NovaOS is back
        move.l  d1,entry_code
        move.l  a1,heap_start                   ; the memory after the program is ours
        move.l  sp,start_sp
again:  move.l  heap_start,heap                 ; (from here again in a new screen size)
        or.w    #INP_HIDEPOINTER,INP+INP_CTRL   ; NovaOS draws its own pointer
        jsr     early_screen                    ; the screen's size, as the Control Panel has it
        lea     VID,a5
        move.w  screen,d0
        add.w   d0,d0
        lea     screen_modes,a0
        move.w  (a0,d0.w),VID_MODE(a5)
        move.w  VID_WIDTH(a5),scr_w
        move.w  VID_HEIGHT(a5),scr_h
        moveq   #0,d0
        move.w  scr_w,d0
        mulu.w  scr_h,d0
        move.l  d0,scr_size
        lea     palette,a0
        lea     VID_PALETTE(a5),a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        bsr     allocate
        bsr     info_start
        move.w  #1,dclick                       ; (medium, until novaos.cfg says)
        bsr     build_list
        jsr     clear_sprites                   ; (far: rmac cannot bsr.l)
        move.w  #APP_SLOT,bar_menus             ; (NovaOS's menus, until an app is in front)
        clr.l   bar_app
        bsr     layout_menus
        move.l  #-1,click_target
        move.w  #-1,menu_open
        move.w  #-1,menu_hover
        move.w  #-1,clock
        move.w  #-1,edit_win
        move.w  #-1,drop_win
        move.w  #-1,anim_win
        move.w  #-1,dock_hover
        move.w  #-1,dock_press
        move.w  #-1,dock_sel
        bsr     check_trash
        lea     nos_mem,a0                      ; the apps' memory from theirs (before the first is opened:
        rom     ROM_MEMHOOK                     ;   the ROM would give it from what is theirs too)
        lea     txt_cfg,a0                      ; the settings, and the windows as they were …
        moveq   #3,d0
        tst.l   entry_kind
        bne.s   .session
        tst.l   SYS+SYS_RESET
        bne.s   .session
        moveq   #1,d0                           ; … but switched on, or after a hard reset, the
        jsr     load_cfg                        ; windows of the desktop saved, if there is one
        lea     txt_desktop,a0
        moveq   #2,d0
        jsr     load_cfg
        bne.s   .loaded
        lea     txt_cfg,a0
        moveq   #2,d0
.session:
        jsr     load_cfg
        bne.s   .loaded
        lea     empty,a0                        ; the first time (nothing kept): the drive's window
        bsr     open_window
.loaded:
        bsr     boot_app                        ; (started for an app: it opened)
        jsr     apply_settings
        jsr     mix_seen_now                    ; (the mixer as novaos.cfg had it: not changed)
        clr.w   dock_off                        ; the Dock: out, or away if it hides
        tst.w   dock_hide
        beq.s   .docked
        move.w  #DOCK_HIDDEN,dock_off
.docked:
.shown: cmp.l   #2,entry_kind                   ; the program could not start
        bne.s   .ok
        bsr     beep
.ok:    lea     nos_alert,a0                    ; the apps' alerts in windows of NovaOS's
        rom     ROM_ALERTHOOK
        lea     nos_appwin,a0                   ; and windows of their own
        rom     ROM_APPWINHOOK
        lea     nos_print,a0                    ; Print's sheet, asked before they print
        rom     ROM_PRINTHOOK
        jsr     spin_make
        lea     pointer_vbl,a0                  ; the busy pointer while something takes long
        rom     ROM_SETVBLHOOK
        bsr     render_desktop
        jsr     render_dock
        bsr     render_bar
        bsr     render_all
        bsr     compose
        move.l  #list,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)

; ════════════════════════════════════════════════════════════════════════
; The main loop: wait for the frame, look at the mouse and the keys, draw what changed
; ════════════════════════════════════════════════════════════════════════

main:   bsr     cpu_sleep                       ; (the frame's work done: each second the CPU's share)
        rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     update_clock
        jsr     mix_watch
        bsr     handle_mouse
        bsr     handle_keys
        jsr     dock_auto
        bsr     tick_apps
        bsr     app_windows
        jsr     check_reload
        jsr     folder_watch                    ; (a folder shown whose files changed: read again)
        jsr     disk_sound                      ; (the disk drive, while it is heard)
        jsr     disk_watch                      ; (a real drive that is watched: a disk put in it is read)
        jsr     power_check                     ; (the machine's window closed: Shut Down asked about)
        jsr     cannot_check                    ; (an app that could not be opened: why, in a box)
        bsr     check_bar
        jsr     update_edit
        tst.w   anim_win                        ; a window on its way into the Dock or out of it
        bmi.s   .still0
        addq.w  #1,anim_frame
        st      dirty
        cmp.w   #ANIM_FRAMES,anim_frame
        blo.s   .still0
        jsr     anim_end
.still0:
        tst.b   cfg_dirty                       ; the windows changed: novaos.cfg, the button up
        beq.s   .kept
        tst.w   buttons
        bne.s   .kept
        tst.w   anim_win                        ; (and none on its way)
        bpl.s   .kept
        clr.b   cfg_dirty
        jsr     save_cfg
.kept:  tst.w   dirty
        beq.s   .still
        clr.w   dirty
        bsr     compose
.still: jsr     draw_pointer
        bra     main

        include "novaos/memory.s"                  ; memory, the screens and the line list
        include "novaos/compose.s"                 ; the screen put together with the blitter
        include "novaos/canvas.s"                  ; drawing on a canvas: fills, text, pictures
        include "novaos/desktop.s"                 ; the desktop and the menu bar
        include "novaos/menus.s"                   ; menus, submenus, menus at the pointer
        include "novaos/volume.s"                  ; the speaker in the menu bar and its menu
        include "novaos/windows.s"                 ; windows: opened, drawn, moved, sized, scrolled
        include "novaos/list_view.s"               ; a folder as a list
        include "novaos/kinds.s"                   ; windows of other kinds: found, made
        include "novaos/pictures.s"                ; pictures: PNG (png.s, last) …
        include "novaos/n68i.s"                    ; … and .n68i
        include "novaos/apps.s"                    ; apps: loaded, called, answered
        include "novaos/cpu_info.s"                ; the CPU's time, NovaOS's information (NI_…)
        include "novaos/mouse.s"                   ; the mouse: pressed, dragged, dropped, menus at the pointer
        include "novaos/keys.s"                    ; the keys: repeated, typed to choose
        include "novaos/actions.s"                 ; what menu items and keys do (ACT_…)
        include "novaos/file_ops.s"                ; files: new folders, names, copies, the Trash
        include "novaos/build.s"                   ; Basic programs and sources built and run
        include "novaos/panel.s"                   ; the Control Panel
        include "novaos/new_sources.s"             ; new sources, and menu items' labels
        include "novaos/config.s"                  ; novaos.cfg: the windows kept between programs
        include "novaos/pointer.s"                 ; the pointer, a sprite
        include "novaos/dock.s"                    ; the Dock
        include "novaos/app_names.s"               ; the Apps menu's names, from the apps' titles
        include "novaos/right_menus.s"             ; the menus held out with the right button
        include "novaos/frames.s"                  ; a window's title bar in the look's shapes
        include "novaos/looks.s"                   ; the looks: NovaOS's colours from system/themes
        include "novaos/texts.s"                   ; texts, menus and tables
        include "novaos/printsheet.s"              ; Print's sheet, asked before an app prints (the last of the code:
                                                   ; what is before it stays within a bsr's reach)
        include "novaos/power.s"                   ; the machine's power button, and Shut Down
        include "novaos/info.s"                    ; Info: what a file or a folder is
        include "novaos/disks.s"                   ; a disk's image in drive A, and how the drive sounds
        include "novaos/realdisk.s"                ; a real disk read in a real drive (a Greaseweazle), into an image
        include "novaos/copying.s"                 ; a copy a step each frame, and the box that tells how far it is
        include "novaos/refresh.s"                 ; Refresh, and folders read again when their files change
        include "novaos/whole_picture.s"           ; a picture on the whole screen, in all its colours (whole.s)
        include "whole.s"
        include "novaos/cannot.s"                  ; an app that cannot be opened says why
        include "png.s"                            ; PNG pictures read (Paint, Folio and Maps read them with it too)
        data
palette:    incbin  "palette.bin"
        even
icons:      incbin  "icons.bin"
pictures:   incbin  "pictures.bin"
dither:     incbin  "dither.bin"
        even

        include "novaos/variables.s"               ; its variables (bss)
