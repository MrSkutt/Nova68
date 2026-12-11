; NovaOS: a desktop for Nova 68, in 68040 assembler.
;
; The ROM starts it when the machine starts without a program (hold Shift for the ROM's
; program list). A menu bar with a clock, the drive on the desktop, and windows onto its
; folders: they are dragged by their title bars, sized from their bottom right corner,
; scrolled with the wheel, brought to the front with a click and closed with the red
; button. A double-click opens a folder, a Basic program or an assembler source (built into a
; program beside it by the host's BUILD, if that is older, and run; its errors shown, and the
; line they are on; with Cmd, Ctrl or Alt, shown as text), a text (includes, notes) in a window
; that shows it with its lines numbered, a picture (PNG, read here: inflate and all, or .n68i),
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
; Files: File has New Folder, Rename (or F2, or a slow second click on a chosen name), Duplicate
; and Move to Trash. An icon dragged to another folder is copied there (with Cmd/Ctrl held: moved),
; and dragged to the Trash, moved there. The Trash is the hidden folder .trash at the drive's top,
; emptied for good by Empty Trash in the NovaOS menu, after asking.
;
; Every text window is an editor, with Devpac's keys: Alt+A assembles (saved first, errors shown
; at their lines), Alt+X runs, Alt+S saves, Alt+F finds and Alt+N again, Alt+G goes to a line,
; Alt+T and Alt+B to the top and the end, Ctrl+Y takes a line out. Text is chosen by dragging,
; a double-click (a word), Shift with a click or the moving keys; Cmd+X, C and V cut, copy and
; paste, Cmd+A chooses all, Cmd+Z undoes and Shift+Cmd+Z does again. The Edit and Source menus
; have the same, and Source makes new Basic programs and sources that run. Unsaved changes are
; asked about when the window closes, and saved before a program runs.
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
; Build:  python3 make_assets.py   (the pictures, already made)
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
MAX_ENTRIES     equ     1024                    ; (HVSC has folders of hundreds)
ENTRY           equ     64                      ; as HOST_DIRINFO writes it: size.l, time.l, name
PATH_MAX        equ     128
HIST_MAX        equ     8                       ; a folder window's way, back and forward
PL_MAX          equ     512                     ; the player's list: songs …
FL_MAX          equ     256                     ; a list of files (dragged, cut or copied): files …
FL_NAME         equ     (PATH_MAX*2)            ; … each its path (as src_buf has it), its name …
FL_DIR          equ     (FL_NAME+80)            ; … and whether it is a folder
FL_ITEM         equ     (FL_DIR+2)
PL_ROW          equ     14                      ; … a row each
PLAYER_W        equ     360                     ; the player
PLAYER_H        equ     300
PL_BUTTONS      equ     (TITLE_H+64)            ; its buttons' row …
PL_TOP          equ     (TITLE_H+98)            ; … and its list's first
DOUBLE          equ     28                      ; frames between the clicks of a double-click
MENU_BUF_W      equ     256
MENU_BUF_H      equ     256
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
HOST_BUILD_SIZE equ     256                     ; BUILD's buffer
DRIVE_W         equ     64                      ; the drive's place on the desktop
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
W_TEXT          equ     48                      ; L  a text window's file
W_LINES         equ     52                      ; L  where each of its lines starts (longs)
W_TEXTLEN       equ     56                      ; L  its length
W_SCROLL        equ     60                      ; L  how far its contents are scrolled, pixels
W_PATH          equ     64                      ; the folder from the drive's top ("" or "asm/demo/"), or the file
W_CLINE         equ     (64+PATH_MAX)           ; L  a text's cursor: its line
W_CCOL          equ     (W_CLINE+4)             ; L  and its byte in the line
W_GOAL          equ     (W_CLINE+8)             ; W  the column up and down keep to
W_MOD           equ     (W_CLINE+10)            ; W  changed, not saved
W_MSG           equ     (W_CLINE+12)            ; L  a message in its status line, or 0
W_CRLF          equ     (W_CLINE+16)            ; W  its lines end with CR LF
W_RO            equ     (W_CLINE+18)            ; W  too large to be changed
W_ANCHOR        equ     (W_CLINE+20)            ; L  where choosing started (its text: to the cursor)
W_HASSEL        equ     (W_CLINE+24)            ; W  text being chosen
W_UNDO          equ     (W_CLINE+26)            ; L  its edits, to be undone (UNDO_MAX)
W_UCUR          equ     (W_CLINE+30)            ; L  the end of those done …
W_UTOP          equ     (W_CLINE+34)            ; L  … and of those undone, to be done again
W_UGROUP        equ     (W_CLINE+38)            ; W  the edit's number: one undo undoes all of it
W_UTYPE         equ     (W_CLINE+40)            ; W  what the last edit was (1 typing)
W_MINI          equ     (W_CLINE+42)            ; W  put away in the Dock
W_MPRESSED      equ     (W_CLINE+44)            ; W  its minimize button held down
W_FPRESSED      equ     (W_CLINE+46)            ; W  its forward button held down
W_HN            equ     (W_CLINE+48)            ; W  a folder's way: the folders on it …
W_HI            equ     (W_CLINE+50)            ; W  … and which of them it shows
W_HIST          equ     (W_CLINE+52)            ; HIST_MAX × PATH_MAX: their paths
W_MARK          equ     (W_CLINE+52+(HIST_MAX*PATH_MAX))   ; MAX_ENTRIES bits: chosen too, with W_SEL
W_APP           equ     (W_MARK+(MAX_ENTRIES/8))   ; L  an app's window: where its app is (its header)
W_SIZE          equ     (W_APP+4)
KIND_FOLDER     equ     1
KIND_ABOUT      equ     2
KIND_TEXT       equ     3
KIND_PICTURE    equ     4
KIND_MUSIC      equ     5
KIND_ALERT      equ     6                       ; Empty Trash: asked first
KIND_PANEL      equ     7                       ; the Control Panel
KIND_APP        equ     8                       ; an app (.app): a program NovaOS calls, in this window
APP_ROOM        equ     $100000                 ; each app window's room for its app: 1 MB
STATUS_H        equ     16                      ; a text window's status line
UNDO_MAX        equ     $20000                  ; a text's edits kept, to be undone
CLIP_MAX        equ     $40000                  ; the clipboard
ALERT_SAVE      equ     2                       ; an alert: changes to be saved?
SAVE_W          equ     420
SAVE_H          equ     130
PANEL_W         equ     420
PANEL_H         equ     292                     ; (above the Dock, on 640 × 360 too)
PANEL_TOP       equ     30                      ; its places
SWATCH_Y        equ     46
WELL_X          equ     90
WELL_Y          equ     86
WELL_W          equ     112
WELL_H          equ     63
NONE_Y          equ     118
ROW2_Y          equ     158
ROW3_Y          equ     202
RIGHT_X         equ     230
SEG_W           equ     60
STEP_W          equ     180
THEMES          equ     6
TUBES           equ     7
MONITORS        equ     6
SCREENS         equ     3                       ; 640 × 360, 1280 × 720, 640 × 480
ROW4_Y          equ     246
SCREEN_SEG      equ     80
DOCK_SEG_X      equ     290                     ; the Dock: always there, or hiding
DOCK_SEG        equ     60
PIC_FILE_MAX    equ     $200000                 ; a picture's file, at most
PIC_IDAT_MAX    equ     $200000                 ; its packed pixels
PIC_RAW_MAX     equ     $800000                 ; and unpacked
TEXT_MAX        equ     $100000                 ; a text window shows files up to 1 MB …
SONG_MAX        equ     $2000000                ; the song that plays: up to 32 MB
LINES_MAX       equ     32768                   ; … and lines
TEXT_COLS       equ     200
LINE_H          equ     11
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
DRAG_TEXT       equ     9                       ; text chosen by dragging
DRAG_MIN        equ     10                      ; the minimize button
DRAG_DOCK       equ     11                      ; an icon in the Dock
DRAG_FWD        equ     12                      ; the forward button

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
ACT_ASSEMBLE    equ     19                      ; the Source menu's: on the text in front
ACT_RUN         equ     20
ACT_SAVE        equ     21
ACT_FIND        equ     22
ACT_FINDNEXT    equ     23
ACT_GOTO        equ     24
ACT_UNDO        equ     25                      ; the Edit menu's
ACT_REDO        equ     26
ACT_CUT         equ     27
ACT_COPY        equ     28
ACT_PASTE       equ     29
ACT_SELALL      equ     30
ACT_NEWBAS      equ     31                      ; new sources
ACT_NEWASM      equ     32
ACT_DELLINE     equ     33                      ; (Ctrl+Y, no menu's)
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
BACK_X          equ     64                      ; the back button in a folder window's title bar

; what the menu bar holds
MENUS           equ     5

        text
start:  move.l  d0,entry_kind                   ; how the last program ended, if NovaOS is back
        move.l  d1,entry_code
        move.l  a1,heap_start                   ; the memory after the program is ours
        move.l  sp,start_sp
again:  move.l  heap_start,heap                 ; (from here again in a new screen size)
        or.w    #INP_HIDEPOINTER,INP+INP_CTRL   ; NovaOS draws its own pointer
        bsr     early_screen                    ; the screen's size, as the Control Panel has it
        lea     VID,a5
        move.w  screen,d0
        add.w   d0,d0
        lea     screen_modes(pc),a0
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
        move.w  #1,dclick                       ; (medium, until novaos.cfg says)
        bsr     build_list
        jsr     clear_sprites                   ; (far: rmac cannot bsr.l)
        bsr     layout_menus
        move.l  #-1,click_target
        move.w  #-1,menu_open
        move.w  #-1,menu_hover
        move.w  #-1,clock
        move.w  #-1,playing
        move.w  #-1,edit_win
        move.w  #-1,drop_win
        move.w  #-1,prompt_win
        move.w  #-1,anim_win
        move.w  #-1,dock_hover
        move.w  #-1,dock_press
        move.w  #-1,dock_sel
        bsr     check_trash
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
        bsr     apply_settings
        clr.w   dock_off                        ; the Dock: out, or away if it hides
        tst.w   dock_hide
        beq.s   .docked
        move.w  #DOCK_HIDDEN,dock_off
.docked:
.shown: cmp.l   #2,entry_kind                   ; the program could not start
        bne.s   .ok
        bsr     beep
.ok:    bsr     render_desktop
        jsr     render_dock
        bsr     render_bar
        bsr     render_all
        bsr     compose
        move.l  #list,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)

; ════════════════════════════════════════════════════════════════════════
; The main loop: wait for the frame, look at the mouse and the keys, draw what changed
; ════════════════════════════════════════════════════════════════════════

main:   rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     update_clock
        bsr     handle_mouse
        bsr     handle_keys
        jsr     dock_auto
        bsr     update_song
        bsr     tick_apps
        bsr     update_edit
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

; ════════════════════════════════════════════════════════════════════════
; Memory, the screens and the line list
; ════════════════════════════════════════════════════════════════════════

; From the heap: two screens, the desktop, the menu bar, an open menu, and each window's
; picture (as large as the screen) and entries
allocate:
        movem.l d0-d2/a0,-(sp)
        move.l  heap,d0
        add.l   #15,d0
        and.b   #$F0,d0
        move.l  d0,screens
        add.l   scr_size,d0
        move.l  d0,screens+4
        add.l   scr_size,d0
        move.l  d0,desk_buf
        add.l   scr_size,d0
        move.l  d0,bar_buf
        moveq   #0,d1
        move.w  scr_w,d1
        mulu.w  #MENU_H,d1
        add.l   d1,d0
        move.l  d0,menu_buf
        add.l   #MENU_BUF_W*MENU_BUF_H,d0
        move.l  d0,dock_buf                     ; the Dock, and the name over it
        moveq   #0,d1
        move.w  scr_w,d1
        mulu.w  #DOCK_BUF_H,d1
        add.l   d1,d0
        lea     wins,a0
        moveq   #MAX_WIN-1,d2
.win:   clr.w   W_FLAGS(a0)
        move.l  d0,W_BUF(a0)
        add.l   scr_size,d0
        move.l  d0,W_ENT(a0)
        add.l   #MAX_ENTRIES*ENTRY,d0
        move.l  d0,W_TEXT(a0)
        add.l   #TEXT_MAX,d0
        move.l  d0,W_LINES(a0)
        add.l   #LINES_MAX*4,d0
        move.l  d0,W_UNDO(a0)
        add.l   #UNDO_MAX,d0
        lea     W_SIZE(a0),a0
        dbf     d2,.win
        move.l  d0,clip_buf
        add.l   #CLIP_MAX,d0
        move.l  d0,png_file
        add.l   #PIC_FILE_MAX,d0
        move.l  d0,png_idat
        add.l   #PIC_IDAT_MAX,d0
        move.l  d0,png_raw
        add.l   #PIC_RAW_MAX,d0
        move.l  d0,desk_pic_buf
        add.l   #TEXT_MAX,d0
        move.l  d0,song_buf                     ; the song that plays, all of it
        add.l   #SONG_MAX,d0
        move.l  d0,app_mem                      ; a room for each window's app
        add.l   #(MAX_WIN*APP_ROOM),d0
        move.l  d0,heap
        movem.l (sp)+,d0-d2/a0
        rts

; The line list: on every line colour 0, the desktop, 1 its shadow, and the square behind an icon
; chosen on it: a gradient down the screen, the theme's
build_list:
        movem.l d0-d7/a0-a1,-(sp)
        lea     themes,a1
        move.w  theme,d0
        mulu.w  #6,d0
        add.l   d0,a1                           ; its top's red, green, blue, then its bottom's
        lea     list,a0
        moveq   #0,d7
.line:  moveq   #0,d6                           ; how far down: 0 – 256
        move.w  d7,d6
        lsl.l   #8,d6
        divu.w  scr_h,d6
        moveq   #0,d0
        bsr.s   .part
        move.l  d1,d3
        moveq   #1,d0
        bsr.s   .part
        move.l  d1,d4
        moveq   #2,d0
        bsr.s   .part
        move.l  d1,d5
        move.l  d3,d0                           ; the desktop: $FF, red, green, blue
        swap    d0
        lsl.l   #8,d4
        or.l    d4,d0
        or.l    d5,d0
        or.l    #$FF000000,d0
        lsr.l   #8,d4
        move.w  d7,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  d0,(a0)+
        moveq   #5,d0                           ; its shadow: 5/8 of it
        moveq   #C_DESKSHADOW,d1
        bsr.s   .shade
        moveq   #6,d0                           ; a chosen icon's square: 3/4, a little darker
        moveq   #C_DESKSEL,d1
        bsr.s   .shade
        addq.w  #1,d7
        cmp.w   scr_h,d7
        blo.s   .line
        move.w  #COP_END,(a0)+
        movem.l (sp)+,d0-d7/a0-a1
        rts
; Colour D1 on this line (D7): D0 eighths of the desktop's D3, D4, D5 (red, green, blue)
.shade: movem.l d1-d5,-(sp)
        mulu.w  d0,d3
        lsr.l   #3,d3
        mulu.w  d0,d4
        lsr.l   #3,d4
        mulu.w  d0,d5
        lsr.l   #3,d5
        move.l  d3,d2
        swap    d2
        lsl.l   #8,d4
        or.l    d4,d2
        or.l    d5,d2
        or.l    #$FF000000,d2
        move.w  d7,(a0)+
        lsl.w   #2,d1
        add.w   #VID_PALETTE,d1
        move.w  d1,(a0)+
        move.l  d2,(a0)+
        movem.l (sp)+,d1-d5
        rts
; Part D0 (red, green, blue) of the theme at D6 / 256 down → D1
.part:  moveq   #0,d1
        move.b  3(a1,d0.w),d1
        move.b  (a1,d0.w),d0
        and.w   #$FF,d0
        sub.w   d0,d1
; D0 = the top's, D1 = the change down → D1 = D0 + D1 · D6 / 256
.mix:   muls.w  d6,d1
        asr.l   #8,d1
        add.l   d0,d1
        and.l   #$FF,d1
        rts

; ════════════════════════════════════════════════════════════════════════
; Putting the screen together, with the blitter
; ════════════════════════════════════════════════════════════════════════

compose:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  back,d0
        lsl.w   #2,d0
        lea     screens,a0
        move.l  (a0,d0.w),a3                    ; the screen not shown
        move.l  a3,cv_screen
        ; the desktop
        move.l  desk_buf,a0
        moveq   #0,d0
        move.w  scr_w,d0
        move.l  a3,a1
        move.l  d0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        moveq   #0,d4
        bsr     blt_copy
        ; the windows, from the back, each over its shadow
        lea     zorder,a2
        move.w  zcount,d7
        bra.s   .next
.win:   moveq   #0,d0
        move.b  (a2)+,d0
        bsr     win_ptr
        move.w  W_X(a0),d0
        addq.w  #3,d0
        move.w  W_Y(a0),d1
        addq.w  #4,d1
        move.w  W_W(a0),d2
        subq.w  #2,d2
        move.w  W_H(a0),d3
        subq.w  #2,d3
        moveq   #C_DESKSHADOW,d4
        bsr     screen_fill
        move.l  W_BUF(a0),a1
        move.w  W_X(a0),d0
        move.w  W_Y(a0),d1
        move.w  W_W(a0),d2
        move.w  W_H(a0),d3
        move.w  W_W(a0),d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.next:  dbf     d7,.win
        ; the Dock over them (unless it is away), and a window on its way into it or out of it
        cmp.w   #DOCK_HIDDEN,dock_off
        bhs.s   .nodock
        jsr     dock_top
        move.w  d0,d1
        sub.w   #DOCK_LABEL,d1
        add.w   dock_off,d1
        move.l  dock_buf,a1
        moveq   #0,d0
        move.w  scr_w,d2
        moveq   #DOCK_BUF_H,d3
        move.w  scr_w,d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.nodock:
        tst.w   anim_win
        bmi.s   .noanim
        jsr     draw_anim
.noanim:
        ; the menu bar, and the menu open under it
        move.l  bar_buf,a1
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #MENU_H,d3
        move.w  scr_w,d5
        moveq   #0,d4
        bsr     screen_blit
        tst.w   menu_open
        bmi.s   .flip
        move.w  menu_left,d0
        addq.w  #3,d0
        move.w  menu_top,d1
        addq.w  #4,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        moveq   #C_DESKSHADOW,d4
        bsr     screen_fill
        move.l  menu_buf,a1
        move.w  menu_left,d0
        move.w  menu_top,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        move.w  #MENU_BUF_W,d5
        moveq   #BLT_MASK,d4
        bsr     screen_blit
.flip:  bsr     blt_wait
        move.l  a3,VID+VID_BITMAP               ; shown from the next frame
        eor.w   #1,back
        movem.l (sp)+,d0-d7/a0-a3
        rts

; A rectangle of colour D4 at D0, D1 (D2 × D3) on the screen being put together, cut to it
screen_fill:
        movem.l d0-d5/a1,-(sp)
        bsr     clip_screen
        tst.w   d2
        ble.s   .done
        tst.w   d3
        ble.s   .done
        move.l  cv_screen,a1
        moveq   #0,d5
        move.w  d1,d5
        mulu.w  scr_w,d5
        add.l   d5,a1
        ext.l   d0
        add.l   d0,a1
        moveq   #0,d1
        move.w  scr_w,d1
        bsr     blt_fill
.done:  movem.l (sp)+,d0-d5/a1
        rts

; A picture A1 (lines of D5 bytes) at D0, D1 (D2 × D3) on the screen being put together, cut to
; it; D4 = BLT_MASK for colour 0 see-through
screen_blit:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d0,d6                           ; where it should start
        move.w  d1,d7
        bsr     clip_screen
        tst.w   d2
        ble.s   .done
        tst.w   d3
        ble.s   .done
        move.w  d0,a0                           ; skip what was cut at the left and the top
        sub.w   d6,d0
        ext.l   d0
        add.l   d0,a1
        move.w  d1,d0
        sub.w   d7,d0
        mulu.w  d5,d0
        add.l   d0,a1
        move.w  a0,d0
        move.l  a1,a0                           ; the source
        move.l  cv_screen,a1
        moveq   #0,d6
        move.w  d1,d6
        mulu.w  scr_w,d6
        add.l   d6,a1
        ext.l   d0
        add.l   d0,a1
        moveq   #0,d0
        move.w  d5,d0                           ; the source's stride
        moveq   #0,d1
        move.w  scr_w,d1
        bsr     blt_copy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; D0, D1, D2, D3 (x, y, w, h) cut to the screen
clip_screen:
        move.l  d4,-(sp)
        tst.w   d0
        bpl.s   .left
        add.w   d0,d2
        moveq   #0,d0
.left:  tst.w   d1
        bpl.s   .top
        add.w   d1,d3
        moveq   #0,d1
.top:   move.w  d0,d4
        add.w   d2,d4
        sub.w   scr_w,d4
        ble.s   .right
        sub.w   d4,d2
.right: move.w  d1,d4
        add.w   d3,d4
        sub.w   scr_h,d4
        ble.s   .bottom
        sub.w   d4,d3
.bottom:
        move.l  (sp)+,d4
        rts

; The blitter: A0 (stride D0) → A1 (stride D1), D2 × D3, flags D4
blt_copy:
        movem.l d0-d1/a2,-(sp)
        lea     BLT,a2
        move.l  a0,BLT_SRC(a2)
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.l   BLT_SRC_W(a2)
        clr.w   BLT_FORMAT(a2)
        move.w  d4,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        movem.l (sp)+,d0-d1/a2
        rts

; A1 (stride D1), D2 × D3, filled with D4
blt_fill:
        move.l  a2,-(sp)
        lea     BLT,a2
        move.l  a1,BLT_DST(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  d4,BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        move.l  (sp)+,a2
        rts

; Before the CPU draws into what the blitter may still be reading
blt_wait:
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
        rts

; ════════════════════════════════════════════════════════════════════════
; Drawing on a canvas: a picture in memory, a line of cv_stride bytes, cut to the clip
; ════════════════════════════════════════════════════════════════════════

; A0 = the picture, D0 = its line, D1, D2 = its width and height: the canvas, all of it the clip
use_canvas:
        move.l  a0,cv_buf
        move.w  d0,cv_stride
        clr.w   clip_x0
        clr.w   clip_y0
        move.w  d1,clip_x1
        move.w  d2,clip_y1
        rts

; D0, D1 → D2, D3: the clip (D2, D3 not included)
set_clip:
        move.w  d0,clip_x0
        move.w  d1,clip_y0
        move.w  d2,clip_x1
        move.w  d3,clip_y1
        rts

; D0 = x, D1 = y, D2 = w, D3 = h, D4 = colour
fill_rect:
        movem.l d0-d6/a0,-(sp)
        move.w  d0,d5
        add.w   d2,d5                           ; the right edge
        cmp.w   clip_x0,d0
        bge.s   .cl
        move.w  clip_x0,d0
.cl:     cmp.w   clip_x1,d5
        ble.s   .cr
        move.w  clip_x1,d5
.cr:     sub.w   d0,d5                           ; the width
        ble.s   .done
        move.w  d1,d6
        add.w   d3,d6
        cmp.w   clip_y0,d1
        bge.s   .ct
        move.w  clip_y0,d1
.ct:     cmp.w   clip_y1,d6
        ble.s   .bot
        move.w  clip_y1,d6
.bot:   sub.w   d1,d6                           ; the height
        ble.s   .done
        move.l  cv_buf,a0
        mulu.w  cv_stride,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0
        moveq   #0,d2
        move.w  cv_stride,d2
        sub.w   d5,d2                           ; to the next line
        subq.w  #1,d6
        and.l   #$FF,d4                         ; the colour in all four bytes of a long
        move.l  d4,d0
        lsl.l   #8,d0
        or.l    d0,d4
        move.l  d4,d0
        swap    d0
        or.l    d0,d4
.row:   move.w  d5,d3                           ; a long at a time, then the bytes left
        lsr.w   #2,d3
        bra.s   .lgo
.lng:   move.l  d4,(a0)+
.lgo:   dbf     d3,.lng
        move.w  d5,d3
        and.w   #3,d3
        bra.s   .bgo
.byt:   move.b  d4,(a0)+
.bgo:   dbf     d3,.byt
        add.l   d2,a0
        dbf     d6,.row
.done:  movem.l (sp)+,d0-d6/a0
        rts

; A frame round D0, D1, D2 × D3 in colour D4, a pixel wide
frame_rect:
        movem.l d0-d3,-(sp)
        move.w  d3,-(sp)
        moveq   #1,d3
        bsr     fill_rect                       ; top
        add.w   (sp),d1
        subq.w  #1,d1
        bsr     fill_rect                       ; bottom
        sub.w   (sp),d1
        addq.w  #1,d1
        move.w  (sp)+,d3
        move.w  d2,-(sp)
        moveq   #1,d2
        bsr     fill_rect                       ; left
        add.w   (sp)+,d0
        subq.w  #1,d0
        bsr     fill_rect                       ; right
        movem.l (sp)+,d0-d3
        rts

; A picture A0 of D2 × D3 at D0, D1; colour 0 see-through
draw_pic:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  d2,d6                           ; its line
        moveq   #0,d7
.yy:     move.w  d1,d4
        add.w   d7,d4
        cmp.w   clip_y0,d4
        blt.s   .nexty
        cmp.w   clip_y1,d4
        bge.s   .done
        move.l  cv_buf,a1
        mulu.w  cv_stride,d4
        add.l   d4,a1
        moveq   #0,d5                           ; x in the picture
.xx:     move.b  (a0,d5.w),d4
        beq.s   .nextx
        move.w  d0,d3
        add.w   d5,d3
        cmp.w   clip_x0,d3
        blt.s   .nextx
        cmp.w   clip_x1,d3
        bge.s   .nextx
        move.b  d4,(a1,d3.w)
.nextx: addq.w  #1,d5
        cmp.w   d6,d5
        blo.s   .xx
.nexty: add.w   d6,a0
        addq.w  #1,d7
        move.w  (sp),d4                         ; (the height was D3, saved third: at 12(sp))
        cmp.w   14(sp),d7
        blo.s   .yy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The text A0 (UTF-8) at D0, D1 (the top of its letters' cell) in colour D2 → D0 = after it.
; D3: bit 0 bold, bit 1 every letter MONO_W wide (for code)
MONO_W          equ     6
draw_text:
        movem.l d1-d7/a0-a3,-(sp)
        lea     font,a2
        move.w  d0,d7                           ; x
.char:  bsr     next_glyph
        tst.l   d4
        bmi     .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5                    ; its width
        mulu.w  #FONT_H,d4
        lea     FONT_ROWS(a2),a3
        add.w   d4,a3                           ; its rows
        move.w  d7,-(sp)
        btst    #1,d3                           ; the same width for all: in the middle of its cell
        beq.s   .left
        moveq   #MONO_W-1,d0
        sub.w   d5,d0
        asr.w   #1,d0
        add.w   d0,d7
.left:  moveq   #0,d6                           ; the row
.row:   move.b  (a3)+,d4
        beq.s   .nextrow
        move.w  d1,-(sp)
        add.w   d6,d1
        cmp.w   clip_y0,d1
        blt.s   .skiprow
        cmp.w   clip_y1,d1
        bge.s   .skiprow
        move.l  cv_buf,a1
        move.w  d1,d0
        mulu.w  cv_stride,d0
        add.l   d0,a1
        move.w  d7,d0
.bit:   lsl.b   #1,d4
        bcc.s   .clear
        bsr.s   .plot
        btst    #0,d3
        beq.s   .clear
        addq.w  #1,d0
        bsr.s   .plot
        subq.w  #1,d0
.clear: addq.w  #1,d0
        tst.b   d4
        bne.s   .bit
.skiprow:
        move.w  (sp)+,d1
.nextrow:
        addq.w  #1,d6
        cmp.w   #FONT_H,d6
        blo.s   .row
        move.w  (sp)+,d7
        bsr     advance
        add.w   d5,d7
        bra     .char
.done:  move.w  d7,d0
        movem.l (sp)+,d1-d7/a0-a3
        rts
.plot:  cmp.w   clip_x0,d0
        blt.s   .out
        cmp.w   clip_x1,d0
        bge.s   .out
        move.b  d2,(a1,d0.w)
.out:   rts

; D5 = a letter's width, D3 the text's kind → D5 = how far it moves the pen
advance:
        btst    #1,d3
        beq.s   .prop
        moveq   #MONO_W,d5
        rts
.prop:  addq.w  #1,d5
        btst    #0,d3
        beq.s   .done
        addq.w  #1,d5
.done:  rts

; The width of the text A0, as draw_text would draw it with D3 → D0
text_width:
        movem.l d4-d5/a0/a2,-(sp)
        lea     font,a2
        moveq   #0,d0
.char:  bsr     next_glyph
        tst.l   d4
        bmi.s   .done
        moveq   #0,d5
        move.b  (a2,d4.w),d5
        bsr     advance
        add.w   d5,d0
        bra.s   .char
.done:  movem.l (sp)+,d4-d5/a0/a2
        rts

; A0 = UTF-8 text → D4 = its next letter's glyph (0 – FONT_GLYPHS − 1), −1 at its end; A0 moves on.
; Letters the font does not have are ?, or the nearest it has (– is -, ” is ")
next_glyph:
        movem.l d5/a1,-(sp)
.again: moveq   #0,d4
        move.b  (a0)+,d4
        beq     .end
        cmp.w   #$80,d4
        blo     .ascii
        cmp.w   #$C0,d4
        blo.s   .again                          ; a stray later byte
        cmp.w   #$E0,d4
        bhs.s   .three
        and.w   #$1F,d4                         ; two bytes
        bsr.s   .later
        bra.s   .map
.three: cmp.w   #$F0,d4
        bhs.s   .four
        and.w   #$0F,d4
        bsr.s   .later
        bsr.s   .later
        bra.s   .map
.four:  bsr.s   .later
        bsr.s   .later
        bsr.s   .later
        moveq   #'?'-32,d4
        bra.s   .done
.later: move.b  (a0),d5                         ; a later byte: 6 more bits (not if it is not one)
        and.b   #$C0,d5
        cmp.b   #$80,d5
        bne.s   .notlater
        move.b  (a0)+,d5
        and.l   #$3F,d5
        lsl.l   #6,d4
        or.l    d5,d4
.notlater:
        rts
.map:   lea     unicode(pc),a1                  ; the code point → the glyph
.find:  move.w  (a1)+,d5
        beq.s   .unknown
        cmp.w   d4,d5
        beq.s   .found
        addq.l  #2,a1
        bra.s   .find
.found: move.w  (a1),d4
        bra.s   .done
.unknown:
        moveq   #'?'-32,d4
        bra.s   .done
.ascii: sub.w   #32,d4
        bpl.s   .print
        moveq   #0,d4                           ; a control character: a space
.print: cmp.w   #95,d4
        blo.s   .done
        moveq   #'?'-32,d4
        bra.s   .done
.end:   moveq   #-1,d4
.done:  movem.l (sp)+,d5/a1
        rts

; Unicode code points → glyphs: the font's own letters, and stand-ins from ASCII
unicode:
        dc.w    $00E4,95,$00E5,96,$00F6,97,$00C4,98,$00C5,99,$00D6,100,$00E9,101,$00FC,102
        dc.w    $2013,'-'-32,$2014,'-'-32,$2212,'-'-32,$2018,39-32,$2019,39-32,$201C,'"'-32
        dc.w    $201D,'"'-32,$2026,'.'-32,$00D7,'x'-32,$2192,'>'-32,$2190,'<'-32,$00B7,'.'-32
        dc.w    $00A0,0,$2022,'*'-32,$00B0,'o'-32,$2264,'<'-32,$2265,'>'-32,$00E8,'e'-32
        dc.w    $00F8,97,$00E6,'a'-32,$00D8,100
        dc.w    0

; The text A0 into A1 (at most 63 bytes), shortened with .. to fit D0 pixels (bold if D3)
fit_text:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a1,a2
        moveq   #62,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        move.w  d0,d2
.try:   move.l  a2,a0
        bsr     text_width
        cmp.w   d2,d0
        ble.s   .done
        move.l  a2,a1                           ; too wide: one letter less, and ..
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; the zero
        cmp.l   a2,a1
        beq.s   .done
        cmp.b   #'.',-1(a1)                     ; the .. already there: before it
        bne.s   .cut
        cmp.b   #'.',-2(a1)
        bne.s   .cut
        subq.l  #2,a1
        cmp.l   a2,a1
        beq.s   .done
.cut:   subq.l  #1,a1
        move.b  #'.',(a1)
        move.b  #'.',1(a1)
        clr.b   2(a1)
        bra.s   .try
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; The desktop and the menu bar
; ════════════════════════════════════════════════════════════════════════

render_desktop:
        movem.l d0-d6/a0-a1,-(sp)
        bsr     blt_wait
        move.l  desk_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        move.w  scr_h,d2
        bsr     use_canvas
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        moveq   #C_DESK,d4
        bsr     fill_rect
        moveq   #0,d0                           ; its picture, if it has one
        moveq   #0,d1
        move.w  scr_w,d2
        move.w  scr_h,d3
        bsr     draw_desk_pic
        bsr     drive_place                     ; the drive, at the top right
        lea     icons+(I_DRIVE*1024),a0
        lea     txt_drive,a1
        moveq   #1,d6
        bsr     desk_icon
        movem.l (sp)+,d0-d6/a0-a1
        rts

; One of the desktop's icons: D0, D1 its column's top left, A0 its picture, A1 its name, D6 which
; (1 the drive, 2 the Trash), chosen when desk_sel or desk_hover is it
desk_icon:
        movem.l d0-d6/a0-a2,-(sp)
        move.l  a1,a2
        moveq   #0,d5
        cmp.w   desk_sel,d6
        beq.s   .lit
        cmp.w   desk_hover,d6
        bne.s   .icon
.lit:   moveq   #1,d5
        movem.w d0-d1,-(sp)                     ; chosen: a little darker behind it, rounded
        add.w   #(DRIVE_W-40)/2,d0
        subq.w  #4,d1
        moveq   #40,d2
        moveq   #40,d3
        moveq   #C_DESKSEL,d4
        bsr     fill_rect
        bsr     round_corners                   ; (the corners the desktop's colour 0)
        movem.w (sp)+,d0-d1
.icon:  movem.w d0-d1,-(sp)
        add.w   #(DRIVE_W-32)/2,d0
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        movem.w (sp)+,d0-d1
        move.l  a2,a0                           ; its name, centred, with a shadow
        moveq   #0,d3
        move.w  d0,d4
        bsr     text_width
        neg.w   d0
        add.w   #DRIVE_W,d0
        asr.w   #1,d0
        add.w   d4,d0
        add.w   #36,d1
        tst.w   d5
        beq.s   .plain
        movem.w d0-d1,-(sp)                     ; chosen: on the accent
        subq.w  #3,d0
        subq.w  #1,d1
        move.w  d0,d2
        bsr     text_width
        exg     d0,d2
        addq.w  #6,d2
        moveq   #FONT_H+2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        bra.s   .white
.plain: addq.w  #1,d0
        addq.w  #1,d1
        moveq   #C_DESKDARK,d2
        bsr     draw_text_keep
        subq.w  #1,d0
        subq.w  #1,d1
.white: moveq   #C_DESKTEXT,d2
        bsr     draw_text_keep
        movem.l (sp)+,d0-d6/a0-a2
        rts

; The desktop's icon under the pointer → D0 = 0 none, 1 the drive, 2 the Trash
desk_at:
        movem.l d1-d3,-(sp)
        moveq   #1,d3
        bsr     drive_place
        bsr.s   .hit
        beq.s   .done
        moveq   #0,d3
.done:  move.l  d3,d0
        movem.l (sp)+,d1-d3
        rts
.hit:   move.w  mouse_x,d2                      ; Z set if the pointer is on the one at D0, D1
        sub.w   d0,d2
        bmi.s   .miss
        cmp.w   #DRIVE_W,d2
        bge.s   .miss
        move.w  mouse_y,d2
        sub.w   d1,d2
        bmi.s   .miss
        cmp.w   #50,d2
        bge.s   .miss
        cmp.w   d2,d2
        rts
.miss:  moveq   #1,d2
        rts

; The desktop's icon D0 opened: 1 the drive, 2 the Trash
open_desk:
        movem.l d0/a0,-(sp)
        cmp.w   #2,d0
        beq.s   .trash
        lea     empty,a0
        bsr     open_window
        bra.s   .done
.trash: bsr     open_trash
.done:  movem.l (sp)+,d0/a0
        rts

; draw_text, keeping D0
draw_text_keep:
        move.w  d0,-(sp)
        bsr     draw_text
        move.w  (sp)+,d0
        rts

; → D0, D1: the drive's place on the desktop (the top left of its column)
drive_place:
        move.w  scr_w,d0
        sub.w   #DRIVE_W+14,d0
        moveq   #MENU_H+14,d1
        rts

; The menu bar: NovaOS's star, the menus' names, and the clock
render_bar:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     blt_wait
        move.l  bar_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        moveq   #MENU_H,d2
        bsr     use_canvas
        moveq   #0,d0
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #MENU_H-1,d3
        moveq   #C_MENUBAR,d4
        bsr     fill_rect
        moveq   #MENU_H-1,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        lea     pictures+P_STAR,a0
        moveq   #12,d0
        moveq   #(MENU_H-P_STAR_H)/2,d1
        moveq   #P_STAR_W,d2
        moveq   #P_STAR_H,d3
        bsr     draw_pic
        moveq   #0,d7                           ; the menus
.menu:  lea     menu_x,a1
        move.w  d7,d6
        add.w   d6,d6
        move.w  (a1,d6.w),d0
        lea     menu_titles,a1
        move.w  d7,d6
        lsl.w   #2,d6
        move.l  (a1,d6.w),a0
        moveq   #0,d3
        tst.w   d7
        bne.s   .notfirst
        moveq   #1,d3                           ; NovaOS in bold
.notfirst:
        moveq   #C_TEXT,d2
        cmp.w   menu_open,d7
        bne.s   .title
        movem.w d0/d3,-(sp)                     ; open: on the accent
        subq.w  #8,d0
        move.w  d0,d5
        bsr     text_width
        move.w  d0,d2
        add.w   #16,d2
        move.w  d5,d0
        moveq   #0,d1
        moveq   #MENU_H-1,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0/d3
        moveq   #C_WHITE,d2
.title: moveq   #(MENU_H-FONT_H)/2,d1
        bsr     draw_text
        addq.w  #1,d7
        cmp.w   #MENUS,d7
        blo.s   .menu
        ; the clock
        lea     clock_text,a0
        moveq   #0,d3
        bsr     text_width
        neg.w   d0
        add.w   scr_w,d0
        sub.w   #14,d0
        moveq   #(MENU_H-FONT_H)/2,d1
        moveq   #C_TEXT,d2
        bsr     draw_text
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Where each menu's name goes on the bar
layout_menus:
        movem.l d0-d3/a0-a2,-(sp)
        lea     menu_titles,a1
        lea     menu_x,a2
        moveq   #34,d1                          ; after the star
        moveq   #0,d2
.menu:  move.w  d1,(a2)+
        move.l  (a1)+,a0
        moveq   #0,d3
        tst.w   d2
        bne.s   .plain
        moveq   #1,d3
.plain: bsr     text_width
        add.w   d0,d1
        add.w   #18,d1
        addq.w  #1,d2
        cmp.w   #MENUS,d2
        blo.s   .menu
        movem.l (sp)+,d0-d3/a0-a2
        rts

; The clock in the menu bar, when the minute changes
update_clock:
        movem.l d0-d3/a0,-(sp)
        move.l  frame,d0
        and.w   #31,d0
        bne.s   .done
        lea     HOST,a0
        clr.l   HOST_ARG0(a0)
        move.l  #HOST_TIME,HOST_CMD(a0)
        move.l  HOST_RESULT(a0),d0
        move.w  d0,d1
        lsr.w   #8,d1                           ; the minute
        swap    d0                              ; the hour
        move.w  d0,d2
        lsl.w   #8,d2
        or.w    d1,d2
        cmp.w   clock,d2
        beq.s   .done
        move.w  d2,clock
        lea     clock_text,a0
        and.l   #$FF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        move.b  #':',(a0)+
        and.l   #$FF,d1
        divu.w  #10,d1
        add.b   #'0',d1
        move.b  d1,(a0)+
        swap    d1
        add.b   #'0',d1
        move.b  d1,(a0)+
        clr.b   (a0)
        bsr     render_bar
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Menus
; ════════════════════════════════════════════════════════════════════════

; Opens menu D0 (or closes the one open, with −1)
open_menu:
        movem.l d0-d7/a0-a2,-(sp)
        move.w  d0,menu_open
        move.w  #-1,menu_hover
        tst.w   d0
        bmi     .shut
        cmp.w   #MENUS,d0
        bhs.s   .popup
        add.w   d0,d0                           ; a menu of the bar: under its name
        lea     menu_x,a0
        move.w  (a0,d0.w),d0
        subq.w  #8,d0
        move.w  d0,menu_left
        move.w  #MENU_H-1,menu_top
        bsr     measure_menu
        bra.s   .placed
.popup: bsr     measure_menu                    ; one at the pointer (MENUS): below and right of
        move.w  ctx_at_x,d0                     ; it, or above or left where there is no room
        move.w  d0,d1
        add.w   menu_mw,d1
        addq.w  #3,d1
        cmp.w   scr_w,d1
        ble.s   .xok
        sub.w   menu_mw,d0
        bpl.s   .xok
        moveq   #0,d0
.xok:   move.w  d0,menu_left
        move.w  ctx_at_y,d0
        move.w  d0,d1
        add.w   menu_mh,d1
        addq.w  #4,d1
        cmp.w   scr_h,d1
        ble.s   .yok
        sub.w   menu_mh,d0
        sub.w   ctx_flip,d0                     ; (a list: above its box)
        cmp.w   #MENU_H,d0
        bge.s   .yok
        moveq   #MENU_H,d0
.yok:   move.w  d0,menu_top
.placed:
        bsr     render_menu
.shut:  bsr     render_bar
        st      dirty
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The open menu's items → A2; its size into menu_mw, menu_mh
measure_menu:
        movem.l d0-d3/a0,-(sp)
        move.l  ctx_items,a2                    ; a menu at the pointer: its items
        move.w  menu_open,d0
        cmp.w   #MENUS,d0
        bhs.s   .popup
        lsl.w   #2,d0
        lea     menu_items,a2
        move.l  (a2,d0.w),a2
.popup: move.l  a2,a1
        moveq   #120,d2                         ; the widest, at least 120 …
        cmp.w   #MENUS,menu_open                ; … or, at the pointer, as wide as asked
        blo.s   .wide
        cmp.w   ctx_minw,d2
        bhs.s   .wide
        move.w  ctx_minw,d2
.wide:
        moveq   #6,d1                           ; the height
.item:  move.w  (a1)+,d0
        bmi.s   .done
        move.l  (a1)+,a0
        tst.w   d0
        bne.s   .text
        addq.w  #SEP_H,d1
        bra.s   .item
.text:  add.w   #ITEM_H,d1
        moveq   #0,d3
        movem.l a0-a1,-(sp)                     ; its name, and its keys after a gap
        bsr     menu_label
        lea     line_buf,a0
        bsr     text_width
        add.w   #30,d0
        cmp.l   #0,a1
        beq.s   .nokeys
        move.w  d0,-(sp)
        move.l  a1,a0
        bsr     text_width
        add.w   (sp)+,d0
        add.w   #24,d0
.nokeys:
        movem.l (sp)+,a0-a1
        cmp.w   d2,d0
        ble.s   .item
        move.w  d0,d2
        bra.s   .item
.done:  move.w  d2,menu_mw
        move.w  d1,menu_mh
        movem.l (sp)+,d0-d3/a0
        rts

render_menu:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     blt_wait
        move.l  menu_buf,a0
        move.w  #MENU_BUF_W,d0
        move.w  #MENU_BUF_W,d1
        move.w  #MENU_BUF_H,d2
        bsr     use_canvas
        bsr     measure_menu
        moveq   #0,d0
        moveq   #0,d1
        move.w  menu_mw,d2
        move.w  menu_mh,d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        moveq   #1,d0
        moveq   #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        bsr     round_corners
        moveq   #3,d6                           ; the line
        moveq   #0,d7                           ; the item
.item:  move.w  (a2)+,d5
        bmi     .done
        move.l  (a2)+,a0
        tst.w   d5
        bne.s   .text
        moveq   #8,d0                           ; a line between
        move.w  d6,d1
        addq.w  #SEP_H/2,d1
        move.w  menu_mw,d2
        sub.w   #16,d2
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        addq.w  #SEP_H,d6
        addq.w  #1,d7
        bra.s   .item
.text:  moveq   #C_TEXT,d2
        cmp.w   menu_hover,d7
        bne.s   .plain
        moveq   #4,d0                           ; under the pointer: on the accent
        move.w  d6,d1
        move.w  menu_mw,d2
        subq.w  #8,d2
        moveq   #ITEM_H,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        moveq   #C_WHITE,d2
.plain: bsr     checked                         ; the view the front window has: a check by it
        bne.s   .unchecked
        movem.l d2/a0,-(sp)
        lea     pictures+P_CHECK,a0
        moveq   #4,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-P_CHECK_H)/2,d1
        moveq   #P_CHECK_W,d2
        moveq   #P_CHECK_H,d3
        cmp.w   menu_hover,d7
        bne.s   .tick
        lea     pictures+P_CHECKWHITE,a0
.tick:  bsr     draw_pic
        movem.l (sp)+,d2/a0
.unchecked:
        move.l  a1,-(sp)
        bsr     menu_label                      ; its name, and its keys at the right
        lea     line_buf,a0
        moveq   #14,d0
        move.w  d6,d1
        addq.w  #(ITEM_H-FONT_H)/2,d1
        moveq   #0,d3
        bsr     draw_text
        cmp.l   #0,a1
        beq.s   .nokeys
        move.l  a1,a0
        bsr     text_width
        neg.w   d0
        add.w   menu_mw,d0
        sub.w   #12,d0
        cmp.w   #C_WHITE,d2
        beq.s   .keycol
        moveq   #C_TEXTDIM,d2
.keycol:
        bsr     draw_text
.nokeys:
        move.l  (sp)+,a1
        add.w   #ITEM_H,d6
        addq.w  #1,d7
        bra     .item
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The item of the open menu at the mouse (D0, D1 on the screen) → D0 = its index, or −1; D1 = its action
menu_item_at:
        movem.l d2-d6/a0/a2,-(sp)
        move.w  d0,d4
        move.w  d1,d5
        bsr     measure_menu
        sub.w   menu_left,d4
        bmi.s   .none
        cmp.w   menu_mw,d4
        bhs.s   .none
        sub.w   menu_top,d5
        subq.w  #3,d5
        bmi.s   .none
        moveq   #0,d6                           ; the item
.item:  move.w  (a2)+,d1
        bmi.s   .none
        move.l  (a2)+,a0
        moveq   #SEP_H,d2
        tst.w   d1
        beq.s   .size
        moveq   #ITEM_H,d2
.size:  cmp.w   d2,d5
        blt.s   .here
        sub.w   d2,d5
        addq.w  #1,d6
        bra.s   .item
.here:  tst.w   d1
        beq.s   .none                           ; a line
        move.w  d6,d0
        bra.s   .done
.none:  moveq   #-1,d0
        moveq   #0,d1
.done:  movem.l (sp)+,d2-d6/a0/a2
        rts

; The menu whose name is at x D0 on the bar → D0, or −1
menu_title_at:
        movem.l d1-d3/a0-a1,-(sp)
        lea     menu_x,a1
        moveq   #MENUS-1,d1
.menu:  move.w  d1,d2
        add.w   d2,d2
        move.w  (a1,d2.w),d3
        subq.w  #8,d3
        cmp.w   d3,d0
        bge.s   .found
        dbf     d1,.menu
        moveq   #-1,d0
        bra.s   .done
.found: tst.w   d1
        bne.s   .ok
        cmp.w   #8,d0                           ; left of the first: the star
        bge.s   .ok
        moveq   #-1,d0
        bra.s   .done
.ok:    move.w  d1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Windows
; ════════════════════════════════════════════════════════════════════════

; D0 = a window's number → A0 = it
win_ptr:
        move.l  d0,-(sp)
        and.l   #$FF,d0
        mulu.w  #W_SIZE,d0
        lea     wins,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; → D0 = the front window's number, or −1
front:  moveq   #0,d0
        move.w  zcount,d0
        subq.w  #1,d0
        bmi.s   .none
        lea     zorder,a0
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        rts
.none:  moveq   #-1,d0
        rts

; Opens a window on the folder A0 (from the drive's top, "" or "asm/"), or brings its window forward
open_window:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  a0,a2
        lea     wins,a1                         ; open already?
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .nextfind
        cmp.w   #KIND_FOLDER,W_KIND(a1)
        bne.s   .nextfind
        movem.l a1,-(sp)
        lea     W_PATH(a1),a0
        move.l  a2,a1
        jsr     same_text
        movem.l (sp)+,a1                        ; (movem keeps the flags)
        bne.s   .nextfind
        bsr     to_front
        bra     .done
.nextfind:
        lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window                     ; a new one
        bmi     .done
        bsr     win_ptr
        move.l  a0,a1
        move.w  #1,W_FLAGS(a1)
        move.w  #KIND_FOLDER,W_KIND(a1)
        lea     W_PATH(a1),a0
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a0)+
        dbeq    d1,.copy
        clr.b   (a0)
        ; cascaded from the top left, as many as are open
        move.w  zcount,d1
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #48,d1
        move.w  d1,W_X(a1)
        mulu.w  #22,d2
        add.w   #MENU_H+24,d2
        move.w  d2,W_Y(a1)
        move.w  #440,d1
        move.w  scr_w,d2
        sub.w   W_X(a1),d2
        sub.w   #20,d2
        cmp.w   d2,d1
        ble.s   .ww
        move.w  d2,d1
.ww:     move.w  d1,W_W(a1)
        move.w  #270,d1
        move.w  scr_h,d2
        sub.w   W_Y(a1),d2
        sub.w   #16,d2
        cmp.w   d2,d1
        ble.s   .hh
        move.w  d2,d1
.hh:     move.w  d1,W_H(a1)
        clr.l   W_SCROLL(a1)
        move.w  #-1,W_SEL(a1)
        clr.w   W_PRESSED(a1)
        clr.w   W_VIEW(a1)
        clr.w   W_ZOOMED(a1)
        clr.w   W_ZPRESSED(a1)
        clr.w   W_BPRESSED(a1)
        move.l  a1,a0
        bsr     load_folder
        move.l  a3,-(sp)                        ; its way starts here
        move.l  a1,a3
        bsr     hist_start
        move.l  (sp)+,a3
        bsr     push_front
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; → D0 = a free window's number (N clear), or −1 (N set)
free_window:
        movem.l d1/a0,-(sp)
        lea     wins,a0
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a0)
        beq.s   .found
        lea     W_SIZE(a0),a0
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        bra.s   .done
.found: clr.w   W_MINI(a0)
        clr.w   W_MPRESSED(a0)
        clr.w   W_FPRESSED(a0)
        clr.w   W_HN(a0)                        ; (its way: none yet)
        clr.w   W_HI(a0)
        tst.l   d0
.done:  movem.l (sp)+,d1/a0
        rts

; Window D0, new, in front of the others: drawn, and the one that was in front drawn as behind
push_front:
        st      cfg_dirty                       ; (the windows changed: kept, soon)
        movem.l d0-d1/a0,-(sp)
        move.l  d0,d1
        bsr     front
        lea     zorder,a0
        move.w  zcount,d1
        move.b  3(sp),(a0,d1.w)                 ; (D0's low byte, saved first)
        addq.w  #1,zcount
        tst.l   d0
        bmi.s   .new
        bsr     win_ptr
        bsr     render_window
.new:   move.l  (sp),d0
        bsr     win_ptr
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0-d1/a0
        rts

; Brings window D0 to the front
to_front:
        movem.l d0-d2/a0,-(sp)
        move.l  d0,d2
        bsr     win_ptr                         ; in the Dock: out of it, in front
        tst.w   W_MINI(a0)
        beq.s   .shown
        jsr     restore
        bra.s   .done
.shown: bsr     front
        cmp.w   d0,d2
        beq.s   .done
        lea     zorder,a0                       ; taken out where it is …
        move.w  zcount,d1
        subq.w  #1,d1
.find:  cmp.b   (a0),d2
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .put
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.put:   subq.w  #1,zcount
        move.l  d2,d0
        bsr     push_front                      ; … and put in front
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Closes window D0
close_window:
        st      cfg_dirty
        movem.l d0-d2/a0,-(sp)
        bsr     win_ptr                         ; an app: told first
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .notapp
        tst.w   W_FLAGS(a0)
        beq.s   .notapp
        move.l  a3,-(sp)
        move.l  a0,a3
        moveq   #EV_CLOSE,d0
        bsr     app_event
        move.l  (sp)+,a3
        move.l  (sp),d0
.notapp:
        cmp.w   playing,d0                      ; its song stops with it
        bne.s   .song
        bsr     stop_song
.song:  cmp.w   edit_win,d0                     ; a name edited in it: no longer
        bne.s   .notedit
        move.w  #-1,edit_win
.notedit:
        cmp.w   prompt_win,d0                   ; its status line's question: no longer
        bne.s   .notprompt
        move.w  #-1,prompt_win
.notprompt:
        cmp.w   anim_win,d0                     ; on its way into the Dock or out of it: no longer
        bne.s   .notanim
        move.w  #-1,anim_win
.notanim:
        move.l  d0,d2
        bsr     win_ptr
        tst.w   W_MINI(a0)                      ; in the Dock: out of it
        beq.s   .notmini
        jsr     unmini
.notmini:
        clr.w   W_FLAGS(a0)
        lea     zorder,a0
        move.w  zcount,d1
        subq.w  #1,d1
        bmi.s   .done
.find:  cmp.b   (a0),d2
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .gone
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.gone:  subq.w  #1,zcount
        bsr     front                           ; the one now in front, drawn as such
        bmi.s   .done
        bsr     win_ptr
        bsr     render_window
.done:  st      dirty
        movem.l (sp)+,d0-d2/a0
        rts

; Draws every window
render_all:
        movem.l d0/d7/a0-a1,-(sp)
        lea     zorder,a1
        move.w  zcount,d7
        bra.s   .next
.win:   moveq   #0,d0
        move.b  (a1)+,d0
        bsr     win_ptr
        bsr     render_window
.next:  dbf     d7,.win
        movem.l (sp)+,d0/d7/a0-a1
        rts

; Reads the folder of window A0 into its entries
load_folder:
        movem.l d0-d2/a1-a2,-(sp)
        exg     a0,a3                           ; (its entries new: none chosen with W_SEL)
        bsr     clear_marks
        exg     a0,a3
        lea     HOST,a1
        move.l  W_ENT(a0),a2
        moveq   #0,d2
.entry: lea     W_PATH(a0),a1
        move.l  a1,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  a2,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        lea     ENTRY(a2),a2
        addq.w  #1,d2
        cmp.w   #MAX_ENTRIES,d2
        blo.s   .entry
.done:  move.w  d2,W_COUNT(a0)
        tst.l   d0                              ; N: not there
        movem.l (sp)+,d0-d2/a1-a2
        rts

; Window A0 drawn into its picture: its frame, title bar, close button, contents and sizing corner
render_window:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  a0,a3
        bsr     blt_wait
        move.l  W_BUF(a3),a0
        move.w  W_W(a3),d0
        move.w  W_W(a3),d1
        move.w  W_H(a3),d2
        bsr     use_canvas
        moveq   #0,d0                           ; the frame and the white inside
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        moveq   #C_BORDER,d4
        bsr     frame_rect
        moveq   #1,d0
        moveq   #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        ; the title bar: darker on the window in front
        moveq   #C_TITLEOFF,d4
        bsr     is_front
        bne.s   .bar
        moveq   #C_TITLE,d4
.bar:   moveq   #TITLE_H-1,d3
        bsr     fill_rect
        moveq   #0,d0
        moveq   #TITLE_H-1,d1
        move.w  W_W(a3),d2
        moveq   #1,d3
        moveq   #C_BORDER,d4
        bsr     fill_rect
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        moveq   #0,d0
        moveq   #0,d1
        bsr     round_corners
        ; the close button
        lea     pictures+P_CLOSEOFF,a0
        bsr     is_front
        bne.s   .close
        lea     pictures+P_CLOSE,a0
        tst.w   W_PRESSED(a3)
        beq.s   .close
        lea     pictures+P_CLOSEDOWN,a0
.close: moveq   #9,d0
        moveq   #(TITLE_H-P_CLOSE_H)/2,d1
        moveq   #P_CLOSE_W,d2
        moveq   #P_CLOSE_H,d3
        bsr     draw_pic
        cmp.w   #KIND_ABOUT,W_KIND(a3)          ; the minimize button
        beq.s   .nomin
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq.s   .nomin
        lea     pictures+P_MINOFF,a0
        bsr     is_front
        bne.s   .min
        lea     pictures+P_MIN,a0
        tst.w   W_MPRESSED(a3)
        beq.s   .min
        lea     pictures+P_MINDOWN,a0
.min:   moveq   #MIN_X,d0
        moveq   #(TITLE_H-P_MIN_H)/2,d1
        moveq   #P_MIN_W,d2
        moveq   #P_MIN_H,d3
        bsr     draw_pic
.nomin:
        cmp.w   #KIND_ABOUT,W_KIND(a3)          ; the zoom button
        beq     .nozoom
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .nozoom
        cmp.w   #KIND_PANEL,W_KIND(a3)
        beq     .nozoom
        cmp.w   #KIND_MUSIC,W_KIND(a3)
        beq     .nozoom
        cmp.w   #KIND_APP,W_KIND(a3)
        beq     .nozoom
        lea     pictures+P_ZOOMOFF,a0
        bsr     is_front
        bne.s   .zoom
        lea     pictures+P_ZOOM,a0
        tst.w   W_ZPRESSED(a3)
        beq.s   .zoom
        lea     pictures+P_ZOOMDOWN,a0
.zoom:  moveq   #ZOOM_X,d0
        moveq   #(TITLE_H-P_ZOOM_H)/2,d1
        moveq   #P_ZOOM_W,d2
        moveq   #P_ZOOM_H,d3
        bsr     draw_pic
        cmp.w   #KIND_FOLDER,W_KIND(a3)         ; a folder: back and forward, grey with nowhere to go
        bne.s   .nozoom
        lea     pictures+P_BACKOFF,a0
        bsr     can_back
        bne.s   .back
        lea     pictures+P_BACK,a0
        tst.w   W_BPRESSED(a3)
        beq.s   .back
        lea     pictures+P_BACKDOWN,a0
.back:  moveq   #BACK_X,d0
        moveq   #(TITLE_H-P_BACK_H)/2,d1
        moveq   #P_BACK_W,d2
        moveq   #P_BACK_H,d3
        bsr     draw_pic
        lea     pictures+P_FWDOFF,a0
        bsr     can_fwd
        bne.s   .fwd
        lea     pictures+P_FWD,a0
        tst.w   W_FPRESSED(a3)
        beq.s   .fwd
        lea     pictures+P_FWDDOWN,a0
.fwd:   moveq   #BACK_X+18,d0
        moveq   #(TITLE_H-P_FWD_H)/2,d1
        moveq   #P_FWD_W,d2
        moveq   #P_FWD_H,d3
        bsr     draw_pic
.nozoom:
        ; the title, centred
        bsr     window_title                    ; → A0
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #200,d0                         ; (clear of the buttons at the left)
        cmp.w   #KIND_APP,W_KIND(a3)            ; (an app's: two of them, no arrows)
        bne.s   .twide
        add.w   #100,d0
.twide: cmp.w   #40,d0
        bge.s   .tw
        moveq   #40,d0
.tw:    moveq   #1,d3
        bsr     fit_text
        lea     line_buf,a0
        bsr     text_width
        neg.w   d0
        add.w   W_W(a3),d0
        asr.w   #1,d0
        moveq   #(TITLE_H-FONT_H)/2,d1
        moveq   #C_TEXT,d2
        bsr     is_front
        beq.s   .ttext
        moveq   #C_TEXTDIM,d2
.ttext: bsr     draw_text
        ; the contents
        cmp.w   #KIND_ALERT,W_KIND(a3)
        bne.s   .notalert
        bsr     render_alert
        bra     .done
.notalert:
        cmp.w   #KIND_PANEL,W_KIND(a3)
        bne.s   .notpanel
        bsr     render_panel
        bra     .done
.notpanel:
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        bne.s   .folder
        bsr     render_about
        bra.s   .grip
.folder:
        cmp.w   #KIND_PICTURE,W_KIND(a3)
        bne.s   .notpic
        bsr     render_picture
        bra     .grip
.notpic:
        cmp.w   #KIND_MUSIC,W_KIND(a3)
        bne.s   .notsong
        bsr     render_music
        bra     .done
.notsong:
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .notapp
        bsr     render_app
        bra     .done
.notapp:
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .files
        bsr     render_text
        bra.s   .grip
.files: tst.w   W_VIEW(a3)
        beq.s   .icons
        bsr     render_list
        bra.s   .grip
.icons: bsr     render_folder
        ; the sizing corner: three short diagonals
.grip:  cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .done
        moveq   #0,d0
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        moveq   #2,d6
.diag:  move.w  d6,d5
        mulu.w  #4,d5
        addq.w  #3,d5                           ; its length
        moveq   #0,d7
.dot:   move.w  W_W(a3),d0
        subq.w  #3,d0
        sub.w   d7,d0
        move.w  W_H(a3),d1
        sub.w   d5,d1
        subq.w  #1,d1
        add.w   d7,d1
        moveq   #1,d2
        moveq   #1,d3
        moveq   #C_GRIP,d4
        bsr     fill_rect
        addq.w  #1,d7
        cmp.w   d5,d7
        blo.s   .dot
        dbf     d6,.diag
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Z set if window A3 is the one in front
is_front:
        movem.l d0-d1/a0,-(sp)
        bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.l   a0,a3
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The four corners of D0, D1, D2 × D3 rounded off: in each the corner pixel and the two beside it
; see-through (0), and the one in from it the colour of the edge there, so that the edge goes round
round_corners:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d4
        bra.s   corners

; The same, the corners in colour D4 (a button on a window)
round_corners_c:
        movem.l d0-d7/a0-a1,-(sp)
corners:
        cmp.w   #4,d2
        blt.s   .done
        cmp.w   #4,d3
        blt.s   .done
        move.w  d0,d5                           ; the left, the right, the top, the bottom
        move.w  d0,d6
        add.w   d2,d6
        subq.w  #1,d6
        move.w  d1,d7
        add.w   d3,d1
        subq.w  #1,d1
        move.w  d1,a0
        move.w  d5,d0                           ; each corner, and which way is in from it
        move.w  d7,d1
        moveq   #1,d2
        moveq   #1,d3
        bsr.s   .one
        move.w  d6,d0
        moveq   #-1,d2
        bsr.s   .one
        move.w  a0,d1
        moveq   #-1,d3
        bsr.s   .one
        move.w  d5,d0
        moveq   #1,d2
        bsr.s   .one
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
; The corner at D0, D1, D2 and D3 in from it (±1), D4 round it
.one:   movem.l d0-d1/d5/a1,-(sp)
        move.w  d4,d5                           ; the edge's colour: two in along the side
        add.w   d2,d0
        add.w   d2,d0
        bsr     pix_addr
        beq.s   .noedge
        move.b  (a1),d5
.noedge:
        movem.l (sp),d0-d1
        bsr.s   .put                            ; the corner …
        add.w   d2,d0
        bsr.s   .put                            ; … the one beside it …
        sub.w   d2,d0
        add.w   d3,d1
        bsr.s   .put                            ; … and the other
        add.w   d2,d0
        bsr     pix_addr                        ; the one in from it: the edge
        beq.s   .out
        move.b  d5,(a1)
.out:   movem.l (sp)+,d0-d1/d5/a1
        rts
.put:   bsr     pix_addr
        beq.s   .off
        move.b  d4,(a1)
.off:   rts

; The canvas's pixel at D0, D1 → A1 (Z clear), or Z set if it is outside the clip
pix_addr:
        cmp.w   clip_x0,d0
        blt.s   .outside
        cmp.w   clip_x1,d0
        bge.s   .outside
        cmp.w   clip_y0,d1
        blt.s   .outside
        cmp.w   clip_y1,d1
        bge.s   .outside
        move.l  d1,-(sp)
        mulu.w  cv_stride,d1
        move.l  cv_buf,a1
        add.l   d1,a1
        move.l  (sp)+,d1
        add.w   d0,a1
        move.l  a1,-(sp)                        ; (a canvas is never at 0: Z clear)
        tst.l   (sp)+
        rts
.outside:
        cmp.w   d0,d0
        rts

; Window A3's title → A0: its folder's name, the drive's for the top
window_title:
        movem.l d0/a1,-(sp)
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: the name it gives
        bne.s   .notapp
        move.l  W_APP(a3),a0
        move.l  APP_TITLE(a0),a0
        bra     .done
.notapp:
        lea     txt_about_title,a0
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq     .done
        lea     txt_empty_title,a0
        cmp.w   #KIND_ALERT,W_KIND(a3)
        bne.s   .notalert
        cmp.w   #ALERT_SAVE,W_VIEW(a3)
        bne.s   .notsavet
        lea     txt_save_title,a0
        bra     .done
.notsavet:
        cmp.w   #ALERT_BUILD,W_VIEW(a3)
        bne     .done
        lea     txt_build_title,a0
        bra     .done
.notalert:
        lea     txt_trash,a0
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .named
        bsr     is_trash
        beq     .done
.named: lea     txt_i_panel,a0
        cmp.w   #KIND_PANEL,W_KIND(a3)
        beq     .done
        lea     txt_drive,a0
        lea     W_PATH(a3),a1
        tst.b   (a1)
        beq     .done
        lea     title_buf,a0                    ; the last part, without its /
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #2,a1                           ; its /
.back:  cmp.l   #0,a1
        lea     W_PATH(a3),a0
        cmp.l   a0,a1
        beq.s   .copy
        cmp.b   #'/',-1(a1)
        beq.s   .copy
        subq.l  #1,a1
        bra.s   .back
.copy:  lea     title_buf,a0
.cp:    move.b  (a1)+,d0
        beq.s   .cut
        cmp.b   #'/',d0
        beq.s   .cut
        move.b  d0,(a0)+
        bra.s   .cp
.cut:   clr.b   (a0)
        cmp.w   #KIND_TEXT,W_KIND(a3)           ; a text changed, not saved: a star after it
        bne.s   .notmod
        tst.w   W_MOD(a3)
        beq.s   .notmod
        move.b  #' ',(a0)+
        move.b  #'*',(a0)+
        clr.b   (a0)
.notmod:
        cmp.w   #KIND_PICTURE,W_KIND(a3)        ; a picture: its size after its name
        bne.s   .titled
        move.l  a0,a1
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  W_TEXTLEN(a3),d0
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'x',(a1)+
        move.b  #' ',(a1)+
        move.w  W_TEXTLEN+2(a3),d0
        bsr     put_number
        clr.b   (a1)
.titled:
        lea     title_buf,a0
.done:  movem.l (sp)+,d0/a1
        rts

; The folder's entries as icons in rows, scrolled; the chosen one on the accent; the scroll bar
render_folder:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box                     ; → D0–D3
        movem.w d0-d3,-(sp)
        move.w  d2,d4
        sub.w   d0,d4
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        ; how many in a row, and how high they all are
        move.w  d4,d5
        subq.w  #8,d5
        ext.l   d5
        divu.w  #CELL_W,d5
        tst.w   d5
        bne.s   .cols
        moveq   #1,d5
.cols:  move.w  d5,W_COLS(a3)
        moveq   #0,d6
        move.w  W_COUNT(a3),d6
        add.w   d5,d6
        subq.w  #1,d6
        divu.w  d5,d6                           ; rows
        mulu.w  #CELL_H,d6
        add.w   #12,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        ; the icons
        moveq   #0,d7
.entry: cmp.w   W_COUNT(a3),d7
        bhs     .bar
        bsr     cell_place                      ; → D0, D1
        movem.w (sp),d2-d3                      ; (the box's left and top)
        cmp.w   clip_y1,d1
        bge     .nexte
        move.w  d1,d2
        add.w   #CELL_H,d2
        cmp.w   clip_y0,d2
        ble     .nexte
        move.l  W_ENT(a3),a2
        move.w  d7,d2
        mulu.w  #ENTRY,d2
        add.l   d2,a2
        bsr     is_chosen                       
        beq.s   .lit
        bsr     is_drop                         ; where a dragged icon would go: lit too
        bne.s   .icon
.lit:   movem.w d0-d1,-(sp)                     ; chosen: a light square behind the icon
        add.w   #(CELL_W-40)/2,d0
        subq.w  #3,d1
        moveq   #40,d2
        moveq   #39,d3
        moveq   #C_ACCENTLIGHT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
.icon:  movem.w d0-d1,-(sp)
        lea     8(a2),a0
        bsr     icon_of
        mulu.w  #1024,d0
        lea     icons,a0
        add.l   d0,a0
        movem.w (sp),d0-d1
        add.w   #(CELL_W-32)/2,d0
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        bsr     editing                         ; its name being edited: in a box instead
        bne.s   .label
        movem.w (sp)+,d0-d1
        add.w   #CELL_W/2,d0
        add.w   #38,d1
        moveq   #1,d2
        bsr     draw_edit
        bra     .nexte
.label: lea     8(a2),a0                        ; the name, centred under it, a folder's without its /
        lea     title_buf,a1
.nm:    move.b  (a0)+,(a1)+
        bne.s   .nm
        cmp.b   #'/',-2(a1)
        bne.s   .slash
        clr.b   -2(a1)
.slash: lea     title_buf,a0
        lea     line_buf,a1
        move.w  #CELL_W-6,d0
        moveq   #0,d3
        bsr     fit_text
        lea     line_buf,a0
        bsr     text_width
        move.w  d0,d4
        movem.w (sp)+,d0-d1
        add.w   #38,d1
        neg.w   d4
        add.w   #CELL_W,d4
        asr.w   #1,d4
        add.w   d4,d0
        moveq   #C_TEXT,d2
        bsr     is_chosen                       
        bne.s   .name
        movem.w d0-d1,-(sp)
        subq.w  #3,d0
        subq.w  #1,d1
        bsr     text_width
        move.w  d0,d2
        addq.w  #6,d2
        movem.w (sp),d0-d1
        subq.w  #3,d0
        subq.w  #1,d1
        moveq   #FONT_H+2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        moveq   #C_WHITE,d2
.name:  moveq   #0,d3
        bsr     draw_text
.nexte: addq.w  #1,d7
        bra     .entry
        ; the scroll bar at the right, and its thumb when there is more than shows
.bar:   addq.l  #8,sp
        bsr     scroll_bar
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Window A3's scroll bar at the right of its contents, and its thumb when there is more than shows
scroll_bar:
        movem.l d0-d7,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        bsr     content_box
        move.w  d0,d5
        add.w   d2,d5                           ; the bar's x
        move.w  d5,d0
        moveq   #SB_W,d2
        moveq   #C_TRACK,d4
        bsr     fill_rect
        bsr     thumb_place                     ; → D2 its top, D4 its height
        beq.s   .done
        add.w   d2,d1
        move.w  d5,d0
        addq.w  #2,d0
        addq.w  #2,d1
        moveq   #SB_W-4,d2
        move.w  d4,d3
        subq.w  #4,d3
        moveq   #C_THUMB,d4
        bsr     fill_rect
.done:  movem.l (sp)+,d0-d7
        rts

; Window A3's scroll bar → D2 = its thumb's top (from the contents' top), D4 = its height, D6 = the
; height shown, D7 = all of it (pixels); Z set if it all shows, and there is no thumb
thumb_place:
        movem.l d0-d1/d3,-(sp)
        bsr     content_box
        moveq   #0,d6
        move.w  d3,d6
        move.l  W_CONTENT(a3),d7
        moveq   #0,d2
        moveq   #0,d4
        cmp.l   d6,d7
        ble.s   .none
        move.l  d6,d4                           ; its height: shown² / all
        mulu.l  d6,d4
        divul.l d7,d4
        cmp.l   #16,d4
        bge.s   .th
        moveq   #16,d4
.th:    move.l  d6,d2                           ; its top: scroll · (shown − thumb) / (all − shown)
        sub.l   d4,d2
        ble.s   .none
        mulu.l  W_SCROLL(a3),d2
        move.l  d7,d0
        sub.l   d6,d0
        divul.l d0,d2
        moveq   #1,d0                           ; Z clear
        bra.s   .done
.none:  moveq   #0,d2
        moveq   #0,d0                           ; Z set
.done:  movem.l (sp)+,d0-d1/d3
        rts

; A press at D0, D1 (in window A3, number D7) on its scroll bar: on the thumb it is dragged, above
; or below it the contents move a page, and again while it is held → Z clear if it was on the bar
bar_press:
        movem.l d0-d7,-(sp)
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        beq.s   .bar
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .no
.bar:   move.w  d0,d4
        move.w  d1,d5
        bsr     content_box
        add.w   d2,d0                           ; the bar's x
        cmp.w   d0,d4
        blt.s   .no
        sub.w   d1,d5                           ; from the contents' top
        bmi.s   .no
        cmp.w   d3,d5
        bge.s   .no
        move.w  d7,drag_win
        bsr     thumb_place                     ; → D2 its top, D4 its height
        beq.s   .yes                            ; all of it shows: nothing to move
        sub.w   d2,d5
        bmi.s   .above
        cmp.w   d4,d5
        bge.s   .below
        move.w  #DRAG_THUMB,drag                ; on the thumb: where on it
        move.w  d5,drag_dy
        bra.s   .yes
.above: moveq   #-1,d0
        bra.s   .page
.below: moveq   #1,d0
.page:  move.w  d0,drag_dx                      ; which way
        move.w  #DRAG_PAGE,drag
        bsr     page_scroll
        move.l  frame,d0                        ; held: again after a moment
        add.l   #REPEAT_FIRST,d0
        move.l  d0,repeat_at
.yes:   moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d0-d7
        rts

REPEAT_FIRST    equ     20                      ; frames before a held scroll bar repeats
REPEAT_NEXT     equ     4                       ; and between its pages after that

; Window A3's contents a page up (drag_dx −1) or down (1)
page_scroll:
        movem.l d0-d3/a0,-(sp)
        bsr     content_box
        sub.w   #LINE_H,d3                      ; a page, less a line
        ext.l   d3
        tst.w   drag_dx
        bpl.s   .down
        neg.l   d3
.down:  move.l  W_SCROLL(a3),d0
        add.l   d3,W_SCROLL(a3)
        bsr     clamp_scroll
        cmp.l   W_SCROLL(a3),d0
        beq.s   .done
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d3/a0
        rts

; The scroll bar held (DRAG_THUMB, DRAG_PAGE) while the pointer moves
bar_held:
        movem.l d0-d7/a0/a3,-(sp)
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        bsr     content_box
        move.w  mouse_y,d5
        sub.w   W_Y(a3),d5
        sub.w   d1,d5                           ; the pointer, from the contents' top
        bsr     thumb_place                     ; → D2 its top, D4 its height, D6 shown, D7 all
        beq     .done
        cmp.w   #DRAG_THUMB,drag
        bne.s   .page
        sub.w   drag_dy,d5                      ; the thumb's new top
        ext.l   d5
        bpl.s   .top
        moveq   #0,d5
.top:   move.l  d6,d1                           ; as far as it goes
        sub.l   d4,d1
        cmp.l   d1,d5
        ble.s   .end
        move.l  d1,d5
.end:   sub.l   d6,d7                           ; scroll = top · (all − shown) / (shown − thumb)
        mulu.l  d7,d5
        divul.l d1,d5
        cmp.l   W_SCROLL(a3),d5
        beq.s   .done
        move.l  d5,W_SCROLL(a3)
        bsr     clamp_scroll
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra.s   .done
.page:  move.l  frame,d0                        ; a page at a time, until the thumb reaches the pointer
        cmp.l   repeat_at,d0
        blo.s   .done
        add.l   #REPEAT_NEXT,d0
        move.l  d0,repeat_at
        tst.w   drag_dx
        bpl.s   .below
        cmp.w   d2,d5
        bge.s   .done
        bra.s   .move
.below: add.w   d4,d2
        cmp.w   d2,d5
        blt.s   .done
.move:  bsr     page_scroll
.done:  movem.l (sp)+,d0-d7/a0/a3
        rts

; Window A3's contents → D0, D1 (its top left in the window), D2, D3 (its size, without the scroll bar)
content_box:
        moveq   #1,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        sub.w   #SB_W+2,d2
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        cmp.w   #KIND_TEXT,W_KIND(a3)           ; a text: its status line under it
        bne.s   .box
        sub.w   #STATUS_H,d3
.box:   rts

; Entry D7's cell in window A3 → D0, D1 (its top left in the window)
cell_place:
        movem.l d2-d5,-(sp)
        bsr     content_box
        tst.w   W_VIEW(a3)
        beq.s   .icons
        move.w  d7,d2                           ; a list: a row each, under the header
        mulu.w  #LIST_ROW,d2
        add.w   #LIST_HEAD,d2
        add.w   d2,d1
        sub.w   W_SCROLL+2(a3),d1
        movem.l (sp)+,d2-d5
        rts
.icons: move.w  d2,d4                           ; centred: the room left over, halved
        move.w  W_COLS(a3),d5
        mulu.w  #CELL_W,d5
        sub.w   d5,d4
        asr.w   #1,d4
        add.w   d4,d0
        moveq   #0,d4
        move.w  d7,d4
        divu.w  W_COLS(a3),d4                   ; row, column
        move.w  d4,d5
        mulu.w  #CELL_H,d5
        add.w   d5,d1
        addq.w  #8,d1
        sub.w   W_SCROLL+2(a3),d1
        swap    d4
        mulu.w  #CELL_W,d4
        add.w   d4,d0
        movem.l (sp)+,d2-d5
        rts

; Keeps window A3's scroll within its contents
clamp_scroll:
        movem.l d0-d3,-(sp)
        bsr     content_box
        move.l  W_CONTENT(a3),d0
        ext.l   d3
        sub.l   d3,d0
        bpl.s   .most
        moveq   #0,d0
.most:  cmp.l   W_SCROLL(a3),d0
        bge.s   .least
        move.l  d0,W_SCROLL(a3)
.least: tst.l   W_SCROLL(a3)
        bpl.s   .done
        clr.l   W_SCROLL(a3)
.done:  movem.l (sp)+,d0-d3
        rts

; The entry of window A3 at D0, D1 (in the window) → D0, or −1
entry_at:
        movem.l d1-d7,-(sp)
        move.w  d0,d5
        move.w  d1,d6
        tst.w   W_VIEW(a3)
        beq.s   .icons
        bsr     content_box                     ; a list: the row under the pointer
        add.w   #LIST_HEAD,d1
        sub.w   d1,d6
        bmi.s   .none
        sub.w   d0,d5
        bmi.s   .none
        cmp.w   d2,d5
        bge.s   .none
        add.w   W_SCROLL+2(a3),d6
        ext.l   d6
        divu.w  #LIST_ROW,d6
        cmp.w   W_COUNT(a3),d6
        bhs.s   .none
        move.w  d6,d0
        bra.s   .done
.icons: moveq   #0,d7
.entry: cmp.w   W_COUNT(a3),d7
        bhs.s   .none
        bsr     cell_place
        move.w  d5,d2
        sub.w   d0,d2
        bmi.s   .next
        cmp.w   #CELL_W,d2
        bge.s   .next
        move.w  d6,d2
        sub.w   d1,d2
        bmi.s   .next
        cmp.w   #CELL_H-8,d2
        bge.s   .next
        move.w  d7,d0
        bra.s   .done
.next:  addq.w  #1,d7
        bra.s   .entry
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7
        rts

; The icon for the name A0 → D0: a folder (/ at its end), or by its extension
icon_of:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  a0,a1
        sub.l   a2,a2                           ; the last .
.end:   move.b  (a1)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a1,a2
        bra.s   .end
.ended: moveq   #I_FOLDER,d0
        cmp.b   #'/',-2(a1)
        beq.s   .done
        moveq   #I_FILE,d0
        move.l  a2,d1
        beq.s   .done
        lea     extensions,a1                   ; "ext",0, kind.b … "",0
.ext:   tst.b   (a1)
        beq.s   .done
        move.l  a2,a0
.cmp:   move.b  (a0)+,d1
        cmp.b   #'A',d1                         ; as lower case
        blo.s   .low
        cmp.b   #'Z',d1
        bhi.s   .low
        add.b   #32,d1
.low:   move.b  (a1)+,d2
        cmp.b   d1,d2
        bne.s   .skip
        tst.b   d2
        bne.s   .cmp
        moveq   #0,d0
        move.b  (a1),d0                         ; the same: its kind
        bra.s   .done
.skip:  tst.b   d2                              ; to the next in the table
        beq.s   .kind
.rest:  tst.b   (a1)+
        bne.s   .rest
.kind:  addq.l  #1,a1
        bra.s   .ext
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; Texts: a file in a window, its lines numbered
; ════════════════════════════════════════════════════════════════════════

NUM_W           equ     (5*MONO_W)              ; the numbers' column

; Opens a window on the file A0 (from the drive's top), or brings its window forward
open_text:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a0,a2
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .nextfind
        cmp.w   #KIND_TEXT,W_KIND(a1)
        bne.s   .nextfind
        movem.l a1,-(sp)
        lea     W_PATH(a1),a0
        move.l  a2,a1
        bsr     same_text
        movem.l (sp)+,a1
        bne.s   .nextfind
        bsr     to_front
        bra     .done
.nextfind:
        lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        move.w  #KIND_TEXT,W_KIND(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a0)+
        dbeq    d1,.copy
        clr.b   (a0)
        move.w  zcount,d1                       ; cascaded, as the folders are
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #64,d1
        move.w  d1,W_X(a3)
        mulu.w  #22,d2
        add.w   #MENU_H+30,d2
        move.w  d2,W_Y(a3)
        move.w  #500,W_W(a3)
        move.w  #290,W_H(a3)
        bsr     fit_window
        move.w  scr_w,d1                        ; within the screen
        sub.w   W_X(a3),d1
        cmp.w   W_W(a3),d1
        bge.s   .fitw
        move.w  d1,W_W(a3)
.fitw:  move.w  scr_h,d1
        sub.w   W_Y(a3),d1
        cmp.w   W_H(a3),d1
        bge.s   .fith
        move.w  d1,W_H(a3)
.fith:  clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_VIEW(a3)
        bsr     load_text
        bne.s   .cannot
        move.w  #1,W_FLAGS(a3)
        bsr     push_front
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Reads window A3's file and finds where its lines start → Z set if it was read
load_text:
        movem.l d0-d3/a0-a2,-(sp)
        lea     file_buf,a1                     ; "/" and its path: from the drive's top
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
.path:  move.b  (a0)+,(a1)+
        bne.s   .path
        lea     file_buf,a0
        move.l  W_TEXT(a3),a1
        move.l  #TEXT_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .fail
        move.l  d0,W_TEXTLEN(a3)
        clr.w   W_RO(a3)                        ; (as large as there is room for: perhaps cut off,
        cmp.l   #TEXT_MAX,d0                    ; not to be changed)
        blo.s   .room
        move.w  #1,W_RO(a3)
.room:  bsr     scan_lines
        clr.l   W_CLINE(a3)
        clr.l   W_CCOL(a3)
        clr.w   W_GOAL(a3)
        clr.w   W_MOD(a3)
        clr.l   W_MSG(a3)
        clr.w   W_HASSEL(a3)
        clr.l   W_UCUR(a3)
        clr.l   W_UTOP(a3)
        clr.w   W_UTYPE(a3)
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; Line D7 of window A3's text into text_buf: tabs out to every eighth column, at most TEXT_COLS
text_line:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  W_LINES(a3),a0
        move.l  d7,d0
        and.l   #$FFFF,d0
        lsl.l   #2,d0
        move.l  W_TEXT(a3),a1
        add.l   (a0,d0.l),a1
        move.l  W_TEXT(a3),a2
        add.l   W_TEXTLEN(a3),a2
        lea     text_buf,a0
        moveq   #0,d2                           ; the column
.char:  cmp.l   a2,a1
        bhs.s   .end
        cmp.w   #TEXT_COLS,d2
        bhs.s   .end
        move.b  (a1)+,d0
        cmp.b   #10,d0
        beq.s   .end
        cmp.b   #13,d0
        beq.s   .char
        cmp.b   #9,d0
        bne.s   .notab
.tab:   move.b  #' ',(a0)+
        addq.w  #1,d2
        move.w  d2,d1
        and.w   #7,d1
        bne.s   .tab
        bra.s   .char
.notab: move.b  d0,(a0)+
        and.b   #$C0,d0                         ; a later byte of a UTF-8 letter takes no column
        cmp.b   #$80,d0
        beq.s   .char
        addq.w  #1,d2
        bra.s   .char
.end:   clr.b   (a0)
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Window A3's text: the numbers in a light column, the lines beside them
render_text:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box
        movem.w d0-d3,-(sp)
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d3
        move.w  #NUM_W+8,d2
        moveq   #C_STRIPE,d4
        bsr     fill_rect
        moveq   #0,d6                           ; how high it all is
        move.w  W_COUNT(a3),d6
        mulu.w  #LINE_H,d6
        addq.w  #8,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        move.l  W_SCROLL(a3),d7                 ; the first line seen, and how much of it is above
        divul.l #LINE_H,d5:d7
        movem.w (sp),d0-d1
        move.w  d1,d6
        addq.w  #4,d6
        sub.w   d5,d6                           ; its line on the screen
.line:  cmp.w   W_COUNT(a3),d7
        bhs     .done
        cmp.w   clip_y1,d6
        bge     .done
        cmp.w   W_SEL(a3),d7                    ; the line an error is on: lit
        bne.s   .unlit
        movem.w (sp),d0-d2
        move.w  d6,d1
        subq.w  #1,d1
        moveq   #LINE_H,d3
        moveq   #C_ACCENTLIGHT,d4
        bsr     fill_rect
.unlit: lea     line_buf,a1                     ; its number, right-aligned
        move.l  d7,d0
        addq.l  #1,d0
        moveq   #5,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
.space: cmp.b   #'0',(a0)
        bne.s   .num
        tst.b   1(a0)
        beq.s   .num
        move.b  #' ',(a0)+
        bra.s   .space
.num:   lea     line_buf,a0
        movem.w (sp),d0
        addq.w  #3,d0
        move.w  d6,d1
        moveq   #C_TEXTDIM,d2
        moveq   #2,d3
        bsr     draw_text
        bsr     sel_line                        ; (its chosen part lit)
        bsr     text_line
        lea     text_buf,a0
        movem.w (sp),d0
        add.w   #NUM_W+14,d0
        move.w  d6,d1
        moveq   #C_TEXT,d2
        moveq   #2,d3
        bsr     draw_text
        cmp.l   W_CLINE(a3),d7                  ; the cursor's line: the cursor
        bne.s   .nocursor
        bsr     text_cursor
.nocursor:
        add.w   #LINE_H,d6
        addq.w  #1,d7
        bra     .line
.done:  addq.l  #8,sp
        bsr     scroll_bar
        bsr     render_status
        movem.l (sp)+,d0-d7/a0-a2
        rts

; Keys the editor uses
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E

; ════════════════════════════════════════════════════════════════════════
; A folder as a list: a small icon, the name, the size and when it changed
; ════════════════════════════════════════════════════════════════════════

render_list:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     content_box
        movem.w d0-d3,-(sp)
        move.w  #1,W_COLS(a3)
        moveq   #0,d6
        move.w  W_COUNT(a3),d6
        mulu.w  #LIST_ROW,d6
        add.w   #LIST_HEAD+4,d6
        move.l  d6,W_CONTENT(a3)
        bsr     clamp_scroll
        ; the columns: the date from the right, the size before it
        move.w  d0,d4
        add.w   d2,d4
        sub.w   #96,d4
        move.w  d4,list_date
        sub.w   #14,d4
        move.w  d4,list_size
        ; the rows, under the header
        move.w  d1,d4
        add.w   #LIST_HEAD,d4
        add.w   d0,d2
        add.w   d1,d3
        move.w  d4,d1
        bsr     set_clip
        moveq   #0,d7
.row:   cmp.w   W_COUNT(a3),d7
        bhs     .header
        bsr     cell_place                      ; → D0, D1
        cmp.w   clip_y1,d1
        bge     .header
        move.w  d1,d5
        add.w   #LIST_ROW,d5
        cmp.w   clip_y0,d5
        ble     .nextr
        move.l  W_ENT(a3),a2
        move.w  d7,d2
        mulu.w  #ENTRY,d2
        add.l   d2,a2
        move.w  d1,d6                           ; the row's top
        ; its background: chosen on the accent, every other a little grey
        moveq   #-1,d4
        bsr     is_chosen                       
        bne.s   .stripe
        moveq   #C_ACCENT,d4
        bra.s   .fill
.stripe:
        bsr     is_drop                         ; where a dragged icon would go: lit
        bne.s   .stripe2
        moveq   #C_ACCENTLIGHT,d4
        bra.s   .fill
.stripe2:
        btst    #0,d7
        beq.s   .bg
        moveq   #C_STRIPE,d4
.fill:  movem.w (sp),d0/d1/d2
        move.w  d6,d1
        moveq   #LIST_ROW,d3
        bsr     fill_rect
.bg:    movem.w (sp),d0
        addq.w  #6,d0                           ; its icon, small
        move.w  d6,d1
        addq.w  #1,d1
        movem.l d0-d1,-(sp)
        lea     8(a2),a0
        bsr     icon_of
        lsl.w   #8,d0
        lea     icons+SMALL_ICONS,a0
        add.w   d0,a0
        movem.l (sp)+,d0-d1
        moveq   #16,d2
        moveq   #16,d3
        bsr     draw_pic
        moveq   #C_TEXT,d5                      ; the colours: white on the accent
        moveq   #C_TEXTDIM,d4
        bsr     is_chosen                       
        bne.s   .colours
        moveq   #C_WHITE,d5
        moveq   #C_WHITE,d4
.colours:
        bsr     editing                         ; its name being edited: in a box instead
        bne.s   .plainname
        movem.w (sp),d0
        add.w   #28,d0
        move.w  d6,d1
        addq.w  #4,d1
        moveq   #0,d2
        bsr     draw_edit
        bra.s   .sizecol
.plainname:
        lea     8(a2),a0                        ; the name, without a folder's /
        lea     title_buf,a1
.nm:    move.b  (a0)+,(a1)+
        bne.s   .nm
        cmp.b   #'/',-2(a1)
        bne.s   .slash
        clr.b   -2(a1)
.slash: lea     title_buf,a0
        lea     line_buf,a1
        move.w  list_size,d0
        movem.w (sp),d1
        sub.w   d1,d0
        sub.w   #84,d0
        moveq   #0,d3
        bsr     fit_text
        lea     line_buf,a0
        movem.w (sp),d0
        add.w   #28,d0
        move.w  d6,d1
        addq.w  #4,d1
        move.w  d5,d2
        bsr     draw_text
.sizecol:
        lea     line_buf,a1                     ; the size, right-aligned
        move.l  (a2),d0
        bsr     format_size
        lea     line_buf,a0
        bsr     text_width
        neg.w   d0
        add.w   list_size,d0
        move.w  d6,d1
        addq.w  #4,d1
        move.w  d4,d2
        bsr     draw_text
        lea     line_buf,a1                     ; when it changed
        move.l  4(a2),d0
        bsr     format_date
        lea     line_buf,a0
        move.w  list_date,d0
        move.w  d6,d1
        addq.w  #4,d1
        bsr     draw_text
.nextr: addq.w  #1,d7
        bra     .row
        ; the header, over the rows
.header:
        movem.w (sp),d0-d3
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d2
        moveq   #LIST_HEAD-1,d3
        moveq   #C_TITLEOFF,d4
        bsr     fill_rect
        add.w   d3,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        movem.w (sp),d0-d1
        addq.w  #4,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        add.w   #28,d0
        lea     txt_h_name,a0
        bsr     draw_text
        lea     txt_h_size,a0
        bsr     text_width
        neg.w   d0
        add.w   list_size,d0
        bsr     draw_text
        lea     txt_h_date,a0
        move.w  list_date,d0
        bsr     draw_text
        addq.l  #8,sp
        bsr     scroll_bar
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The size D0 (−1 a folder) as text into A1: "--", "512 B", "12 KB", "1.4 MB"
format_size:
        movem.l d0-d2/a0-a1,-(sp)
        tst.l   d0
        bpl.s   .file
        lea     txt_dashes,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        bra.s   .done
.file:  cmp.l   #1024,d0
        bhs.s   .kb
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'B',(a1)+
        bra.s   .end
.kb:    cmp.l   #1024*1024,d0
        bhs.s   .mb
        add.l   #1023,d0
        moveq   #10,d1
        lsr.l   d1,d0
        bsr     put_number
        move.b  #' ',(a1)+
        move.b  #'K',(a1)+
        move.b  #'B',(a1)+
        bra.s   .end
.mb:    move.l  d0,d2                           ; whole megabytes, and a tenth
        moveq   #20,d1
        lsr.l   d1,d0
        bsr     put_number
        and.l   #$FFFFF,d2
        mulu.l  #10,d2
        moveq   #20,d1
        lsr.l   d1,d2
        move.b  #'.',(a1)+
        add.b   #'0',d2
        move.b  d2,(a1)+
        move.b  #' ',(a1)+
        move.b  #'M',(a1)+
        move.b  #'B',(a1)+
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; D0 = a number, D1 = how many digits: written to A1, which moves on
digits: movem.l d0-d3,-(sp)
        add.l   d1,a1
        move.l  a1,d3
        subq.w  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  d3,a1
        movem.l (sp)+,d0-d3
        rts

; D0 as a number into A1, which moves on
put_number:
        movem.l d0-d2/a0,-(sp)
        lea     -12(sp),sp
        move.l  sp,a0
        moveq   #0,d2
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,(a0)+
        addq.w  #1,d2
        tst.l   d0
        bne.s   .digit
.out:   move.b  -(a0),(a1)+
        subq.w  #1,d2
        bne.s   .out
        lea     12(sp),sp
        movem.l (sp)+,d0-d2/a0
        rts

; A time (local, seconds since 1970) as "2026-12-10 14:32" into A1. The day becomes a date as in
; Howard Hinnant's days_from_civil, backwards: from the year 0000-03-01, in 400-year eras
format_date:
        movem.l d0-d7/a1,-(sp)
        move.l  d0,d7
        divul.l #86400,d6:d7                    ; D7 = days, D6 = the second of the day
        add.l   #719468,d7
        move.l  d7,d0
        divul.l #146097,d0                      ; the era
        move.l  d0,d1
        mulu.l  #146097,d1
        move.l  d7,d2
        sub.l   d1,d2                           ; the day of the era
        move.l  d2,d3                           ; the year of the era
        divul.l #1460,d3
        move.l  d2,d4
        sub.l   d3,d4
        move.l  d2,d3
        divul.l #36524,d3
        add.l   d3,d4
        move.l  d2,d3
        divul.l #146096,d3
        sub.l   d3,d4
        divul.l #365,d4
        move.l  d0,d5                           ; the year
        mulu.l  #400,d5
        add.l   d4,d5
        move.l  d4,d3                           ; the day of the year (from March)
        mulu.l  #365,d3
        move.l  d4,d1
        lsr.l   #2,d1
        add.l   d1,d3
        move.l  d4,d1
        divul.l #100,d1
        sub.l   d1,d3
        move.l  d2,d1
        sub.l   d3,d1
        move.l  d1,d3                           ; the month (from March)
        mulu.l  #5,d3
        addq.l  #2,d3
        divul.l #153,d3
        move.l  d3,d4                           ; the day
        mulu.l  #153,d4
        addq.l  #2,d4
        divul.l #5,d4
        sub.l   d4,d1
        addq.l  #1,d1
        move.l  d3,d4                           ; the month, 1–12
        addq.l  #3,d4
        cmp.l   #12,d4
        ble.s   .month
        sub.l   #12,d4
.month: cmp.l   #2,d4                           ; January and February: the next year
        bhi.s   .year
        addq.l  #1,d5
.year:  move.l  d5,d0
        bsr     put_number
        move.b  #'-',(a1)+
        move.l  d4,d0
        bsr     two_digits
        move.b  #'-',(a1)+
        move.l  d1,d0
        bsr     two_digits
        move.b  #' ',(a1)+
        move.l  d6,d0
        divul.l #3600,d0
        bsr     two_digits
        move.b  #':',(a1)+
        move.l  d6,d0
        divul.l #3600,d1:d0
        move.l  d1,d0
        divul.l #60,d0
        bsr     two_digits
        clr.b   (a1)
        movem.l (sp)+,d0-d7/a1
        rts

; D0 (0–99) as two digits into A1, which moves on
two_digits:
        movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        movem.l (sp)+,d0-d1
        rts

; D7 = a menu item: Z set if it is the View that the front window has
checked:
        movem.l d0/a0,-(sp)
        cmp.w   #ACT_TUBE0,d5                   ; the Control Panel's lists: the one chosen
        blo.s   .notlist
        cmp.w   #ACT_MON0+MONITORS,d5
        bhs.s   .notlist
        move.w  tube,d0
        add.w   #ACT_TUBE0,d0
        cmp.w   #ACT_MON0,d5
        blo.s   .cmp
        move.w  monitor,d0
        add.w   #ACT_MON0,d0
        bra.s   .cmp
.notlist:
        cmp.w   #ACT_NEWWIN,d5                  ; folders in new windows
        bne.s   .notnew
        tst.w   new_windows
        beq.s   .no
        cmp.w   d0,d0
        bra.s   .done
.notnew:
        cmp.w   #ACT_ICONS,d5
        beq.s   .view
        cmp.w   #ACT_LISTV,d5
        bne.s   .no
.view:  bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        bne.s   .no
        moveq   #ACT_ICONS,d0
        tst.w   W_VIEW(a0)
        beq.s   .cmp
        moveq   #ACT_LISTV,d0
.cmp:   cmp.w   d0,d5
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Windows of other kinds: finding one, a new one
; ════════════════════════════════════════════════════════════════════════

; The window of kind D1 on the path A0 → D0 (N clear), or −1 (N set)
find_window:
        movem.l a1-a2,-(sp)
        move.l  a0,a2
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   W_KIND(a1),d1
        bne.s   .next
        movem.l a0-a1,-(sp)
        lea     W_PATH(a1),a0
        move.l  a2,a1
        bsr     same_text
        movem.l (sp)+,a0-a1
        beq.s   .found
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        bra.s   .done
.found: tst.l   d0
.done:  movem.l (sp)+,a1-a2
        rts

; A new window of kind D1 on the path A2, cascaded, not yet shown → D0 its number, A3 it (N set if none)
new_window:
        movem.l d1-d2/a0/a2,-(sp)
        bsr     free_window
        bmi.s   .done
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_FLAGS(a3)
        move.w  d1,W_KIND(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a0)+
        dbeq    d1,.copy
        clr.b   (a0)
        move.w  zcount,d1
        and.w   #7,d1
        move.w  d1,d2
        mulu.w  #26,d1
        add.w   #80,d1
        move.w  d1,W_X(a3)
        mulu.w  #22,d2
        add.w   #MENU_H+34,d2
        move.w  d2,W_Y(a3)
        move.w  #360,W_W(a3)
        move.w  #240,W_H(a3)
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_VIEW(a3)
        clr.w   W_COUNT(a3)
        tst.l   d0
.done:  movem.l (sp)+,d1-d2/a0/a2
        rts

; Z set if the name A0 has the extension A1 (lower case, without its .)
has_ext:
        movem.l d0-d1/a0-a2,-(sp)
        sub.l   a2,a2
.end:   move.b  (a0)+,d0
        beq.s   .ended
        cmp.b   #'.',d0
        bne.s   .end
        move.l  a0,a2
        bra.s   .end
.ended: move.l  a2,d0
        beq.s   .no
.cmp:   move.b  (a2)+,d0
        cmp.b   #'A',d0
        blo.s   .low
        cmp.b   #'Z',d0
        bhi.s   .low
        add.b   #32,d0
.low:   move.b  (a1)+,d1
        cmp.b   d0,d1
        bne.s   .done
        tst.b   d1
        bne.s   .cmp
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; Pictures: PNG, read here (the chunks, inflate, the filters), and .n68i, in the colour cube
; ════════════════════════════════════════════════════════════════════════

; Opens a window on the picture A0 (from the drive's top), or brings its window forward
open_picture:
        movem.l d0-d3/a0-a3,-(sp)
        moveq   #KIND_PICTURE,d1
        bsr     find_window
        bmi.s   .new
        bsr     to_front
        bra.s   .done
.new:   move.l  a0,a2
        bsr     new_window
        bmi.s   .done
        bsr     load_picture
        bne.s   .cannot
        bsr     size_for_picture
        move.w  #1,W_FLAGS(a3)
        bsr     push_front
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Reads window A3's picture into its pixels: the cube's colours, 0 see-through → Z set if it could
load_picture:
        movem.l d0-d2/a0-a2,-(sp)
        bsr     read_file                       ; → D0 = its length, into png_file
        ble.s   .fail
        move.l  png_file,a0
        move.l  W_TEXT(a3),a1
        cmp.l   #$89504E47,(a0)                 ; \x89 P N G
        bne.s   .n68i
        bsr     png_decode
        bra.s   .decoded
.n68i:  cmp.l   #"N68I",(a0)
        bne.s   .fail
        bsr     n68i_decode
.decoded:
        tst.l   d0
        bmi.s   .fail
        move.l  d0,W_TEXTLEN(a3)                ; width << 16 | height
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Window A3's file into png_file → D0 = its length, or an error (the flags as D0's)
read_file:
        movem.l d1/a0-a1,-(sp)
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
.path:  move.b  (a0)+,(a1)+
        bne.s   .path
        lea     file_buf,a0
        move.l  png_file,a1
        move.l  #PIC_FILE_MAX,d1
        rom     ROM_LOAD
        movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; Window A3 sized for its picture: as many times larger as fit, up to 4, or smaller to fit; kept on the screen
size_for_picture:
        movem.l d0-d5,-(sp)
        moveq   #0,d4
        move.w  W_TEXTLEN(a3),d4                ; the picture's width
        moveq   #0,d5
        move.w  W_TEXTLEN+2(a3),d5              ; and height
        move.w  scr_w,d2                        ; the room for it
        sub.w   #80,d2
        move.w  scr_h,d3
        sub.w   #MENU_H+70,d3
        bsr     fit_size                        ; → D0, D1
        addq.w  #2,d0
        cmp.w   #MIN_W,d0
        bge.s   .wide
        move.w  #MIN_W,d0
.wide:  move.w  d0,W_W(a3)
        add.w   #TITLE_H+1,d1
        cmp.w   #MIN_H,d1
        bge.s   .high
        move.w  #MIN_H,d1
.high:  move.w  d1,W_H(a3)
        move.w  scr_w,d0                        ; on the screen
        sub.w   W_W(a3),d0
        cmp.w   W_X(a3),d0
        bge.s   .inx
        move.w  d0,W_X(a3)
.inx:   move.w  scr_h,d0
        sub.w   W_H(a3),d0
        cmp.w   W_Y(a3),d0
        bge.s   .iny
        move.w  d0,W_Y(a3)
.iny:   movem.l (sp)+,d0-d5
        rts

; A picture D4 × D5 in a room D2 × D3 → D0 × D1: whole times larger (up to 8) if it fits, else smaller
fit_size:
        movem.l d2-d7,-(sp)
        moveq   #8,d6
.zoom:  move.l  d4,d0
        mulu.w  d6,d0
        move.l  d5,d1
        mulu.w  d6,d1
        cmp.w   d2,d0
        bgt.s   .less
        cmp.w   d3,d1
        ble.s   .done
.less:  subq.w  #1,d6
        bne.s   .zoom
        move.l  d4,d0                           ; too large: smaller, its shape kept
        mulu.w  d3,d0                           ; w · room h against h · room w
        move.l  d5,d1
        mulu.w  d2,d1
        cmp.l   d1,d0
        blo.s   .byh
        moveq   #0,d0                           ; as wide as the room
        move.w  d2,d0
        move.l  d5,d1
        mulu.w  d2,d1
        divu.w  d4,d1
        bra.s   .min
.byh:   moveq   #0,d1                           ; as high as the room
        move.w  d3,d1
        move.l  d4,d0
        mulu.w  d3,d0
        divu.w  d5,d0
.min:   tst.w   d0
        bne.s   .w1
        moveq   #1,d0
.w1:    tst.w   d1
        bne.s   .done
        moveq   #1,d1
.done:  movem.l (sp)+,d2-d7
        rts

; Window A3's picture in the middle of it, as large as fits, on a checked ground where it is see-through
render_picture:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #1,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        subq.w  #2,d2
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        movem.w d0-d3,-(sp)
        add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        movem.w (sp),d0-d3
        moveq   #C_TRACK,d4
        bsr     fill_rect
        moveq   #0,d4
        move.w  W_TEXTLEN(a3),d4                ; the picture
        moveq   #0,d5
        move.w  W_TEXTLEN+2(a3),d5
        bsr     fit_size                        ; → D0 × D1 shown
        move.w  d0,d6
        move.w  d1,d7
        movem.w (sp),d0-d3                      ; its top left: in the middle
        sub.w   d6,d2
        asr.w   #1,d2
        add.w   d2,d0
        sub.w   d7,d3
        asr.w   #1,d3
        add.w   d3,d1
        ; which column of the picture each column shown is
        lea     pic_cols,a0
        moveq   #0,d2
.col:   move.l  d2,d3
        mulu.w  d4,d3
        divu.w  d6,d3
        move.w  d3,(a0)+
        addq.w  #1,d2
        cmp.w   d6,d2
        blo.s   .col
        ; the rows
        move.l  cv_buf,a1
        move.w  d1,d3
        mulu.w  cv_stride,d3
        add.l   d3,a1
        ext.l   d0
        add.l   d0,a1                           ; the top left on the canvas
        moveq   #0,d2                           ; the row shown
.row:   move.l  d2,d3                           ; its row of the picture
        mulu.w  d5,d3
        divu.w  d7,d3
        mulu.w  d4,d3
        move.l  W_TEXT(a3),a2
        add.l   d3,a2
        lea     pic_cols,a0
        move.l  a1,-(sp)
        moveq   #0,d1                           ; the column shown
.px:    move.w  (a0)+,d3
        move.b  (a2,d3.w),d0
        bne.s   .put
        move.w  d1,d0                           ; see-through: a light checked ground
        eor.w   d2,d0
        and.w   #8,d0
        sne     d0
        and.b   #C_WHITE-C_SEPARATOR,d0
        add.b   #C_SEPARATOR,d0
.put:   move.b  d0,(a1)+
        addq.w  #1,d1
        cmp.w   d6,d1
        blo.s   .px
        move.l  (sp)+,a1
        add.w   cv_stride,a1
        addq.w  #1,d2
        cmp.w   d7,d2
        blo.s   .row
        addq.l  #8,sp
        movem.l (sp)+,d0-d7/a0-a2
        rts

; A0 = a PNG file, D0 = its length, A1 = where its pixels go (a byte each: the cube's colour,
; 0 see-through) → D0 = width << 16 | height, or −1. Any bit depth and colour type; not interlaced
png_decode:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a1,png_out
        lea     (a0,d0.l),a6                    ; its end
        addq.l  #8,a0                           ; after the signature
        move.l  png_idat,a2                     ; the IDAT chunks' data, gathered here
        lea     png_pal,a1                      ; the palette: opaque, until tRNS says
        move.w  #255,d1
.opaque:
        move.l  #$FF000000,(a1)+
        dbf     d1,.opaque
        clr.l   png_w
.chunk: lea     8(a0),a1
        cmp.l   a6,a1
        bhi     .fail
        move.l  (a0)+,d1                        ; its length
        move.l  (a0)+,d2                        ; its type
        lea     (a0,d1.l),a1                    ; its end
        cmp.l   a6,a1
        bhi     .fail
        cmp.l   #"IHDR",d2
        bne.s   .notihdr
        move.l  (a0),png_w
        move.l  4(a0),png_h
        moveq   #0,d3
        move.b  8(a0),d3
        move.w  d3,png_depth
        move.b  9(a0),d3
        move.w  d3,png_ctype
        tst.b   12(a0)                          ; interlaced: not read
        bne     .fail
        bra     .nextchunk
.notihdr:
        cmp.l   #"PLTE",d2
        bne.s   .notplte
        divu.w  #3,d1
        subq.w  #1,d1
        bmi     .nextchunk
        lea     png_pal,a3
        move.l  a0,a4
.plte:  moveq   #0,d3
        move.b  (a4)+,d3
        swap    d3
        move.b  (a4)+,d4
        lsl.w   #8,d4
        move.b  (a4)+,d4
        move.w  d4,d3
        or.l    #$FF000000,d3
        move.l  d3,(a3)+
        dbf     d1,.plte
        bra     .nextchunk
.notplte:
        cmp.l   #"tRNS",d2
        bne.s   .nottrns
        cmp.w   #3,png_ctype
        bne     .nextchunk
        subq.w  #1,d1
        bmi     .nextchunk
        lea     png_pal,a3
        move.l  a0,a4
.trns:  move.b  (a4)+,(a3)
        addq.l  #4,a3
        dbf     d1,.trns
        bra.s   .nextchunk
.nottrns:
        cmp.l   #"IDAT",d2
        bne.s   .notidat
        move.l  a2,d3                           ; room for it?
        add.l   d1,d3
        sub.l   png_idat,d3
        cmp.l   #PIC_IDAT_MAX,d3
        bhi     .fail
        move.l  a0,a4
        bra.s   .idatgo
.idat:  move.b  (a4)+,(a2)+
.idatgo:
        subq.l  #1,d1
        bpl.s   .idat
        bra.s   .nextchunk
.notidat:
        cmp.l   #"IEND",d2
        beq.s   .data
.nextchunk:
        lea     4(a1),a0                        ; past its CRC
        bra     .chunk
        ; its pixels: unpacked (after zlib's two bytes), unfiltered, then into the cube
.data:  tst.l   png_w
        beq     .fail
        move.l  png_w,d0                        ; at most what a window holds
        mulu.l  png_h,d0
        cmp.l   #TEXT_MAX,d0
        bhi     .fail
        cmp.l   #4096,png_w
        bhi     .fail
        moveq   #0,d0                           ; bits a pixel: channels × depth
        move.w  png_ctype,d0
        lea     png_channels(pc),a0
        move.b  (a0,d0.w),d0
        beq     .fail
        mulu.w  png_depth,d0
        move.l  d0,d1                           ; bytes a whole pixel, at least 1
        addq.l  #7,d1
        lsr.l   #3,d1
        move.w  d1,png_bpp
        mulu.l  png_w,d0                        ; bytes a row
        addq.l  #7,d0
        lsr.l   #3,d0
        move.l  d0,png_row
        move.l  png_idat,a0
        addq.l  #2,a0
        move.l  a2,d0
        sub.l   a0,d0
        ble     .fail
        move.l  png_raw,a1
        move.l  #PIC_RAW_MAX,d1
        bsr     inflate
        tst.l   d0
        bmi     .fail
        move.l  png_row,d1                      ; all of it there?
        addq.l  #1,d1
        mulu.l  png_h,d1
        cmp.l   d1,d0
        blo     .fail
        bsr     png_unfilter
        bsr     png_pixels
        move.l  png_w,d0
        swap    d0
        move.w  png_h+2,d0
        bra.s   .done
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts

; the channels of each colour type: grey, –, RGB, palette, grey + alpha, –, RGBA
png_channels:
        dc.b    1,0,3,1,2,0,4,0

; The rows unfiltered in place: none, sub, up, average, Paeth, each with a loop of its own. The
; first row has a row of zeros above it (in the packed data's buffer, no longer needed)
png_unfilter:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  png_idat,a1                     ; the zeros above the first row
        move.l  png_row,d0
.zero:  clr.b   (a1)+
        subq.l  #1,d0
        bne.s   .zero
        move.l  png_idat,a1
        move.l  png_raw,a0                      ; the first row's filter byte
        moveq   #0,d3
        move.w  png_bpp,d3
        move.l  png_h,png_rows
.row:   moveq   #0,d6
        move.b  (a0)+,d6                        ; its filter
        move.l  png_row,d5                      ; its bytes
        move.l  d5,d7
        sub.l   d3,d7                           ; those after the first pixel
        cmp.w   #1,d6
        beq.s   .sub
        cmp.w   #2,d6
        beq.s   .up
        cmp.w   #3,d6
        beq     .avg
        cmp.w   #4,d6
        beq     .paeth
        tst.w   d6
        bne     .done                           ; not a PNG filter
        bra     .next
        ; sub: the byte a pixel to the left added
.sub:   lea     (a0,d3.l),a2
        move.l  a0,a3
        bra.s   .subgo
.subl:  move.b  (a3)+,d0
        add.b   d0,(a2)+
.subgo: subq.l  #1,d7
        bpl.s   .subl
        bra     .next
        ; up: the byte above
.up:    move.l  a0,a2
        move.l  a1,a3
        move.l  d5,d7
        bra.s   .upgo
.upl:   move.b  (a3)+,d0
        add.b   d0,(a2)+
.upgo:  subq.l  #1,d7
        bpl.s   .upl
        bra     .next
        ; average: half of left and above (the first pixel: half of above)
.avg:   move.l  a0,a2
        move.l  a1,a4
        move.w  d3,d4
        bra.s   .avg1go
.avg1:  move.b  (a4)+,d0
        lsr.b   #1,d0
        add.b   d0,(a2)+
.avg1go:
        dbf     d4,.avg1
        move.l  a0,a3
        bra.s   .avggo
.avgl:  moveq   #0,d0
        move.b  (a3)+,d0
        moveq   #0,d1
        move.b  (a4)+,d1
        add.w   d1,d0
        lsr.w   #1,d0
        add.b   d0,(a2)+
.avggo: subq.l  #1,d7
        bpl.s   .avgl
        bra     .next
        ; Paeth: whichever of left, above and above-left is nearest left + above − above-left
.paeth: move.l  a0,a2
        move.l  a1,a4
        move.w  d3,d4                           ; the first pixel: above (left and above-left are 0)
        bra.s   .p1go
.p1:    move.b  (a4)+,d0
        add.b   d0,(a2)+
.p1go:  dbf     d4,.p1
        move.l  a0,a3                           ; left
        move.l  a1,a5                           ; above-left
        bra.s   .pgo
.pl:    moveq   #0,d0
        move.b  (a3)+,d0                        ; a
        moveq   #0,d1
        move.b  (a4)+,d1                        ; b
        moveq   #0,d2
        move.b  (a5)+,d2                        ; c
        move.w  d1,d4                           ; pa = |b − c|
        sub.w   d2,d4
        bpl.s   .pa
        neg.w   d4
.pa:    move.w  d0,d5                           ; pb = |a − c|
        sub.w   d2,d5
        bpl.s   .pb
        neg.w   d5
.pb:    move.w  d0,d6                           ; pc = |a + b − 2c|
        add.w   d1,d6
        sub.w   d2,d6
        sub.w   d2,d6
        bpl.s   .pc
        neg.w   d6
.pc:    cmp.w   d5,d4
        bhi.s   .notA
        cmp.w   d6,d4
        bhi.s   .notA
        add.b   d0,(a2)+
        bra.s   .pgo
.notA:  cmp.w   d6,d5
        bhi.s   .isC
        add.b   d1,(a2)+
        bra.s   .pgo
.isC:   add.b   d2,(a2)+
.pgo:   subq.l  #1,d7
        bpl.s   .pl
.next:  move.l  a0,a1                           ; this row is above the next
        add.l   png_row,a0                      ; at the next one's filter byte
        subq.l  #1,png_rows
        bne     .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The unfiltered rows → png_out: each pixel's colour in the cube (dithered), or 0 if see-through
png_pixels:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  png_out,a1
        lea     dither,a2                       ; the cube's parts: red (+ the cube's start), green, blue
        lea     4096(a2),a5
        lea     8192(a2),a6
        move.l  png_raw,a0
        addq.l  #1,a0                           ; the first row, after its filter byte
        moveq   #0,d7                           ; y
        cmp.w   #8,png_depth                    ; 8-bit RGB and RGBA, the most of them: quicker
        bne.s   .row
        cmp.w   #6,png_ctype
        beq     .quick
        cmp.w   #2,png_ctype
        beq     .quick
.row:   moveq   #0,d6                           ; x
.px:    bsr     png_rgba                        ; → D0–D3 = r, g, b, a
        cmp.w   #128,d3
        blo.s   .clear
        move.w  d7,d4                           ; the place in the Bayer matrix
        and.w   #3,d4
        lsl.w   #2,d4
        move.w  d6,d5
        and.w   #3,d5
        or.w    d5,d4
        lsl.w   #8,d4
        move.w  d4,d5
        add.w   d0,d5
        move.b  (a2,d5.w),d3
        move.w  d4,d5
        add.w   d1,d5
        add.b   (a5,d5.w),d3
        add.w   d2,d4
        add.b   (a6,d4.w),d3
        move.b  d3,(a1)+
        bra.s   .nextpx
.clear: clr.b   (a1)+
.nextpx:
        addq.l  #1,d6
        cmp.l   png_w,d6
        blo.s   .px
        add.l   png_row,a0
        addq.l  #1,a0
        addq.l  #1,d7
        cmp.l   png_h,d7
        blo.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.quick: move.l  a0,a3                           ; the row
        move.w  d7,d5                           ; its place in the Bayer matrix, × 256
        and.w   #3,d5
        lsl.w   #8,d5
        lsl.w   #2,d5
        moveq   #0,d6
.qpx:   moveq   #0,d0
        move.b  (a3)+,d0
        moveq   #0,d1
        move.b  (a3)+,d1
        moveq   #0,d2
        move.b  (a3)+,d2
        cmp.w   #6,png_ctype
        bne.s   .opaque
        cmp.b   #128,(a3)+
        blo.s   .qclear
.opaque:
        move.w  d6,d4
        and.w   #3,d4
        lsl.w   #8,d4
        or.w    d5,d4
        add.w   d4,d0
        add.w   d4,d1
        add.w   d4,d2
        move.b  (a2,d0.w),d3
        add.b   (a5,d1.w),d3
        add.b   (a6,d2.w),d3
        move.b  d3,(a1)+
        bra.s   .qnext
.qclear:
        clr.b   (a1)+
.qnext: addq.l  #1,d6
        cmp.l   png_w,d6
        blo.s   .qpx
        add.l   png_row,a0
        addq.l  #1,a0
        addq.l  #1,d7
        cmp.l   png_h,d7
        blo.s   .quick
        bra.s   .done

; Pixel D6 of the row A0 → D0 = red, D1 = green, D2 = blue, D3 = alpha (0–255)
png_rgba:
        movem.l d4-d5/a3,-(sp)
        moveq   #0,d3
        move.b  #255,d3
        move.w  png_ctype,d4
        move.w  png_depth,d5
        cmp.w   #8,d5
        blo.s   .bits
        cmp.w   #3,d4
        beq.s   .bits
        lsr.w   #3,d5                           ; a channel's bytes: 1 or 2 (the first is the high one)
        moveq   #0,d0
        lea     png_channels(pc),a3
        move.b  (a3,d4.w),d0
        mulu.w  d5,d0
        mulu.w  d6,d0
        lea     (a0,d0.l),a3                    ; the pixel
        moveq   #0,d0
        move.b  (a3),d0
        add.w   d5,a3
        cmp.w   #0,d4                           ; grey
        beq.s   .grey
        cmp.w   #4,d4                           ; grey and alpha
        bne.s   .colour
        move.b  (a3),d3
.grey:  move.w  d0,d1
        move.w  d0,d2
        bra.s   .done
.colour:
        moveq   #0,d1
        move.b  (a3),d1
        add.w   d5,a3
        moveq   #0,d2
        move.b  (a3),d2
        add.w   d5,a3
        cmp.w   #6,d4                           ; RGBA
        bne.s   .done
        move.b  (a3),d3
        bra.s   .done
        ; under 8 bits, or a palette: the value from its bits
.bits:  move.l  d6,d0
        mulu.w  d5,d0                           ; the bit where it starts
        move.l  d0,d1
        lsr.l   #3,d1
        moveq   #0,d2
        move.b  (a0,d1.l),d2
        and.w   #7,d0
        add.w   d5,d0
        neg.w   d0
        addq.w  #8,d0                           ; shifted down by 8 − depth − its bit
        lsr.w   d0,d2
        moveq   #1,d0
        lsl.w   d5,d0
        subq.w  #1,d0
        and.w   d0,d2                           ; the value
        cmp.w   #3,d4
        beq.s   .palette
        mulu.w  #255,d2                         ; grey: 0 – 255
        divu.w  d0,d2
        move.w  d2,d0
        move.w  d2,d1
        bra.s   .done
.palette:
        lsl.w   #2,d2
        lea     png_pal,a3
        move.l  (a3,d2.w),d0
        moveq   #0,d3
        rol.l   #8,d0
        move.b  d0,d3                           ; alpha
        rol.l   #8,d0
        moveq   #0,d1
        moveq   #0,d2
        move.b  d0,d1                           ; (red, for now)
        rol.l   #8,d0
        move.b  d0,d2                           ; (green)
        rol.l   #8,d0
        and.l   #$FF,d0                         ; blue
        exg     d0,d1                           ; red, green, blue in order
        exg     d1,d2
.done:  movem.l (sp)+,d4-d5/a3
        rts

; ── Inflate (RFC 1951), after puff.c by Mark Adler: A0 = the packed data, D0 = its length,
; A1 = where it goes, D1 = room → D0 = its length unpacked, or −1. While it works: A5 the input,
; A6 its end, A4 the output, D7 the bits read and not used, D6 how many
inflate:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  sp,inf_sp
        move.l  a0,a5
        lea     (a0,d0.l),a6
        move.l  a1,a4
        move.l  a1,inf_start
        add.l   d1,a1
        move.l  a1,inf_end
        moveq   #0,d7
        moveq   #0,d6
.block: moveq   #1,d0
        bsr     inf_bits
        move.w  d0,-(sp)                        ; the last block?
        moveq   #2,d0
        bsr     inf_bits
        tst.w   d0
        bne.s   .packed
        bsr     inf_stored
        bra.s   .next
.packed:
        cmp.w   #1,d0
        bne.s   .dynamic
        bsr     inf_fixed
        bra.s   .next
.dynamic:
        cmp.w   #2,d0
        bne     inf_fail
        bsr     inf_dynamic
.next:  tst.w   (sp)+
        beq.s   .block
        move.l  a4,d0
        sub.l   inf_start,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts
inf_fail:
        move.l  inf_sp,sp
        moveq   #-1,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; D0 bits (0–16) → D0, the first read the lowest
inf_bits:
        move.l  d1,-(sp)
.fill:  cmp.w   d0,d6
        bge.s   .have
        cmp.l   a6,a5
        bhs     inf_fail
        moveq   #0,d1
        move.b  (a5)+,d1
        lsl.l   d6,d1
        or.l    d1,d7
        addq.w  #8,d6
        bra.s   .fill
.have:  moveq   #1,d1
        lsl.l   d0,d1
        subq.l  #1,d1
        and.l   d7,d1
        lsr.l   d0,d7
        sub.w   d0,d6
        move.l  d1,d0
        move.l  (sp)+,d1
        rts

; A stored block: its length, its complement, its bytes
inf_stored:
        movem.l d0-d1,-(sp)
        moveq   #0,d7                           ; what is left of this byte is dropped
        moveq   #0,d6
        move.l  a6,d0
        sub.l   a5,d0
        cmp.l   #4,d0
        blo     inf_fail
        moveq   #0,d0
        move.b  1(a5),d0
        lsl.w   #8,d0
        move.b  (a5),d0
        addq.l  #4,a5
        move.l  a6,d1
        sub.l   a5,d1
        cmp.l   d0,d1
        blo     inf_fail
        move.l  inf_end,d1
        sub.l   a4,d1
        cmp.l   d0,d1
        blo     inf_fail
        bra.s   .go
.copy:  move.b  (a5)+,(a4)+
.go:    subq.l  #1,d0
        bpl.s   .copy
        movem.l (sp)+,d0-d1
        rts

INF_FAST        equ     (2*(16+320))            ; in a table: the quick one, 512 words: symbol | length << 12

; The Huffman table A0 (16 counts, then the symbols, words, then the quick table) from D0 code
; lengths at A1 (words)
inf_construct:
        movem.l d0-d7/a2,-(sp)
        moveq   #15,d1
        move.l  a0,a2
.clear: clr.w   (a2)+
        dbf     d1,.clear
        move.w  d0,d1
        subq.w  #1,d1
        move.l  a1,a2
.count: move.w  (a2)+,d2
        add.w   d2,d2
        addq.w  #1,(a0,d2.w)
        dbf     d1,.count
        lea     inf_offs,a2                     ; where each length's symbols start
        clr.w   2(a2)
        moveq   #1,d1
.offs:  move.w  d1,d2
        add.w   d2,d2
        move.w  (a2,d2.w),d3
        add.w   (a0,d2.w),d3
        move.w  d3,2(a2,d2.w)
        addq.w  #1,d1
        cmp.w   #15,d1
        blo.s   .offs
        moveq   #0,d1                           ; the symbols, in order
.sym:   cmp.w   d0,d1
        bhs.s   .done
        move.w  d1,d2
        add.w   d2,d2
        move.w  (a1,d2.w),d2
        beq.s   .nosym
        add.w   d2,d2
        move.w  (a2,d2.w),d3
        addq.w  #1,(a2,d2.w)
        add.w   d3,d3
        move.w  d1,32(a0,d3.w)
.nosym: addq.w  #1,d1
        bra.s   .sym
        ; the quick table: each code of up to 9 bits, its bits reversed (they come lowest first),
        ; at every index that starts with them
.done:  lea     INF_FAST(a0),a2
        move.w  #511,d1
.clrf:  clr.w   (a2)+
        dbf     d1,.clrf
        lea     INF_FAST(a0),a2
        moveq   #0,d2                           ; the code
        moveq   #0,d3                           ; the next symbol in the list
        moveq   #1,d1                           ; the length
.flen:  move.w  d1,d4
        add.w   d4,d4
        move.w  (a0,d4.w),d4                    ; how many of this length
        bra.s   .fnext
.fsym:  move.w  d3,d5
        add.w   d5,d5
        move.w  32(a0,d5.w),d5                  ; the symbol
        addq.w  #1,d3
        cmp.w   #9,d1
        bhi.s   .fskip
        move.w  d2,d6                           ; its code reversed
        moveq   #0,d7
        move.w  d1,d0
        subq.w  #1,d0
.rev:   add.w   d7,d7
        lsr.w   #1,d6
        bcc.s   .zero
        addq.w  #1,d7
.zero:  dbf     d0,.rev
        move.w  d1,d0                           ; the entry
        lsl.w   #8,d0
        lsl.w   #4,d0
        or.w    d0,d5
        moveq   #1,d0                           ; every 2^length from it
        lsl.w   d1,d0
.fill:  move.w  d7,d6
        add.w   d6,d6
        move.w  d5,(a2,d6.w)
        add.w   d0,d7
        cmp.w   #512,d7
        blo.s   .fill
.fskip: addq.w  #1,d2
.fnext: subq.w  #1,d4
        bpl.s   .fsym
        add.w   d2,d2
        addq.w  #1,d1
        cmp.w   #15,d1
        bls.s   .flen
        movem.l (sp)+,d0-d7/a2
        rts

; A symbol by the table A0 → D0, a bit at a time
inf_decode:
        movem.l d1-d5/a1,-(sp)
.need:  cmp.w   #9,d6                           ; nine bits at hand: the quick table
        bhs.s   .quick
        cmp.l   a6,a5
        bhs.s   .slow                           ; at the end of the data: a bit at a time
        moveq   #0,d1
        move.b  (a5)+,d1
        lsl.l   d6,d1
        or.l    d1,d7
        addq.w  #8,d6
        bra.s   .need
.quick: move.w  d7,d1
        and.w   #511,d1
        add.w   d1,d1
        lea     INF_FAST(a0),a1
        move.w  (a1,d1.w),d0
        beq.s   .slow                           ; a longer code
        move.w  d0,d1
        lsr.w   #8,d1
        lsr.w   #4,d1
        lsr.l   d1,d7
        sub.w   d1,d6
        and.w   #$1FF,d0
        movem.l (sp)+,d1-d5/a1
        rts
.slow:  moveq   #0,d1                           ; the code
        moveq   #0,d2                           ; the first code of this length
        moveq   #0,d3                           ; the index of its first symbol
        moveq   #1,d4                           ; the length
.len:   tst.w   d6
        bne.s   .bit
        cmp.l   a6,a5
        bhs     inf_fail
        moveq   #0,d7
        move.b  (a5)+,d7
        moveq   #8,d6
.bit:   moveq   #1,d5
        and.l   d7,d5
        lsr.l   #1,d7
        subq.w  #1,d6
        or.w    d5,d1
        move.w  d4,d5
        add.w   d5,d5
        move.w  (a0,d5.w),d5                    ; how many codes of this length
        move.w  d1,d0
        sub.w   d2,d0
        cmp.w   d5,d0
        blo.s   .found
        add.w   d5,d3
        add.w   d5,d2
        add.w   d2,d2
        add.w   d1,d1
        addq.w  #1,d4
        cmp.w   #15,d4
        bls.s   .len
        bra     inf_fail
.found: add.w   d3,d0
        add.w   d0,d0
        move.w  32(a0,d0.w),d0
        movem.l (sp)+,d1-d5/a1
        rts

; The symbols of a block, with the tables inf_lencode and inf_distcode, to its end
inf_codes:
        movem.l d0-d4/a0-a1,-(sp)
.sym:   lea     inf_lencode,a0
        bsr     inf_decode
        cmp.w   #256,d0
        blo     .literal
        beq     .done
        sub.w   #257,d0                         ; a length …
        cmp.w   #29,d0
        bhs     inf_fail
        move.w  d0,d2
        add.w   d0,d0
        lea     inf_lbase(pc),a1
        move.w  (a1,d0.w),d3
        lea     inf_lext(pc),a1
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        beq.s   .nolx
        bsr     inf_bits
        add.w   d0,d3
.nolx:  lea     inf_distcode,a0                 ; … and a distance back
        bsr     inf_decode
        cmp.w   #30,d0
        bhs     inf_fail
        move.w  d0,d2
        add.w   d0,d0
        lea     inf_dbase(pc),a1
        moveq   #0,d4
        move.w  (a1,d0.w),d4
        lea     inf_dext(pc),a1
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        beq.s   .nodx
        bsr     inf_bits
        add.l   d0,d4
.nodx:  move.l  a4,a1
        sub.l   d4,a1
        cmp.l   inf_start,a1
        blo     inf_fail
        move.l  inf_end,d0
        sub.l   a4,d0
        cmp.l   d3,d0
        blo     inf_fail
        subq.w  #1,d3
.copy:  move.b  (a1)+,(a4)+
        dbf     d3,.copy
        bra     .sym
.literal:
        cmp.l   inf_end,a4
        bhs     inf_fail
        move.b  d0,(a4)+
        bra     .sym
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; A block with the fixed codes
inf_fixed:
        movem.l d0-d1/a0-a1,-(sp)
        lea     inf_lengths,a1
        move.w  #143,d1
.l8:    move.w  #8,(a1)+
        dbf     d1,.l8
        moveq   #111,d1
.l9:    move.w  #9,(a1)+
        dbf     d1,.l9
        moveq   #23,d1
.l7:    move.w  #7,(a1)+
        dbf     d1,.l7
        moveq   #7,d1
.l8b:   move.w  #8,(a1)+
        dbf     d1,.l8b
        lea     inf_lencode,a0
        lea     inf_lengths,a1
        move.w  #288,d0
        bsr     inf_construct
        lea     inf_lengths,a1
        moveq   #29,d1
.d5:    move.w  #5,(a1)+
        dbf     d1,.d5
        lea     inf_distcode,a0
        lea     inf_lengths,a1
        moveq   #30,d0
        bsr     inf_construct
        bsr     inf_codes
        movem.l (sp)+,d0-d1/a0-a1
        rts

; A block with its own codes: their lengths, themselves packed by a code of code lengths
inf_dynamic:
        movem.l d0-d5/a0-a2,-(sp)
        moveq   #5,d0
        bsr     inf_bits
        add.w   #257,d0
        move.w  d0,d3                           ; lengths and literals
        moveq   #5,d0
        bsr     inf_bits
        addq.w  #1,d0
        move.w  d0,d4                           ; distances
        moveq   #4,d0
        bsr     inf_bits
        addq.w  #4,d0
        move.w  d0,d5                           ; code length codes
        cmp.w   #286,d3
        bhi     inf_fail
        cmp.w   #30,d4
        bhi     inf_fail
        lea     inf_lengths,a1                  ; the code lengths' code
        moveq   #18,d1
.zero:  clr.w   (a1)+
        dbf     d1,.zero
        lea     inf_order(pc),a2
        lea     inf_lengths,a1
        moveq   #0,d2
.order: moveq   #3,d0
        bsr     inf_bits
        moveq   #0,d1
        move.b  (a2)+,d1
        add.w   d1,d1
        move.w  d0,(a1,d1.w)
        addq.w  #1,d2
        cmp.w   d5,d2
        blo.s   .order
        lea     inf_lencode,a0
        moveq   #19,d0
        bsr     inf_construct
        ; the lengths, with repeats
        move.w  d3,d5
        add.w   d4,d5                           ; all of them
        moveq   #0,d2                           ; how many so far
.len:   cmp.w   d5,d2
        bhs.s   .built
        lea     inf_lencode,a0
        bsr     inf_decode
        cmp.w   #16,d0
        bhs.s   .repeat
        move.w  d2,d1
        add.w   d1,d1
        move.w  d0,(a1,d1.w)
        addq.w  #1,d2
        bra.s   .len
.repeat:
        moveq   #0,d1                           ; the length repeated
        cmp.w   #16,d0
        bne.s   .zeros
        tst.w   d2
        beq     inf_fail
        move.w  d2,d1
        add.w   d1,d1
        move.w  -2(a1,d1.w),d1
        moveq   #2,d0
        bsr     inf_bits
        addq.w  #3,d0
        bra.s   .times
.zeros: cmp.w   #17,d0
        bne.s   .zeros18
        moveq   #3,d0
        bsr     inf_bits
        addq.w  #3,d0
        bra.s   .times
.zeros18:
        moveq   #7,d0
        bsr     inf_bits
        add.w   #11,d0
.times: move.w  d2,a2
        add.w   d0,a2
        cmp.w   d5,a2
        bhi     inf_fail
.put:   move.w  d2,a2
        add.w   a2,a2
        move.w  d1,(a1,a2.w)
        addq.w  #1,d2
        subq.w  #1,d0
        bne.s   .put
        bra.s   .len
.built: lea     inf_lencode,a0
        lea     inf_lengths,a1
        move.w  d3,d0
        bsr     inf_construct
        lea     inf_distcode,a0
        move.w  d3,d0
        add.w   d0,d0
        lea     (a1,d0.w),a1
        move.w  d4,d0
        bsr     inf_construct
        bsr     inf_codes
        movem.l (sp)+,d0-d5/a0-a2
        rts

inf_order:
        dc.b    16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15
        even
inf_lbase:
        dc.w    3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258
inf_lext:
        dc.b    0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0
        even
inf_dbase:
        dc.w    1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073
        dc.w    4097,6145,8193,12289,16385,24577
inf_dext:
        dc.b    0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13
        even

; An .n68i picture: A0 = it, D0 = its length, A1 = where its pixels go → D0 = width << 16 | height, or −1.
; Its first frame; a byte a pixel (with its palette), RGB565 or RGB888
n68i_decode:
        movem.l d1-d7/a0-a6,-(sp)
        moveq   #0,d4
        move.w  IMG_W(a0),d4
        moveq   #0,d5
        move.w  IMG_H(a0),d5
        move.l  d4,d0
        mulu.l  d5,d0
        beq     .fail
        cmp.l   #TEXT_MAX,d0
        bhi     .fail
        move.l  a0,a3
        add.l   IMG_DATA(a0),a3                 ; the pixels
        lea     dither,a2
        lea     4096(a2),a5
        lea     8192(a2),a6
        moveq   #0,d7                           ; y
.row:   moveq   #0,d6                           ; x
.px:    move.w  IMG_FORMAT(a0),d3
        cmp.w   #IMGF_PLANES,d3
        bne.s   .notpl
        bsr     plane_pixel
        bra.s   .index
.notpl: cmp.w   #IMGF_INDEXED,d3
        bne.s   .notidx
        moveq   #0,d3
        move.b  (a3)+,d3
.index: tst.w   d3
        beq     .clear
        sub.w   IMG_FIRST(a0),d3                ; its colour in the picture's palette
        bmi.s   .black
        cmp.w   IMG_COLOURS(a0),d3
        bhs.s   .black
        lsl.w   #2,d3
        move.l  IMG_PALETTE(a0,d3.w),d3
        moveq   #0,d2
        move.b  d3,d2                           ; blue
        lsr.l   #8,d3
        moveq   #0,d1
        move.b  d3,d1                           ; green
        lsr.l   #8,d3
        moveq   #0,d0
        move.b  d3,d0                           ; red
        bra.s   .cube
.black: moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        bra.s   .cube
.notidx:
        cmp.w   #IMGF_RGB565,d3
        bne.s   .notword
        move.w  (a3)+,d3
        move.w  d3,d0
        lsr.w   #8,d0
        and.w   #$F8,d0
        move.w  d3,d1
        lsr.w   #3,d1
        and.w   #$FC,d1
        move.w  d3,d2
        lsl.w   #3,d2
        and.w   #$F8,d2
        bra.s   .cube
.notword:
        cmp.w   #IMGF_RGB888,d3
        bne.s   .fail
        moveq   #0,d0
        move.b  (a3)+,d0
        moveq   #0,d1
        move.b  (a3)+,d1
        moveq   #0,d2
        move.b  (a3)+,d2
.cube:  move.w  d7,d3                           ; dithered into the cube, as a PNG's
        and.w   #3,d3
        lsl.w   #2,d3
        move.w  d6,-(sp)
        and.w   #3,(sp)
        or.w    (sp)+,d3
        lsl.w   #8,d3
        move.w  d3,-(sp)
        add.w   d0,d3
        move.b  (a2,d3.w),d0
        move.w  (sp),d3
        add.w   d1,d3
        add.b   (a5,d3.w),d0
        move.w  (sp)+,d3
        add.w   d2,d3
        add.b   (a6,d3.w),d0
        move.b  d0,(a1)+
        bra.s   .nextpx
.clear: clr.b   (a1)+
.nextpx:
        addq.w  #1,d6
        cmp.w   d4,d6
        blo     .px
        addq.w  #1,d7
        cmp.w   d5,d7
        blo     .row
        move.l  d4,d0
        swap    d0
        move.w  d5,d0
        bra.s   .done
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        rts

; D6 = x, D7 = y, A0 = a .n68i of bitplanes → D3 = the pixel's colour, a bit from each plane
plane_pixel:
        movem.l d0-d2/d4/a4,-(sp)
        moveq   #0,d0
        move.w  IMG_W(a0),d0
        addq.l  #7,d0
        lsr.l   #3,d0                           ; a row's bytes
        moveq   #0,d1
        move.w  d7,d1
        mulu.l  d0,d1
        moveq   #0,d2
        move.w  d6,d2
        lsr.l   #3,d2
        add.l   d2,d1
        move.l  a0,a4
        add.l   IMG_DATA(a0),a4
        add.l   d1,a4                           ; its byte in the first plane
        mulu.w  IMG_H(a0),d0                    ; a plane's bytes
        move.w  d6,d2
        not.w   d2
        and.w   #7,d2                           ; its bit: the leftmost pixel in bit 7
        moveq   #0,d3
        moveq   #0,d1                           ; the plane
        move.w  IMG_PLANES(a0),d4
        bra.s   .next
.plane: btst    d2,(a4)
        beq.s   .zero
        bset    d1,d3
.zero:  add.l   d0,a4
        addq.w  #1,d1
.next:  dbf     d4,.plane
        movem.l (sp)+,d0-d2/d4/a4
        rts

; ════════════════════════════════════════════════════════════════════════
; Apps: programs (.app) in a window of their own, which NovaOS calls with what happens to it
; ════════════════════════════════════════════════════════════════════════

; Opens the app A0 (from the drive's top) in a window of its own, in the middle of the screen
open_app:
        movem.l d0-d2/a0-a3,-(sp)
        move.l  a0,a2
        moveq   #KIND_APP,d1
        bsr     new_window                      ; (its path A2)
        bmi.s   .cannot
        bsr     load_app
        bne.s   .cannot
        move.w  scr_w,d1                        ; (D0 its number, for push_front)
        sub.w   W_W(a3),d1
        asr.w   #1,d1
        move.w  d1,W_X(a3)
        move.w  scr_h,d1
        sub.w   W_H(a3),d1
        asr.w   #1,d1
        add.w   #MENU_H/2,d1
        move.w  d1,W_Y(a3)
        move.w  #1,W_FLAGS(a3)
        bsr     push_front
        moveq   #EV_OPEN,d0
        moveq   #0,d1
        moveq   #0,d2
        bsr     app_event
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a3
        rts

; Window A3's app (W_PATH) loaded into the window's room → Z set if it is there; the window its
; size then
load_app:
        movem.l d0-d1/d7/a0-a1,-(sp)
        bsr     my_number                       ; → D7
        lea     app_path,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
        bsr     copy_str
        moveq   #0,d0                           ; its room: APP_ROOM (1 MB) for each window
        move.w  d7,d0
        swap    d0
        lsl.l   #4,d0
        add.l   app_mem,d0
        move.l  d0,a1
        move.l  a1,W_APP(a3)
        move.l  #APP_ROOM,d1
        lea     app_path,a0
        rom     ROM_LOADAT
        tst.l   d0
        bmi.s   .no
        move.l  W_APP(a3),a0
        cmp.l   #"NAPP",APP_MAGIC(a0)
        bne.s   .no
        move.w  APP_W(a0),W_W(a3)
        move.w  APP_H(a0),d0
        add.w   #TITLE_H+1,d0
        move.w  d0,W_H(a3)
        cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/d7/a0-a1
        rts

; Window A3's app called: D0 = what happened (EV_…), D1, D2 its values → D0 = its answer (APP_…).
; What it draws, it draws on its contents (the ROM's canvas), 0, 0 their top left
app_event:
        movem.l d1-d7/a0-a6,-(sp)
        movem.l d0-d2,-(sp)
        move.l  W_BUF(a3),a0
        moveq   #0,d0
        move.w  W_W(a3),d0
        mulu.w  #TITLE_H,d0
        add.l   d0,a0
        moveq   #0,d1
        move.w  W_W(a3),d1
        move.l  d1,d2
        moveq   #0,d3
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d0-d2
        move.l  W_APP(a3),a0
        move.l  APP_EVENT(a0),a1
        jsr     (a1)
        movem.l (sp)+,d1-d7/a0-a6
        rts

; Its answer D0 for window A3: drawn again, or closed
app_answer:
        movem.l d0-d1/d7/a0,-(sp)
        btst    #1,d0
        beq.s   .open
        bsr     my_number
        move.l  d7,d0
        bsr     close_window
        bra.s   .done
.open:  btst    #0,d0
        beq.s   .done
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d1/d7/a0
        rts

; App window A3's contents: the window's white, then what the app draws
render_app:
        movem.l d0-d4,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        sub.w   #TITLE_H+1,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        moveq   #EV_DRAW,d0
        moveq   #0,d1
        move.w  W_W(a3),d1
        moveq   #0,d2
        move.w  d3,d2
        bsr     app_event
        movem.l (sp)+,d0-d4
        rts

; A press in app window A3 (D0, D1 in it) → Z set if it was in its contents (the app's)
app_press:
        movem.l d0-d2,-(sp)
        cmp.w   #TITLE_H,d1
        blt.s   .no
        move.w  d0,d2
        exg     d1,d2
        sub.w   #TITLE_H,d2
        ext.l   d1
        ext.l   d2
        moveq   #EV_PRESS,d0
        bsr     app_event
        bsr     app_answer
        cmp.w   d0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d2
        rts

; → A3 the front window and Z set if it is an app's (and no menu is open); D0 kept
front_app:
        movem.l d0/a0,-(sp)
        tst.w   menu_open
        bpl.s   .no
        bsr     front
        bmi.s   .no
        bsr     win_ptr
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .no
        move.l  a0,a3
        movem.l (sp)+,d0/a0
        ori.b   #4,ccr                          ; (Z set)
        rts
.no:    movem.l (sp)+,d0/a0
        andi.b  #$FB,ccr                        ; (Z clear)
        rts

; Each app told a frame has gone (EV_TICK)
tick_apps:
        movem.l d0-d2/d7/a3,-(sp)
        lea     wins,a3
        moveq   #0,d7
.each:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .next
        moveq   #EV_TICK,d0
        moveq   #0,d1
        moveq   #0,d2
        bsr     app_event
        bsr     app_answer
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d7
        cmp.w   #MAX_WIN,d7
        blo.s   .each
        movem.l (sp)+,d0-d2/d7/a3
        rts

; ════════════════════════════════════════════════════════════════════════
; Songs: a .n68s in a little player, played by the ROM
; ════════════════════════════════════════════════════════════════════════

open_music:
        movem.l d0-d3/a0-a3,-(sp)
        move.l  a0,a2
        bsr     find_player                     ; → D0, A3: the player, if there is one
        bpl.s   .there
        moveq   #KIND_MUSIC,d1
        bsr     new_window                      ; (its song A2)
        bmi.s   .cannot
        move.w  #PLAYER_W,W_W(a3)
        move.w  #PLAYER_H,W_H(a3)
        move.w  #1,W_FLAGS(a3)
        bsr     push_front
        bra.s   .list
.there: bsr     to_front
        lea     W_PATH(a3),a1                   ; the song, the player's now
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a2)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
.list:  bsr     pl_from_song                    ; the songs in its folder, on the list
        move.w  pl_cur,d0
        bsr     pl_play
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; → D0 = the player's window number and A3 the window (N clear), or −1 (N set) if there is none
find_player:
        lea     wins,a3
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_MUSIC,W_KIND(a3)
        beq.s   .found
.next:  lea     W_SIZE(a3),a3
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        moveq   #-1,d0
        rts
.found: tst.l   d0
        rts

; The player's (A3) list: the songs in the folder of its song (W_PATH), that one where it is
pl_from_song:
        movem.l d0/a0-a1,-(sp)
        clr.w   pl_count
        clr.w   pl_cur
        clr.w   pl_top
        lea     W_PATH(a3),a0                   ; its folder: the path to its last /
        lea     pl_dir,a1
        bsr     copy_str
        lea     pl_dir,a0
        move.l  a0,a1
.scan:  move.b  (a0)+,d0
        beq.s   .cut
        cmp.b   #'/',d0
        bne.s   .scan
        move.l  a0,a1
        bra.s   .scan
.cut:   clr.b   (a1)
        lea     pl_dir,a0
        bsr     pl_add_folder
        lea     W_PATH(a3),a0
        bsr     pl_find
        bpl.s   .found
        bsr     pl_add                          ; (not among them: after them)
        move.w  pl_count,d0
        subq.w  #1,d0
        bpl.s   .found
        moveq   #0,d0
.found: move.w  d0,pl_cur
        bsr     pl_show_cur
        movem.l (sp)+,d0/a0-a1
        rts

; The songs in the folder A0 (from the drive's top, ending with /, or "" for the top) onto the list
pl_add_folder:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d2                           ; the entry
.entry: move.l  a2,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  #info_buf,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        addq.l  #1,d2
        cmp.l   #-1,info_buf                    ; a folder: not a song
        beq.s   .entry
        lea     info_buf+8,a0                   ; a song's name?
        bsr     is_song_name
        bne.s   .entry
        move.l  a2,a0                           ; the folder and the name
        lea     pl_tmp,a1
        bsr     copy_str
        lea     info_buf+8,a0
        bsr     copy_str
        lea     pl_tmp,a0
        bsr     pl_add
        beq.s   .entry
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Z set if the name A0 is a song's: its extension one the player plays
is_song_name:
        movem.l d0/a1,-(sp)
        lea     song_exts,a1
.ext:   tst.b   (a1)
        beq.s   .no
        bsr     has_ext
        beq.s   .yes
.skip:  tst.b   (a1)+
        bne.s   .skip
        bra.s   .ext
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  movem.l (sp)+,d0/a1
        rts

; The song A0 (a path from the drive's top) at the end of the list → Z set, or Z clear if it is full
pl_add:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  pl_count,d0
        cmp.w   #PL_MAX,d0
        bhs.s   .full
        mulu.w  #PATH_MAX,d0
        lea     pl_paths,a1
        add.l   d0,a1
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        addq.w  #1,pl_count
        moveq   #0,d0
        bra.s   .done
.full:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The song A0 on the list → D0 = its place (N clear), or −1 (N set)
pl_find:
        movem.l a1,-(sp)
        lea     pl_paths,a1
        moveq   #0,d0
.next:  cmp.w   pl_count,d0
        bhs.s   .none
        bsr     same_text
        beq.s   .found
        lea     PATH_MAX(a1),a1
        addq.w  #1,d0
        bra.s   .next
.none:  moveq   #-1,d0
        bra.s   .done
.found: tst.l   d0
.done:  movem.l (sp)+,a1
        rts

; The player A3 plays its list's song D0 (once: then the next)
pl_play:
        movem.l d0-d1/a0-a1,-(sp)
        tst.w   pl_count
        beq.s   .done
        move.w  d0,pl_cur
        mulu.w  #PATH_MAX,d0
        lea     pl_paths,a0
        add.l   d0,a0
        lea     W_PATH(a3),a1
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        bsr     pl_show_cur
        st      cfg_dirty
        bsr     load_song
        bne.s   .cannot
        bsr     win_num
        bsr     play_song
        bra.s   .shown
.cannot:
        bsr     stop_song
        bsr     beep
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The next song on the list, after the last the first; and the one before
pl_next:
        movem.l d0,-(sp)
        move.w  pl_cur,d0
        addq.w  #1,d0
        cmp.w   pl_count,d0
        blo.s   .play
        moveq   #0,d0
.play:  bsr     pl_play
        movem.l (sp)+,d0
        rts

pl_prev:
        movem.l d0,-(sp)
        move.w  pl_cur,d0
        subq.w  #1,d0
        bpl.s   .play
        move.w  pl_count,d0
        subq.w  #1,d0
        bpl.s   .play
        moveq   #0,d0
.play:  bsr     pl_play
        movem.l (sp)+,d0
        rts

; → D0 = the rows of the list the player A3 shows
pl_rows:
        move.w  W_H(a3),d0
        sub.w   #PL_TOP+8,d0
        bpl.s   .some
        moveq   #0,d0
.some:  ext.l   d0
        divu.w  #PL_ROW,d0
        ext.l   d0
        rts

; The list scrolled so that the song it is at is seen
pl_show_cur:
        movem.l d0-d1,-(sp)
        move.w  pl_cur,d1
        cmp.w   pl_top,d1
        bge.s   .below
        move.w  d1,pl_top
        bra.s   .done
.below: bsr     pl_rows
        add.w   pl_top,d0
        cmp.w   d0,d1
        blt.s   .done
        sub.w   d0,d1
        add.w   d1,pl_top
        addq.w  #1,pl_top
.done:  movem.l (sp)+,d0-d1
        rts

; A press in the player A3 (D0, D1 in it; D7 its number) → Z set if it was on its buttons or its list
music_press:
        movem.l d0-d5/a0,-(sp)
        move.w  d0,d4
        move.w  d1,d5
        cmp.w   #PL_BUTTONS,d5                  ; the buttons: back, Play / Stop, forward
        blt     .no
        cmp.w   #PL_BUTTONS+22,d5
        bge.s   .list
        cmp.w   #56,d4
        blt.s   .no
        cmp.w   #92,d4
        blt.s   .back
        cmp.w   #98,d4
        blt.s   .no
        cmp.w   #174,d4
        blt.s   .play
        cmp.w   #180,d4
        blt.s   .no
        cmp.w   #216,d4
        bge.s   .no
        bsr     pl_next
        bra.s   .yes
.back:  bsr     pl_prev
        bra.s   .yes
.play:  move.w  d7,d0
        cmp.w   playing,d0
        bne.s   .start
        bsr     stop_song
        bra.s   .yes
.start: move.w  pl_cur,d0
        bsr     pl_play
        bra.s   .yes
.list:  sub.w   #PL_TOP,d5                      ; a row of the list: that song
        bmi.s   .no
        cmp.w   #6,d4
        blt.s   .no
        ext.l   d5
        divu.w  #PL_ROW,d5
        bsr     pl_rows
        cmp.w   d0,d5
        bhs.s   .no
        move.w  pl_top,d0
        add.w   d5,d0
        cmp.w   pl_count,d0
        bhs.s   .no
        bsr     pl_play
.yes:   moveq   #0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d5/a0
        rts

; A dragged icon let go on the player (D0): its song, or a folder's songs, on the list; played if none is
pl_drop:
        movem.l d0-d2/a0-a3,-(sp)
        move.l  a0,a2
        bsr     win_ptr
        move.l  a0,a3
        move.l  a2,a0
        move.w  pl_count,d2                     ; where the new ones start
        cmp.w   #I_FOLDER,d1
        bne.s   .file
        bsr     pl_add_folder
        bra.s   .added
.file:  bsr     is_song_name
        bne.s   .cannot
        bsr     pl_add
.added: cmp.w   pl_count,d2
        beq.s   .cannot
        tst.w   playing
        bpl.s   .shown
        move.w  d2,d0
        bsr     pl_play
        bra.s   .done
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a3
        rts

; Window A3's song into its buffer → Z set if it is one
load_song:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     song_path                       ; as much as the window shows: its start
        move.l  W_TEXT(a3),a1
        move.l  #TEXT_MAX,d1
        bsr     read_song
        ble.s   .fail
        cmp.l   d1,d0
        bls.s   .fits
        move.l  d1,d0
.fits:  move.l  d0,W_TEXTLEN(a3)
        move.l  W_TEXT(a3),a0
        bsr     is_song                         ; (a tracker's song, or a register stream)
        bne.s   .fail
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Window D0's song (A3) starts, any other stops
play_song:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     stop_song
        bsr     song_path                       ; all of it, into the buffer of the one that plays
        move.l  song_buf,a1                     ; (the window has as much as it shows)
        move.l  #SONG_MAX,d1
        bsr     read_song
        ble.s   .done
        cmp.l   d1,d0                           ; (too large for it: not played)
        bhi.s   .done
        move.l  song_buf,a0
        bsr     is_song
        bne.s   .done
        moveq   #0,d1                           ; once: then the next on the list
        rom     ROM_MUSICPLAY
        tst.l   d0
        bne.s   .done
        move.l  (sp),d0
        move.w  d0,playing
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The song file_buf names as an .n68s (the host makes one of a tracker song, a MOD or an XM) into
; A1, at most D1 bytes → D0 = its whole length (more than D1: not all of it there), or an error (N set)
read_song:
        move.l  #file_buf,HOST+HOST_ARG0
        move.l  a1,HOST+HOST_ARG1
        move.l  d1,HOST+HOST_ARG2
        move.l  #HOST_SONG,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        rts

; Z set if A0 is a song the ROM plays: "N68S" (a tracker's), or "N68R" (a register stream: a YM's)
is_song:
        cmp.l   #"N68S",(a0)
        beq.s   .yes
        cmp.l   #"N68R",(a0)
.yes:   rts

; Window A3's song's path into file_buf
song_path:
        movem.l a0-a1,-(sp)
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
.path:  move.b  (a0)+,(a1)+
        bne.s   .path
        movem.l (sp)+,a0-a1
        rts

stop_song:
        movem.l d0-d1/a0/a3,-(sp)
        move.w  playing,d0
        bmi.s   .done
        move.w  #-1,playing
        rom     ROM_MUSICSTOP
        bsr     win_ptr                         ; its window: drawn as stopped
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq.s   .done
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d1/a0/a3
        rts

; Each frame: the playing song's window shows where it is and which channels sound
update_song:
        movem.l d0/a0/a3,-(sp)
        move.w  playing,d0
        bmi.s   .done
        rom     ROM_MUSICPOS                    ; at its end by itself: the next on the list
        tst.l   d0
        bpl.s   .playing
        move.w  playing,d0
        move.w  #-1,playing
        bsr     win_ptr
        move.l  a0,a3
        bsr     pl_next
        bra.s   .done
.playing:
        move.l  frame,d0
        and.w   #3,d0
        bne.s   .done
        move.w  playing,d0
        bsr     win_ptr
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0/a3
        rts

; The player: the song's name, where it is, a light for each channel, and Play or Stop
render_music:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        subq.w  #1,d3
        bsr     set_clip
        lea     icons+(I_MUSIC*1024),a0
        moveq   #14,d0
        moveq   #TITLE_H+12,d1
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        move.l  W_TEXT(a3),a2                   ; its title, or the file's name
        move.l  a2,a0
        add.l   $28(a2),a0
        tst.b   (a0)
        bne.s   .titled
        bsr     window_title
.titled:
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #70,d0
        moveq   #1,d3
        bsr     fit_text
        lea     line_buf,a0
        moveq   #56,d0
        moveq   #TITLE_H+12,d1
        moveq   #C_TEXT,d2
        bsr     draw_text
        ; where it is
        bsr     my_number                       ; → D7 = this window's number
        lea     txt_stopped,a0
        cmp.w   playing,d7
        bne.s   .where
        rom     ROM_MUSICPOS
        tst.l   d0
        bmi.s   .where
        lea     line_buf,a1
        lea     txt_position,a0
.c1:    move.b  (a0)+,(a1)+
        bne.s   .c1
        subq.l  #1,a1
        move.l  d0,d4
        swap    d0
        and.l   #$FFFF,d0
        addq.l  #1,d0
        bsr     put_number
        lea     txt_of,a0
.c2:    move.b  (a0)+,(a1)+
        bne.s   .c2
        subq.l  #1,a1
        moveq   #0,d0
        move.w  $0C(a2),d0
        bsr     put_number
        lea     txt_row,a0
.c3:    move.b  (a0)+,(a1)+
        bne.s   .c3
        subq.l  #1,a1
        moveq   #0,d0
        move.w  d4,d0
        bsr     put_number
        clr.b   (a1)
        lea     line_buf,a0
.where: moveq   #56,d0
        moveq   #TITLE_H+28,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
        ; a light for each channel (a voice): green while it is heard
        moveq   #0,d6
        move.w  $06(a2),d5
        cmp.w   #16,d5
        bls.s   .lights
        moveq   #16,d5
.lights:
        cmp.w   d5,d6
        bhs.s   .button
        moveq   #C_GREY,d4
        cmp.w   playing,d7
        bne.s   .light
        lea     AUD,a0
        move.w  d6,d0
        mulu.w  #AUD_VOICE,d0
        btst    #0,AUD_CMD+3(a0,d0.l)
        beq.s   .light
        tst.l   AUD_VOLUME(a0,d0.l)             ; (sounding, and loud enough to be heard)
        beq.s   .light
        moveq   #C_GREEN,d4
.light: move.w  d6,d0
        mulu.w  #12,d0
        add.w   #56,d0
        moveq   #TITLE_H+46,d1
        moveq   #8,d2
        moveq   #8,d3
        bsr     fill_rect
        addq.w  #1,d6
        bra.s   .lights
.button:
        ; the buttons: back, Play or Stop, forward
        moveq   #56,d0
        moveq   #PL_BUTTONS,d1
        moveq   #36,d2
        moveq   #22,d3
        moveq   #C_BUTTON,d4
        bsr     button_box
        addq.w  #6,d1
        lea     txt_pl_back,a0
        moveq   #C_TEXT,d5
        moveq   #1,d3
        bsr     centre_text
        subq.w  #6,d1
        move.w  #180,d0                         ; (the forward button: its box, then its arrows)
        moveq   #22,d3
        bsr     button_box
        addq.w  #6,d1
        lea     txt_pl_fwd,a0
        moveq   #1,d3
        bsr     centre_text
        subq.w  #6,d1
        moveq   #98,d0
        moveq   #76,d2
        moveq   #22,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        moveq   #C_WHITE,d4
        bsr     round_corners_c
        lea     txt_play,a0
        cmp.w   playing,d7
        bne.s   .label
        lea     txt_stop,a0
.label: addq.w  #6,d1
        moveq   #1,d3
        moveq   #C_WHITE,d5
        bsr     centre_text
        ; the list: each song's name, the one it is at lit
        moveq   #8,d0
        move.w  #PL_TOP-6,d1
        move.w  W_W(a3),d2
        sub.w   #16,d2
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        tst.w   pl_count
        bne.s   .songs
        lea     txt_pl_empty,a0
        moveq   #12,d0
        move.w  #PL_TOP+2,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
        bra     .listed
.songs: bsr     pl_rows
        move.w  d0,d6                           ; the rows
        moveq   #0,d5                           ; this one
.row:   cmp.w   d6,d5
        bhs     .listed
        move.w  pl_top,d7
        add.w   d5,d7                           ; its song
        cmp.w   pl_count,d7
        bhs.s   .listed
        move.w  d5,d1
        mulu.w  #PL_ROW,d1
        add.w   #PL_TOP,d1
        moveq   #C_TEXT,d2
        cmp.w   pl_cur,d7
        bne.s   .name
        moveq   #6,d0                           ; the one it is at: on the accent
        subq.w  #1,d1
        move.w  W_W(a3),d2
        sub.w   #12,d2
        moveq   #PL_ROW,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        addq.w  #1,d1
        moveq   #C_WHITE,d2
.name:  move.w  d7,d0
        mulu.w  #PATH_MAX,d0
        lea     pl_paths,a0
        add.l   d0,a0
        bsr     last_part                       ; → A0
        movem.w d1-d2,-(sp)
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #30,d0
        moveq   #0,d3
        bsr     fit_text
        movem.w (sp)+,d1-d2
        lea     line_buf,a0
        moveq   #12,d0
        addq.w  #2,d1
        moveq   #0,d3
        bsr     draw_text
        addq.w  #1,d5
        bra     .row
.listed:
        movem.l (sp)+,d0-d7/a0-a2
        rts

; → D7 = window A3's number
my_number:
        move.l  a3,d7
        sub.l   #wins,d7
        divu.w  #W_SIZE,d7
        and.l   #$FFFF,d7
        rts

; The About box: NovaOS's star, its name and an OK button
render_about:
        movem.l d0-d4/a0,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        lea     pictures+P_BIGSTAR,a0
        move.w  W_W(a3),d0
        sub.w   #P_BIGSTAR_W,d0
        asr.w   #1,d0
        moveq   #TITLE_H+10,d1
        moveq   #P_BIGSTAR_W,d2
        moveq   #P_BIGSTAR_H,d3
        bsr     draw_pic
        lea     about_lines,a2
        move.w  #TITLE_H+64,d1
.line:  move.l  (a2)+,d0
        beq.s   .button
        move.l  d0,a0
        moveq   #0,d3
        move.w  (a2)+,d3                        ; bold?
        bsr     text_width
        neg.w   d0
        add.w   W_W(a3),d0
        asr.w   #1,d0
        moveq   #C_TEXT,d2
        tst.w   d3
        bne.s   .say
        moveq   #C_TEXTDIM,d2
.say:   bsr     draw_text
        add.w   #14,d1
        bra.s   .line
.button:
        bsr     ok_button                       ; → D0–D3
        moveq   #C_BUTTONEDGE,d4
        bsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        bsr     round_corners
        lea     txt_ok,a0
        moveq   #1,d3
        move.w  d0,d4
        bsr     text_width
        neg.w   d0
        add.w   #70,d0
        asr.w   #1,d0
        add.w   d4,d0
        addq.w  #6,d1
        moveq   #C_WHITE,d2
        bsr     draw_text
        movem.l (sp)+,d0-d4/a0
        rts

; The About box's OK button in window A3 → D0–D3
ok_button:
        move.w  W_W(a3),d0
        sub.w   #70,d0
        asr.w   #1,d0
        move.w  W_H(a3),d1
        sub.w   #34,d1
        moveq   #70,d2
        moveq   #22,d3
        rts

; Opens the About box, in the middle of the screen
open_about:
        movem.l d0-d1/a0-a1,-(sp)
        lea     wins,a1                         ; open already: forward
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   #KIND_ABOUT,W_KIND(a1)
        bne.s   .next
        bsr     to_front
        bra.s   .done
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi.s   .done
        bsr     win_ptr
        move.w  #1,W_FLAGS(a0)
        move.w  #KIND_ABOUT,W_KIND(a0)
        clr.b   W_PATH(a0)
        move.w  #260,W_W(a0)
        move.w  #200,W_H(a0)
        move.w  scr_w,d1
        sub.w   #260,d1
        asr.w   #1,d1
        move.w  d1,W_X(a0)
        move.w  scr_h,d1
        sub.w   #200,d1
        asr.w   #1,d1
        move.w  d1,W_Y(a0)
        clr.w   W_PRESSED(a0)
        clr.w   W_ZPRESSED(a0)
        clr.w   W_BPRESSED(a0)
        clr.w   W_ZOOMED(a0)
        clr.w   W_COUNT(a0)
        bsr     push_front
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The mouse
; ════════════════════════════════════════════════════════════════════════

handle_mouse:
        movem.l d0-d7/a0-a3,-(sp)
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
        move.w  INP_MOUSE_WHEEL(a0),d2
        beq.s   .nowheel
        bsr     wheel
.nowheel:
        move.w  INP_MOUSE_BTN(a0),d2            ; the right button: a menu of what is under it,
        lsr.w   #1,d2                           ; an item chosen as it is let go there
        and.w   #1,d2
        move.w  rbutton,d3
        move.w  d2,rbutton
        cmp.w   d2,d3
        beq.s   .rsame
        tst.w   d2
        beq.s   .rup
        tst.w   buttons                         ; (not while the left is held)
        bne.s   .rsame
        moveq   #2,d0
        bsr     context_press
        bra.s   .rsame
.rup:   cmp.w   #2,ctx_held
        bne.s   .rsame
        bsr     context_release
.rsame: move.w  mouse_x,d0
        move.w  mouse_y,d1
        move.w  INP_MOUSE_BTN(a0),d2
        and.w   #1,d2
        move.w  buttons,d3
        move.w  d2,buttons
        ; held: dragging
        tst.w   d2
        beq.s   .up
        tst.w   d3
        bne     .held
        btst    #1,INP_MODS+1(a0)               ; Ctrl+click: as the right button, as on the Mac
        beq.s   .left
        moveq   #1,d0
        bsr     context_press
        bra     .done
.left:  bsr     press
        bra     .done
.up:    tst.w   d3
        beq.s   .hover
        cmp.w   #1,ctx_held                     ; (a Ctrl+click's menu)
        bne.s   .lrel
        bsr     context_release
        bra.s   .hover
.lrel:  bsr     release
.hover: bsr     dock_hover_check                ; over the Dock: the name of the icon
        tst.w   menu_open                       ; a menu open: what is under the pointer
        bmi     .done
        bsr     menu_item_at
        cmp.w   menu_hover,d0
        beq     .done
        move.w  d0,menu_hover
        bsr     render_menu
        st      dirty
        bra     .done
.held:  move.w  drag,d4
        cmp.w   #DRAG_TEXT,d4
        bne.s   .nottext
        bsr     text_drag
        bra     .done
.nottext:
        cmp.w   #DRAG_ICON,d4
        bne.s   .noticon
        bsr     icon_held
        bra     .done
.noticon:
        cmp.w   #DRAG_THUMB,d4
        beq.s   .bar
        cmp.w   #DRAG_PAGE,d4
        bne.s   .notbar
.bar:   bsr     bar_held
        bra     .done
.notbar:
        cmp.w   #DRAG_MOVE,d4
        bne.s   .notmove
        move.w  drag_win,d0
        bsr     win_ptr
        move.w  mouse_x,d1
        sub.w   drag_dx,d1
        move.w  mouse_y,d2
        sub.w   drag_dy,d2
        cmp.w   #MENU_H,d2                      ; the title bar stays on the screen
        bge.s   .ytop
        moveq   #MENU_H,d2
.ytop:  move.w  scr_h,d3
        sub.w   #TITLE_H,d3
        cmp.w   d3,d2
        ble.s   .ybot
        move.w  d3,d2
.ybot:  move.w  W_W(a0),d3
        neg.w   d3
        add.w   #60,d3
        cmp.w   d3,d1
        bge.s   .xl
        move.w  d3,d1
.xl:    move.w  scr_w,d3
        sub.w   #60,d3
        cmp.w   d3,d1
        ble.s   .xr
        move.w  d3,d1
.xr:    cmp.w   W_X(a0),d1
        bne.s   .moved
        cmp.w   W_Y(a0),d2
        beq     .done
.moved: move.w  d1,W_X(a0)
        move.w  d2,W_Y(a0)
        clr.w   W_ZOOMED(a0)
        st      dirty
        bra     .done
.notmove:
        cmp.w   #DRAG_SIZE,d4
        bne     .notsize
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  mouse_x,d1
        add.w   drag_dx,d1
        sub.w   W_X(a3),d1                      ; the new width
        cmp.w   #MIN_W,d1
        bge.s   .wmin
        move.w  #MIN_W,d1
.wmin:  move.w  scr_w,d2
        sub.w   W_X(a3),d2
        cmp.w   d2,d1
        ble.s   .wmax
        move.w  d2,d1
.wmax:  move.w  mouse_y,d2
        add.w   drag_dy,d2
        sub.w   W_Y(a3),d2
        cmp.w   #MIN_H,d2
        bge.s   .hmin
        move.w  #MIN_H,d2
.hmin:  move.w  scr_h,d3
        sub.w   W_Y(a3),d3
        cmp.w   d3,d2
        ble.s   .hmax
        move.w  d3,d2
.hmax:  cmp.w   W_W(a3),d1
        bne.s   .sized
        cmp.w   W_H(a3),d2
        beq     .done
.sized: move.w  d1,W_W(a3)
        move.w  d2,W_H(a3)
        clr.w   W_ZOOMED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notsize:
        cmp.w   #DRAG_ZOOM,d4
        bne.s   .notzoom
        move.w  drag_win,d0                     ; the zoom button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_zoom
        cmp.w   W_ZPRESSED(a3),d0
        beq     .done
        move.w  d0,W_ZPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notzoom:
        cmp.w   #DRAG_MIN,d4
        bne.s   .notminb
        move.w  drag_win,d0                     ; the minimize button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_min
        cmp.w   W_MPRESSED(a3),d0
        beq     .done
        move.w  d0,W_MPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notminb:
        cmp.w   #DRAG_BACK,d4
        bne.s   .notbackb
        move.w  drag_win,d0                     ; the back button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_back
        cmp.w   W_BPRESSED(a3),d0
        beq     .done
        move.w  d0,W_BPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notbackb:
        cmp.w   #DRAG_FWD,d4
        bne.s   .notfwdb
        move.w  drag_win,d0                     ; the forward button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_fwd
        cmp.w   W_FPRESSED(a3),d0
        beq     .done
        move.w  d0,W_FPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notfwdb:
        cmp.w   #DRAG_CLOSE,d4
        bne     .done
        move.w  drag_win,d0                     ; the button down while the pointer is on it
        bsr     win_ptr
        move.l  a0,a3
        bsr     on_close
        cmp.w   W_PRESSED(a3),d0
        beq     .done
        move.w  d0,W_PRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

MIN_X           equ     27                      ; the minimize button
ZOOM_X          equ     45

; → D0 = 1 if the pointer is on window A3's minimize button, else 0
on_min: cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .no
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #MIN_X-2,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; → D0 = 1 if the pointer is on window A3's zoom button, else 0
on_zoom:
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .no
        cmp.w   #KIND_MUSIC,W_KIND(a3)
        beq.s   .no
        cmp.w   #KIND_APP,W_KIND(a3)
        beq.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #ZOOM_X-2,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Z set if window A3 is a folder below the drive's top (it has a back button)
has_back:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        tst.b   W_PATH(a3)
        beq.s   .no
        bsr     is_trash                        ; the Trash: nothing above it
        beq.s   .no
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    moveq   #1,d0
.done:  rts

; → D0 = 1 if the pointer is on window A3's back button, else 0
on_back:
        bsr     can_back
        bne.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #BACK_X,d0
        cmp.w   #P_BACK_W,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; → D0 = 1 if the pointer is on window A3's forward button (and it can go forward), else 0
on_fwd: bsr     can_fwd
        bne.s   .no
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #BACK_X+18,d0
        cmp.w   #P_FWD_W,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Z set if folder window A3 can go back: on its way, or up a folder
can_back:
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done                           ; (not a folder: Z clear, no)
        tst.w   W_HN(a3)
        beq.s   .up
        tst.w   W_HI(a3)
        beq.s   .up
        cmp.w   d0,d0                           ; (Z set: yes)
.done:  rts
.up:    bra     has_back                        ; nothing before: up a folder, if there is one

; Z set if folder window A3 can go forward, where it went before going back
can_fwd:
        movem.l d0,-(sp)
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .done
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   W_HN(a3),d0
        blo.s   .yes
        moveq   #1,d0                           ; (Z clear)
        bra.s   .done
.yes:   cmp.w   d0,d0
.done:  movem.l (sp)+,d0
        rts

; Window A3's folder (W_PATH) where its way starts: back and forward forgotten
hist_start:
        movem.l d0/a0-a1,-(sp)
        move.w  #1,W_HN(a3)
        clr.w   W_HI(a3)
        lea     W_PATH(a3),a0
        lea     W_HIST(a3),a1
        moveq   #(PATH_MAX/4)-1,d0
.cp:    move.l  (a0)+,(a1)+
        dbf     d0,.cp
        movem.l (sp)+,d0/a0-a1
        rts

; Window A3 went to the folder it shows now (W_PATH): on its way after the one it was in, what was
; ahead of that forgotten (the oldest too, when the way is full)
hist_push:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   #HIST_MAX,d0
        blo.s   .room
        lea     W_HIST(a3),a1                   ; full: each moved down one, the oldest gone
        lea     PATH_MAX(a1),a0
        move.w  #(((HIST_MAX-1)*PATH_MAX)/4)-1,d1
.down:  move.l  (a0)+,(a1)+
        dbf     d1,.down
        subq.w  #1,d0
.room:  move.w  d0,W_HI(a3)
        move.w  d0,d1
        addq.w  #1,d1
        move.w  d1,W_HN(a3)
        mulu.w  #PATH_MAX,d0
        lea     W_HIST(a3),a1
        add.l   d0,a1
        lea     W_PATH(a3),a0
        moveq   #(PATH_MAX/4)-1,d1
.cp:    move.l  (a0)+,(a1)+
        dbf     d1,.cp
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Window A3 back where it was before; with nothing before, up a folder
go_back:
        movem.l d0,-(sp)
        tst.w   W_HN(a3)
        beq.s   .up
        move.w  W_HI(a3),d0
        beq.s   .up
        subq.w  #1,d0
        bsr     hist_show
        bra.s   .done
.up:    bsr     go_up
.done:  movem.l (sp)+,d0
        rts

; Window A3 forward again, where it went before it went back
go_fwd:
        movem.l d0,-(sp)
        move.w  W_HI(a3),d0
        addq.w  #1,d0
        cmp.w   W_HN(a3),d0
        bhs.s   .none
        bsr     hist_show
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,d0
        rts

; Window A3 shows the folder D0 on its way, and is there on it now; a folder that is gone: a beep
hist_show:
        movem.l d0-d1/a0-a1,-(sp)
        lea     W_PATH(a3),a0                   ; (where it is, should that one be gone)
        lea     hist_tmp,a1
        moveq   #(PATH_MAX/4)-1,d1
.keep:  move.l  (a0)+,(a1)+
        dbf     d1,.keep
        move.w  d0,d1
        mulu.w  #PATH_MAX,d1
        lea     W_HIST(a3),a0
        add.l   d1,a0
        lea     W_PATH(a3),a1
        moveq   #(PATH_MAX/4)-1,d1
.cp:    move.l  (a0)+,(a1)+
        dbf     d1,.cp
        move.l  a3,a0
        bsr     load_folder
        bpl.s   .there
        lea     hist_tmp,a0                     ; gone: where it was
        lea     W_PATH(a3),a1
        moveq   #(PATH_MAX/4)-1,d1
.back:  move.l  (a0)+,(a1)+
        dbf     d1,.back
        move.l  a3,a0
        bsr     load_folder
        bsr     beep
        bra.s   .shown
.there: move.w  d0,W_HI(a3)
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        st      cfg_dirty
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Window A3 shows the folder A0 instead (a path from the drive's top)
go_into:
        st      cfg_dirty
        movem.l d0/a0-a1,-(sp)
        tst.w   W_HN(a3)                        ; (on its way: where it was, if it has none yet)
        bne.s   .onway
        bsr     hist_start
.onway: lea     W_PATH(a3),a1
        moveq   #PATH_MAX-2,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        bsr     hist_push
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
        movem.l (sp)+,d0/a0-a1
        rts

; Window A3 as large as the screen under the menu bar, or back to the size it had
toggle_zoom:
        st      cfg_dirty
        movem.l d0/a0,-(sp)
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq     .done
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .done
        cmp.w   #KIND_PANEL,W_KIND(a3)
        beq.s   .done
        cmp.w   #KIND_MUSIC,W_KIND(a3)
        beq.s   .done
        cmp.w   #KIND_APP,W_KIND(a3)
        beq.s   .done
        tst.w   W_ZOOMED(a3)
        beq.s   .zoom
        move.w  W_SAVE(a3),W_X(a3)
        move.w  W_SAVE+2(a3),W_Y(a3)
        move.w  W_SAVE+4(a3),W_W(a3)
        move.w  W_SAVE+6(a3),W_H(a3)
        clr.w   W_ZOOMED(a3)
        bra.s   .shown
.zoom:  move.w  W_X(a3),W_SAVE(a3)
        move.w  W_Y(a3),W_SAVE+2(a3)
        move.w  W_W(a3),W_SAVE+4(a3)
        move.w  W_H(a3),W_SAVE+6(a3)
        clr.w   W_X(a3)
        move.w  #MENU_H,W_Y(a3)
        move.w  scr_w,W_W(a3)
        bsr     usable_bottom                   ; down to the Dock, unless it hides
        sub.w   #MENU_H,d0
        move.w  d0,W_H(a3)
        move.w  #1,W_ZOOMED(a3)
.shown: move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0
        rts

; → D0 = 1 if the pointer is on window A3's close button, else 0
on_close:
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #7,d0
        cmp.w   #16,d0
        bhs.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        cmp.w   #TITLE_H,d0
        bhs.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; The button pressed at mouse_x, mouse_y
press:  movem.l d0-d7/a0-a3,-(sp)
        tst.w   edit_win                        ; a name being edited: a click on it goes on, any
        bmi.s   .noedit                         ; other ends it, the name kept
        bsr     in_edit_box
        beq     .done
        moveq   #1,d0
        bsr     stop_edit
.noedit:
        tst.w   prompt_win
        bmi.s   .noprompt
        bsr     end_prompt
.noprompt:
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        ; a menu open: an item does its work, anywhere else closes it
        tst.w   menu_open
        bmi.s   .nomenu
        cmp.w   #MENU_H,d1
        bge.s   .inmenu
        bsr     menu_title_at
        cmp.w   menu_open,d0
        beq.s   .shut
        tst.w   d0
        bmi.s   .shut
        bsr     open_menu
        bra     .done
.inmenu:
        bsr     menu_item_at
        move.w  d1,d2
        moveq   #-1,d0
        bsr     open_menu
        tst.w   d2
        beq     .done
        move.w  d2,d0
        bsr     do_action
        bra     .done
.shut:  moveq   #-1,d0
        bsr     open_menu
        bra     .done
.nomenu:
        cmp.w   #MENU_H,d1
        bge.s   .below
        bsr     menu_title_at
        tst.w   d0
        bmi     .done
        bsr     open_menu
        bra     .done
.below: bsr     dock_item_at                    ; the Dock: its icon pressed, opened when let go
        tst.w   d1
        beq.s   .notdock
        move.w  d0,dock_press
        move.w  #DRAG_DOCK,drag
        bsr     render_dock
        st      dirty
        bra     .done
.notdock:
        bsr     window_at                       ; → D0, the window, or −1
        bmi     .desktop
        move.w  d0,d7
        bsr     to_front
        bsr     win_ptr
        move.l  a0,a3
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  mouse_y,d1
        sub.w   W_Y(a3),d1
        cmp.w   #TITLE_H,d1
        bge     .notitle
        bsr     on_close
        tst.w   d0
        beq.s   .notclose
        move.w  #DRAG_CLOSE,drag
        move.w  d7,drag_win
        move.w  #1,W_PRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notclose:
        bsr     on_min
        tst.w   d0
        beq.s   .notmin
        move.w  #DRAG_MIN,drag
        move.w  d7,drag_win
        move.w  #1,W_MPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notmin:
        bsr     on_zoom
        tst.w   d0
        beq.s   .title
        move.w  #DRAG_ZOOM,drag
        move.w  d7,drag_win
        move.w  #1,W_ZPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.title: bsr     on_back
        tst.w   d0
        beq.s   .notback
        move.w  #DRAG_BACK,drag
        move.w  d7,drag_win
        move.w  #1,W_BPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notback:
        bsr     on_fwd
        tst.w   d0
        beq.s   .notfwd
        move.w  #DRAG_FWD,drag
        move.w  d7,drag_win
        move.w  #1,W_FPRESSED(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notfwd:
        move.w  d7,d0                           ; a double-click on the title: zoom
        swap    d0
        move.w  #$7FFF,d0
        bsr     clicked
        bne.s   .move
        bsr     toggle_zoom
        bra     .done
.move:  move.w  #DRAG_MOVE,drag
        move.w  d7,drag_win
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  d0,drag_dx
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        move.w  d0,drag_dy
        bra     .done
.notitle:
        cmp.w   #KIND_PANEL,W_KIND(a3)          ; the Control Panel: its settings
        bne.s   .notpanel
        bsr     panel_press
        bra     .done
.notpanel:
        cmp.w   #KIND_ALERT,W_KIND(a3)          ; Empty Trash: its two buttons
        bne.s   .notalert
        bsr     alert_press
        bra     .done
.notalert:
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        bne.s   .corner
        movem.w d0-d1,-(sp)                     ; the About box: OK closes it
        bsr     ok_button
        movem.w (sp)+,d4-d5
        sub.w   d0,d4
        bmi     .done
        cmp.w   d2,d4
        bge     .done
        sub.w   d1,d5
        bmi     .done
        cmp.w   d3,d5
        bge     .done
        move.w  d7,d0
        bsr     close_window
        bra     .done
.corner:
        cmp.w   #KIND_MUSIC,W_KIND(a3)          ; the player: its buttons and its list
        bne.s   .notsong
        bsr     music_press
        beq     .done
.notsong:
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: all of its contents its own
        bne.s   .notappw
        bsr     app_press
        beq     .done
.notappw:
        move.w  W_W(a3),d2                      ; the sizing corner
        sub.w   d0,d2
        cmp.w   #GRIP,d2
        bgt.s   .content
        move.w  W_H(a3),d3
        sub.w   d1,d3
        cmp.w   #GRIP,d3
        bgt.s   .content
        move.w  #DRAG_SIZE,drag
        move.w  d7,drag_win
        move.w  d2,drag_dx
        move.w  d3,drag_dy
        bra     .done
.content:
        bsr     bar_press
        bne     .done
        cmp.w   #KIND_TEXT,W_KIND(a3)           ; a text: the cursor there
        bne.s   .nottext
        bsr     text_click
        bra     .done
.nottext:
        bsr     entry_at
        move.w  d0,d6
        bmi.s   .plain
        move.w  INP+INP_MODS,d1                 ; Shift: from the one chosen to this; Cmd: this one too, or not
        btst    #0,d1
        bne     .range
        btst    #3,d1
        bne     .toggle
.plain: move.w  W_SEL(a3),d5                    ; (chosen before)
        move.w  d6,d7                           ; one of those chosen: they stay chosen (to be dragged),
        bsr     is_chosen                       ; this one W_SEL
        bne.s   .alone
        tst.w   d6
        bmi.s   .alone
        move.w  W_SEL(a3),d0
        bsr     set_mark
        move.w  d6,d0
        moveq   #0,d1
        bsr     put_mark
        bra.s   .picked
.alone:
        bsr     clear_marks
.picked:
        bsr     my_number                       ; (D7 the window's number again)
        cmp.w   W_SEL(a3),d6
        beq.s   .same
        move.w  d6,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.same:  tst.w   d6
        bmi     .nodouble
        move.w  #DRAG_ICON,drag                 ; it may be dragged from here
        move.w  d7,drag_win
        move.w  d6,drag_entry
        move.w  mouse_x,press_x
        move.w  mouse_y,press_y
        clr.w   dragging
        move.w  d7,d0                           ; a double-click on it opens it
        swap    d0
        move.w  d6,d0
        bsr     clicked
        bne.s   .single
        clr.l   edit_pending
        clr.w   drag
        move.w  d6,d0
        bsr     open_entry
        bra     .nodouble
.single:
        cmp.w   d5,d6                           ; chosen already, and on its name: renamed in a moment
        bne     .nodouble
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .nodouble
        bsr     on_name
        bne     .nodouble
        move.l  frame,d0
        add.l   double_time,d0
        addq.l  #2,d0
        move.l  d0,edit_pending
        move.w  d7,edit_pend_win
        move.w  d6,edit_pend_entry
        bra.s   .nodouble
.range: move.w  W_SEL(a3),d0                    ; Shift: all from the one chosen to this one
        bpl.s   .from
        move.w  d6,W_SEL(a3)
        bra.s   .marked
.from:  move.w  d6,d1
        bsr     mark_range
        bra.s   .marked
.toggle:
        move.w  d6,d7                           ; Cmd: this one chosen too, or no longer
        bsr     is_chosen
        bne.s   .add
        cmp.w   W_SEL(a3),d6
        bne.s   .unmark
        bsr     first_mark                      ; (W_SEL no longer: another chosen one is, if any)
        move.w  d0,W_SEL(a3)
        bmi.s   .marked
        moveq   #0,d1
        bsr     put_mark
        bra.s   .marked
.unmark:
        move.w  d6,d0
        moveq   #0,d1
        bsr     put_mark
        bra.s   .marked
.add:   tst.w   W_SEL(a3)
        bpl.s   .more
        move.w  d6,W_SEL(a3)
        bra.s   .marked
.more:  move.w  d6,d0
        bsr     set_mark
.marked:
        bsr     my_number                       ; → D7
        move.l  a3,a0
        bsr     render_window
        st      dirty
.nodouble:
        tst.w   desk_sel
        beq     .done
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
        bra     .done
.desktop:
        bsr     desk_at                         ; the drive or the Trash?
        tst.w   d0
        beq.s   .nodrive
        move.w  d0,d2
        cmp.w   desk_sel,d0
        beq.s   .chosen
        move.w  d0,desk_sel
        bsr     render_desktop
        st      dirty
.chosen:
        move.l  #$FFFF0000,d0                   ; a double-click opens it
        add.w   d2,d0
        bsr     clicked
        bne     .done
        move.w  d2,d0
        bsr     open_desk
        bra     .done
.nodrive:
        tst.w   desk_sel
        beq     .done
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The right button (D0 = 2), or a Ctrl+click (1), pressed: what is under the pointer chosen, and a
; menu of what may be done with it opened there. Let go on an item, it is done; let go where it was
; pressed, the menu stays, an item clicked as in any menu.
context_press:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  d0,d6
        tst.w   menu_open                       ; a menu open: shut first
        bmi.s   .nomenu
        moveq   #-1,d0
        bsr     open_menu
.nomenu:
        clr.w   ctx_held
        tst.w   edit_win                        ; a name being edited: kept
        bmi.s   .noedit
        moveq   #1,d0
        bsr     stop_edit
.noedit:
        tst.w   prompt_win
        bmi.s   .noprompt
        bsr     end_prompt
.noprompt:
        cmp.w   #MENU_H,mouse_y                 ; on the bar: nothing
        blt     .done
        bsr     dock_item_at                    ; the Dock: its icon's menu
        tst.w   d1
        beq.s   .notdock
        tst.w   d0
        bmi     .done
        move.w  d0,dock_sel
        move.w  #1,dock_menu                    ; (out while its menu is open)
        lea     dock_kind,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        add.w   d1,d1
        add.w   d1,d1
        lea     ctx_dock,a1
        move.l  (a1,d1.w),a1
        bra     .show
.notdock:
        bsr     window_at                       ; → D0, the window, or −1
        bmi     .desktop
        move.w  d0,d7
        bsr     to_front
        bsr     win_ptr
        move.l  a0,a3
        tst.w   desk_sel                        ; nothing on the desktop chosen now
        beq.s   .nodesk
        clr.w   desk_sel
        bsr     render_desktop
        st      dirty
.nodesk:
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  mouse_y,d1
        sub.w   W_Y(a3),d1
        move.w  W_KIND(a3),d2
        lea     ctx_window,a1
        cmp.w   #KIND_ALERT,d2                  ; asked something: only its buttons
        beq     .done
        cmp.w   #KIND_ABOUT,d2
        beq     .done
        cmp.w   #TITLE_H,d1                     ; the title bar: Close
        blt     .show
        cmp.w   #KIND_TEXT,d2
        bne.s   .nottext
        lea     ctx_text,a1                     ; a text: the editor's
        bra     .show
.nottext:
        cmp.w   #KIND_FOLDER,d2
        bne     .show
        bsr     entry_at                        ; a folder: the icon under the pointer chosen
        move.w  d0,d5
        cmp.w   W_SEL(a3),d5
        beq.s   .same
        move.w  d5,W_SEL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.same:  lea     ctx_space,a1                    ; nothing there: the folder's
        tst.w   d5
        bmi.s   .show
        move.w  d5,d0
        bsr     entry_path                      ; → D1, its icon: what may be done with it
        lea     ctx_icons,a1
        add.w   d1,d1
        add.w   d1,d1
        move.l  (a1,d1.w),a1
        bra.s   .show
.desktop:
        bsr     desk_at                         ; the drive (1), the Trash (2), or neither (0)
        cmp.w   desk_sel,d0
        beq.s   .dsame
        move.w  d0,desk_sel
        bsr     render_desktop
        st      dirty
.dsame: lea     ctx_desk,a1
        tst.w   d0
        beq.s   .show
        lea     ctx_drive,a1
.show:  move.l  a1,ctx_items
        move.w  d6,ctx_held
        move.w  mouse_x,ctx_at_x                ; at the pointer, as narrow as it may be
        move.w  mouse_y,ctx_at_y
        clr.w   ctx_flip
        clr.w   ctx_minw
        moveq   #MENUS,d0
        bsr     open_menu
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The button that opened a menu at the pointer let go: on one of its items, that is done
context_release:
        movem.l d0-d2,-(sp)
        clr.w   ctx_held
        tst.w   menu_open
        bmi.s   .done
        move.w  mouse_x,d0
        move.w  mouse_y,d1
        bsr     menu_item_at                    ; → D0 the item, D1 its action
        tst.w   d0
        bmi.s   .done
        move.w  d1,d2
        beq.s   .done
        moveq   #-1,d0
        bsr     open_menu
        move.w  d2,d0
        bsr     do_action
.done:  movem.l (sp)+,d0-d2
        rts

; ── More than one chosen: W_SEL, and the window's marks ─────────────────

; Z set if entry D7 of window A3 is chosen: W_SEL, or marked
is_chosen:
        cmp.w   W_SEL(a3),d7
        beq.s   .done
        movem.l d0-d1/a0,-(sp)
        move.w  d7,d0
        bmi.s   .no
        cmp.w   #MAX_ENTRIES,d0
        bhs.s   .no
        move.w  d0,d1
        lsr.w   #3,d1
        and.w   #7,d0
        lea     W_MARK(a3),a0
        btst    d0,(a0,d1.w)
        beq.s   .no
        cmp.w   d0,d0                           ; (Z set)
        bra.s   .out
.no:    moveq   #1,d0                           ; (Z clear)
.out:   movem.l (sp)+,d0-d1/a0
.done:  rts

; Entry D0 of window A3 marked (D1 = 1), or not (D1 = 0); set_mark marks it
set_mark:
        move.l  d1,-(sp)
        moveq   #1,d1
        bsr.s   put_mark
        move.l  (sp)+,d1
        rts
put_mark:
        movem.l d0/d2/a0,-(sp)
        tst.w   d0
        bmi.s   .done
        cmp.w   #MAX_ENTRIES,d0
        bhs.s   .done
        move.w  d0,d2
        lsr.w   #3,d2
        and.w   #7,d0
        lea     W_MARK(a3),a0
        bclr    d0,(a0,d2.w)
        tst.w   d1
        beq.s   .done
        bset    d0,(a0,d2.w)
.done:  movem.l (sp)+,d0/d2/a0
        rts

; Entries D0 to D1 (either first) of window A3 marked
mark_range:
        movem.l d0-d1,-(sp)
        cmp.w   d0,d1
        bge.s   .up
        exg     d0,d1
.up:    bsr.s   set_mark
        addq.w  #1,d0
        cmp.w   d1,d0
        ble.s   .up
        movem.l (sp)+,d0-d1
        rts

; Window A3's marks cleared: only W_SEL chosen
clear_marks:
        movem.l d0/a0,-(sp)
        lea     W_MARK(a3),a0
        moveq   #(MAX_ENTRIES/32)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        movem.l (sp)+,d0/a0
        rts

; → D0 = window A3's first marked entry, or −1 (N set)
first_mark:
        movem.l d1/a0,-(sp)
        lea     W_MARK(a3),a0
        moveq   #0,d0
.find:  cmp.w   W_COUNT(a3),d0
        bhs.s   .none
        move.w  d0,d1
        lsr.w   #3,d1
        btst    d0,(a0,d1.w)                    ; (btst on memory takes the bit number modulo 8)
        bne.s   .found
        addq.w  #1,d0
        bra.s   .find
.none:  moveq   #-1,d0
        bra.s   .done
.found: tst.w   d0
.done:  movem.l (sp)+,d1/a0
        rts

; Into the list A1: window A3's entry D0 alone, or (D0 −1, or D0 one of them) all those chosen
gather:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  a1,a2
        clr.w   (a2)
        move.w  d0,d6
        bmi.s   .all
        move.w  d6,d7
        bsr     is_chosen
        beq.s   .all
        bsr.s   .one
        bra.s   .done
.all:   moveq   #0,d7
.next:  cmp.w   W_COUNT(a3),d7
        bhs.s   .done
        bsr     is_chosen
        bne.s   .skip
        move.w  d7,d6
        bsr.s   .one
.skip:  addq.w  #1,d7
        bra.s   .next
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
.one:   move.w  (a2),d1                         ; entry D6 at the list's end, as entry_source makes it
        cmp.w   #FL_MAX,d1
        bhs.s   .full
        move.w  d6,d0
        bsr     entry_source                    ; → src_buf, name_buf, D3
        mulu.w  #FL_ITEM,d1
        lea     2(a2,d1.l),a1
        move.l  a1,-(sp)
        lea     src_buf,a0
        bsr     copy_str
        move.l  (sp),a1
        lea     FL_NAME(a1),a1
        lea     name_buf,a0
        bsr     copy_str
        move.l  (sp)+,a1
        move.w  d3,FL_DIR(a1)
        addq.w  #1,(a2)
.full:  rts

; The list A1's file D0 → src_buf, name_buf and D3 (1 a folder), as entry_source makes them
take:
        movem.l d0/a0-a2,-(sp)
        mulu.w  #FL_ITEM,d0
        lea     2(a1,d0.l),a2
        move.l  a2,a0
        lea     src_buf,a1
        bsr     copy_str
        lea     FL_NAME(a2),a0
        lea     name_buf,a1
        bsr     copy_str
        move.w  FL_DIR(a2),d3
        movem.l (sp)+,d0/a0-a2
        rts

; A click on D0 (what it hit) → Z set if it is the second of a double-click
clicked:
        movem.l d1,-(sp)
        move.l  frame,d1
        sub.l   click_time,d1
        cmp.l   click_target,d0
        bne.s   .first
        cmp.l   double_time,d1
        bhi.s   .first
        move.l  #-1,click_target                ; (a third click starts again)
        moveq   #0,d1
        bra.s   .done
.first: move.l  d0,click_target
        move.l  frame,click_time
        moveq   #1,d1
.done:  movem.l (sp)+,d1
        rts

; The button let go
release:
        movem.l d0-d1/a0/a3,-(sp)
        cmp.w   #DRAG_ICON,drag                 ; an icon let go: where it went
        bne.s   .noticon
        tst.w   dragging
        bne.s   .dropped
        move.w  drag_win,d0                     ; not dragged: the one pressed alone chosen
        bsr     win_ptr
        move.l  a0,a3
        bsr     first_mark
        bmi     .end
        bsr     clear_marks
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .end
.dropped:
        bsr     drop_icon
        bra     .end
.noticon:
        cmp.w   #DRAG_BACK,drag                 ; the back button let go on it: back
        bne.s   .notback
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_BPRESSED(a3)
        bsr     on_back
        tst.w   d0
        beq     .stay
        bsr     go_back
        bra     .end
.notback:
        cmp.w   #DRAG_FWD,drag                  ; the forward button: forward
        bne.s   .notfwd
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_FPRESSED(a3)
        bsr     on_fwd
        tst.w   d0
        beq     .stay
        bsr     go_fwd
        bra     .end
.notfwd:
        cmp.w   #DRAG_ZOOM,drag
        bne.s   .notzoom
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_ZPRESSED(a3)
        bsr     on_zoom
        tst.w   d0
        beq.s   .stay
        bsr     toggle_zoom
        bra     .end
.notzoom:
        cmp.w   #DRAG_MIN,drag                  ; the minimize button let go on it: into the Dock
        bne.s   .notmin
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_MPRESSED(a3)
        bsr     on_min
        tst.w   d0
        beq     .stay
        move.w  drag_win,d0
        bsr     minimize
        bra     .end
.notmin:
        cmp.w   #DRAG_DOCK,drag                 ; the Dock's icon let go on it: opened
        bne.s   .notdock
        bsr     dock_release
        bra     .end
.notdock:
        cmp.w   #DRAG_CLOSE,drag
        bne     .end
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        clr.w   W_PRESSED(a3)
        bsr     on_close
        tst.w   d0
        beq.s   .stay
        move.w  drag_win,d0
        bsr     ask_close
        bra.s   .end
.stay:  move.l  a3,a0
        bsr     render_window
        st      dirty
.end:   tst.w   drag                            ; (a window moved or sized: kept)
        beq.s   .nodrag
        st      cfg_dirty
.nodrag:
        clr.w   drag
        movem.l (sp)+,d0-d1/a0/a3
        rts

; The window at mouse_x, mouse_y → D0 (N clear), or −1 (N set)
window_at:
        movem.l d1-d3/a0-a1,-(sp)
        lea     zorder,a1
        move.w  zcount,d3
        subq.w  #1,d3
        bmi.s   .none
.win:   moveq   #0,d0
        move.b  (a1,d3.w),d0
        bsr     win_ptr
        move.w  mouse_x,d1
        sub.w   W_X(a0),d1
        bmi.s   .next
        cmp.w   W_W(a0),d1
        bge.s   .next
        move.w  mouse_y,d1
        sub.w   W_Y(a0),d1
        bmi.s   .next
        cmp.w   W_H(a0),d1
        bge.s   .next
        tst.l   d0
        bra.s   .done
.next:  dbf     d3,.win
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts

; The wheel turned D2 steps over the pointer's window: its contents scroll
wheel:  movem.l d0-d2/a0/a3,-(sp)
        bsr     window_at
        bmi     .done
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_MUSIC,W_KIND(a3)          ; the player: its list, three rows a step
        bne.s   .notplayer
        muls.w  #-3,d2
        add.w   pl_top,d2
        bsr     pl_rows
        neg.w   d0
        add.w   pl_count,d0                     ; (the last row at the bottom, at most)
        cmp.w   d0,d2
        ble.s   .most
        move.w  d0,d2
.most:  tst.w   d2
        bpl.s   .least
        moveq   #0,d2
.least: cmp.w   pl_top,d2
        beq     .done
        move.w  d2,pl_top
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .done
.notplayer:
        moveq   #-24,d0                         ; a folder: 24 pixels a step, a text three lines
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        beq.s   .step
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .done
        moveq   #-(3*LINE_H),d0
.step:  muls.w  d0,d2
        move.l  W_SCROLL(a3),d0
        ext.l   d2
        add.l   d2,W_SCROLL(a3)
        bsr     clamp_scroll
        cmp.l   W_SCROLL(a3),d0
        beq.s   .done
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d2/a0/a3
        rts

; ════════════════════════════════════════════════════════════════════════
; The keys
; ════════════════════════════════════════════════════════════════════════

; (their codes, KEY_…, are in nova68.i)

handle_keys:
        movem.l d0-d3/a0/a3,-(sp)
        tst.w   edit_win                        ; a name being edited: the keys are its
        bmi.s   .noname
        bsr     edit_keys
        bra     .done
.noname:
        tst.w   menu_open                       ; a text in front: the editor's
        bpl.s   .drain
        bsr     front
        bmi.s   .drain
        bsr     win_ptr
        cmp.w   #KIND_TEXT,W_KIND(a0)
        bne.s   .drain
        move.l  a0,a3
        bsr     editor_keys
        bra     .done
.drain: bsr     front_app                       ; an app in front: typed text is its
        bne.s   .nochars
        move.l  INP+INP_CHAR,d1
        beq.s   .next
        moveq   #EV_KEY,d0
        moveq   #0,d2
        bsr     app_event
        bsr     app_answer
        bra.s   .drain
.nochars:
        tst.l   INP+INP_CHAR                    ; otherwise not wanted
        bne.s   .nochars
.next:  move.l  INP+INP_KEY,d0
        beq     .done
        bpl.s   .next                           ; let go of
        and.l   #$FFFF,d0
        move.w  INP+INP_MODS,d1
        and.w   #INP_CTRL_KEY|INP_GUI,d1
        beq     .plain
        moveq   #ACT_DUPLICATE,d2               ; Cmd+D, Cmd+Shift+N, Cmd+Backspace (with Shift: empty it)
        cmp.w   #KEY_D,d0
        beq.s   .act
        moveq   #ACT_NEWFOLDER,d2
        cmp.w   #KEY_N,d0
        bne.s   .notn
        btst    #0,INP+INP_MODS+1               ; (Shift)
        bne.s   .act
        bra     .next
.notn:  cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notbs
        moveq   #ACT_TRASH,d2
        btst    #0,INP+INP_MODS+1
        beq.s   .act
        moveq   #ACT_EMPTY,d2
.act:   move.l  d2,d0
        bsr     do_action
        bra     .next
.notbs: cmp.w   #KEY_W,d0
        bne.s   .notw
        moveq   #ACT_CLOSE,d0
        bsr     do_action
        bra.s   .next
.notw:  cmp.w   #KEY_M,d0                       ; Cmd+M: into the Dock
        bne.s   .notm
        moveq   #ACT_MINIMIZE,d0
        bsr     do_action
        bra.s   .next
.notm:  cmp.w   #KEY_LBRACKET,d0                ; Cmd+[ back, Cmd+] forward
        bne.s   .notlb
        moveq   #ACT_BACK,d0
        bsr     do_action
        bra     .next
.notlb: cmp.w   #KEY_RBRACKET,d0
        bne.s   .notrb
        moveq   #ACT_FWD,d0
        bsr     do_action
        bra     .next
.notrb: moveq   #ACT_CUT,d2                     ; Cmd+X, C, V: the files' Cut, Copy and Paste
        cmp.w   #KEY_X,d0
        beq.s   .clip
        moveq   #ACT_COPY,d2
        cmp.w   #KEY_C,d0
        beq.s   .clip
        moveq   #ACT_PASTE,d2
        cmp.w   #KEY_V,d0
        beq.s   .clip
        moveq   #ACT_SELALL,d2
        cmp.w   #KEY_A,d0
        bne.s   .notclip
.clip:  move.l  d2,d0
        bsr     do_action
        bra     .next
.notclip:
        cmp.w   #KEY_O,d0
        bne     .next
        moveq   #ACT_OPEN,d0
        bsr     do_action
        bra     .next
.plain: bsr     front_app                       ; an app in front: keys without Cmd or Ctrl are its
        bne.s   .notappkey
        move.l  d0,d2
        moveq   #0,d1
        moveq   #EV_KEY,d0
        bsr     app_event
        bsr     app_answer
        bra     .next
.notappkey:
        bsr     alert_keys                      ; Empty Trash asking: Return empties, Esc does not
        beq     .next
        cmp.w   #KEY_F2,d0
        bne.s   .notf2
        moveq   #ACT_RENAME,d0
        bsr     do_action
        bra     .next
.notf2: cmp.w   #KEY_ESC,d0
        bne.s   .notesc
        tst.w   menu_open
        bmi     .next
        moveq   #-1,d0
        bsr     open_menu
        bra     .next
.notesc:
        cmp.w   #KEY_RETURN,d0
        beq.s   .open
        cmp.w   #KEY_ENTER,d0
        bne.s   .notret
.open:  moveq   #ACT_OPEN,d0
        bsr     do_action
        bra     .next
.notret:
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notback
        moveq   #ACT_UP,d0
        bsr     do_action
        bra     .next
.notback:
        moveq   #-1,d2                          ; the arrows: the choice moves
        cmp.w   #KEY_LEFT,d0
        beq.s   .arrow
        moveq   #1,d2
        cmp.w   #KEY_RIGHT,d0
        beq.s   .arrow
        cmp.w   #KEY_UP,d0
        beq.s   .rowup
        cmp.w   #KEY_DOWN,d0
        bne     .next
        moveq   #0,d2
        bra.s   .rows
.rowup: moveq   #-1,d2
.rows:  bsr     front
        bmi     .next
        bsr     win_ptr
        move.l  a0,a3
        move.w  W_COLS(a3),d3
        tst.w   d2
        beq.s   .down
        neg.w   d3
.down:  move.w  d3,d2
.arrow: bsr     front
        bmi     .next
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .next
        move.w  W_SEL(a3),d0
        bpl.s   .move
        moveq   #0,d0
        bra.s   .chosen
.move:  add.w   d2,d0
        bmi     .next
        cmp.w   W_COUNT(a3),d0
        bhs     .next
.chosen:
        bsr     clear_marks
        move.w  d0,W_SEL(a3)
        bsr     show_entry
        move.l  a3,a0
        bsr     render_window
        st      dirty
        bra     .next
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; Scrolls window A3 so that its chosen entry shows
show_entry:
        movem.l d0-d7,-(sp)
        move.w  W_SEL(a3),d7
        bmi.s   .done
        bsr     cell_place                      ; D1 = its top, now
        move.w  d1,d4
        bsr     content_box
        moveq   #CELL_H,d5
        tst.w   W_VIEW(a3)
        beq.s   .seen
        add.w   #LIST_HEAD,d1                   ; a list: below its header, a row high
        sub.w   #LIST_HEAD,d3
        moveq   #LIST_ROW,d5
.seen:  cmp.w   d1,d4
        bge.s   .below
        sub.w   d4,d1
        ext.l   d1
        sub.l   d1,W_SCROLL(a3)
        bra.s   .clamp
.below: add.w   d3,d1                           ; the box's bottom
        add.w   d5,d4
        sub.w   d1,d4
        ble.s   .done
        ext.l   d4
        add.l   d4,W_SCROLL(a3)
.clamp: bsr     clamp_scroll
.done:  movem.l (sp)+,d0-d7
        rts

; ════════════════════════════════════════════════════════════════════════
; What things do
; ════════════════════════════════════════════════════════════════════════

; Action D0 (ACT_…)
do_action:
        movem.l d0-d2/a0/a3,-(sp)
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
        cmp.w   #ACT_NEWBAS,d0                  ; a new source, in the folder in front
        blo.s   .notnewsrc
        cmp.w   #ACT_NEWASM,d0
        bhi.s   .notnewsrc
        bsr     new_source
        bra     .done
.notnewsrc:
        cmp.w   #ACT_ASSEMBLE,d0                ; the Source and Edit menus: the text in front
        blo.s   .notsource
        bsr     source_action
        bra     .done
.notsource:
        cmp.w   #ACT_ABOUT,d0
        bne.s   .notabout
        bsr     open_about
        bra     .done
.notabout:
        cmp.w   #ACT_LIST,d0
        bne.s   .notlist
        bsr     save_all                        ; the ROM's program list (the texts saved first)
        bsr     save_cfg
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
        move.w  d0,d2
        bsr     front
        bmi     .nowin
        bsr     win_ptr
        move.l  a0,a3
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
.notmk: cmp.w   #ACT_RENAME,d2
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
.done:  movem.l (sp)+,d0-d2/a0/a3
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
        movem.l d0-d1/a0-a2,-(sp)
        cmp.w   #I_APP,d0
        bne.s   .other
        move.l  a2,a0                           ; an app (.app): in a window; a program: run
        lea     ext_app,a1
        bsr     has_ext
        bne.s   .launch
        lea     path_buf,a0
        bsr     open_app
        bra     .done
.launch:
        lea     path_buf,a0
        bsr     launch
        bra     .done
.other: move.l  a2,a0                           ; Basic or assembler: built, if it has to be, and
        bsr     is_source                       ; run; with Cmd, Ctrl or Alt, shown as text
        bne.s   .notbas
        move.w  INP+INP_MODS,d1
        and.w   #INP_CTRL_KEY|INP_GUI|INP_ALT,d1
        bne     .text
        lea     path_buf,a0
        bsr     build_run
        bra     .done
.notbas:
        cmp.w   #I_PIC,d0                       ; a picture: PNG or .n68i
        bne.s   .notpic
        lea     ext_png,a1
        bsr     has_ext
        beq.s   .pic
        lea     ext_n68i,a1
        bsr     has_ext
        bne.s   .cannot
.pic:   lea     path_buf,a0
        bsr     open_picture
        bra.s   .done
.notpic:
        cmp.w   #I_MUSIC,d0                     ; a song: .n68s, or one the host makes one (a tracker
        bne.s   .text                           ; song, a MOD, an XM)
        lea     song_exts,a1
.songext:
        tst.b   (a1)
        beq.s   .cannot
        bsr     has_ext
        beq.s   .song
.nextext:
        tst.b   (a1)+
        bne.s   .nextext
        bra.s   .songext
.song:  lea     path_buf,a0
        bsr     open_music
        bra.s   .done
.text:  lea     path_buf,a0                     ; the rest as text
        bsr     open_text
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d1/a0-a2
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
.onway: move.l  a0,a1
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
        bsr     hist_push
        clr.l   W_SCROLL(a3)
        move.w  #-1,W_SEL(a3)
        move.l  a3,a0
        bsr     load_folder
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0-a1
        rts

; Starts the program A0 (a path from the drive's top): the windows kept, the busy pointer shown
launch: movem.l d0-d1/a0,-(sp)
        bsr     save_all                        ; (the texts' changes saved first)
        bsr     save_cfg
        move.w  #1,busy
        bsr     draw_pointer
        rom     ROM_WAITVBL
        movem.l (sp),d0-d1/a0
        rom     ROM_RUN                         ; returns only if it cannot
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
; is free. D1 = the host's command (HOST_RENAME or HOST_COPY, from src_buf; or HOST_MKDIR), D2 = how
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
.two:   move.l  a0,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  d1,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #ERR_EXISTS,d0
        bne.s   .done
        addq.w  #1,d7
        cmp.w   #100,d7
        blo     .try
.done:  movem.l (sp)+,d1-d7/a0-a2
        rts

; Every folder window read again, each keeping its choice by name; one whose folder is gone closes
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
; file A0, starts with A1 instead (paths from the drive's top)
move_paths:
        movem.l d0-d2/a0-a4,-(sp)
        move.l  a0,a2
        move.l  a1,a4
        lea     wins,a3
        moveq   #MAX_WIN-1,d2
.win:   tst.w   W_FLAGS(a3)
        beq.s   .next
        lea     W_PATH(a3),a0
        move.l  a2,a1
.cmp:   move.b  (a1)+,d0
        beq.s   .start
        cmp.b   (a0)+,d0
        beq.s   .cmp
        bra.s   .next
.start: cmp.b   #'/',-2(a1)                     ; a folder: anything in it
        beq.s   .moved
        tst.b   (a0)                            ; a file: only itself
        bne.s   .next
.moved: move.l  a0,d1                           ; the rest of its path
        lea     path_tmp,a1
        move.l  a4,a0
        bsr     copy_str
        move.l  d1,a0
        bsr     copy_str
        move.l  a1,d0
        sub.l   #path_tmp,d0
        cmp.l   #PATH_MAX-1,d0
        bhs.s   .next                           ; too long: left as it was
        lea     path_tmp,a0
        lea     W_PATH(a3),a1
        bsr     copy_str
.next:  lea     W_SIZE(a3),a3
        dbf     d2,.win
        movem.l (sp)+,d0-d2/a0-a4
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
        tst.l   d0
        bne.s   .cannot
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
        bra     .done
.paste: tst.w   fclip_has
        beq     .cannot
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
        bsr     beep                            ; (that one not: the others go on)
        bra     .each
.pasted:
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
        movem.l d0-d4/a0-a1,-(sp)
        bsr     is_trash
        beq.s   .cannot
        move.w  W_SEL(a3),d4
        bmi.s   .cannot
        move.w  d4,d0
        bsr     entry_source
        bsr     make_trash
        lea     dst_dir,a1
        lea     txt_trash_top,a0
        bsr     copy_str
        lea     name_buf,a0
        moveq   #HOST_RENAME,d1
        moveq   #1,d2
        bsr     try_names
        tst.l   d0
        bne.s   .cannot
        bsr     followed                        ; windows on it go with it into the Trash
        bsr     reload_folders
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
.done:  movem.l (sp)+,d0-d4/a0-a1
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
        tst.w   d2
        beq     .redraw
        tst.w   edit_len                        ; no name, or a hidden one: not taken
        beq     .bad
        cmp.b   #'.',edit_buf
        beq     .bad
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
        lea     edit_buf,a0                     ; chosen by its new name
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
        bmi.s   .text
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
        bra.s   .done
.text:  tst.w   menu_open                       ; a text in front: its cursor blinks
        bpl.s   .done
        bsr     front
        bmi.s   .done
        bsr     win_ptr
        cmp.w   #KIND_TEXT,W_KIND(a0)
        bne.s   .done
        move.l  frame,d0
        sub.l   edit_t0,d0
        lsr.l   #5,d0
        and.w   #1,d0
        cmp.w   edit_blink,d0
        beq.s   .done
        move.w  d0,edit_blink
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
.keys:  move.l  INP+INP_KEY,d0
        beq     .done
        bpl.s   .keys                           ; let go of
        and.l   #$FFFF,d0
        move.w  INP+INP_MODS,d1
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
        cmp.w   #KIND_MUSIC,W_KIND(a3)          ; the player: on its list (7)
        bne.s   .notplayer
        moveq   #7,d0
        bra.s   .done
.notplayer:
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
.desk:  bsr     desk_at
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
        bsr     icon_of
        mulu.w  #1024,d0
        add.l   #icons,d0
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
        bsr     render_desktop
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
        bsr     render_desktop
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
        cmp.w   #7,d4                           ; onto the player: on its list
        bne.s   .notplayer
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        move.w  drag_entry,d0
        cmp.w   W_COUNT(a3),d0
        bhs     .done
        bsr     entry_path                      ; → A0, D1 its icon
        move.w  d5,d0
        bsr     pl_drop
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
        moveq   #0,d7
.each:  cmp.w   drag_list,d7
        bhs     .done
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
        move.w  d6,d0
        bsr     entry_name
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
        bsr     beep
        bra     .each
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
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        cmp.w   #ALERT_BUILD,W_VIEW(a3)
        beq     .build
        cmp.w   #ALERT_SAVE,W_VIEW(a3)
        beq     .save
        lea     icons+(I_TRASHFULL*1024),a0
        moveq   #22,d0
        moveq   #TITLE_H+14,d1
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        lea     txt_ask1,a0
        moveq   #70,d0
        moveq   #TITLE_H+16,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        lea     txt_ask2,a0
        moveq   #70,d0
        moveq   #TITLE_H+32,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
.buttons:
        moveq   #0,d5                           ; Cancel, Show Line or Don't Save, plain
        bsr     alert_button
        moveq   #1,d5                           ; Empty Trash, OK or Save, on the accent
        bsr     alert_button
        cmp.w   #ALERT_SAVE,W_VIEW(a3)          ; and Cancel
        bne.s   .two
        moveq   #2,d5
        bsr     alert_button
.two:   movem.l (sp)+,d0-d7/a0-a2
        rts
.save:  move.w  save_win,d0                     ; the text's icon, and the question
        bsr     win_ptr
        lea     W_PATH(a0),a2
        move.l  a2,a0
        bsr     icon_of
        mulu.w  #1024,d0
        lea     icons,a0
        add.l   d0,a0
        moveq   #22,d0
        moveq   #TITLE_H+14,d1
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        move.l  a2,a0                           ; "Save the changes to name?"
.slast: move.b  (a0)+,d0
        beq.s   .snamed
        cmp.b   #'/',d0
        bne.s   .slast
        move.l  a0,a2
        bra.s   .slast
.snamed:
        lea     path_tmp,a1
        lea     txt_save_q,a0
        bsr     copy_str
        move.l  a2,a0
        bsr     copy_str
        move.b  #'?',(a1)+
        clr.b   (a1)
        lea     path_tmp,a0
        lea     line_buf,a1
        move.w  W_W(a3),d0
        sub.w   #70+16,d0
        moveq   #1,d3
        bsr     fit_text
        lea     line_buf,a0
        moveq   #70,d0
        moveq   #TITLE_H+16,d1
        moveq   #C_TEXT,d2
        bsr     draw_text
        lea     txt_save_q2,a0
        moveq   #70,d0
        moveq   #TITLE_H+32,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
        bra     .buttons
.build: lea     build_src,a0                    ; the source's icon
        bsr     icon_of
        mulu.w  #1024,d0
        lea     icons,a0
        add.l   d0,a0
        moveq   #22,d0
        moveq   #TITLE_H+14,d1
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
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
        bsr     fit_text
        lea     line_buf,a0
        moveq   #70,d0
        moveq   #TITLE_H+16,d1
        moveq   #C_TEXT,d2
        bsr     draw_text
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
        bsr     fit_text
        lea     line_buf,a0
        moveq   #70,d0
        move.w  d7,d1
        moveq   #C_TEXTDIM,d2
        bsr     draw_text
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
        cmp.w   #ALERT_SAVE,W_VIEW(a3)
        bne.s   .two
        moveq   #16,d0                          ; changes: Don't Save at the left,
        moveq   #100,d2
        tst.w   d5
        beq.s   .done
        move.w  W_W(a3),d0                      ; Save at the right, Cancel before it
        sub.w   #16+80,d0
        moveq   #80,d2
        cmp.w   #1,d5
        beq.s   .done
        sub.w   #10+80,d0
        bra.s   .done
.two:   moveq   #110,d4                         ; the right one's width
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

; Button D5 of the question drawn
alert_button:
        movem.l d0-d4/a0,-(sp)
        bsr     alert_place
        moveq   #C_BUTTONEDGE,d4
        bsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_BUTTON,d4
        cmp.w   #1,d5
        bne.s   .face
        moveq   #C_ACCENT,d4
.face:  bsr     fill_rect
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     round_corners_c
        lea     txt_cancel,a0
        cmp.w   #ALERT_SAVE,W_VIEW(a3)
        bne.s   .notsave
        cmp.w   #2,d5
        beq.s   .label
        lea     txt_dontsave,a0
        tst.w   d5
        beq.s   .label
        lea     txt_save,a0
        bra.s   .label
.notsave:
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
.label: move.w  d2,d4                           ; its name, centred
        move.w  d0,-(sp)
        moveq   #0,d3
        cmp.w   #1,d5
        bne.s   .plain
        moveq   #1,d3
.plain: bsr     text_width
        neg.w   d0
        add.w   d4,d0
        asr.w   #1,d0
        add.w   (sp)+,d0
        addq.w  #6,d1
        moveq   #C_TEXT,d2
        cmp.w   #1,d5
        bne.s   .col
        moveq   #C_WHITE,d2
.col:   bsr     draw_text
        movem.l (sp)+,d0-d4/a0
        rts

; A click at D0, D1 in the question (window A3): Cancel closes it, Empty Trash empties the Trash
alert_press:
        movem.l d0-d7,-(sp)
        move.w  d0,d6                           ; the click
        move.w  d1,d7
        moveq   #1,d5
        cmp.w   #ALERT_SAVE,W_VIEW(a3)          ; (three buttons)
        bne.s   .button
        moveq   #2,d5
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
        cmp.w   #ALERT_SAVE,d0
        beq.s   .save
        cmp.w   #ALERT_BUILD,d0
        beq.s   .build
        tst.w   d1
        beq.s   .done
        bsr     empty_trash
        bra.s   .done
.save:  cmp.w   #2,d1                           ; changes: Cancel, nothing
        beq.s   .done
        move.l  a3,-(sp)
        move.w  save_win,d0
        bsr     win_ptr
        move.l  a0,a3
        tst.w   d1                              ; Save: saved, then closed; Don't Save: closed
        beq.s   .unsaved
        bsr     save_text
        bne.s   .kept
.unsaved:
        move.w  save_win,d0
        bsr     close_window
.kept:  move.l  (sp)+,a3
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
        cmp.w   #ALERT_SAVE,W_VIEW(a3)          ; (changes: Esc cancels)
        bne.s   .notsave
        moveq   #2,d0
        bra.s   .answer
.notsave:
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

; ════════════════════════════════════════════════════════════════════════
; Basic programs (and sources) built and run
; ════════════════════════════════════════════════════════════════════════

; Entry D0 of window A3: its path from the drive's top into path_buf → A0 = path_buf, D1 = its icon
entry_path:
        movem.l d0/a1-a2,-(sp)
        bsr     entry_name
        move.l  a0,a2
        lea     path_buf,a1
        lea     W_PATH(a3),a0
        bsr     copy_str
        move.l  a2,a0
        bsr     copy_str
        move.l  a2,a0
        bsr     icon_of
        moveq   #0,d1
        move.w  d0,d1
        lea     path_buf,a0
        movem.l (sp)+,d0/a1-a2
        rts

; Z set if the name A0 is a source that can be built: .bas or .s
is_source:
        move.l  a1,-(sp)
        lea     ext_bas,a1
        bsr     has_ext
        beq.s   .done
        lea     ext_s,a1
        bsr     has_ext
.done:  move.l  (sp)+,a1
        rts

; The source A0 (.bas or .s, from the drive's top) built into the program beside it, if that is
; older, by the host (BUILD), and run; what went wrong in a window
build_run:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     build_source
        tst.l   d0
        bne.s   .done
        lea     build_src,a0                    ; its program: the same name, .n68
        lea     path_buf,a1
        bsr     copy_str
.dot:   cmp.b   #'.',-(a1)
        bne.s   .dot
        addq.l  #1,a1
        move.b  #'n',(a1)+
        move.b  #'6',(a1)+
        move.b  #'8',(a1)+
        clr.b   (a1)
        lea     app_path,a1                     ; an app ("NAPP" at its start): opened in a window
        move.b  #'/',(a1)+
        lea     path_buf,a0
        bsr     copy_str
        lea     app_path,a0
        lea     app_peek,a1
        moveq   #32,d1
        rom     ROM_LOAD
        cmp.l   #32,d0
        bne.s   .program
        cmp.l   #"NAPP",app_peek+28
        bne.s   .program
        lea     path_buf,a0
        bsr     open_app
        bra.s   .done
.program:
        lea     path_buf,a0
        bsr     launch
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The source A0 built into the program beside it, if that is older → D0 = 0 when it is, else an
; error: what went wrong is shown (ERR_BUILD: the errors, with Show Line), or beeped
build_source:
        movem.l d1/a0-a1,-(sp)
        lea     build_src,a1                    ; kept, for the errors' window
        bsr     copy_str
        move.w  #1,busy                         ; the busy pointer while it is built
        bsr     draw_pointer
        rom     ROM_WAITVBL
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     build_src,a0
        bsr     copy_str
        move.l  #file_buf,HOST+HOST_ARG0
        move.l  #build_msg,HOST+HOST_ARG1
        move.l  #HOST_BUILD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bra.s   .check
.wait:  rom     ROM_WAITVBL                     ; built as the frame goes on: asked again after it
        move.l  #HOST_BUILT,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
.check: cmp.l   #1,d0
        beq.s   .wait
        clr.w   busy
        bsr     draw_pointer
        tst.l   d0
        beq.s   .done
        cmp.l   #ERR_BUILD,d0
        bne.s   .cannot
        bsr     open_errors
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The source that could not be built, at its first error's line, lit
show_error:
        movem.l d0/a0/a3,-(sp)
        lea     build_src,a0
        bsr     open_text
        bsr     front
        bmi.s   .done
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .done
        move.l  build_msg,d0                    ; the line, from 0
        subq.l  #1,d0
        bmi.s   .done
        move.w  d0,W_SEL(a3)
        move.l  d0,W_CLINE(a3)                  ; the cursor on it
        clr.l   W_CCOL(a3)
        clr.w   W_GOAL(a3)
        move.l  frame,edit_t0
        clr.w   edit_blink
        subq.l  #4,d0                           ; a few lines above it show too
        bpl.s   .top
        moveq   #0,d0
.top:   mulu.w  #LINE_H,d0
        move.l  d0,W_SCROLL(a3)
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0/a3
        rts

; ════════════════════════════════════════════════════════════════════════
; The Control Panel: the desktop's colours and picture, the accent, the double-click, the screen
; ════════════════════════════════════════════════════════════════════════

; Every setting put into effect: at the start, after novaos.cfg
apply_settings:
        bsr     build_list                      ; the desktop's colours
        bsr     apply_accent
        bsr     apply_dclick
        bsr     apply_screen
        bsr     load_desk_pic
        rts

; The accent colour (9) and its light (10) from swatch number accent
apply_accent:
        movem.l d0-d4/a0,-(sp)
        move.w  accent,d0
        add.w   #C_SWATCH0,d0
        lsl.w   #2,d0
        lea     palette,a0
        move.l  (a0,d0.w),d0                    ; $AARRGGBB
        move.l  d0,VID+VID_PALETTE+(C_ACCENT*4)
        moveq   #0,d2                           ; its light: each part c + (255 − c) · 49 / 64
        moveq   #16,d3
.part:  move.l  d0,d1
        lsr.l   d3,d1
        and.l   #$FF,d1
        move.l  #255,d4
        sub.l   d1,d4
        mulu.w  #49,d4
        lsr.l   #6,d4
        add.l   d4,d1
        lsl.l   d3,d1
        or.l    d1,d2
        subq.w  #8,d3
        bpl.s   .part
        or.l    #$FF000000,d2
        move.l  d2,VID+VID_PALETTE+(C_ACCENTLIGHT*4)
        movem.l (sp)+,d0-d4/a0
        rts

; The frames between the clicks of a double-click, from dclick (slow, medium, fast)
apply_dclick:
        movem.l d0/a0,-(sp)
        move.w  dclick,d0
        lsl.w   #2,d0
        lea     dclick_frames(pc),a0
        move.l  (a0,d0.w),double_time
        movem.l (sp)+,d0/a0
        rts
dclick_frames:
        dc.l    40,28,18

; The picture tube and the monitor: NovaOS's wish to the host, kept by the programs it starts
; unless they wish otherwise (0 for both: as the user chose)
apply_screen:
        movem.l d0/a0-a1,-(sp)
        move.w  tube,d0
        bne.s   .notuser
        move.w  #CRT_USER,VID+VID_CRT
        bra.s   .frame
.notuser:
        cmp.w   #1,d0
        bne.s   .look
        move.w  #CRT_OFF,VID+VID_CRT
        bra.s   .frame
.look:  subq.w  #2,d0
        mulu.w  #12,d0
        lea     tubes(pc),a0
        add.l   d0,a0
        lea     VID+VID_CRT_SCAN,a1
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.w  #CRT_ON,VID+VID_CRT
.frame: move.w  monitor,VID+VID_FRAME
        movem.l (sp)+,d0/a0-a1
        rts

; The host's looks, as percent: scanlines, curve, mask, vignette, brightness, softness
tubes:  dc.w    55,50,50,50,122,100             ; Standard
        dc.w    25,15,20,25,108,60              ; Subtle
        dc.w    75,30,70,40,135,70              ; Arcade monitor
        dc.w    60,90,60,90,128,100             ; Old TV
        dc.w    45,0,0,0,112,0                  ; Sharp and flat
tube_names:
        dc.l    txt_s_default,txt_s_off,txt_s_standard,txt_s_subtle,txt_s_arcade,txt_s_oldtv,txt_s_sharp
monitor_names:
        dc.l    txt_s_default,txt_s_none,txt_s_c64,txt_s_atari,txt_s_tv,txt_s_vga
dclick_names:
        dc.l    txt_s_slow,txt_s_medium,txt_s_fast
dock_names:
        dc.l    txt_s_always,txt_s_autohide
screen_names:
        dc.l    txt_s_640,txt_s_1280,txt_s_480
screen_modes:
        dc.w    1,3,5                           ; the video chip's modes for them

; Segments, one chosen: D0, D1 their left top, D2 each one's width, D3 how many, D4 the one
; chosen, A0 their names (a table)
draw_segments:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  a0,a1
        move.w  d2,seg_w
        move.w  d3,seg_n
        move.w  d4,seg_c
        mulu.w  d3,d2                           ; all of them: a button
        moveq   #22,d3
        moveq   #C_BUTTON,d4
        bsr     button_box
        move.w  d0,d7                           ; the left
        moveq   #0,d6
.seg:   move.w  d6,d0
        mulu.w  seg_w,d0
        add.w   d7,d0                           ; this one's
        moveq   #C_TEXT,d5
        cmp.w   seg_c,d6
        bne.s   .plain
        move.w  seg_w,d2                        ; chosen: on the accent
        moveq   #22,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        moveq   #C_WHITE,d5
        bra.s   .name
.plain: tst.w   d6                              ; a line before it
        beq.s   .name
        moveq   #1,d2
        moveq   #22,d3
        moveq   #C_BUTTONEDGE,d4
        bsr     fill_rect
.name:  move.w  d6,d2
        lsl.w   #2,d2
        move.l  (a1,d2.w),a0
        move.w  seg_w,d2
        addq.w  #6,d1
        moveq   #0,d3
        bsr     centre_text
        subq.w  #6,d1
        addq.w  #1,d6
        cmp.w   seg_n,d6
        blo.s   .seg
        move.w  d7,d0                           ; the row's ends rounded, as one button
        move.w  seg_w,d2
        mulu.w  seg_n,d2
        moveq   #22,d3
        moveq   #C_WHITE,d4
        bsr     round_corners_c
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The screen's size from novaos.cfg, before anything is made for it
early_screen:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   screen
        lea     txt_cfg,a0
        lea     cfg_buf,a1
        move.l  #CFG_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #18,d0
        blt.s   .done
        cmp.l   #"NOS5",cfg_buf
        beq.s   .sized
        cmp.l   #"NOS6",cfg_buf
        beq.s   .sized
        cmp.l   #"NOS7",cfg_buf
        bne.s   .done
.sized: move.w  cfg_buf+16,d0
        cmp.w   #SCREENS,d0
        bhs.s   .done
        move.w  d0,screen
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; NovaOS again from its start, in the screen's new size: its windows kept (novaos.cfg), and all
; that is made for the screen made again
restart:
        bsr     anim_end
        bsr     save_all
        bsr     save_cfg
        bsr     stop_song
        move.l  start_sp,sp
        clr.l   entry_kind
        lea     wins,a0
        moveq   #MAX_WIN-1,d0
.gone:  clr.w   W_FLAGS(a0)
        lea     W_SIZE(a0),a0
        dbf     d0,.gone
        clr.w   zcount
        clr.w   mini_count
        clr.w   dock_lit
        clr.w   drag
        clr.w   dragging
        clr.w   desk_sel
        clr.w   desk_hover
        clr.w   panel_lit
        clr.w   busy
        clr.l   edit_pending
        move.w  #-1,prompt_win
        move.l  #3,entry_kind                   ; (NovaOS again: the windows as they were)
        bra     again

; The desktop's picture (desk_pic) read into desk_pic_buf → desk_has, desk_pw, desk_ph; one that
; cannot be read is forgotten
load_desk_pic:
        movem.l d0-d1/a0-a1,-(sp)
        clr.w   desk_has
        tst.b   desk_pic
        beq.s   .done
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     desk_pic,a0
        bsr     copy_str
        lea     file_buf,a0
        move.l  png_file,a1
        move.l  #PIC_FILE_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .fail
        move.l  png_file,a0
        move.l  desk_pic_buf,a1
        cmp.l   #$89504E47,(a0)                 ; \x89 P N G
        bne.s   .n68i
        bsr     png_decode
        bra.s   .decoded
.n68i:  cmp.l   #"N68I",(a0)
        bne.s   .fail
        bsr     n68i_decode
.decoded:
        tst.l   d0
        bmi.s   .fail
        move.w  d0,desk_ph
        swap    d0
        move.w  d0,desk_pw
        move.w  #1,desk_has
        bsr     cover_size
        bra.s   .done
.fail:  clr.b   desk_pic
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; desk_pw × desk_ph → cov_w × cov_h (as large as covers the screen, its shape kept), cov_x, cov_y
; (how much of it is cut off at the left and the top); a small picture is tiled instead (desk_tiled)
cover_size:
        movem.l d0-d1,-(sp)
        clr.w   desk_tiled
        move.w  scr_w,d0
        lsr.w   #1,d0
        cmp.w   desk_pw,d0
        blo.s   .cover
        move.w  scr_h,d0
        lsr.w   #1,d0
        cmp.w   desk_ph,d0
        blo.s   .cover
        move.w  #1,desk_tiled
        bra.s   .done
.cover: moveq   #0,d0
        move.w  desk_pw,d0
        mulu.w  scr_h,d0
        moveq   #0,d1
        move.w  desk_ph,d1
        mulu.w  scr_w,d1
        cmp.l   d1,d0
        bls.s   .bywidth
        move.w  scr_h,cov_h                     ; wider than the screen: as high as it
        divu.w  desk_ph,d0
        move.w  d0,cov_w
        bra.s   .cut
.bywidth:
        move.w  scr_w,cov_w                     ; as wide as it
        divu.w  desk_pw,d1
        move.w  d1,cov_h
.cut:   move.w  cov_w,d0
        sub.w   scr_w,d0
        asr.w   #1,d0
        move.w  d0,cov_x
        move.w  cov_h,d0
        sub.w   scr_h,d0
        asr.w   #1,d0
        move.w  d0,cov_y
.done:  movem.l (sp)+,d0-d1
        rts

; The desktop's picture in D0, D1, D2 × D3 on the canvas, as it is on the whole screen (tiled, or
; covering it): its see-through pixels leave what is there
draw_desk_pic:
        movem.l d0-d7/a0-a2,-(sp)
        tst.w   desk_has
        beq     .done
        move.l  cv_buf,a1
        moveq   #0,d4
        move.w  d1,d4
        mulu.w  cv_stride,d4
        add.l   d4,a1
        ext.l   d0
        add.l   d0,a1                           ; its top left
        moveq   #0,d4
        move.w  desk_pw,d4
        moveq   #0,d5
        move.w  desk_ph,d5
        lea     pic_cols,a0                     ; each column's column of the picture
        moveq   #0,d6
.col:   move.l  d6,d7                           ; where on the screen
        mulu.w  scr_w,d7
        divu.w  d2,d7
        and.l   #$FFFF,d7
        tst.w   desk_tiled
        beq.s   .ccover
        divu.w  d4,d7
        swap    d7
        bra.s   .cput
.ccover:
        add.w   cov_x,d7
        mulu.w  d4,d7
        divu.w  cov_w,d7
.cput:  move.w  d7,(a0)+
        addq.w  #1,d6
        cmp.w   d2,d6
        blo.s   .col
        moveq   #0,d6                           ; the rows
.row:   move.l  d6,d7
        mulu.w  scr_h,d7
        divu.w  d3,d7
        and.l   #$FFFF,d7
        tst.w   desk_tiled
        beq.s   .rcover
        divu.w  d5,d7
        swap    d7
        and.l   #$FFFF,d7
        bra.s   .rput
.rcover:
        add.w   cov_y,d7
        mulu.w  d5,d7
        divu.w  cov_h,d7
        and.l   #$FFFF,d7
.rput:  mulu.l  d4,d7
        move.l  desk_pic_buf,a2
        add.l   d7,a2                           ; its row of the picture
        lea     pic_cols,a0
        moveq   #0,d7
.px:    move.w  (a0)+,d0
        move.b  (a2,d0.w),d0
        beq.s   .clear
        move.b  d0,(a1,d7.w)
.clear: addq.w  #1,d7
        cmp.w   d2,d7
        blo.s   .px
        add.w   cv_stride,a1
        addq.w  #1,d6
        cmp.w   d3,d6
        blo.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Theme D4's gradient in D0, D1, D2 × D3 on the canvas, dithered in the colour cube
draw_gradient:
        movem.l d0-d7/a0-a6,-(sp)
        lea     themes,a4
        mulu.w  #6,d4
        add.l   d4,a4
        move.l  cv_buf,a0
        moveq   #0,d4
        move.w  d1,d4
        mulu.w  cv_stride,d4
        add.l   d4,a0
        ext.l   d0
        add.l   d0,a0                           ; the top left
        lea     dither,a2
        lea     4096(a2),a5
        lea     8192(a2),a6
        lea     grad4,a3
        moveq   #0,d7
.row:   moveq   #0,d0                           ; how far down, 0–255
        move.w  d7,d0
        lsl.l   #8,d0
        divu.w  d3,d0
        moveq   #0,d4                           ; its red, green and blue
        move.b  (a4),d4
        moveq   #0,d1
        move.b  3(a4),d1
        sub.w   d4,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d4
        moveq   #0,d5
        move.b  1(a4),d5
        moveq   #0,d1
        move.b  4(a4),d1
        sub.w   d5,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d5
        moveq   #0,d6
        move.b  2(a4),d6
        moveq   #0,d1
        move.b  5(a4),d1
        sub.w   d6,d1
        muls.w  d0,d1
        asr.l   #8,d1
        add.w   d1,d6
        lea     4(a3),a1                        ; the row's four colours, one for each column of the
        moveq   #3,d1                           ; Bayer matrix
.four:  move.w  d7,d0
        and.w   #3,d0
        lsl.w   #2,d0
        or.w    d1,d0
        lsl.w   #8,d0
        move.w  d1,-(sp)
        move.w  d0,d1
        add.w   d4,d1
        move.b  (a2,d1.w),-(a1)
        move.w  d0,d1
        add.w   d5,d1
        move.b  (a5,d1.w),d1
        add.b   d1,(a1)
        add.w   d6,d0
        move.b  (a6,d0.w),d1
        add.b   d1,(a1)
        move.w  (sp)+,d1
        dbf     d1,.four
        move.l  a0,a1
        moveq   #0,d0
.col:   move.w  d0,d1
        and.w   #3,d1
        move.b  (a3,d1.w),(a1)+
        addq.w  #1,d0
        cmp.w   d2,d0
        blo.s   .col
        add.w   cv_stride,a0
        addq.w  #1,d7
        cmp.w   d3,d7
        blo     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The desktop's colours: each theme's top and bottom, red, green, blue
themes: dc.b    30,48,110,122,70,150            ; twilight
        dc.b    12,58,112,36,148,168            ; ocean
        dc.b    18,56,38,96,140,78              ; forest
        dc.b    70,36,96,232,118,84             ; sunset
        dc.b    34,36,44,112,116,128            ; graphite
        dc.b    6,8,22,44,34,86                 ; midnight
        even

; The picture A0 (a path from the drive's top, PNG or .n68i) on the desktop, kept
set_desk_pic:
        movem.l d0/a0-a1,-(sp)
        lea     ext_png,a1
        bsr     has_ext
        beq.s   .pic
        lea     ext_n68i,a1
        bsr     has_ext
        bne.s   .cannot
.pic:   lea     desk_pic,a1
        moveq   #PATH_MAX-2,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        move.w  #1,busy                         ; the busy pointer while it is read
        bsr     draw_pointer
        rom     ROM_WAITVBL
        bsr     load_desk_pic
        clr.w   busy
        bsr     draw_pointer
        tst.w   desk_has
        beq.s   .cannot
        bsr     render_desktop
        bsr     render_panels
        bsr     save_cfg
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The Control Panel's window drawn again, if it is open
render_panels:
        movem.l d0/a0,-(sp)
        lea     wins,a0
        moveq   #MAX_WIN-1,d0
.win:   tst.w   W_FLAGS(a0)
        beq.s   .next
        cmp.w   #KIND_PANEL,W_KIND(a0)
        bne.s   .next
        bsr     render_window
        st      dirty
.next:  lea     W_SIZE(a0),a0
        dbf     d0,.win
        movem.l (sp)+,d0/a0
        rts

; Opens the Control Panel, or brings it forward
open_panel:
        movem.l d0-d1/a0-a1,-(sp)
        lea     wins,a1
        moveq   #0,d0
.find:  tst.w   W_FLAGS(a1)
        beq.s   .next
        cmp.w   #KIND_PANEL,W_KIND(a1)
        bne.s   .next
        bsr     to_front
        bra.s   .done
.next:  lea     W_SIZE(a1),a1
        addq.w  #1,d0
        cmp.w   #MAX_WIN,d0
        blo.s   .find
        bsr     free_window
        bmi.s   .done
        bsr     win_ptr
        move.w  #1,W_FLAGS(a0)
        move.w  #KIND_PANEL,W_KIND(a0)
        clr.b   W_PATH(a0)
        move.w  #PANEL_W,W_W(a0)
        move.w  #PANEL_H,W_H(a0)
        move.w  scr_w,d1
        sub.w   #PANEL_W,d1
        asr.w   #1,d1
        move.w  d1,W_X(a0)
        move.l  d0,-(sp)                        ; in the middle of the room for windows
        bsr     usable_bottom
        move.w  d0,d1
        move.l  (sp)+,d0
        sub.w   #MENU_H+PANEL_H,d1
        asr.w   #1,d1
        bpl.s   .top
        moveq   #0,d1
.top:   add.w   #MENU_H,d1
        move.w  d1,W_Y(a0)
        clr.w   W_PRESSED(a0)
        clr.w   W_ZPRESSED(a0)
        clr.w   W_BPRESSED(a0)
        clr.w   W_ZOOMED(a0)
        clr.w   W_COUNT(a0)
        bsr     push_front
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A button's box: D0, D1, D2 × D3, its edge and face D4, the window's white at its corners
button_box:
        movem.l d0-d4,-(sp)
        move.l  d4,-(sp)
        moveq   #C_BUTTONEDGE,d4
        bsr     fill_rect
        move.l  (sp)+,d4
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        bsr     fill_rect
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     round_corners_c
        movem.l (sp)+,d0-d4
        rts

; The text A0 centred in D0 … D0 + D2 at D1, in colour D5 (D3: bold)
centre_text:
        movem.l d0-d5,-(sp)
        move.w  d0,d4
        bsr     text_width
        neg.w   d0
        add.w   d2,d0
        asr.w   #1,d0
        add.w   d4,d0
        move.w  d5,d2
        bsr     draw_text
        movem.l (sp)+,d0-d5
        rts

; A stepper: the name A0 between < and >, at D0, D1 (STEP_W × 22)
draw_stepper:
        movem.l d0-d5/a0,-(sp)
        move.w  #STEP_W,d2
        moveq   #22,d3
        moveq   #C_BUTTON,d4
        bsr     button_box
        movem.w d0-d1,-(sp)
        add.w   #22,d0                          ; its two lines
        moveq   #1,d2
        moveq   #C_BUTTONEDGE,d4
        bsr     fill_rect
        add.w   #STEP_W-44,d0
        bsr     fill_rect
        movem.w (sp),d0-d1
        addq.w  #6,d1
        moveq   #C_TEXT,d5
        moveq   #0,d3
        add.w   #22,d0
        move.w  #STEP_W-44,d2
        bsr     centre_text                     ; its name
        movem.w (sp)+,d0-d1
        addq.w  #6,d1
        lea     txt_left,a0
        moveq   #22,d2
        bsr     centre_text
        add.w   #STEP_W-22,d0
        lea     txt_right,a0
        bsr     centre_text
        movem.l (sp)+,d0-d5/a0
        rts

; The Control Panel drawn
render_panel:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d0
        moveq   #TITLE_H,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        ; the desktop: its themes
        lea     txt_p_desktop,a0
        moveq   #20,d0
        moveq   #PANEL_TOP,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        moveq   #0,d7
.theme: move.w  d7,d0
        mulu.w  #64,d0
        add.w   #20,d0
        moveq   #SWATCH_Y,d1
        cmp.w   theme,d7                        ; the one chosen: in a frame
        bne.s   .unchosen
        movem.w d0-d1,-(sp)
        subq.w  #3,d0
        subq.w  #3,d1
        moveq   #56+6,d2
        moveq   #30+6,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
        addq.w  #2,d0
        addq.w  #2,d1
        subq.w  #4,d2
        subq.w  #4,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
.unchosen:
        moveq   #56,d2
        moveq   #30,d3
        move.w  d7,d4
        bsr     draw_gradient
        addq.w  #1,d7
        cmp.w   #THEMES,d7
        blo.s   .theme
        ; its picture: the desktop in small, where a picture is dropped
        lea     txt_p_picture,a0
        moveq   #20,d0
        moveq   #WELL_Y+24,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
        moveq   #WELL_X-1,d0
        moveq   #WELL_Y-1,d1
        moveq   #WELL_W+2,d2
        moveq   #WELL_H+2,d3
        moveq   #C_BORDER,d4
        tst.w   panel_lit
        beq.s   .well
        moveq   #WELL_X-2,d0
        moveq   #WELL_Y-2,d1
        moveq   #WELL_W+4,d2
        moveq   #WELL_H+4,d3
        moveq   #C_ACCENT,d4
.well:  bsr     fill_rect
        moveq   #WELL_X,d0
        moveq   #WELL_Y,d1
        moveq   #WELL_W,d2
        moveq   #WELL_H,d3
        move.w  theme,d4
        bsr     draw_gradient
        bsr     draw_desk_pic
        tst.w   desk_has
        bne.s   .named
        lea     txt_p_drag,a0                   ; none: how to give it one
        move.w  #WELL_X+WELL_W+16,d0
        moveq   #WELL_Y+12,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
        lea     txt_p_drag2,a0
        move.w  #WELL_X+WELL_W+16,d0
        moveq   #WELL_Y+26,d1
        bsr     draw_text
        bra.s   .accent
.named: lea     desk_pic,a0                     ; its name, and None
        move.l  a0,a2
.last:  move.b  (a0)+,d0
        beq.s   .lastend
        cmp.b   #'/',d0
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.lastend:
        move.l  a2,a0
        lea     line_buf,a1
        move.w  #PANEL_W-WELL_X-WELL_W-32,d0
        moveq   #0,d3
        bsr     fit_text
        lea     line_buf,a0
        move.w  #WELL_X+WELL_W+16,d0
        moveq   #WELL_Y+8,d1
        moveq   #C_TEXT,d2
        bsr     draw_text
        move.w  #WELL_X+WELL_W+16,d0
        moveq   #NONE_Y,d1
        moveq   #70,d2
        moveq   #22,d3
        moveq   #C_BUTTON,d4
        bsr     button_box
        addq.w  #6,d1
        lea     txt_s_none,a0
        moveq   #C_TEXT,d5
        moveq   #0,d3
        bsr     centre_text
        ; the accent colour
.accent:
        lea     txt_p_accent,a0
        moveq   #20,d0
        move.w  #ROW2_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        moveq   #0,d7
.swatch:
        move.w  d7,d0
        mulu.w  #24,d0
        add.w   #20,d0
        move.w  #ROW2_Y+18,d1
        cmp.w   accent,d7
        bne.s   .plain
        movem.w d0-d1,-(sp)
        subq.w  #3,d0
        subq.w  #3,d1
        moveq   #24,d2
        moveq   #24,d3
        moveq   #C_TEXTDIM,d4
        bsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
.plain: moveq   #18,d2
        moveq   #18,d3
        move.w  d7,d4
        add.w   #C_SWATCH0,d4
        bsr     fill_rect
        moveq   #C_WHITE,d4
        bsr     round_corners_c
        addq.w  #1,d7
        cmp.w   #8,d7
        blo.s   .swatch
        ; the double-click: slow, medium, fast
        lea     txt_p_dclick,a0
        move.w  #RIGHT_X,d0
        move.w  #ROW2_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        move.w  #RIGHT_X,d0
        move.w  #ROW2_Y+16,d1
        moveq   #SEG_W,d2
        moveq   #3,d3
        move.w  dclick,d4
        lea     dclick_names(pc),a0
        bsr     draw_segments
        lea     txt_p_screen,a0                 ; the screen's size
        moveq   #20,d0
        move.w  #ROW4_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        moveq   #20,d0
        move.w  #ROW4_Y+16,d1
        moveq   #SCREEN_SEG,d2
        moveq   #SCREENS,d3
        move.w  screen,d4
        lea     screen_names(pc),a0
        bsr     draw_segments
        lea     txt_p_dock,a0                   ; the Dock: always there, or hiding
        move.w  #DOCK_SEG_X,d0
        move.w  #ROW4_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        move.w  #DOCK_SEG_X,d0
        move.w  #ROW4_Y+16,d1
        moveq   #DOCK_SEG,d2
        moveq   #2,d3
        move.w  dock_hide,d4
        lea     dock_names(pc),a0
        bsr     draw_segments
        ; the picture tube and the monitor
        lea     txt_p_tube,a0
        moveq   #20,d0
        move.w  #ROW3_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        move.w  tube,d0
        lsl.w   #2,d0
        lea     tube_names(pc),a0
        move.l  (a0,d0.w),a0
        moveq   #20,d0
        move.w  #ROW3_Y+16,d1
        bsr     draw_stepper
        lea     txt_p_monitor,a0
        move.w  #RIGHT_X,d0
        move.w  #ROW3_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        move.w  monitor,d0
        lsl.w   #2,d0
        lea     monitor_names(pc),a0
        move.l  (a0,d0.w),a0
        move.w  #RIGHT_X,d0
        move.w  #ROW3_Y+16,d1
        bsr     draw_stepper
        movem.l (sp)+,d0-d7/a0-a2
        rts

; Z set if the pointer is on the Control Panel's (A3) picture well
on_well:
        movem.l d0,-(sp)
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        sub.w   #WELL_X,d0
        bmi.s   .no
        cmp.w   #WELL_W,d0
        bge.s   .no
        move.w  mouse_y,d0
        sub.w   W_Y(a3),d0
        sub.w   #WELL_Y,d0
        bmi.s   .no
        cmp.w   #WELL_H,d0
        bge.s   .no
        cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0
        rts

; Z set if D0, D1 is in the box D2, D3, D4 × D5
in_box:
        movem.l d0-d1,-(sp)
        sub.w   d2,d0
        bmi.s   .no
        cmp.w   d4,d0
        bge.s   .no
        sub.w   d3,d1
        bmi.s   .no
        cmp.w   d5,d1
        bge.s   .no
        cmp.w   d0,d0
        bra.s   .out
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d1
        rts

; A click at D0, D1 in the Control Panel (A3): a setting changed, put into effect and kept
panel_press:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7                           ; a theme?
.theme: move.w  d7,d2
        mulu.w  #64,d2
        add.w   #20,d2
        moveq   #SWATCH_Y,d3
        moveq   #56,d4
        moveq   #30,d5
        bsr     in_box
        bne.s   .nottheme
        move.w  d7,theme
        bsr     build_list
        bra     .changed
.nottheme:
        addq.w  #1,d7
        cmp.w   #THEMES,d7
        blo.s   .theme
        tst.w   desk_has                        ; None: no picture
        beq.s   .notnone
        move.w  #WELL_X+WELL_W+16,d2
        moveq   #NONE_Y,d3
        moveq   #70,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notnone
        clr.w   desk_has
        clr.b   desk_pic
        bsr     render_desktop
        bra     .changed
.notnone:
        moveq   #0,d7                           ; an accent?
.accent:
        move.w  d7,d2
        mulu.w  #24,d2
        add.w   #20,d2
        move.w  #ROW2_Y+18,d3
        moveq   #18,d4
        moveq   #18,d5
        bsr     in_box
        bne.s   .notaccent
        move.w  d7,accent
        bsr     apply_accent
        bra     .changed
.notaccent:
        addq.w  #1,d7
        cmp.w   #8,d7
        blo.s   .accent
        move.w  #RIGHT_X,d2                     ; the double-click?
        move.w  #ROW2_Y+16,d3
        move.w  #3*SEG_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notdclick
        sub.w   #RIGHT_X,d0
        ext.l   d0
        divu.w  #SEG_W,d0
        move.w  d0,dclick
        bsr     apply_dclick
        bra     .changed
.notdclick:
        moveq   #20,d2                          ; the picture tube?
        move.w  #ROW3_Y+16,d3
        move.w  #STEP_W,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .nottube
        move.w  d0,d6                           ; on its name: the list
        sub.w   d2,d6
        cmp.w   #22,d6
        blo.s   .tubestep
        cmp.w   #STEP_W-22,d6
        bhs.s   .tubestep
        lea     tube_names(pc),a0
        moveq   #TUBES,d5
        moveq   #ACT_TUBE0,d6
        bsr     open_dropdown
        bra     .done
.tubestep:
        move.w  tube,d6
        moveq   #TUBES,d5
        moveq   #20,d2
        bsr     step_it
        move.w  d6,tube
        bsr     apply_screen
        bra     .changed
.nottube:
        move.w  #RIGHT_X,d2                     ; the monitor?
        move.w  #ROW3_Y+16,d3
        move.w  #STEP_W,d4
        moveq   #22,d5
        bsr     in_box
        bne     .notmonitor
        move.w  d0,d6                           ; on its name: the list
        sub.w   d2,d6
        cmp.w   #22,d6
        blo.s   .monstep
        cmp.w   #STEP_W-22,d6
        bhs.s   .monstep
        lea     monitor_names(pc),a0
        moveq   #MONITORS,d5
        moveq   #ACT_MON0,d6
        bsr     open_dropdown
        bra     .done
.monstep:
        move.w  monitor,d6
        moveq   #MONITORS,d5
        move.w  #RIGHT_X,d2
        bsr     step_it
        move.w  d6,monitor
        bsr     apply_screen
        bra.s   .changed
.notmonitor:
        moveq   #20,d2                          ; the screen's size: NovaOS again, in it
        move.w  #ROW4_Y+16,d3
        move.w  #SCREENS*SCREEN_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .notscreen
        sub.w   #20,d0
        ext.l   d0
        divu.w  #SCREEN_SEG,d0
        cmp.w   screen,d0
        beq.s   .done
        move.w  d0,screen
        bra     restart
.notscreen:
        move.w  #DOCK_SEG_X,d2                  ; the Dock: always there, or hiding
        move.w  #ROW4_Y+16,d3
        move.w  #2*DOCK_SEG,d4
        moveq   #22,d5
        bsr     in_box
        bne.s   .done
        sub.w   #DOCK_SEG_X,d0
        ext.l   d0
        divu.w  #DOCK_SEG,d0
        move.w  d0,dock_hide
.changed:
        bsr     save_cfg
        move.l  a3,a0
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0-d7/a0
        rts

; A list of choices under the box at D2, D3 of window A3 (STEP_W wide): D5 of them, named in the
; table A0, their actions from D6 on, the one chosen checked. A menu: let go on a choice, or click it
open_dropdown:
        movem.l d0/d5-d6/a0-a1,-(sp)
        lea     drop_items,a1
        subq.w  #1,d5
.item:  move.w  d6,(a1)+
        move.l  (a0)+,(a1)+
        addq.w  #1,d6
        dbf     d5,.item
        move.w  #-1,(a1)
        move.l  #drop_items,ctx_items
        move.w  W_X(a3),d0                      ; under the box, as wide; above it if no room
        add.w   d2,d0
        move.w  d0,ctx_at_x
        move.w  W_Y(a3),d0
        add.w   d3,d0
        add.w   #22,d0
        move.w  d0,ctx_at_y
        move.w  #22,ctx_flip
        move.w  #STEP_W,ctx_minw
        move.w  #1,ctx_held                     ; (the button down: let go on a choice)
        moveq   #MENUS,d0
        bsr     open_menu
        movem.l (sp)+,d0/d5-d6/a0-a1
        rts

; The Control Panel's list chose D0: a picture tube or a monitor, put into effect and kept
panel_choice:
        movem.l d0,-(sp)
        sub.w   #ACT_TUBE0,d0
        cmp.w   #TUBES,d0
        bhs.s   .monitor
        move.w  d0,tube
        bra.s   .set
.monitor:
        sub.w   #TUBES,d0
        move.w  d0,monitor
.set:   bsr     apply_screen
        bsr     save_cfg
        bsr     render_panels
        st      dirty
        movem.l (sp)+,d0
        rts

; D6, one of D5, one on (a click on the stepper at D2's right half) or back (its left), round
step_it:
        add.w   #STEP_W/2,d2
        cmp.w   d2,d0
        blt.s   .back
        addq.w  #1,d6
        cmp.w   d5,d6
        blo.s   .done
        moveq   #0,d6
        bra.s   .done
.back:  subq.w  #1,d6
        bpl.s   .done
        move.w  d5,d6
        subq.w  #1,d6
.done:  rts

; ════════════════════════════════════════════════════════════════════════
; The editor: every text window's text is typed in, saved, built and run, with Devpac's keys
; ════════════════════════════════════════════════════════════════════════

; Window A3's lines found again: where each starts (after every LF a line, an empty one at the end
; after a last LF), whether they end with CR LF, and whether there are too many to edit
scan_lines:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  W_TEXT(a3),a0
        move.l  a0,a2
        move.l  a0,d0
        add.l   W_TEXTLEN(a3),d0                ; the end
        move.l  W_LINES(a3),a1
        clr.l   (a1)+
        moveq   #1,d2
        clr.w   W_CRLF(a3)
.scan:  cmp.l   a0,d0
        bls.s   .counted
        cmp.b   #10,(a0)+
        bne.s   .scan
        cmp.w   #LINES_MAX,d2
        bhs.s   .toomany
        move.l  a0,d1
        sub.l   a2,d1
        move.l  d1,(a1)+                        ; a line after it
        addq.w  #1,d2
        cmp.w   #2,d2                           ; the first: CR LF?
        bne.s   .scan
        cmp.l   #2,d1
        blo.s   .scan
        cmp.b   #13,-2(a0)
        bne.s   .scan
        move.w  #1,W_CRLF(a3)
        bra.s   .scan
.toomany:
        move.w  #1,W_RO(a3)
.counted:
        move.w  d2,W_COUNT(a3)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; Line D0 of window A3 → D0 = where it starts, D1 = where its letters end (before its CR LF)
line_bounds:
        movem.l d2/a0-a1,-(sp)
        and.l   #$FFFF,d0
        move.l  W_LINES(a3),a0
        move.l  d0,d2
        lsl.l   #2,d2
        addq.w  #1,d0
        cmp.w   W_COUNT(a3),d0
        blo.s   .inside
        move.l  W_TEXTLEN(a3),d1                ; the last: to the end
        bra.s   .start
.inside:
        move.l  4(a0,d2.l),d1                   ; the next one's start, less its LF
        subq.l  #1,d1
.start: move.l  (a0,d2.l),d0
        cmp.l   d0,d1                           ; less a CR before it
        bls.s   .done
        move.l  W_TEXT(a3),a1
        cmp.b   #13,-1(a1,d1.l)
        bne.s   .done
        subq.l  #1,d1
.done:  movem.l (sp)+,d2/a0-a1
        rts

; → D0, the cursor's place in window A3's text
cur_offset:
        move.l  d1,-(sp)
        move.l  W_CLINE(a3),d0
        bsr     line_bounds
        add.l   W_CCOL(a3),d0
        move.l  (sp)+,d1
        rts

; The cursor of window A3 to the place D0 in its text
set_cursor:
        movem.l d0-d4/a0,-(sp)
        move.l  W_LINES(a3),a0
        moveq   #0,d1                           ; the last line that starts at it or before, among
        moveq   #0,d2                           ; D1 … D2 − 1
        move.w  W_COUNT(a3),d2
.half:  move.l  d2,d3
        sub.l   d1,d3
        cmp.l   #1,d3
        bls.s   .found
        move.l  d1,d3
        add.l   d2,d3
        lsr.l   #1,d3
        move.l  d3,d4
        lsl.l   #2,d4
        cmp.l   (a0,d4.l),d0
        blo.s   .lower
        move.l  d3,d1
        bra.s   .half
.lower: move.l  d3,d2
        bra.s   .half
.found: move.l  d1,W_CLINE(a3)
        lsl.l   #2,d1
        sub.l   (a0,d1.l),d0
        move.l  d0,W_CCOL(a3)
        movem.l (sp)+,d0-d4/a0
        rts

; → D0, the cursor's column on the screen (tabs to every eighth, a UTF-8 letter one)
cursor_col:
        movem.l d1-d3/a0,-(sp)
        move.l  W_CLINE(a3),d0
        bsr     line_bounds
        move.l  W_TEXT(a3),a0
        add.l   d0,a0
        move.l  W_CCOL(a3),d3
        moveq   #0,d0
        bra.s   .next
.byte:  move.b  (a0)+,d1
        cmp.b   #9,d1
        bne.s   .notab
        addq.w  #8,d0
        and.w   #$FFF8,d0
        bra.s   .next
.notab: cmp.b   #13,d1
        beq.s   .next
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .next
        addq.w  #1,d0
.next:  subq.l  #1,d3
        bpl.s   .byte
        movem.l (sp)+,d1-d3/a0
        rts

; Line D0 of window A3, column D1 on the screen → D0, the byte in the line nearest before it
col_offset:
        movem.l d1-d5/a0,-(sp)
        move.l  d1,d5                           ; the column wanted
        bsr     line_bounds
        move.l  W_TEXT(a3),a0
        add.l   d0,a0
        move.l  d1,d4
        sub.l   d0,d4                           ; its bytes
        moveq   #0,d0                           ; the byte
        moveq   #0,d3                           ; its column
.char:  cmp.l   d4,d0
        bhs.s   .done
        cmp.w   d5,d3
        bhs.s   .done
        move.b  (a0,d0.l),d1
        cmp.b   #9,d1
        bne.s   .notab
        move.w  d3,d2                           ; a tab: past the column, stop before it
        addq.w  #8,d2
        and.w   #$FFF8,d2
        cmp.w   d5,d2
        bhi.s   .done
        move.w  d2,d3
        addq.l  #1,d0
        bra.s   .char
.notab: addq.l  #1,d0                           ; a letter: all its bytes
.cont:  cmp.l   d4,d0
        bhs.s   .one
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .one
        addq.l  #1,d0
        bra.s   .cont
.one:   addq.w  #1,d3
        bra.s   .char
.done:  movem.l (sp)+,d1-d5/a0
        rts

; D1 bytes at A0 moved D4 on (from the end, as they overlap)
move_up:
        movem.l d1-d2/a0-a1,-(sp)
        lea     (a0,d1.l),a0
        lea     (a0,d4.l),a1
        move.l  d1,d2
        and.w   #3,d2
        bra.s   .bgo
.byt:   move.b  -(a0),-(a1)
.bgo:   dbf     d2,.byt
        lsr.l   #2,d1
        bra.s   .lgo
.lng:   move.l  -(a0),-(a1)
.lgo:   subq.l  #1,d1
        bpl.s   .lng
        movem.l (sp)+,d1-d2/a0-a1
        rts

; D1 bytes at A0 moved D4 back
move_down:
        movem.l d1-d2/a0-a1,-(sp)
        move.l  a0,a1
        sub.l   d4,a1
        move.l  d1,d2
        lsr.l   #2,d1
        bra.s   .lgo
.lng:   move.l  (a0)+,(a1)+
.lgo:   subq.l  #1,d1
        bpl.s   .lng
        and.w   #3,d2
        bra.s   .bgo
.byt:   move.b  (a0)+,(a1)+
.bgo:   dbf     d2,.byt
        movem.l (sp)+,d1-d2/a0-a1
        rts

; The lines of window A3 after line D1 start D0 bytes later (or earlier)
shift_lines:
        movem.l d1-d2/a0,-(sp)
        move.l  W_LINES(a3),a0
        addq.l  #1,d1
        moveq   #0,d2
        move.w  W_COUNT(a3),d2
        sub.l   d1,d2
        ble.s   .done
        lsl.l   #2,d1
        add.l   d1,a0
.add:   add.l   d0,(a0)+
        subq.l  #1,d2
        bne.s   .add
.done:  movem.l (sp)+,d1-d2/a0
        rts

; Z clear (and a beep) if window A3's text cannot be changed
ed_locked:
        tst.w   W_RO(a3)
        beq.s   .free
        bsr     beep
        move.l  #txt_toolarge,W_MSG(a3)
        moveq   #1,d0
        rts
.free:  cmp.w   d0,d0
        rts

; D0 bytes from A0 into window A3's text at the cursor, the cursor after them
ed_insert:
        movem.l d0-d4/a0-a2,-(sp)
        move.l  d0,d4                           ; how many
        bsr     ed_locked
        bne     .done
        move.l  W_TEXTLEN(a3),d1
        add.l   d4,d1
        cmp.l   #TEXT_MAX,d1
        bhi     .full
        move.l  a0,a2                           ; the bytes
        bsr     cur_offset
        move.l  d0,d3                           ; where they go
        move.l  W_TEXT(a3),a0                   ; what is after it moved on
        move.l  W_TEXTLEN(a3),d1
        sub.l   d3,d1
        add.l   d3,a0
        bsr     move_up
        move.l  W_TEXT(a3),a1                   ; the new ones
        add.l   d3,a1
        move.l  d4,d1
        bra.s   .cpgo
.cp:    move.b  (a2)+,(a1)+
.cpgo:  subq.l  #1,d1
        bpl.s   .cp
        add.l   d4,W_TEXTLEN(a3)
        moveq   #1,d0                           ; kept, to be undone
        move.l  d3,d1
        move.l  d4,d2
        move.l  W_TEXT(a3),a0
        add.l   d3,a0
        bsr     undo_record
        sub.l   d4,a2                           ; a LF among them: the lines found again; else
        move.l  d4,d1                           ; those after this one start later
        moveq   #0,d2
.lf:    subq.l  #1,d1
        bmi.s   .nolf
        cmp.b   #10,(a2)+
        bne.s   .lf
        moveq   #1,d2
.nolf:  tst.w   d2
        beq.s   .shift
        bsr     scan_lines
        bra.s   .placed
.shift: move.l  W_CLINE(a3),d1
        move.l  d4,d0
        bsr     shift_lines
.placed:
        move.l  d3,d0
        add.l   d4,d0
        bsr     set_cursor
        move.w  #1,W_MOD(a3)
        bra.s   .done
.full:  bsr     beep
        move.l  #txt_toolarge,W_MSG(a3)
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; Window A3's text from D0 to before D1 taken out, the cursor at D0
ed_delete:
        movem.l d0-d5/a0,-(sp)
        cmp.l   d0,d1
        bls     .done
        move.l  d0,d3                           ; from
        move.l  d1,d5                           ; to
        bsr     ed_locked
        bne     .done
        move.l  d5,d4
        sub.l   d3,d4                           ; how many
        move.l  W_TEXT(a3),a0                   ; a LF among them?
        moveq   #0,d2
        move.l  d3,d0
.lf:    cmp.l   d5,d0
        bhs.s   .move
        cmp.b   #10,(a0,d0.l)
        beq.s   .haslf
        addq.l  #1,d0
        bra.s   .lf
.haslf: moveq   #1,d2
.move:  movem.l d0-d2/a0,-(sp)                  ; what goes, kept to be undone
        moveq   #2,d0
        move.l  d3,d1
        move.l  d4,d2
        add.l   d3,a0
        bsr     undo_record
        movem.l (sp)+,d0-d2/a0
        tst.w   d2                              ; (the cursor's line, while the lines are as they were)
        bne.s   .moved
        move.l  d3,d0
        bsr     set_cursor
.moved: add.l   d5,a0                           ; what is after them moved back
        move.l  W_TEXTLEN(a3),d1
        sub.l   d5,d1
        bsr     move_down
        sub.l   d4,W_TEXTLEN(a3)
        tst.w   d2
        beq.s   .shift
        bsr     scan_lines
        bra.s   .placed
.shift: move.l  W_CLINE(a3),d1
        move.l  d4,d0
        neg.l   d0
        bsr     shift_lines
.placed:
        move.l  d3,d0
        bsr     set_cursor
        move.w  #1,W_MOD(a3)
.done:  movem.l (sp)+,d0-d5/a0
        rts

; The letter D0 (Unicode) as UTF-8 in utf_buf → D1, its bytes
utf8_encode:
        movem.l d0/d2/a0,-(sp)
        lea     utf_buf,a0
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        bra.s   .made
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d2
        lsr.l   #6,d2
        or.b    #$C0,d2
        move.b  d2,(a0)+
        bra.s   .last1
.three: cmp.l   #$10000,d0
        bhs.s   .four
        move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #4,d2
        or.b    #$E0,d2
        move.b  d2,(a0)+
        bra.s   .last2
.four:  move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #8,d2
        lsr.l   #2,d2
        or.b    #$F0,d2
        move.b  d2,(a0)+
        move.l  d0,d2
        lsr.l   #8,d2
        lsr.l   #4,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.last2: move.l  d0,d2
        lsr.l   #6,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.last1: move.b  d0,d2
        and.b   #$3F,d2
        or.b    #$80,d2
        move.b  d2,(a0)+
.made:  move.l  a0,d1
        sub.l   #utf_buf,d1
        movem.l (sp)+,d0/d2/a0
        rts

; The letter D0 typed into window A3
ed_type:
        movem.l d0-d1/a0,-(sp)
        bsr     utf8_encode
        lea     utf_buf,a0
        move.l  d1,d0
        bsr     ed_insert
        movem.l (sp)+,d0-d1/a0
        rts

; Return: a new line, as far in as the one it leaves
ed_newline:
        movem.l d0-d2/a0-a1,-(sp)
        lea     ind_buf,a1
        tst.w   W_CRLF(a3)
        beq.s   .lf
        move.b  #13,(a1)+
.lf:    move.b  #10,(a1)+
        move.l  W_CLINE(a3),d0                  ; its spaces and tabs, up to the cursor
        bsr     line_bounds
        move.l  W_TEXT(a3),a0
        add.l   d0,a0
        move.l  W_CCOL(a3),d1
        moveq   #60,d2
.ind:   subq.l  #1,d1
        bmi.s   .made
        move.b  (a0)+,d0
        cmp.b   #9,d0
        beq.s   .keep
        cmp.b   #' ',d0
        bne.s   .made
.keep:  move.b  d0,(a1)+
        subq.w  #1,d2
        bne.s   .ind
.made:  move.l  a1,d0
        lea     ind_buf,a0
        sub.l   a0,d0
        bsr     ed_insert
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Backspace: the letter before the cursor out, or the line joined to the one before
ed_back:
        movem.l d0-d2/a0,-(sp)
        bsr     cur_offset
        move.l  d0,d2                           ; to
        tst.l   W_CCOL(a3)
        bne.s   .letter
        move.l  W_CLINE(a3),d0
        beq.s   .done
        subq.l  #1,d0
        bsr     line_bounds                     ; where the line before ends
        move.l  d1,d0
        bra.s   .cut
.letter:
        move.l  W_TEXT(a3),a0
        move.l  d2,d0
.back:  subq.l  #1,d0
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1                         ; inside a letter: further back
        beq.s   .back
.cut:   move.l  d2,d1
        bsr     ed_delete
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Delete: the letter after the cursor out, or the next line joined to this
ed_del:
        movem.l d0-d3/a0,-(sp)
        move.l  W_CLINE(a3),d0
        bsr     line_bounds
        move.l  d0,d2
        add.l   W_CCOL(a3),d2                   ; from
        cmp.l   d1,d2
        blo.s   .letter
        move.l  W_CLINE(a3),d0                  ; at its end: its line break, if a line follows
        addq.l  #1,d0
        cmp.w   W_COUNT(a3),d0
        bhs.s   .done
        lsl.l   #2,d0
        move.l  W_LINES(a3),a0
        move.l  (a0,d0.l),d1
        bra.s   .cut
.letter:
        move.l  W_TEXT(a3),a0
        move.l  d2,d0
.fwd:   addq.l  #1,d0
        cmp.l   d1,d0
        bhs.s   .end
        move.b  (a0,d0.l),d3
        and.b   #$C0,d3
        cmp.b   #$80,d3
        beq.s   .fwd
.end:   move.l  d0,d1
.cut:   move.l  d2,d0
        bsr     ed_delete
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Ctrl+Y: the cursor's line out
ed_delline:
        movem.l d0-d2/a0,-(sp)
        move.l  W_LINES(a3),a0
        move.l  W_CLINE(a3),d2
        move.l  d2,d0
        lsl.l   #2,d0
        move.l  (a0,d0.l),d0                    ; from its start …
        move.l  d2,d1
        addq.l  #1,d1
        cmp.w   W_COUNT(a3),d1
        bhs.s   .last
        lsl.l   #2,d1
        move.l  (a0,d1.l),d1                    ; … to the next one's
        bra.s   .cut
.last:  tst.l   d2                              ; the last: to the end, and the break before it
        beq.s   .whole
        move.l  d2,d0
        subq.l  #1,d0
        bsr     line_bounds
        move.l  d1,d0
.whole: move.l  W_TEXTLEN(a3),d1
.cut:   bsr     ed_delete
        movem.l (sp)+,d0-d2/a0
        rts

; The cursor a letter back, or to the end of the line before
ed_left:
        movem.l d0-d1/a0,-(sp)
        tst.l   W_CCOL(a3)
        bne.s   .letter
        move.l  W_CLINE(a3),d0
        beq.s   .done
        subq.l  #1,d0
        move.l  d0,W_CLINE(a3)
        bsr     line_bounds
        sub.l   d0,d1
        move.l  d1,W_CCOL(a3)
        bra.s   .done
.letter:
        bsr     cur_offset
        move.l  W_TEXT(a3),a0
.back:  subq.l  #1,d0
        subq.l  #1,W_CCOL(a3)
        beq.s   .done
        move.b  (a0,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The cursor a letter on, or to the start of the next line
ed_right:
        movem.l d0-d2/a0,-(sp)
        move.l  W_CLINE(a3),d0
        bsr     line_bounds
        move.l  d0,d2
        add.l   W_CCOL(a3),d2
        cmp.l   d1,d2
        blo.s   .letter
        move.l  W_CLINE(a3),d0
        addq.l  #1,d0
        cmp.w   W_COUNT(a3),d0
        bhs.s   .done
        move.l  d0,W_CLINE(a3)
        clr.l   W_CCOL(a3)
        bra.s   .done
.letter:
        move.l  W_TEXT(a3),a0
.fwd:   addq.l  #1,d2
        addq.l  #1,W_CCOL(a3)
        cmp.l   d1,d2
        bhs.s   .done
        move.b  (a0,d2.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .fwd
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The cursor D0 lines up (−) or down, to the column it was in
ed_vert:
        movem.l d0-d1,-(sp)
        add.l   W_CLINE(a3),d0
        bpl.s   .top
        moveq   #0,d0
.top:   moveq   #0,d1
        move.w  W_COUNT(a3),d1
        subq.l  #1,d1
        cmp.l   d1,d0
        ble.s   .bottom
        move.l  d1,d0
.bottom:
        move.l  d0,W_CLINE(a3)
        moveq   #0,d1
        move.w  W_GOAL(a3),d1
        bsr     col_offset
        move.l  d0,W_CCOL(a3)
        movem.l (sp)+,d0-d1
        rts

; → D0, the lines a page of window A3 holds, less one
ed_page:
        movem.l d1-d3,-(sp)
        bsr     content_box
        moveq   #0,d0
        move.w  d3,d0
        divu.w  #LINE_H,d0
        and.l   #$FFFF,d0
        subq.l  #1,d0
        bgt.s   .done
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d3
        rts

; The cursor to the start (D0 = 0) or the end (1) of its line
ed_home_end:
        movem.l d0-d1,-(sp)
        tst.w   d0
        bne.s   .end
        clr.l   W_CCOL(a3)
        bra.s   .done
.end:   move.l  W_CLINE(a3),d0
        bsr     line_bounds
        sub.l   d0,d1
        move.l  d1,W_CCOL(a3)
.done:  movem.l (sp)+,d0-d1
        rts

; The cursor to the top (D0 = 0) or the end (1) of the text
ed_top_end:
        movem.l d0,-(sp)
        tst.w   d0
        bne.s   .end
        clr.l   W_CLINE(a3)
        clr.l   W_CCOL(a3)
        bra.s   .done
.end:   move.l  W_TEXTLEN(a3),d0
        bsr     set_cursor
.done:  movem.l (sp)+,d0
        rts

; Window A3 scrolled so that its cursor shows
ed_show:
        movem.l d0-d3,-(sp)
        moveq   #0,d0                           ; (all its lines, now)
        move.w  W_COUNT(a3),d0
        mulu.w  #LINE_H,d0
        addq.l  #8,d0
        move.l  d0,W_CONTENT(a3)
        bsr     content_box
        move.l  W_CLINE(a3),d0
        mulu.w  #LINE_H,d0                      ; its line's top
        move.l  W_SCROLL(a3),d1
        cmp.l   d1,d0
        bhs.s   .below
        move.l  d0,W_SCROLL(a3)
        bra.s   .clamp
.below: add.l   #LINE_H+8,d0                    ; its bottom
        ext.l   d3
        add.l   d3,d1
        cmp.l   d1,d0
        bls.s   .clamp
        sub.l   d3,d0
        move.l  d0,W_SCROLL(a3)
.clamp: bsr     clamp_scroll
        movem.l (sp)+,d0-d3
        rts

; Window A3 after a change: its cursor showing, drawn again
ed_changed:
        move.l  a0,-(sp)
        move.l  frame,edit_t0
        clr.w   edit_blink
        bsr     ed_show
        move.l  a3,a0
        bsr     render_window
        st      dirty
        move.l  (sp)+,a0
        rts

; The cursor in a text window, on the line at D6 (on the canvas), if the window is in front
text_cursor:
        movem.l d0-d4,-(sp)
        bsr     is_front
        bne.s   .done
        tst.w   edit_blink
        bne.s   .done
        bsr     win_num
        cmp.w   prompt_win,d0                   ; (typing in the status line instead)
        beq.s   .done
        bsr     cursor_col
        cmp.w   #TEXT_COLS,d0
        bhs.s   .done
        mulu.w  #MONO_W,d0
        add.w   #1+NUM_W+14,d0
        move.w  d6,d1
        subq.w  #1,d1
        moveq   #2,d2
        moveq   #LINE_H,d3
        moveq   #C_ACCENT,d4
        bsr     fill_rect
.done:  movem.l (sp)+,d0-d4
        rts

; The status line under a text: where the cursor is and a message, or what is being asked
render_status:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     content_box
        add.w   d3,d1
        move.w  d1,d7                           ; its top
        moveq   #0,d0
        moveq   #0,d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        bsr     set_clip
        moveq   #1,d0
        move.w  d7,d1
        move.w  W_W(a3),d2
        subq.w  #2,d2
        moveq   #1,d3
        moveq   #C_SEPARATOR,d4
        bsr     fill_rect
        addq.w  #1,d1
        moveq   #STATUS_H-1,d3
        moveq   #C_TITLEOFF,d4
        bsr     fill_rect
        add.w   #(STATUS_H-FONT_H)/2,d7         ; the letters' top
        bsr     win_num
        cmp.w   prompt_win,d0
        beq     .prompt
        lea     line_buf,a1                     ; "Line 12, column 5"
        lea     txt_ed_line,a0
        bsr     copy_str
        move.l  W_CLINE(a3),d0
        addq.l  #1,d0
        bsr     put_number
        lea     txt_ed_col,a0
        bsr     copy_str
        bsr     cursor_col
        and.l   #$FFFF,d0
        addq.l  #1,d0
        bsr     put_number
        clr.b   (a1)
        lea     line_buf,a0
        moveq   #8,d0
        move.w  d7,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        bsr     draw_text
        move.l  W_MSG(a3),d0                    ; a message after it
        beq.s   .done
        move.l  d0,a0
        move.w  #140,d0
        move.w  d7,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        bsr     draw_text
        bra.s   .done
.prompt:
        lea     txt_ed_find,a0
        cmp.w   #1,prompt_kind
        beq.s   .label
        lea     txt_ed_goto,a0
.label: moveq   #8,d0
        move.w  d7,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        bsr     draw_text
        add.w   #10,d0
        moveq   #0,d2
        bsr     draw_edit
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Window A3's text saved → D0 = 0, or an error (with a beep; Z clear)
save_text:
        movem.l d1-d3/a0-a1,-(sp)
        lea     file_buf,a1
        move.b  #'/',(a1)+
        lea     W_PATH(a3),a0
        bsr     copy_str
        lea     file_buf,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  W_TEXT(a3),a0
        move.l  W_TEXTLEN(a3),d2
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d0
        cmp.l   W_TEXTLEN(a3),d0
        bne.s   .fail
        clr.w   W_MOD(a3)
        move.l  #txt_saved,W_MSG(a3)
        bsr     reload_folders                  ; (its size and time in the lists)
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,W_MSG(a3)
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        tst.l   d0
        rts

; Every text with changes saved: before NovaOS makes way for a program, or starts again
save_all:
        movem.l d0/a3,-(sp)
        lea     wins,a3
        moveq   #MAX_WIN-1,d0
.win:   tst.w   W_FLAGS(a3)
        beq.s   .next
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .next
        tst.w   W_MOD(a3)
        beq.s   .next
        move.l  d0,-(sp)
        bsr     save_text
        move.l  (sp)+,d0
.next:  lea     W_SIZE(a3),a3
        dbf     d0,.win
        movem.l (sp)+,d0/a3
        rts

; Window D0 closed, unless it is a text with changes not saved: then asked first
ask_close:
        movem.l d0-d3/a0/a3,-(sp)
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .close
        tst.w   W_MOD(a3)
        beq.s   .close
        move.w  d0,save_win
        moveq   #ALERT_SAVE,d1
        move.w  #SAVE_W,d2
        move.w  #SAVE_H,d3
        bsr     new_alert
        bra.s   .done
.close: bsr     close_window
.done:  movem.l (sp)+,d0-d3/a0/a3
        rts

; The Source menu's action D0 on the text in front (and Devpac's keys): assemble, run, save,
; find, find next, go to a line
source_action:
        movem.l d0-d2/a0/a3,-(sp)
        move.w  d0,d2
        bsr     front
        bmi     .cannot
        bsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne     .cannot
        cmp.w   #ACT_SAVE,d2
        bne.s   .notsave
        bsr     save_text
        bsr     ed_changed
        bra     .done
.notsave:
        cmp.w   #ACT_FIND,d2
        bne.s   .notfind
        moveq   #1,d0
        bsr     open_prompt
        bra     .done
.notfind:
        cmp.w   #ACT_GOTO,d2
        bne.s   .notgoto
        moveq   #2,d0
        bsr     open_prompt
        bra     .done
.notgoto:
        cmp.w   #ACT_FINDNEXT,d2
        bne.s   .notnext
        bsr     find_next
        bra     .done
.notnext:
        cmp.w   #ACT_UNDO,d2                    ; the Edit menu's
        blo.s   .notedit
        bsr     edit_action
        bra     .done
.notedit:
        lea     W_PATH(a3),a0                   ; assemble or run: a source, saved first
        bsr     is_source
        bne.s   .cannot
        tst.w   W_MOD(a3)
        beq.s   .saved
        bsr     save_text
        bne.s   .done
.saved: lea     W_PATH(a3),a0
        cmp.w   #ACT_RUN,d2
        bne.s   .assemble
        bsr     build_run
        bra.s   .done
.assemble:
        bsr     build_source
        tst.l   d0
        bne.s   .done
        move.l  #txt_built,W_MSG(a3)
        bsr     ed_changed
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d2/a0/a3
        rts

; What window A3 asks in its status line: D0 = 1 find (the last text found, chosen), 2 a line
open_prompt:
        movem.l d0/a0-a1,-(sp)
        move.w  d0,prompt_kind
        bsr     win_num
        move.w  d0,prompt_win
        lea     edit_buf,a1
        clr.b   (a1)
        cmp.w   #1,prompt_kind
        bne.s   .empty
        lea     find_text,a0
        bsr     copy_str
.empty: move.l  a1,d0
        sub.l   #edit_buf,d0
        move.w  d0,edit_len
        move.w  d0,edit_cur
        move.w  #1,edit_all
        bsr     ed_changed
        movem.l (sp)+,d0/a0-a1
        rts

; The status line's question no longer asked
end_prompt:
        movem.l d0/a0,-(sp)
        move.w  prompt_win,d0
        bmi.s   .done
        move.w  #-1,prompt_win
        bsr     win_ptr
        tst.w   W_FLAGS(a0)
        beq.s   .done
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0
        rts

; The keys while the status line asks (window A3): typing, Return does it, Esc does not
prompt_keys:
        movem.l d0-d3,-(sp)
        moveq   #0,d2                           ; changed: shown again
.chars: move.l  INP+INP_CHAR,d0
        beq.s   .keys
        cmp.l   #32,d0
        blo.s   .chars
        cmp.l   #127,d0
        beq.s   .chars
        cmp.w   #2,prompt_kind                  ; a line: only its digits
        bne.s   .put
        cmp.l   #'0',d0
        blo.s   .chars
        cmp.l   #'9',d0
        bhi.s   .chars
.put:   bsr     edit_insert
        moveq   #1,d2
        bra.s   .chars
.keys:  move.l  INP+INP_KEY,d0
        beq     .shown
        bpl.s   .keys
        and.l   #$FFFF,d0
        moveq   #1,d2
        cmp.w   #KEY_RETURN,d0
        beq.s   .doit
        cmp.w   #KEY_ENTER,d0
        beq.s   .doit
        cmp.w   #KEY_ESC,d0
        bne.s   .notesc
        bsr     end_prompt
        bra     .out
.notesc:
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
        bne.s   .keys
        bsr     edit_right
        bra.s   .keys
.doit:  move.w  prompt_kind,d3
        bsr     end_prompt
        cmp.w   #1,d3
        bne.s   .line
        lea     edit_buf,a0                     ; find it: kept, and as lower case for finding
        lea     find_text,a1
        bsr     copy_str
        lea     edit_buf,a0
        lea     find_low,a1
        moveq   #0,d1
.low:   move.b  (a0)+,d0
        beq.s   .lowed
        cmp.b   #'A',d0
        blo.s   .lowc
        cmp.b   #'Z',d0
        bhi.s   .lowc
        add.b   #32,d0
.lowc:  move.b  d0,(a1)+
        addq.w  #1,d1
        bra.s   .low
.lowed: move.w  d1,find_len
        bsr     find_next
        bra.s   .out
.line:  lea     edit_buf,a0                     ; go to a line
        moveq   #0,d0
.digit: moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   .number
        sub.b   #'0',d1
        mulu.w  #10,d0
        add.l   d1,d0
        cmp.l   #65535,d0
        blo.s   .digit
.number:
        tst.l   d0
        beq.s   .out
        subq.l  #1,d0
        moveq   #0,d1
        move.w  W_COUNT(a3),d1
        subq.l  #1,d1
        cmp.l   d1,d0
        bls.s   .there
        move.l  d1,d0
.there: move.l  d0,W_CLINE(a3)
        clr.l   W_CCOL(a3)
        clr.w   W_GOAL(a3)
        move.w  d0,W_SEL(a3)
        bsr     ed_changed
        bra.s   .out
.shown: tst.w   d2
        beq.s   .out
        move.l  frame,edit_t0
        clr.w   edit_blink
        move.l  a3,a0
        bsr     render_window
        st      dirty
.out:   movem.l (sp)+,d0-d3
        rts

; The text last asked for, after the cursor in window A3 (round to its start, any case): the
; cursor to it, its line lit; not there, a beep
find_next:
        movem.l d0-d6/a0-a1,-(sp)
        move.w  find_len,d5
        beq.s   .none
        move.l  W_TEXT(a3),a0
        move.l  W_TEXTLEN(a3),d4
        beq.s   .none
        bsr     cur_offset
        move.l  d0,d6
        addq.l  #1,d6                           ; from after the cursor
        move.l  d4,d3                           ; every place once
.try:   cmp.l   d4,d6
        blo.s   .in
        moveq   #0,d6
.in:    lea     find_low,a1
        move.l  d6,d0
        moveq   #0,d1
.cmp:   cmp.w   d5,d1
        bhs.s   .found
        cmp.l   d4,d0
        bhs.s   .miss
        move.b  (a0,d0.l),d2
        cmp.b   #'A',d2
        blo.s   .low
        cmp.b   #'Z',d2
        bhi.s   .low
        add.b   #32,d2
.low:   cmp.b   (a1,d1.w),d2
        bne.s   .miss
        addq.l  #1,d0
        addq.w  #1,d1
        bra.s   .cmp
.miss:  addq.l  #1,d6
        subq.l  #1,d3
        bpl.s   .try
.none:  bsr     beep
        move.l  #txt_notfound,W_MSG(a3)
        bsr     ed_changed
        bra.s   .done
.found: move.l  d6,W_ANCHOR(a3)                 ; what was found, chosen
        move.w  #1,W_HASSEL(a3)
        move.l  d6,d0
        moveq   #0,d1
        move.w  d5,d1
        add.l   d1,d0
        bsr     set_cursor
        bsr     cursor_col
        move.w  d0,W_GOAL(a3)
        bsr     ed_changed
.done:  movem.l (sp)+,d0-d6/a0-a1
        rts

; Devpac's Alt keys: the key, then the action (−1 the top, −2 the end)
alt_keys:
        dc.w    KEY_A,ACT_ASSEMBLE
        dc.w    KEY_X,ACT_RUN
        dc.w    KEY_S,ACT_SAVE
        dc.w    KEY_F,ACT_FIND
        dc.w    KEY_N,ACT_FINDNEXT
        dc.w    KEY_G,ACT_GOTO
        dc.w    KEY_T,-1
        dc.w    KEY_B,-2
        dc.w    0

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

; ── The editor: choosing text, the clipboard, undo, new sources ──────────

; Line D0 of window A3, D1 bytes into it → D0, their column on the screen
col_at:
        movem.l d1-d3/a0,-(sp)
        move.l  d1,d3
        bsr     line_bounds
        move.l  W_TEXT(a3),a0
        add.l   d0,a0
        moveq   #0,d0
        bra.s   .next
.byte:  move.b  (a0)+,d1
        cmp.b   #9,d1
        bne.s   .notab
        addq.w  #8,d0
        and.w   #$FFF8,d0
        bra.s   .next
.notab: cmp.b   #13,d1
        beq.s   .next
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .next
        addq.w  #1,d0
.next:  subq.l  #1,d3
        bpl.s   .byte
        movem.l (sp)+,d1-d3/a0
        rts

; Window A3's chosen text → D0 from, D1 to; Z set if none is chosen
sel_range:
        tst.w   W_HASSEL(a3)
        beq.s   .none
        bsr     cur_offset
        move.l  W_ANCHOR(a3),d1
        cmp.l   d0,d1
        beq.s   .none
        bhi.s   .order
        exg     d0,d1
.order: tst.l   d1                              ; (Z clear: D1 is more than D0)
        rts
.none:  cmp.w   d0,d0
        rts

; Choosing starts where the cursor is, unless it has already started
sel_start:
        tst.w   W_HASSEL(a3)
        bne.s   .done
        move.l  d0,-(sp)
        bsr     cur_offset
        move.l  d0,W_ANCHOR(a3)
        move.w  #1,W_HASSEL(a3)
        move.l  (sp)+,d0
.done:  rts

; Nothing chosen any more if the cursor is back where choosing started
sel_tidy:
        move.l  d0,-(sp)
        bsr     cur_offset
        cmp.l   W_ANCHOR(a3),d0
        bne.s   .done
        clr.w   W_HASSEL(a3)
.done:  move.l  (sp)+,d0
        rts

; The chosen text out of window A3 → Z clear if there was some
sel_delete:
        movem.l d0-d1,-(sp)
        bsr     sel_range
        beq.s   .none
        clr.w   W_HASSEL(a3)
        bsr     ed_delete
        moveq   #1,d0
        bra.s   .out
.none:  clr.w   W_HASSEL(a3)
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d1
        rts

; The chosen part of line D7 (its top at D6) lit behind its letters
sel_line:
        movem.l d0-d6,-(sp)
        bsr     sel_range
        beq     .done
        move.l  d0,d4                           ; the choice: from …
        move.l  d1,d5                           ; … to
        move.l  d7,d0
        bsr     line_bounds                     ; this line: its start, its end
        cmp.l   d0,d5
        bls     .done
        cmp.l   d1,d4
        bhi     .done
        move.l  d0,d6
        moveq   #0,d3                           ; on past its end: its line break lit too
        cmp.l   d1,d5
        bls.s   .inside
        move.l  d1,d5
        moveq   #1,d3
.inside:
        sub.l   d6,d4
        bpl.s   .from
        moveq   #0,d4
.from:  sub.l   d6,d5
        move.l  d7,d0                           ; the columns: from …
        move.l  d4,d1
        bsr     col_at
        move.w  d0,d4
        move.l  d7,d0                           ; … to
        move.l  d5,d1
        bsr     col_at
        add.w   d3,d0
        move.w  d0,d5
        sub.w   d4,d5
        ble.s   .done
        move.w  d4,d0
        mulu.w  #MONO_W,d0
        add.w   #1+NUM_W+14,d0
        move.l  24(sp),d1                       ; (the line's top)
        subq.w  #1,d1
        move.w  d5,d2
        mulu.w  #MONO_W,d2
        moveq   #LINE_H,d3
        moveq   #C_SEPARATOR,d4                 ; grey behind, the light accent in front
        bsr     is_front
        bne.s   .back
        moveq   #C_ACCENTLIGHT,d4
.back:  jsr     fill_rect
.done:  movem.l (sp)+,d0-d6
        rts

; An edit of kind D1 begins (1 typing: one undo with the typing just before; 2 anything else)
ed_group:
        cmp.w   #1,d1
        bne.s   .new
        cmp.w   W_UTYPE(a3),d1
        beq.s   .same
.new:   addq.w  #1,W_UGROUP(a3)
.same:  move.w  d1,W_UTYPE(a3)
        rts

; An edit of window A3 kept, to be undone: D0 = 1 bytes went in, 2 came out, at D1, D2 of them, A0
; them. A record: kind.w, group.w, place.l, bytes.l, the bytes (even), then its size.l
undo_record:
        movem.l d0-d5/a0-a1,-(sp)
        tst.w   undoing
        bne     .done
        move.l  d2,d3
        addq.l  #1,d3
        and.l   #-2,d3
        add.l   #16,d3                          ; its size
        move.l  W_UCUR(a3),d4
        add.l   d3,d4
        cmp.l   #UNDO_MAX,d4
        bls.s   .room
        clr.l   W_UCUR(a3)                      ; no room: what was kept forgotten
        clr.l   W_UTOP(a3)
        cmp.l   #UNDO_MAX,d3
        bhi.s   .done                           ; (too large to be undone)
.room:  move.l  W_UNDO(a3),a1
        add.l   W_UCUR(a3),a1
        move.w  d0,(a1)+
        move.w  W_UGROUP(a3),(a1)+
        move.l  d1,(a1)+
        move.l  d2,(a1)+
        move.l  d2,d5
        bra.s   .cpgo
.cp:    move.b  (a0)+,(a1)+
.cpgo:  subq.l  #1,d5
        bpl.s   .cp
        move.l  d2,d5
        and.l   #1,d5
        add.l   d5,a1
        move.l  d3,(a1)+
        add.l   d3,W_UCUR(a3)
        move.l  W_UCUR(a3),W_UTOP(a3)           ; (what was undone can no longer be done again)
.done:  movem.l (sp)+,d0-d5/a0-a1
        rts

; Cmd+Z: the last edit undone (all of what one key or command did)
ed_undo:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  W_UNDO(a3),a1
        move.l  W_UCUR(a3),d0
        beq     .none
        move.l  -4(a1,d0.l),d1
        sub.l   d1,d0
        move.w  2(a1,d0.l),d4                   ; its group
        move.w  #1,undoing
.rec:   move.l  W_UCUR(a3),d0
        beq.s   .undone
        move.l  -4(a1,d0.l),d1
        sub.l   d1,d0
        cmp.w   2(a1,d0.l),d4
        bne.s   .undone
        move.l  d0,W_UCUR(a3)
        lea     (a1,d0.l),a0
        move.l  4(a0),d1
        move.l  8(a0),d2
        cmp.w   #1,(a0)
        bne.s   .wasout
        move.l  d1,d0                           ; it went in: out again
        add.l   d2,d1
        bsr     ed_delete
        bra.s   .rec
.wasout:
        move.l  d1,d0                           ; it came out: in again
        bsr     set_cursor
        lea     12(a0),a0
        move.l  d2,d0
        bsr     ed_insert
        bra.s   .rec
.undone:
        clr.w   undoing
        clr.w   W_HASSEL(a3)
        clr.w   W_UTYPE(a3)
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; Shift+Cmd+Z: what was undone done again
ed_redo:
        movem.l d0-d4/a0-a1,-(sp)
        move.l  W_UNDO(a3),a1
        move.l  W_UCUR(a3),d0
        cmp.l   W_UTOP(a3),d0
        bhs     .none
        move.w  2(a1,d0.l),d4                   ; its group
        move.w  #1,undoing
.rec:   move.l  W_UCUR(a3),d0
        cmp.l   W_UTOP(a3),d0
        bhs.s   .redone
        lea     (a1,d0.l),a0
        cmp.w   2(a0),d4
        bne.s   .redone
        move.l  8(a0),d2                        ; its size
        move.l  d2,d3
        addq.l  #1,d3
        and.l   #-2,d3
        add.l   #16,d3
        add.l   d3,W_UCUR(a3)
        move.l  4(a0),d1
        cmp.w   #1,(a0)
        bne.s   .wasout
        move.l  d1,d0                           ; in again
        bsr     set_cursor
        lea     12(a0),a0
        move.l  d2,d0
        bsr     ed_insert
        bra.s   .rec
.wasout:
        move.l  d1,d0                           ; out again
        add.l   d2,d1
        bsr     ed_delete
        bra.s   .rec
.redone:
        clr.w   undoing
        clr.w   W_HASSEL(a3)
        clr.w   W_UTYPE(a3)
        bra.s   .done
.none:  bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; Cmd+C: the chosen text onto the clipboard → Z clear if there was some
ed_copy:
        movem.l d0-d2/a0-a1,-(sp)
        bsr     sel_range
        beq.s   .none
        move.l  d1,d2
        sub.l   d0,d2
        cmp.l   #CLIP_MAX,d2
        bhi.s   .none
        move.l  d2,clip_len
        move.l  W_TEXT(a3),a0
        add.l   d0,a0
        move.l  clip_buf,a1
        bra.s   .cpgo
.cp:    move.b  (a0)+,(a1)+
.cpgo:  subq.l  #1,d2
        bpl.s   .cp
        moveq   #1,d0
        bra.s   .out
.none:  bsr     beep
        moveq   #0,d0
.out:   movem.l (sp)+,d0-d2/a0-a1
        rts

; The actions of the Edit menu (D2) on the text A3: undo, redo, cut, copy, paste, all
edit_action:
        movem.l d0-d1/a0,-(sp)
        moveq   #2,d1
        bsr     ed_group
        cmp.w   #ACT_UNDO,d2
        bne.s   .notundo
        bsr     ed_undo
        bra.s   .done
.notundo:
        cmp.w   #ACT_REDO,d2
        bne.s   .notredo
        bsr     ed_redo
        bra.s   .done
.notredo:
        cmp.w   #ACT_COPY,d2
        bne.s   .notcopy
        bsr     ed_copy
        bra.s   .done
.notcopy:
        cmp.w   #ACT_CUT,d2
        bne.s   .notcut
        bsr     ed_copy
        beq.s   .done
        bsr     sel_delete
        bra.s   .done
.notcut:
        cmp.w   #ACT_PASTE,d2
        bne.s   .notpaste
        bsr     sel_delete
        move.l  clip_len,d0
        beq.s   .done
        move.l  clip_buf,a0
        bsr     ed_insert
        bra.s   .done
.notpaste:
        cmp.w   #ACT_SELALL,d2                  ; all of it
        bne.s   .done
        clr.l   W_ANCHOR(a3)
        move.w  #1,W_HASSEL(a3)
        move.l  W_TEXTLEN(a3),d0
        bsr     set_cursor
.done:  move.w  #-1,W_SEL(a3)
        bsr     cursor_col
        move.w  d0,W_GOAL(a3)
        bsr     ed_changed
        movem.l (sp)+,d0-d1/a0
        rts

; Z set if the byte D0 is part of a word (a letter, a digit, _ or ., or of a letter beyond ASCII)
word_char:
        cmp.b   #$80,d0
        bhs.s   .yes
        cmp.b   #'_',d0
        beq.s   .yes
        cmp.b   #'.',d0
        beq.s   .yes
        cmp.b   #'0',d0
        blo.s   .no
        cmp.b   #'9',d0
        bls.s   .yes
        cmp.b   #'A',d0
        blo.s   .no
        cmp.b   #'Z',d0
        bls.s   .yes
        cmp.b   #'a',d0
        blo.s   .no
        cmp.b   #'z',d0
        bls.s   .yes
.no:    cmp.b   #$FF,d0                         ; (Z clear: below $80 here, so not $FF)
        rts
.yes:   cmp.b   d0,d0
        rts

; The word at the cursor chosen (a double-click)
select_word:
        movem.l d0-d4/a0,-(sp)
        move.l  W_CLINE(a3),d0
        bsr     line_bounds
        move.l  d0,d3                           ; the line's start and end
        move.l  d1,d4
        bsr     cur_offset
        move.l  W_TEXT(a3),a0
        move.l  d0,d1                           ; back to the word's start …
.back:  cmp.l   d3,d1
        bls.s   .start
        move.b  -1(a0,d1.l),d0
        bsr     word_char
        bne.s   .start
        subq.l  #1,d1
        bra.s   .back
.start: move.l  d1,d2
        bsr     cur_offset                      ; … on to its end
        move.l  d0,d1
.fwd:   cmp.l   d4,d1
        bhs.s   .end
        move.b  (a0,d1.l),d0
        bsr     word_char
        bne.s   .end
        addq.l  #1,d1
        bra.s   .fwd
.end:   cmp.l   d2,d1
        beq.s   .done
        move.l  d2,W_ANCHOR(a3)
        move.w  #1,W_HASSEL(a3)
        move.l  d1,d0
        bsr     set_cursor
.done:  movem.l (sp)+,d0-d4/a0
        rts

; D0, D1 in a text window (A3) → the cursor there; Z clear if it was the status line
text_pos:
        movem.l d0-d5,-(sp)
        move.w  d0,d4
        move.w  d1,d5
        bsr     content_box
        sub.w   d1,d5                           ; from the text's top
        cmp.w   d3,d5
        bge.s   .status
        sub.w   #NUM_W+14,d4                    ; from the letters' left
        sub.w   d0,d4
        subq.w  #4,d5
        ext.l   d5
        add.l   W_SCROLL(a3),d5
        bpl.s   .line
        moveq   #0,d5
.line:  divu.w  #LINE_H,d5
        and.l   #$FFFF,d5
        moveq   #0,d0
        move.w  W_COUNT(a3),d0
        subq.l  #1,d0
        cmp.l   d0,d5
        bls.s   .inside
        move.l  d0,d5
.inside:
        move.l  d5,W_CLINE(a3)
        add.w   #MONO_W/2,d4                    ; the column nearest
        bpl.s   .col
        moveq   #0,d4
.col:   ext.l   d4
        divu.w  #MONO_W,d4
        moveq   #0,d1
        move.w  d4,d1
        move.w  d1,W_GOAL(a3)
        move.l  d5,d0
        bsr     col_offset
        move.l  d0,W_CCOL(a3)
        moveq   #0,d0
        bra.s   .done
.status:
        moveq   #1,d0
.done:  movem.l (sp)+,d0-d5
        rts

; A click at D0, D1 in a text window (A3): the cursor there, ready to choose by dragging; with
; Shift, chosen to there; a double-click chooses the word
text_click:
        movem.l d0-d2,-(sp)
        clr.w   W_UTYPE(a3)
        move.w  #-1,W_SEL(a3)
        clr.l   W_MSG(a3)
        btst    #0,INP+INP_MODS+1
        beq.s   .plain
        bsr     sel_start                       ; Shift: from where the cursor was
        bsr     text_pos
        bra.s   .drag
.plain: bsr     text_pos
        bne.s   .done
        bsr     cur_offset
        move.l  d0,W_ANCHOR(a3)
        move.w  #1,W_HASSEL(a3)
        bsr     win_num                         ; a double-click: the word
        swap    d0
        move.w  #$7FFE,d0
        bsr     clicked
        bne.s   .drag
        bsr     select_word
.drag:  bsr     win_num
        move.w  d0,drag_win
        move.w  #DRAG_TEXT,drag
        bsr     sel_tidy
        bsr     ed_changed
.done:  movem.l (sp)+,d0-d2
        rts

; The button held in a text: chosen to the pointer, the text scrolling at its top and bottom
text_drag:
        movem.l d0-d5/a0/a3,-(sp)
        move.w  drag_win,d0
        bsr     win_ptr
        move.l  a0,a3
        bsr     cur_offset
        move.l  d0,d5                           ; (where the cursor was)
        bsr     content_box
        move.w  mouse_y,d4
        sub.w   W_Y(a3),d4
        cmp.w   d1,d4                           ; above the text: up a line
        bge.s   .notabove
        move.l  W_SCROLL(a3),d2
        sub.l   #LINE_H,d2
        bpl.s   .up
        moveq   #0,d2
.up:    move.l  d2,W_SCROLL(a3)
        move.w  d1,d4
        bra.s   .placed
.notabove:
        add.w   d3,d1                           ; below it: down a line
        cmp.w   d1,d4
        blt.s   .placed
        add.l   #LINE_H,W_SCROLL(a3)
        bsr     clamp_scroll
        move.w  d1,d4
        subq.w  #1,d4
.placed:
        move.w  mouse_x,d0
        sub.w   W_X(a3),d0
        move.w  d4,d1
        bsr     text_pos
        bsr     cur_offset
        cmp.l   d5,d0
        beq.s   .done
        move.w  #1,W_HASSEL(a3)
        bsr     sel_tidy
        bsr     ed_changed
.done:  movem.l (sp)+,d0-d5/a0/a3
        rts

; Z set if the key D0 moves the cursor
is_move_key:
        cmp.w   #KEY_LEFT,d0
        beq.s   .yes
        cmp.w   #KEY_RIGHT,d0
        beq.s   .yes
        cmp.w   #KEY_UP,d0
        beq.s   .yes
        cmp.w   #KEY_DOWN,d0
        beq.s   .yes
        cmp.w   #KEY_HOME,d0
        beq.s   .yes
        cmp.w   #KEY_END,d0
        beq.s   .yes
        cmp.w   #KEY_PAGEUP,d0
        beq.s   .yes
        cmp.w   #KEY_PAGEDOWN,d0
.yes:   rts

; The cursor moved by the key D0 (Cmd or Ctrl held, D1: to the ends) → D6 = 1 if up or down
ed_move:
        movem.l d0-d1,-(sp)
        moveq   #0,d6
        and.w   #INP_CTRL_KEY|INP_GUI,d1
        bne.s   .far
        cmp.w   #KEY_LEFT,d0
        bne.s   .notleft
        bsr     ed_left
        bra     .done
.notleft:
        cmp.w   #KEY_RIGHT,d0
        bne.s   .notright
        bsr     ed_right
        bra     .done
.notright:
        cmp.w   #KEY_HOME,d0
        bne.s   .nothome
        moveq   #0,d0
        bsr     ed_home_end
        bra.s   .done
.nothome:
        cmp.w   #KEY_END,d0
        bne.s   .notend
        moveq   #1,d0
        bsr     ed_home_end
        bra.s   .done
.notend:
        moveq   #1,d6                           ; up and down: the column kept
        cmp.w   #KEY_UP,d0
        bne.s   .notup
        moveq   #-1,d0
        bra.s   .vert
.notup: cmp.w   #KEY_DOWN,d0
        bne.s   .notdown
        moveq   #1,d0
        bra.s   .vert
.notdown:
        move.w  d0,d1
        bsr     ed_page
        cmp.w   #KEY_PAGEUP,d1
        bne.s   .vert
        neg.l   d0
.vert:  bsr     ed_vert
        bra.s   .done
.far:   moveq   #0,d1                           ; Cmd: up the top, down the end, left and right the line's
        cmp.w   #KEY_UP,d0
        beq.s   .ends
        moveq   #1,d1
        cmp.w   #KEY_DOWN,d0
        beq.s   .ends
        moveq   #0,d1
        cmp.w   #KEY_LEFT,d0
        beq.s   .line
        moveq   #1,d1
        cmp.w   #KEY_RIGHT,d0
        bne.s   .done
.line:  move.l  d1,d0
        bsr     ed_home_end
        bra.s   .done
.ends:  move.l  d1,d0
        bsr     ed_top_end
.done:  movem.l (sp)+,d0-d1
        rts

; The keys in a text window in front (A3): typing, moving and choosing (Shift), Devpac's Alt keys,
; Cmd's: W, Z, X, C, V, A and the arrows; Ctrl+Y
editor_keys:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     win_num
        cmp.w   prompt_win,d0
        bne.s   .typing
        bsr     prompt_keys
        bra     .out
.typing:
        moveq   #0,d7                           ; changed: shown again
.chars: move.l  INP+INP_CHAR,d0
        beq.s   .keys
        btst    #3,INP+INP_MODS+1               ; with Cmd: not typing
        bne.s   .chars
        move.w  INP+INP_MODS,d1
        and.w   #INP_CTRL_KEY|INP_ALT,d1
        cmp.w   #INP_CTRL_KEY,d1                ; with Ctrl (and not AltGr's Alt): not typing
        beq.s   .chars
        cmp.l   #9,d0
        beq.s   .type
        cmp.l   #32,d0
        blo.s   .chars
        cmp.l   #127,d0
        beq.s   .chars
        cmp.l   #128,d0
        blo.s   .type
        cmp.w   #INP_ALT,d1                     ; Alt alone and a letter beyond ASCII: Alt's key
        beq.s   .chars                          ; (Option+A is å), a command, not typed
.type:  move.w  #-1,W_SEL(a3)
        clr.l   W_MSG(a3)
        moveq   #1,d1                           ; typing: undone with the typing before it
        bsr     ed_group
        bsr     sel_delete
        bsr     ed_type
        bsr     cursor_col
        move.w  d0,W_GOAL(a3)
        moveq   #1,d7
        bra.s   .chars
.keys:  move.l  INP+INP_KEY,d0
        beq     .done
        bpl.s   .keys
        and.l   #$FFFF,d0
        moveq   #1,d7
        moveq   #0,d6                           ; up or down: the column kept
        move.w  #-1,W_SEL(a3)
        clr.l   W_MSG(a3)
        move.w  INP+INP_MODS,d1
        move.w  d1,d2
        and.w   #INP_CTRL_KEY|INP_ALT,d2
        cmp.w   #INP_CTRL_KEY|INP_ALT,d2        ; AltGr: a letter, typed
        beq     .keys
        bsr     is_move_key                     ; moving: with Shift choosing, without no longer
        bne.s   .notmove
        btst    #0,d1
        beq.s   .unchoose
        bsr     sel_start
        bra.s   .move
.unchoose:
        clr.w   W_HASSEL(a3)
.move:  clr.w   W_UTYPE(a3)
        bsr     ed_move
        bsr     sel_tidy
        bra     .goal
.notmove:
        btst    #3,d1
        bne     .cmd
        btst    #1,d1
        bne     .cmd
        btst    #2,d1
        bne     .alt
        move.w  d1,d3
        moveq   #2,d1                           ; an edit of its own, to be undone
        cmp.w   #KEY_RETURN,d0
        beq.s   .newline
        cmp.w   #KEY_ENTER,d0
        bne.s   .notret
.newline:
        bsr     ed_group
        bsr     sel_delete
        bsr     ed_newline
        bra     .goal
.notret:
        cmp.w   #KEY_BACKSPACE,d0
        bne.s   .notbs
        bsr     ed_group
        bsr     sel_delete
        bne     .goal
        bsr     ed_back
        bra     .goal
.notbs: cmp.w   #KEY_DELETE,d0
        bne     .keys
        bsr     ed_group
        bsr     sel_delete
        bne     .goal
        bsr     ed_del
        bra     .goal
        ; Cmd or Ctrl: W closes; Z undoes (with Shift: again); X, C, V the clipboard; A all; Ctrl+Y
.cmd:   cmp.w   #KEY_W,d0
        bne.s   .notw
        bsr     win_num
        bsr     ask_close
        moveq   #0,d7
        bra     .out
.notw:  cmp.w   #KEY_M,d0                       ; M: the text into the Dock
        bne.s   .notm
        moveq   #ACT_MINIMIZE,d0
        bsr     do_action
        moveq   #0,d7
        bra     .out
.notm:  lea     cmd_keys(pc),a0
.cfind: move.w  (a0)+,d2
        beq     .keys
        move.w  (a0)+,d3
        cmp.w   d2,d0
        bne.s   .cfind
        cmp.w   #ACT_UNDO,d3                    ; Shift with Z: redo
        bne.s   .act
        btst    #0,d1
        beq.s   .act
        moveq   #ACT_REDO,d3
.act:   cmp.w   #ACT_DELLINE,d3
        bne.s   .edit
        moveq   #2,d1
        bsr     ed_group
        bsr     ed_delline
        bra     .goal
.edit:  move.w  d3,d2
        bsr     edit_action
        moveq   #0,d7
        bra     .keys
        ; Alt: Devpac's
.alt:   lea     alt_keys(pc),a0
.afind: move.w  (a0)+,d2
        beq     .keys
        move.w  (a0)+,d3
        cmp.w   d2,d0
        bne.s   .afind
        tst.w   d3                              ; (moves: here)
        bmi.s   .ends
        move.w  d3,d0
        bsr     source_action
        moveq   #0,d7
        bra     .out
.ends:  clr.w   W_HASSEL(a3)                    ; T the top, B the end
        moveq   #0,d0
        cmp.w   #-1,d3
        beq.s   .top
        moveq   #1,d0
.top:   bsr     ed_top_end
.goal:  tst.w   d6
        bne     .keys
        bsr     cursor_col
        move.w  d0,W_GOAL(a3)
        bra     .keys
.done:  tst.w   d7
        beq.s   .out
        bsr     ed_changed
.out:   movem.l (sp)+,d0-d7/a0-a2
        rts

; Cmd's keys in a text: the key, then the action
cmd_keys:
        dc.w    KEY_Z,ACT_UNDO
        dc.w    KEY_X,ACT_CUT
        dc.w    KEY_C,ACT_COPY
        dc.w    KEY_V,ACT_PASTE
        dc.w    KEY_A,ACT_SELALL
        dc.w    KEY_Y,ACT_DELLINE
        dc.w    0

; A new source in the folder of the window in front (a folder's, or a text's own; the top
; without one): "untitled.bas" (D0 = ACT_NEWBAS) or "untitled.s", from a start that runs, opened
new_source:
        movem.l d0-d4/a0-a3,-(sp)
        lea     tpl_bas,a2
        lea     ext_dotbas,a3
        cmp.w   #ACT_NEWBAS,d0
        beq.s   .kind
        lea     tpl_asm,a2
        lea     ext_dots,a3
.kind:  lea     path_tmp,a1                     ; the folder
        clr.b   (a1)
        jsr     front
        bmi.s   .folder
        jsr     win_ptr
        cmp.w   #KIND_FOLDER,W_KIND(a0)
        beq.s   .copy
        cmp.w   #KIND_TEXT,W_KIND(a0)
        bne.s   .folder
.copy:  move.l  a0,d4                           ; (the window)
        lea     W_PATH(a0),a0
        bsr     copy_str
        move.l  d4,a0
        cmp.w   #KIND_TEXT,W_KIND(a0)           ; a text: its folder, up to its last /
        bne.s   .folder
.cut:   cmp.l   #path_tmp,a1
        beq.s   .cutdone
        cmp.b   #'/',-1(a1)
        beq.s   .cutdone
        subq.l  #1,a1
        bra.s   .cut
.cutdone:
        clr.b   (a1)
.folder:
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
        lea     file_buf+1,a0                   ; opened, the cursor at its end
        bsr     open_text
        jsr     front
        bmi.s   .done
        jsr     win_ptr
        move.l  a0,a3
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .done
        move.l  W_TEXTLEN(a3),d0
        bsr     set_cursor
        bsr     ed_changed
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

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

; ════════════════════════════════════════════════════════════════════════
; The windows kept between programs: novaos.cfg beside NovaOS
; ════════════════════════════════════════════════════════════════════════

CFG_WIN         equ     (16+PATH_MAX)            ; kind, x, y, w, h, scroll.l, view; the path

save_cfg:
        move.l  a0,-(sp)
        lea     txt_cfg,a0
        bsr     write_cfg
        move.l  (sp)+,a0
        rts

; Save Desktop: the windows kept in desktop.inf, for when NovaOS is switched on
save_desktop:
        move.l  a0,-(sp)
        bsr     save_cfg                        ; (and as they are now)
        lea     txt_desktop,a0
        bsr     write_cfg
        move.l  (sp)+,a0
        rts

; The settings and the windows written to the file A0 (in NovaOS's folder)
write_cfg:
        movem.l d0-d3/a0-a4,-(sp)
        move.l  a0,a4
        lea     cfg_buf,a1
        move.l  #"NOS7",(a1)+
        move.w  new_windows,(a1)+
        move.w  theme,(a1)+                     ; the Control Panel's settings
        move.w  accent,(a1)+
        move.w  dclick,(a1)+
        move.w  tube,(a1)+
        move.w  monitor,(a1)+
        move.w  screen,(a1)+
        move.w  dock_hide,(a1)+
        lea     desk_pic,a0
        moveq   #PATH_MAX/4-1,d0
.pic:   move.l  (a0)+,(a1)+
        dbf     d0,.pic
        move.w  dock_favs,(a1)+                 ; the Dock's favourites
        lea     dock_paths,a0
        move.w  dock_favs,d0
        mulu.w  #PATH_MAX/4,d0
        bra.s   .fnext
.fav:   move.l  (a0)+,(a1)+
.fnext: dbf     d0,.fav
        move.w  zcount,d0                       ; the windows: those shown, then those in the Dock
        add.w   mini_count,d0
        move.w  d0,(a1)+
        lea     zorder,a2
        move.w  zcount,d3
        moveq   #0,d1
        bsr.s   .list
        lea     mini_order,a2
        move.w  mini_count,d3
        moveq   #1,d1
        bsr.s   .list
        move.l  a4,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d3
        move.l  d3,d1
        lea     cfg_buf,a0
        move.l  a1,d2
        sub.l   a0,d2
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d3/a0-a4
        rts
; The D3 windows listed at A2 written at A1, D1 = 1 if they are in the Dock
.list:  bra.s   .next
.win:   moveq   #0,d0
        move.b  (a2)+,d0
        jsr     win_ptr
        move.w  W_KIND(a0),(a1)+
        move.w  W_X(a0),(a1)+
        move.w  W_Y(a0),(a1)+
        move.w  W_W(a0),(a1)+
        move.w  W_H(a0),(a1)+
        move.l  W_SCROLL(a0),(a1)+
        move.w  W_VIEW(a0),(a1)+
        move.w  d1,(a1)+
        lea     W_PATH(a0),a0
        moveq   #PATH_MAX/4-1,d0
.path:  move.l  (a0)+,(a1)+
        dbf     d0,.path
.next:  dbf     d3,.win
        rts

; The file A0 (novaos.cfg, desktop.inf) read: D0 bit 0 its settings, bit 1 its windows (each folder
; read again) → Z clear if it was there
load_cfg:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  d0,d4
        lea     cfg_buf,a1
        move.l  #CFG_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #6,d0
        blt     .none
        lea     cfg_buf,a1
        moveq   #3,d2                           ; NOS7: with the Dock hiding or not
        cmp.l   #"NOS7",(a1)
        beq.s   .four
        moveq   #2,d2                           ; NOS6: with the Dock's favourites and windows
        cmp.l   #"NOS6",(a1)
        beq.s   .four
        moveq   #0,d2                           ; NOS5: with the screen's size
        cmp.l   #"NOS5",(a1)
        beq.s   .five
        cmp.l   #"NOS4",(a1)
        beq.s   .four
        cmp.l   #"NOS3",(a1)+                   ; (before the Control Panel)
        bne     .none
        move.w  (a1)+,d0
        btst    #0,d4
        beq     .wins
        move.w  d0,new_windows
        bra     .wins
.five:  moveq   #1,d2
.four:  addq.l  #4,a1
        move.w  (a1)+,d0
        btst    #0,d4
        beq.s   .nonew
        move.w  d0,new_windows
.nonew:
        lea     theme,a0                        ; the settings, each within its choices
        moveq   #THEMES,d1
        bsr     .setting
        lea     accent,a0
        moveq   #8,d1
        bsr     .setting
        lea     dclick,a0
        moveq   #3,d1
        bsr     .setting
        lea     tube,a0
        moveq   #TUBES,d1
        bsr     .setting
        lea     monitor,a0
        moveq   #MONITORS,d1
        bsr     .setting
        tst.w   d2
        beq.s   .noscreen
        addq.l  #2,a1                           ; (the screen's size: read at the start)
.noscreen:
        cmp.w   #3,d2                           ; NOS7: the Dock always there, or hiding
        blo.s   .nohide
        move.w  (a1)+,d0
        btst    #0,d4
        beq.s   .nohide
        and.w   #1,d0
        move.w  d0,dock_hide
.nohide:
        btst    #0,d4                           ; (the desktop's picture: a setting too)
        bne.s   .takepic
        lea     PATH_MAX(a1),a1
        bra.s   .dock
.takepic:
        lea     desk_pic,a0
        moveq   #PATH_MAX/4-1,d1
.pic:   move.l  (a1)+,(a0)+
        dbf     d1,.pic
        clr.b   desk_pic+PATH_MAX-1
.dock:  cmp.w   #2,d2                           ; NOS6 on: the Dock's favourites, a setting too
        blo.s   .wins
        moveq   #0,d0
        move.w  (a1)+,d0
        cmp.w   #DOCK_FAVS-1,d0
        bhi     .done
        btst    #0,d4
        bne.s   .takefavs
        mulu.w  #PATH_MAX,d0
        add.l   d0,a1
        bra.s   .wins
.takefavs:
        move.w  d0,dock_favs
        lea     dock_paths,a0
        mulu.w  #PATH_MAX/4,d0
        bra.s   .fnext
.fav:   move.l  (a1)+,(a0)+
.fnext: dbf     d0,.fav
.wins:  btst    #1,d4                           ; the windows, if wanted
        beq     .read
        move.w  (a1)+,d3
        cmp.w   #MAX_WIN,d3
        bhi     .done
        bra     .next
.win:   jsr     free_window
        bmi     .done
        jsr     win_ptr
        move.l  a0,a3
        move.w  #1,W_FLAGS(a3)
        move.w  (a1)+,W_KIND(a3)
        move.w  (a1)+,W_X(a3)
        move.w  (a1)+,W_Y(a3)
        move.w  (a1)+,W_W(a3)
        move.w  (a1)+,W_H(a3)
        move.l  (a1)+,W_SCROLL(a3)
        move.w  (a1)+,W_VIEW(a3)
        cmp.w   #2,d2                           ; NOS6 on: whether it is in the Dock
        blo.s   .shownwin
        move.w  (a1)+,W_MINI(a3)
.shownwin:
        move.w  #-1,W_SEL(a3)
        clr.w   W_PRESSED(a3)
        clr.w   W_ZPRESSED(a3)
        clr.w   W_BPRESSED(a3)
        clr.w   W_ZOOMED(a3)
        clr.w   W_COUNT(a3)
        lea     W_PATH(a3),a0
        moveq   #PATH_MAX/4-1,d1
.path:  move.l  (a1)+,(a0)+
        dbf     d1,.path
        clr.b   W_PATH+PATH_MAX-1(a3)
        cmp.w   #KIND_PANEL,W_KIND(a3)          ; the Control Panel: its size, whatever was kept
        bne.s   .notpanel
        move.w  #PANEL_W,W_W(a3)
        move.w  #PANEL_H,W_H(a3)
.notpanel:
        bsr     fit_window
        cmp.w   #KIND_TEXT,W_KIND(a3)
        bne.s   .notext
        bsr     load_text                       ; a text: read again, or gone
        beq.s   .front
.gone:  clr.w   W_FLAGS(a3)
        bra     .next
.notext:
        cmp.w   #KIND_PICTURE,W_KIND(a3)
        bne.s   .notpic
        bsr     load_picture
        beq.s   .front
        bra.s   .gone
.notpic:
        cmp.w   #KIND_MUSIC,W_KIND(a3)
        bne.s   .notsong
        cmp.w   #PLAYER_H,W_H(a3)               ; (an older song window: the player's size)
        bge.s   .tall
        move.w  #PLAYER_W,W_W(a3)
        move.w  #PLAYER_H,W_H(a3)
.tall:  bsr     pl_from_song
        bsr     load_song
        beq.s   .front
        bra.s   .gone
.notsong:
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: loaded again, and opened
        bne.s   .notapp
        bsr     load_app
        bne     .gone
        moveq   #EV_OPEN,d0
        moveq   #0,d1
        moveq   #0,d2
        bsr     app_event
        bra     .front
.notapp:
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .gone
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .front
        move.l  a3,a0
        jsr     load_folder                     ; a folder that is gone: no window
        bmi     .gone
        bsr     hist_start
.front: tst.w   W_MINI(a3)                      ; in the Dock: there, with its picture made small
        beq.s   .shownw
        move.w  #1,W_MINI(a3)
        lea     mini_order,a0
        move.w  mini_count,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,mini_count
        move.l  a3,a0
        jsr     render_window
        bsr     make_thumb
        bra.s   .next
.shownw:
        lea     zorder,a0
        move.w  zcount,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,zcount
.next:  dbf     d3,.win
.read:  moveq   #1,d0                           ; (Z clear: it was there)
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts

; A setting from A1 into A0 if it is below D1 (and the settings are wanted)
.setting:
        move.w  (a1)+,d0
        btst    #0,d4
        beq.s   .wrong
        cmp.w   d1,d0
        bhs.s   .wrong
        move.w  d0,(a0)
.wrong: rts

; Window A3 kept on the screen, whatever size the screen now is
fit_window:
        movem.l d0,-(sp)
        cmp.w   #MIN_W,W_W(a3)
        bge.s   .w0
        move.w  #MIN_W,W_W(a3)
.w0:    move.w  scr_w,d0
        cmp.w   W_W(a3),d0
        bge.s   .w1
        move.w  d0,W_W(a3)
.w1:    cmp.w   #MIN_H,W_H(a3)
        bge.s   .h0
        move.w  #MIN_H,W_H(a3)
.h0:    move.w  scr_h,d0
        sub.w   #MENU_H,d0
        cmp.w   W_H(a3),d0
        bge.s   .h1
        move.w  d0,W_H(a3)
.h1:    move.w  scr_w,d0
        sub.w   #60,d0
        cmp.w   W_X(a3),d0
        bge.s   .xx
        move.w  d0,W_X(a3)
.xx:     cmp.w   #MENU_H,W_Y(a3)
        bge.s   .y0
        move.w  #MENU_H,W_Y(a3)
.y0:    move.w  scr_h,d0
        sub.w   #TITLE_H,d0
        cmp.w   W_Y(a3),d0
        bge.s   .y1
        move.w  d0,W_Y(a3)
.y1:    movem.l (sp)+,d0
        rts

; ════════════════════════════════════════════════════════════════════════
; The pointer, a sprite
; ════════════════════════════════════════════════════════════════════════

draw_pointer:
        movem.l d0/a0-a1,-(sp)
        lea     VID+VID_SPRITE+(SPR_POINTER*VID_SPRITE_SIZE),a1
        lea     pictures+P_POINTER,a0
        move.l  #(P_POINTER_W<<16)|P_POINTER_H,d0
        tst.w   busy
        beq.s   .arrow
        lea     pictures+P_BUSY,a0
        move.l  #(P_BUSY_W<<16)|P_BUSY_H,d0
.arrow: move.l  a0,SPR_IMAGE(a1)
        move.l  d0,SPR_W(a1)
        moveq   #0,d0
        move.w  mouse_x,d0
        tst.w   busy
        beq.s   .xx
        subq.w  #8,d0
.xx:     swap    d0
        move.l  d0,SPR_X(a1)
        moveq   #0,d0
        move.w  mouse_y,d0
        tst.w   busy
        beq.s   .yy
        subq.w  #8,d0
.yy:     swap    d0
        move.l  d0,SPR_Y(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
        movem.l (sp)+,d0/a0-a1
        rts

clear_sprites:
        movem.l d0/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.w   SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        movem.l (sp)+,d0/a0
        rts

; Z set if the texts A0 and A1 are the same
same_text:
        movem.l a0-a1,-(sp)
.cmp:   cmpm.b  (a0)+,(a1)+
        bne.s   .done
        tst.b   -1(a0)
        bne.s   .cmp
.done:  movem.l (sp)+,a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The Dock: the drive and the favourites, the windows put away, and the Trash
; ════════════════════════════════════════════════════════════════════════

; → D0 = the Dock's top on the screen
dock_top:
        move.w  scr_h,d0
        sub.w   #DOCK_GAP+DOCK_H,d0
        rts

; → D0 = the bottom of the room for windows: above the Dock, or the screen's if the Dock hides
usable_bottom:
        tst.w   dock_hide
        beq.s   .dock
        move.w  scr_h,d0
        rts
.dock:  bsr     dock_top
        subq.w  #2,d0
        rts

; Each frame, if the Dock hides: out when the pointer reaches the screen's bottom (or a window is on
; its way into it or out of it, or it is pressed, or its menu is open), away again once the pointer
; is above it; a few lines a frame
dock_auto:
        movem.l d0-d2,-(sp)
        moveq   #0,d2                           ; where it should be: 0 out
        tst.w   dock_hide
        beq.s   .go
        tst.w   anim_win
        bpl.s   .go
        cmp.w   #DRAG_DOCK,drag
        beq.s   .go
        tst.w   dock_menu
        beq.s   .nomenu
        tst.w   menu_open
        bpl.s   .go
        clr.w   dock_menu
.nomenu:
        bsr     dock_top                        ; out: while the pointer is on it …
        tst.w   dock_off
        beq.s   .on
        move.w  scr_h,d0                        ; … away: once it is at the screen's bottom
        subq.w  #2,d0
.on:    cmp.w   mouse_y,d0
        ble.s   .go
        moveq   #DOCK_HIDDEN,d2
.go:    move.w  dock_off,d0
        cmp.w   d2,d0
        beq.s   .done
        blt.s   .down
        sub.w   #DOCK_STEP,d0
        cmp.w   d2,d0
        bge.s   .moved
        move.w  d2,d0
        bra.s   .moved
.down:  add.w   #DOCK_STEP,d0
        cmp.w   d2,d0
        ble.s   .moved
        move.w  d2,d0
.moved: move.w  d0,dock_off
        st      dirty
.done:  movem.l (sp)+,d0-d2
        rts

; Its icons laid out: what each is (dock_kind, dock_ref) and where (dock_ix), centred on the screen
dock_layout:
        movem.l d0-d3/a0-a2,-(sp)
        lea     dock_kind,a0
        lea     dock_ref,a1
        clr.b   (a0)+                           ; the drive
        clr.b   (a1)+
        moveq   #1,d0
        moveq   #0,d1
        bra.s   .fnext
.fav:   move.b  #1,(a0)+                        ; the favourites
        move.b  d1,(a1)+
        addq.w  #1,d0
        addq.w  #1,d1
.fnext: cmp.w   dock_favs,d1
        blo.s   .fav
        move.w  d0,dock_nfav
        lea     mini_order,a2                   ; the windows put away
        moveq   #0,d1
        bra.s   .mnext
.mini:  move.b  #2,(a0)+
        move.b  (a2)+,(a1)+
        addq.w  #1,d0
        addq.w  #1,d1
.mnext: cmp.w   mini_count,d1
        blo.s   .mini
        move.b  #3,(a0)+                        ; the Trash
        clr.b   (a1)+
        addq.w  #1,d0
        move.w  d0,dock_n
        moveq   #DOCK_SLOT,d1                   ; each icon's room: less if they would not fit
        move.w  d0,d2
        mulu.w  #DOCK_SLOT,d2
        add.w   #DOCK_SEP+8+16,d2
        cmp.w   scr_w,d2
        bls.s   .room
        moveq   #0,d1
        move.w  scr_w,d1
        sub.w   #DOCK_SEP+8+16,d1
        divu.w  d0,d1
.room:  move.w  d1,dock_slot
        move.w  d0,d2                           ; its width, and its left
        mulu.w  d1,d2
        add.w   #DOCK_SEP+8,d2
        move.w  d2,dock_w
        move.w  scr_w,d3
        sub.w   d2,d3
        asr.w   #1,d3
        move.w  d3,dock_x
        lea     dock_ix,a0                      ; each icon's room's left
        addq.w  #4,d3
        moveq   #0,d2
.pos:   cmp.w   dock_nfav,d2
        bne.s   .noline
        add.w   #DOCK_SEP,d3
.noline:
        move.w  d3,(a0)+
        add.w   d1,d3
        addq.w  #1,d2
        cmp.w   d0,d2
        blo.s   .pos
        movem.l (sp)+,d0-d3/a0-a2
        rts

; → D0 = the Dock's icon under the pointer, or −1 (N set); D1 = 1 if the pointer is on the Dock
dock_item_at:
        movem.l d2-d3/a0,-(sp)
        moveq   #-1,d0                          ; (not while it is away, or on its way)
        moveq   #0,d1
        tst.w   dock_off
        bne.s   .done
        bsr     dock_top
        move.w  mouse_y,d2
        sub.w   d0,d2
        moveq   #-1,d0
        moveq   #0,d1
        tst.w   d2
        bmi.s   .done
        cmp.w   #DOCK_H,d2
        bge.s   .done
        move.w  mouse_x,d2
        sub.w   dock_x,d2
        bmi.s   .done
        cmp.w   dock_w,d2
        bge.s   .done
        moveq   #1,d1
        lea     dock_ix,a0
        moveq   #0,d3
.item:  cmp.w   dock_n,d3
        bhs.s   .done
        move.w  mouse_x,d2
        sub.w   (a0)+,d2
        bmi.s   .other
        cmp.w   dock_slot,d2
        bge.s   .other
        move.l  d3,d0
        bra.s   .done
.other: addq.w  #1,d3
        bra.s   .item
.done:  tst.w   d0
        movem.l (sp)+,d2-d3/a0
        rts

; The Dock drawn into dock_buf: its panel, its icons (one pressed, or the Trash with an icon over
; it, a little darker), and over it the name of the one pointed at
render_dock:
        movem.l d0-d7/a0-a3,-(sp)
        jsr     blt_wait
        bsr     dock_layout
        move.l  dock_buf,a0
        move.w  scr_w,d0
        move.w  scr_w,d1
        moveq   #DOCK_BUF_H,d2
        jsr     use_canvas
        moveq   #0,d0                           ; see-through, but for what is drawn
        moveq   #0,d1
        move.w  scr_w,d2
        moveq   #DOCK_BUF_H,d3
        moveq   #0,d4
        jsr     fill_rect
        move.w  dock_x,d0                       ; the panel, its edge lit while an icon would
        moveq   #DOCK_LABEL,d1                  ; be kept there
        move.w  dock_w,d2
        moveq   #DOCK_H,d3
        moveq   #C_BORDER,d4
        cmp.w   #2,dock_lit
        bne.s   .edge
        moveq   #C_ACCENT,d4
.edge:  jsr     fill_rect
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_TITLE,d4
        jsr     fill_rect
        subq.w  #1,d0
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        jsr     round_corners
        lea     dock_ix,a0                      ; the line after the favourites
        move.w  dock_nfav,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d0
        subq.w  #(DOCK_SEP/2)+1,d0
        moveq   #DOCK_LABEL+6,d1
        moveq   #1,d2
        moveq   #DOCK_H-12,d3
        moveq   #C_BORDER,d4
        jsr     fill_rect
        moveq   #0,d7                           ; the icons
.item:  cmp.w   dock_n,d7
        bhs     .items
        lea     dock_ix,a0
        move.w  d7,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d5                    ; its room's left
        lea     dock_ref,a0
        moveq   #0,d6
        move.b  (a0,d7.w),d6
        lea     dock_kind,a0
        moveq   #0,d4
        move.b  (a0,d7.w),d4
        cmp.w   dock_press,d7
        beq.s   .lit
        cmp.w   #3,d4
        bne.s   .unlit
        cmp.w   #1,dock_lit
        bne.s   .unlit
.lit:   move.w  d4,-(sp)
        move.w  d5,d0
        addq.w  #1,d0
        moveq   #DOCK_LABEL+2,d1
        move.w  dock_slot,d2
        subq.w  #2,d2
        moveq   #DOCK_H-4,d3
        moveq   #C_GREY,d4
        jsr     fill_rect
        moveq   #C_TITLE,d4
        jsr     round_corners_c
        move.w  (sp)+,d4
.unlit: move.w  dock_slot,d0                    ; its picture, in the middle of its room
        sub.w   #DOCK_ICON,d0
        asr.w   #1,d0
        add.w   d5,d0
        moveq   #DOCK_LABEL+((DOCK_H-DOCK_ICON)/2),d1
        tst.w   d4
        bne.s   .notdrive
        lea     icons+(I_DRIVE*1024),a0
        bra     .draw
.notdrive:
        cmp.w   #1,d4
        bne.s   .notfav
        move.w  d6,d2
        mulu.w  #PATH_MAX,d2
        lea     dock_paths,a0
        add.l   d2,a0
        move.l  d0,-(sp)
        jsr     icon_of
        mulu.w  #1024,d0
        lea     icons,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        bra.s   .draw
.notfav:
        cmp.w   #2,d4
        bne.s   .trash
        cmp.w   anim_win,d6                     ; a window on its way in: there once it is
        bne.s   .thumb
        tst.w   anim_out
        beq.s   .next
.thumb: movem.l d0-d4/a0/a3,-(sp)               ; a thin edge round its small picture
        move.l  d0,d4
        move.l  d6,d0
        jsr     win_ptr
        move.l  a0,a3
        bsr     thumb_size                      ; → D2, D3
        moveq   #DOCK_ICON,d0
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   d4,d0
        subq.w  #1,d0
        moveq   #DOCK_ICON,d4
        sub.w   d3,d4
        asr.w   #1,d4
        add.w   d4,d1
        subq.w  #1,d1
        addq.w  #2,d2
        addq.w  #2,d3
        moveq   #C_BORDERDARK,d4
        jsr     fill_rect
        movem.l (sp)+,d0-d4/a0/a3
        move.w  d6,d2
        mulu.w  #(DOCK_ICON*DOCK_ICON),d2
        lea     thumbs,a0
        add.l   d2,a0
        bra.s   .draw
.trash: lea     icons+(I_TRASH*1024),a0
        tst.w   trash_full
        beq.s   .draw
        lea     icons+(I_TRASHFULL*1024),a0
.draw:  moveq   #DOCK_ICON,d2
        moveq   #DOCK_ICON,d3
        jsr     draw_pic
.next:  addq.w  #1,d7
        bra     .item
.items: move.w  dock_hover,d0                   ; the name of the one pointed at, above it
        bmi     .done
        cmp.w   dock_n,d0
        bhs     .done
        lea     dock_ix,a0
        move.w  d0,d5
        add.w   d5,d5
        move.w  (a0,d5.w),d5
        move.w  dock_slot,d1
        lsr.w   #1,d1
        add.w   d1,d5                           ; its middle
        bsr     dock_name                       ; → A0
        lea     line_buf,a1
        move.w  #240,d0
        moveq   #0,d3
        jsr     fit_text
        lea     line_buf,a0
        jsr     text_width
        add.w   #12,d0
        move.w  d0,d2                           ; the label's width, its left
        move.w  d5,d0
        move.w  d2,d1
        lsr.w   #1,d1
        sub.w   d1,d0
        bpl.s   .l0
        moveq   #0,d0
.l0:    move.w  scr_w,d1
        sub.w   d2,d1
        cmp.w   d1,d0
        ble.s   .l1
        move.w  d1,d0
.l1:    moveq   #1,d1
        moveq   #FONT_H+6,d3
        moveq   #C_BORDER,d4
        jsr     fill_rect
        movem.w d0-d3,-(sp)
        addq.w  #1,d0
        addq.w  #1,d1
        subq.w  #2,d2
        subq.w  #2,d3
        moveq   #C_MENUBAR,d4
        jsr     fill_rect
        movem.w (sp)+,d0-d3
        jsr     round_corners
        addq.w  #6,d0
        addq.w  #3,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        lea     line_buf,a0
        jsr     draw_text
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The name of the Dock's icon D0 → A0
dock_name:
        movem.l d0-d1/a1/a3,-(sp)
        and.l   #$FFFF,d0
        lea     dock_ref,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        lea     dock_kind,a0
        move.b  (a0,d0.w),d0
        lea     txt_drive,a0
        beq.s   .done
        lea     txt_trash,a0
        cmp.b   #3,d0
        beq.s   .done
        cmp.b   #2,d0
        bne.s   .fav
        move.l  d1,d0                           ; a window: its title
        jsr     win_ptr
        move.l  a0,a3
        jsr     window_title
        bra.s   .done
.fav:   move.w  d1,d0                           ; a favourite: the last part of its path
        mulu.w  #PATH_MAX,d0
        lea     dock_paths,a0
        add.l   d0,a0
        bsr     last_part
.done:  movem.l (sp)+,d0-d1/a1/a3
        rts

; The last part of the path A0, without a / at its end → A0 (dock_namebuf)
last_part:
        movem.l d0/a1-a2,-(sp)
        move.l  a0,a2
        move.l  a0,a1
.scan:  move.b  (a1)+,d0
        beq.s   .end
        cmp.b   #'/',d0
        bne.s   .scan
        tst.b   (a1)                            ; a / not at the end: the part after it
        beq.s   .scan
        move.l  a1,a2
        bra.s   .scan
.end:   lea     dock_namebuf,a1
        moveq   #62,d0
.copy:  move.b  (a2)+,(a1)
        beq.s   .copied
        cmp.b   #'/',(a1)
        beq.s   .copied
        addq.l  #1,a1
        dbf     d0,.copy
.copied:
        clr.b   (a1)
        lea     dock_namebuf,a0
        movem.l (sp)+,d0/a1-a2
        rts

; The pointer moved: the name over the Dock's icon under it (none while a menu is open)
dock_hover_check:
        movem.l d0-d1,-(sp)
        moveq   #-1,d0
        tst.w   menu_open
        bpl.s   .set
        bsr     dock_item_at
.set:   cmp.w   dock_hover,d0
        beq.s   .same
        move.w  d0,dock_hover
        bsr     render_dock
        st      dirty
.same:  movem.l (sp)+,d0-d1
        rts

; The button let go after a press on the Dock: on the icon pressed, it is opened
dock_release:
        movem.l d0-d2,-(sp)
        move.w  dock_press,d2                   ; (D1 is dock_item_at's)
        move.w  #-1,dock_press
        bsr     render_dock
        st      dirty
        bsr     dock_item_at
        bmi.s   .done
        cmp.w   d2,d0
        bne.s   .done
        bsr     dock_open
.done:  movem.l (sp)+,d0-d2
        rts

; The Dock's icon D0 opened: the drive, a favourite, a window put away (shown again), the Trash
dock_open:
        movem.l d0-d1/a0,-(sp)
        and.l   #$FFFF,d0
        cmp.w   dock_n,d0
        bhs.s   .done
        lea     dock_ref,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        lea     dock_kind,a0
        move.b  (a0,d0.w),d0
        bne.s   .notdrive
        lea     empty,a0
        jsr     open_window
        bra.s   .done
.notdrive:
        cmp.b   #1,d0
        bne.s   .notfav
        move.w  d1,d0
        mulu.w  #PATH_MAX,d0
        lea     dock_paths,a0
        add.l   d0,a0
        bsr     open_path
        bra.s   .done
.notfav:
        cmp.b   #2,d0
        bne.s   .trash
        move.l  d1,d0
        bsr     restore
        bra.s   .done
.trash: bsr     open_trash
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The file or folder A0 (from the drive's top) kept in the Dock, after the favourites there
dock_add:
        movem.l d0-d1/a0-a1,-(sp)
        lea     dock_paths,a1                   ; there already: nothing
        moveq   #0,d0
.find:  cmp.w   dock_favs,d0
        bhs.s   .new
        bsr     same_text
        beq.s   .done
        lea     PATH_MAX(a1),a1
        addq.w  #1,d0
        bra.s   .find
.new:   cmp.w   #DOCK_FAVS-1,d0
        bhs.s   .full
        moveq   #PATH_MAX-2,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        addq.w  #1,dock_favs
        bsr     render_dock
        st      cfg_dirty
        st      dirty
        bra.s   .done
.full:  bsr     beep
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The favourite the Dock's menu was for (dock_sel) taken out of it
dock_remove:
        movem.l d0-d1/a0-a2,-(sp)
        move.w  dock_sel,d1
        bmi.s   .done
        cmp.w   dock_n,d1
        bhs.s   .done
        lea     dock_kind,a0
        cmp.b   #1,(a0,d1.w)
        bne.s   .done
        lea     dock_ref,a0
        moveq   #0,d0
        move.b  (a0,d1.w),d0
        mulu.w  #PATH_MAX,d0
        lea     dock_paths,a1                   ; those after it moved down
        add.l   d0,a1
        lea     PATH_MAX(a1),a0
        lea     dock_paths+((DOCK_FAVS-1)*PATH_MAX),a2
.move:  cmp.l   a2,a0
        bhs.s   .moved
        move.b  (a0)+,(a1)+
        bra.s   .move
.moved: subq.w  #1,dock_favs
        bsr     render_dock
        st      cfg_dirty
        st      dirty
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; Window D0 put away into the Dock (not an alert or the About box): made small there, and on its
; way into it
minimize:
        movem.l d0-d2/a0-a1/a3,-(sp)
        and.l   #$FF,d0
        bsr     anim_end
        jsr     win_ptr
        move.l  a0,a3
        tst.w   W_FLAGS(a3)
        beq     .done
        tst.w   W_MINI(a3)
        bne     .done
        cmp.w   #KIND_ALERT,W_KIND(a3)
        beq     .cannot
        cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq     .cannot
        cmp.w   edit_win,d0                     ; a name edited in it: kept
        bne.s   .noedit
        move.l  d0,-(sp)
        moveq   #1,d0
        bsr     stop_edit
        move.l  (sp)+,d0
.noedit:
        cmp.w   prompt_win,d0                   ; its status line's question: no longer
        bne.s   .noprompt
        bsr     end_prompt
.noprompt:
        clr.w   W_MPRESSED(a3)
        move.l  a3,a0
        jsr     render_window
        bsr     make_thumb
        bsr     unlist                          ; no longer shown …
        move.w  #1,W_MINI(a3)                   ; … but in the Dock
        lea     mini_order,a0
        move.w  mini_count,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,mini_count
        move.w  d0,anim_win                     ; on its way there, from where it was
        clr.w   anim_frame
        clr.w   anim_out
        lea     anim_from,a1
        bsr     win_rect
        bsr     render_dock                     ; (its place laid out: the last before the Trash)
        move.w  dock_n,d0
        subq.w  #2,d0
        lea     anim_to,a1
        bsr     slot_rect
        jsr     front                           ; the one now in front, drawn as such
        bmi.s   .nofront
        jsr     win_ptr
        jsr     render_window
.nofront:
        st      cfg_dirty
        st      dirty
        bra.s   .done
.cannot:
        bsr     beep
.done:  movem.l (sp)+,d0-d2/a0-a1/a3
        rts

; Window D0 taken out of the Dock and on its way back to where it was, then in front
restore:
        movem.l d0-d2/a0-a1/a3,-(sp)
        and.l   #$FF,d0
        bsr     anim_end
        jsr     win_ptr
        move.l  a0,a3
        tst.w   W_MINI(a3)
        beq.s   .done
        lea     mini_order,a0                   ; where it is in the Dock: where it comes from
        moveq   #0,d1
.find:  cmp.w   mini_count,d1
        bhs.s   .done
        cmp.b   (a0,d1.w),d0
        beq.s   .found
        addq.w  #1,d1
        bra.s   .find
.found: move.l  d0,d2
        move.w  dock_nfav,d0
        add.w   d1,d0
        lea     anim_from,a1
        bsr     slot_rect
        move.l  d2,d0
        bsr     unmini                          ; (the Dock drawn without it)
        lea     anim_to,a1
        bsr     win_rect
        move.w  d0,anim_win
        clr.w   anim_frame
        move.w  #1,anim_out
        st      dirty
.done:  movem.l (sp)+,d0-d2/a0-a1/a3
        rts

; Window D0 no longer in the Dock
unmini:
        movem.l d1/a0,-(sp)
        lea     mini_order,a0
        move.w  mini_count,d1
        subq.w  #1,d1
        bmi.s   .done
.find:  cmp.b   (a0),d0
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .gone
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.gone:  subq.w  #1,mini_count
.done:  jsr     win_ptr
        clr.w   W_MINI(a0)
        bsr     render_dock
        movem.l (sp)+,d1/a0
        rts

; Window D0 taken out of the windows shown (zorder), if it is there
unlist:
        movem.l d1-d2/a0,-(sp)
        move.l  d0,d2
        lea     zorder,a0
        move.w  zcount,d1
        subq.w  #1,d1
        bmi.s   .done
.find:  cmp.b   (a0),d2
        beq.s   .take
        addq.l  #1,a0
        dbf     d1,.find
        bra.s   .done
.take:  subq.w  #1,d1
        bmi.s   .gone
.shift: move.b  1(a0),(a0)+
        dbf     d1,.shift
.gone:  subq.w  #1,zcount
.done:  movem.l (sp)+,d1-d2/a0
        rts

; Window A3's picture made small, as the Dock shows it: its size → D2, D3 (32 its longer side)
thumb_size:
        movem.l d0-d1,-(sp)
        moveq   #DOCK_ICON,d2
        moveq   #DOCK_ICON,d3
        move.w  W_W(a3),d0
        move.w  W_H(a3),d1
        cmp.w   d1,d0
        blo.s   .tall
        mulu.w  d1,d3
        divu.w  d0,d3
        bra.s   .sized
.tall:  mulu.w  d0,d2
        divu.w  d1,d2
.sized: and.l   #$FFFF,d2
        and.l   #$FFFF,d3
        cmp.w   #2,d2
        bhs.s   .wok
        moveq   #2,d2
.wok:   cmp.w   #2,d3
        bhs.s   .hok
        moveq   #2,d3
.hok:   movem.l (sp)+,d0-d1
        rts

; Window D0's picture made small (by the blitter) into its square in thumbs, in the middle of it
make_thumb:
        movem.l d0-d3/a0-a3,-(sp)
        jsr     win_ptr
        move.l  a0,a3
        lea     thumbs,a1
        and.l   #$FF,d0
        mulu.w  #(DOCK_ICON*DOCK_ICON),d0
        add.l   d0,a1
        move.l  a1,a0
        move.w  #((DOCK_ICON*DOCK_ICON)/4)-1,d1
.clr:   clr.l   (a0)+
        dbf     d1,.clr
        bsr     thumb_size                      ; → D2, D3
        moveq   #DOCK_ICON,d0
        sub.w   d2,d0
        asr.w   #1,d0
        ext.l   d0
        add.l   d0,a1
        moveq   #DOCK_ICON,d0
        sub.w   d3,d0
        asr.w   #1,d0
        mulu.w  #DOCK_ICON,d0
        add.l   d0,a1
        jsr     blt_wait
        lea     BLT,a2
        move.l  W_BUF(a3),BLT_SRC(a2)
        moveq   #0,d0
        move.w  W_W(a3),d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  a1,BLT_DST(a2)
        move.l  #DOCK_ICON,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        move.w  W_W(a3),BLT_SRC_W(a2)
        move.w  W_H(a3),BLT_SRC_H(a2)
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)                   ; (its corners' 0s stay see-through)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        jsr     blt_wait
        movem.l (sp)+,d0-d3/a0-a3
        rts

; Window A3's place, cut to the screen → at A1: x, y, w, h
win_rect:
        movem.l d0-d3,-(sp)
        move.w  W_X(a3),d0
        move.w  W_Y(a3),d1
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        jsr     clip_screen
        tst.w   d2
        bgt.s   .wok
        moveq   #1,d2
.wok:   tst.w   d3
        bgt.s   .hok
        moveq   #1,d3
.hok:   movem.w d0-d3,(a1)
        movem.l (sp)+,d0-d3
        rts

; Where window A3's small picture is in the Dock as its icon D0 → at A1: x, y, w, h
slot_rect:
        movem.l d0-d4/a0,-(sp)
        lea     dock_ix,a0
        add.w   d0,d0
        move.w  (a0,d0.w),d4
        move.w  dock_slot,d0
        sub.w   #DOCK_ICON,d0
        asr.w   #1,d0
        add.w   d0,d4                           ; its square's left
        bsr     thumb_size                      ; → D2, D3
        moveq   #DOCK_ICON,d0
        sub.w   d2,d0
        asr.w   #1,d0
        add.w   d4,d0
        move.w  d0,(a1)
        bsr     dock_top
        addq.w  #(DOCK_H-DOCK_ICON)/2,d0
        moveq   #DOCK_ICON,d1
        sub.w   d3,d1
        asr.w   #1,d1
        add.w   d1,d0
        move.w  d0,2(a1)
        move.w  d2,4(a1)
        move.w  d3,6(a1)
        movem.l (sp)+,d0-d4/a0
        rts

; The window on its way into the Dock or out of it there at once: out of it, in front
anim_end:
        movem.l d0/a0,-(sp)
        moveq   #0,d0
        move.w  anim_win,d0
        bmi.s   .done
        move.w  #-1,anim_win
        tst.w   anim_out
        beq.s   .in
        jsr     push_front
        bra.s   .shown
.in:    bsr     render_dock                     ; its small picture there now
.shown: st      dirty
.done:  movem.l (sp)+,d0/a0
        rts

; The window on its way, scaled from anim_from to anim_to as far as it has come (anim_frame):
; faster and faster into the Dock, slower and slower out of it
draw_anim:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d6
        move.w  anim_frame,d6
        lsl.l   #8,d6
        divu.w  #ANIM_FRAMES,d6                 ; 0 – 256
        and.l   #$FFFF,d6
        tst.w   anim_out
        bne.s   .out
        mulu.w  d6,d6
        lsr.l   #8,d6
        bra.s   .eased
.out:   move.w  #256,d5
        sub.w   d6,d5
        mulu.w  d5,d5
        lsr.l   #8,d5
        move.w  #256,d6
        sub.w   d5,d6
.eased: lea     anim_from,a0
        lea     anim_to,a1
        lea     anim_now,a2
        moveq   #3,d7
.part:  move.w  (a0)+,d0
        move.w  (a1)+,d1
        sub.w   d0,d1
        muls.w  d6,d1
        asr.l   #8,d1
        add.w   d0,d1
        move.w  d1,(a2)+
        dbf     d7,.part
        moveq   #0,d0
        move.w  anim_win,d0
        jsr     win_ptr
        move.l  W_BUF(a0),a1
        move.w  W_W(a0),d5
        move.w  W_W(a0),d6
        move.w  W_H(a0),d7
        lea     anim_now,a2
        move.w  (a2)+,d0
        move.w  (a2)+,d1
        move.w  (a2)+,d2
        move.w  (a2)+,d3
        tst.w   d2
        bgt.s   .wok
        moveq   #1,d2
.wok:   tst.w   d3
        bgt.s   .hok
        moveq   #1,d3
.hok:   bsr     screen_blit_scaled
        movem.l (sp)+,d0-d7/a0-a3
        rts

; Picture A1 (D5 a line, D6 × D7) scaled into D0, D1, D2 × D3 on the screen being put together, its
; 0s left out (all of it on the screen)
screen_blit_scaled:
        movem.l d0-d1/a0/a2,-(sp)
        lea     BLT,a2
        jsr     blt_wait
        move.l  a1,BLT_SRC(a2)
        move.l  cv_screen,a0
        mulu.w  scr_w,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0
        move.l  a0,BLT_DST(a2)
        moveq   #0,d0
        move.w  scr_w,d0
        move.l  d0,BLT_DST_STRIDE(a2)
        moveq   #0,d0
        move.w  d5,d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        move.w  d6,BLT_SRC_W(a2)
        move.w  d7,BLT_SRC_H(a2)
        clr.w   BLT_FORMAT(a2)
        move.w  #BLT_MASK,BLT_FLAGS(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        movem.l (sp)+,d0-d1/a0/a2
        rts

; ════════════════════════════════════════════════════════════════════════
; Texts and tables
; ════════════════════════════════════════════════════════════════════════

menu_titles:
        dc.l    txt_m_novaos,txt_m_file,txt_m_edit,txt_m_view,txt_m_source
menu_items:
        dc.l    items_novaos,items_file,items_edit,items_view,items_source
items_novaos:
        dc.w    ACT_ABOUT
        dc.l    txt_i_about
        dc.w    ACT_PANEL
        dc.l    txt_i_panel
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
        dc.w    ACT_NEWFOLDER
        dc.l    txt_i_newfolder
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
items_source:
        dc.w    ACT_NEWBAS
        dc.l    txt_i_newbas
        dc.w    ACT_NEWASM
        dc.l    txt_i_newasm
        dc.w    0
        dc.l    0
        dc.w    ACT_ASSEMBLE
        dc.l    txt_i_assemble
        dc.w    ACT_RUN
        dc.l    txt_i_run
        dc.w    0
        dc.l    0
        dc.w    ACT_SAVE
        dc.l    txt_i_save
        dc.w    0
        dc.l    0
        dc.w    ACT_FIND
        dc.l    txt_i_find
        dc.w    ACT_FINDNEXT
        dc.l    txt_i_findnext
        dc.w    ACT_GOTO
        dc.l    txt_i_goto
        dc.w    -1
items_view:
        dc.w    ACT_ICONS
        dc.l    txt_i_icons
        dc.w    ACT_LISTV
        dc.l    txt_i_listv
        dc.w    0
        dc.l    0
        dc.w    ACT_NEWWIN
        dc.l    txt_i_newwin
        dc.w    -1

; Menus at the pointer (the right button, or Ctrl+click), without their keys
ctx_icons:                                      ; by the icon under the pointer
        dc.l    ctx_plain,ctx_folder,ctx_plain,ctx_source,ctx_source,ctx_textfile,ctx_picture
        dc.l    ctx_plain,ctx_textfile,ctx_plain,ctx_plain
ctx_folder:
        dc.w    ACT_OPEN
        dc.l    txt_i_open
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
        dc.w    ACT_DESKPIC
        dc.l    txt_i_deskpic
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
        dc.w    ACT_NEWBAS
        dc.l    txt_i_newbas
        dc.w    ACT_NEWASM
        dc.l    txt_i_newasm
        dc.w    0
        dc.l    0
        dc.w    ACT_ICONS
        dc.l    txt_i_icons
        dc.w    ACT_LISTV
        dc.l    txt_i_listv
        dc.w    0
        dc.l    0
        dc.w    ACT_UP
        dc.l    txt_i_up
        dc.w    0
        dc.l    0
        dc.w    ACT_PASTE
        dc.l    txt_i_paste
        dc.w    -1
ctx_text:                                       ; a text: the editor's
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
        dc.w    0
        dc.l    0
        dc.w    ACT_ASSEMBLE
        dc.l    txt_i_assemble
        dc.w    ACT_RUN
        dc.l    txt_i_run
        dc.w    0
        dc.l    0
        dc.w    ACT_SAVE
        dc.l    txt_i_save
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
        dc.w    -1
ctx_drive:
        dc.w    ACT_OPENDESK
        dc.l    txt_i_open
        dc.w    -1
ctx_dock:                                       ; the Dock's icons, by their kind
        dc.l    ctx_dockdrive,ctx_dockfav,ctx_dockwin,ctx_docktrash
ctx_dockdrive:
        dc.w    ACT_DOCKOPEN
        dc.l    txt_i_open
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
        dc.b    "n68s",0,I_MUSIC
        dc.b    "amostrk",0,I_MUSIC
        dc.b    "amosinst",0,I_MUSIC
        dc.b    "wav",0,I_MUSIC
        dc.b    "mod",0,I_MUSIC
        dc.b    "xm",0,I_MUSIC
        dc.b    "ym",0,I_MUSIC
        dc.b    "sid",0,I_MUSIC
        dc.b    0

txt_m_novaos:   dc.b    "NovaOS",0
txt_m_file:     dc.b    "File",0
txt_i_about:    dc.b    "About NovaOS",0
txt_i_list:     dc.b    "Program List",0
txt_i_open:     dc.b    "Open",0
txt_i_close:    dc.b    "Close Window",9,"Cmd+W",0
txt_i_minimize: dc.b    "Minimize",9,"Cmd+M",0
txt_i_remove:   dc.b    "Remove from Dock",0
txt_i_up:       dc.b    "Enclosing Folder",0
txt_i_back:     dc.b    "Back",9,"Cmd+[",0
txt_i_fwd:      dc.b    "Forward",9,"Cmd+]",0
txt_i_drive:    dc.b    "Nova HD",0
txt_m_view:     dc.b    "View",0
txt_i_icons:    dc.b    "as Icons",0
txt_i_listv:    dc.b    "as List",0
txt_i_newwin:   dc.b    "Folders in New Windows",0
txt_i_newfolder:
                dc.b    "New Folder",9,"Shift+Cmd+N",0
txt_i_rename:   dc.b    "Rename",9,"F2",0
txt_i_duplicate:
                dc.b    "Duplicate",9,"Cmd+D",0
txt_i_trash:    dc.b    "Move to Trash",9,"Cmd+Backspace",0
txt_m_source:   dc.b    "Source",0
txt_m_edit:     dc.b    "Edit",0
txt_i_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_i_redo:     dc.b    "Redo",9,"Shift+Cmd+Z",0
txt_i_cut:      dc.b    "Cut",9,"Cmd+X",0
txt_i_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_i_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_i_selall:   dc.b    "Select All",9,"Cmd+A",0
txt_i_newbas:   dc.b    "New Basic Program",0
txt_i_newasm:   dc.b    "New Assembler Source",0
txt_untitled_file:
                dc.b    "untitled",0
ext_dotbas:     dc.b    ".bas",0
ext_dots:       dc.b    ".s",0
ext_dotn68:     dc.b    ".n68",0
txt_i_assemble: dc.b    "Assemble",9,"Alt+A",0
txt_i_run:      dc.b    "Run",9,"Alt+X",0
txt_i_save:     dc.b    "Save",9,"Alt+S",0
txt_i_find:     dc.b    "Find...",9,"Alt+F",0
txt_i_findnext: dc.b    "Find Next",9,"Alt+N",0
txt_i_goto:     dc.b    "Go to Line...",9,"Alt+G",0
txt_saved:      dc.b    "Saved.",0
txt_notsaved:   dc.b    "It could not be saved.",0
txt_built:      dc.b    "Built, no errors.",0
txt_notfound:   dc.b    "Not found.",0
txt_toolarge:   dc.b    "Too large to be changed.",0
txt_ed_line:    dc.b    "Line ",0
txt_ed_col:     dc.b    ", column ",0
txt_ed_find:    dc.b    "Find:",0
txt_ed_goto:    dc.b    "Go to line:",0
txt_save_q:     dc.b    "Save the changes to ",0
txt_save_q2:    dc.b    "If you do not, they are lost.",0
txt_dontsave:   dc.b    "Don't Save",0
txt_save_title: dc.b    "Not Saved",0
txt_save:       dc.b    "Save",0
txt_i_empty:    dc.b    "Empty Trash",0
txt_i_astext:   dc.b    "Open as Text",0
txt_i_panel:    dc.b    "Control Panel",0
txt_i_deskpic:  dc.b    "Use as Desktop Picture",0
txt_p_desktop:  dc.b    "Desktop",0
txt_p_picture:  dc.b    "Picture",0
txt_p_drag:     dc.b    "Drag a picture here:",0
txt_p_drag2:    dc.b    "a PNG or a .n68i",0
txt_p_accent:   dc.b    "Accent Colour",0
txt_p_dclick:   dc.b    "Double-Click Speed",0
txt_p_tube:     dc.b    "Picture Tube",0
txt_p_monitor:  dc.b    "Monitor",0
txt_p_screen:   dc.b    "Screen",0
txt_p_dock:     dc.b    "Dock",0
txt_s_always:   dc.b    "Always",0
txt_s_autohide: dc.b    "Auto-hide",0
txt_s_640:      dc.b    "640 x 360",0
txt_s_1280:     dc.b    "1280 x 720",0
txt_s_480:      dc.b    "640 x 480 (4:3)",0
txt_s_default:  dc.b    "Default",0
txt_s_off:      dc.b    "Off",0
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
txt_copy:       dc.b    " copy",0
txt_empty_title:
                dc.b    "Empty Trash",0
txt_ask1:       dc.b    "Empty the Trash?",0
txt_ask2:       dc.b    "What is in it is erased for good.",0
txt_cancel:     dc.b    "Cancel",0
txt_h_name:     dc.b    "Name",0
txt_h_size:     dc.b    "Size",0
txt_h_date:     dc.b    "Modified",0
txt_dashes:     dc.b    "--",0
txt_play:       dc.b    "Play",0
txt_pl_back:    dc.b    "<<",0
txt_pl_fwd:     dc.b    ">>",0
txt_pl_empty:   dc.b    "Drag songs or a folder of them here",0
txt_stop:       dc.b    "Stop",0
txt_stopped:    dc.b    "Stopped",0
txt_position:   dc.b    "Position ",0
txt_of:         dc.b    " of ",0
txt_row:        dc.b    ", row ",0
ext_png:        dc.b    "png",0
ext_app:        dc.b    "app",0
ext_n68i:       dc.b    "n68i",0
ext_n68s:       dc.b    "n68s",0
song_exts:      dc.b    "n68s",0,"amostrk",0,"mod",0,"xm",0,"ym",0,"sid",0,0    ; the songs the player plays
txt_drive:      dc.b    "Nova HD",0
txt_about_title:
                dc.b    "About NovaOS",0
txt_a1:         dc.b    "NovaOS 0.3",0
txt_a2:         dc.b    "A desktop for Nova 68",0
txt_a3:         dc.b    "68040 - 128 MB",0
txt_ok:         dc.b    "OK",0
txt_cfg:        dc.b    "novaos.cfg",0
txt_desktop:    dc.b    "desktop.inf",0
txt_i_savedesk: dc.b    "Save Desktop",0
empty:          dc.b    0
        even

        data
palette:    incbin  "palette.bin"
font:       incbin  "font.bin"
        even
icons:      incbin  "icons.bin"
pictures:   incbin  "pictures.bin"
dither:     incbin  "dither.bin"
        even

        bss
CFG_SIZE        equ     (8+12+2+PATH_MAX+2+((DOCK_FAVS-1)*PATH_MAX)+(MAX_WIN*(CFG_WIN+2)))
frame:      ds.l    1
heap:       ds.l    1
app_mem:    ds.l    1                           ; the apps' rooms, APP_ROOM for each window
app_path:   ds.b    PATH_MAX+2
app_peek:   ds.l    8                           ; a program's header and its first long: "NAPP"?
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
repeat_at:  ds.l    1
edit_pending:
            ds.l    1                           ; a slow second click on a name: renamed at this frame
edit_t0:    ds.l    1                           ; the edit's last change: its cursor shows from then
double_time:
            ds.l    1
clip_buf:   ds.l    1                           ; the clipboard: its bytes, how many
clip_len:   ds.l    1                           ; frames between the clicks of a double-click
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
mouse_x:    ds.w    1
mouse_y:    ds.w    1
buttons:    ds.w    1
rbutton:    ds.w    1                           ; the right button, as it was
ctx_held:   ds.w    1                           ; a menu at the pointer opened by a button held: 2 the right, 1 Ctrl+click
ctx_items:  ds.l    1                           ; its items
song_buf:   ds.l    1                           ; the song that plays
hist_tmp:   ds.b    PATH_MAX                    ; (a folder window's path, kept a moment)
pl_count:   ds.w    1                           ; the player's list: how many songs …
pl_cur:     ds.w    1                           ; … the one it is at …
pl_top:     ds.w    1                           ; … the first row shown …
pl_tmp:     ds.b    PATH_MAX*2                  ; (a path being made)
pl_dir:     ds.b    PATH_MAX                    ; (the folder they are taken from)
pl_paths:   ds.b    PL_MAX*PATH_MAX             ; … and their paths
fclip_has:  ds.w    1                           ; a file cut or copied, to be pasted:
fclip_move: ds.w    1                           ; (1 cut: moved)
drag_list:  ds.w    1                           ; the files dragged: how many, and each
            ds.b    FL_MAX*FL_ITEM
clip_list:  ds.w    1                           ; the files cut or copied
            ds.b    FL_MAX*FL_ITEM
ctx_at_x:   ds.w    1                           ; where it opens: at the pointer, or under a box
ctx_at_y:   ds.w    1
ctx_flip:   ds.w    1                           ; (the box's height, to be above it instead)
ctx_minw:   ds.w    1                           ; as wide as the box, at least
drop_items: ds.w    3*8+1                       ; a list's items, made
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
list_size:  ds.w    1
list_date:  ds.w    1
clock:      ds.w    1
busy:       ds.w    1
playing:    ds.w    1                           ; the window whose song plays, −1 = none
trash_full: ds.w    1
theme:      ds.w    1                           ; the Control Panel's settings: the desktop's colours,
accent:     ds.w    1                           ; the accent, the double-click (0 slow – 2 fast),
dclick:     ds.w    1                           ; the picture tube (0 the user's, 1 off, 2– a look)
tube:       ds.w    1                           ; and the monitor (0 the user's, 1 none, 2– one)
monitor:    ds.w    1
screen:     ds.w    1                           ; the screen's size: 0 640 × 360, 1 1280 × 720, 2 640 × 480
seg_w:      ds.w    1
seg_n:      ds.w    1
seg_c:      ds.w    1
desk_has:   ds.w    1                           ; the desktop's picture: read, its size,
desk_pw:    ds.w    1
desk_ph:    ds.w    1
desk_tiled: ds.w    1                           ; small: tiled; or as large as covers the screen,
cov_w:      ds.w    1                           ; cut off as much at the left and the top
cov_h:      ds.w    1
cov_x:      ds.w    1
cov_y:      ds.w    1
panel_lit:  ds.w    1                           ; a picture dragged over the Control Panel's desktop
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
edit_blink: ds.w    1
edit_box:   ds.w    4                           ; where its box is, in the window
edit_pend_win:
            ds.w    1
prompt_win: ds.w    1                           ; the text whose status line asks, −1 = none
prompt_kind:
            ds.w    1                           ; 1 find, 2 go to a line
save_win:   ds.w    1                           ; the text asked about (changes not saved)
find_len:   ds.w    1
undoing:    ds.w    1                           ; edits being undone or done again: not kept
edit_pend_entry:
            ds.w    1
png_file:   ds.l    1
png_idat:   ds.l    1
png_raw:    ds.l    1
png_out:    ds.l    1
png_w:      ds.l    1
png_h:      ds.l    1
png_row:    ds.l    1
png_rows:   ds.l    1
png_bpp:    ds.w    1
png_depth:  ds.w    1
png_ctype:  ds.w    1
png_pal:    ds.l    256
inf_sp:     ds.l    1
inf_start:  ds.l    1
inf_end:    ds.l    1
inf_lencode:
            ds.w    16+320+512
inf_distcode:
            ds.w    16+320+512
inf_lengths:
            ds.w    320
inf_offs:   ds.w    17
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
cfg_dirty:  ds.b    1                           ; the windows changed since novaos.cfg was written
clock_text: ds.b    8
line_buf:   ds.b    64
title_buf:  ds.b    64
path_buf:   ds.b    PATH_MAX*2
src_buf:    ds.b    PATH_MAX*2                  ; file operations: the path from …
dst_buf:    ds.b    PATH_MAX*2                  ; … the path to …
dst_dir:    ds.b    PATH_MAX*2                  ; … in this folder
path_tmp:   ds.b    PATH_MAX*2
op_name:    ds.b    80                          ; the name it got
name_buf:   ds.b    80
sel_name:   ds.b    80
edit_buf:   ds.b    64
edit_old:   ds.b    64
info_buf:   ds.b    ENTRY
utf_buf:    ds.b    4
grad4:      ds.b    4
find_text:  ds.b    64                          ; the text found last, as typed
find_low:   ds.b    64                          ; and as lower case
ind_buf:    ds.b    80                          ; a new line's start
desk_pic:   ds.b    PATH_MAX                    ; the desktop's picture, from the drive's top
build_src:  ds.b    PATH_MAX                    ; the source built last (from the drive's top)
        even
build_msg:  ds.b    HOST_BUILD_SIZE             ; its errors: the line.l, then the text
file_buf:   ds.b    PATH_MAX+2
text_buf:   ds.b    TEXT_COLS*3+8
        even
wins:       ds.b    MAX_WIN*W_SIZE
cfg_buf:    ds.b    CFG_SIZE
        even
list:       ds.l    (720*6)+1                   ; three colours a line, up to 720 lines
