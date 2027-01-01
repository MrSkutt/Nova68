; Browser: web pages, Gemini and Gopher pages, FTP and SFTP folders, read in NovaOS, an app (see the manual's Apps).
;
; The computer Nova 68 runs on fetches the pages (HOST_NETGET, HOST_NETDONE) and makes them the
; Markdown Help lays out (system/markdown.s): a web page's text (its HTML read by the host: no scripts are
; run), Gemtext's lines, a Gopher menu's items, an FTP folder's files, each link a whole address. While a page comes the window goes on; it shows the page when it is there.
;
; At the top: Home (its own page of places to start), Back, Reload and the address. A press on the
; address, Cmd+L or a letter typed edits it; Return goes there, Esc leaves it as it was. An address
; without https://, gemini://, gopher:// or ftp:// is taken as the web's (https://). A page that asks for a text (a search) has
; the address field ask for it, Return sends it (a password shown as *s). A link pressed goes there. A file that is no page
; is asked about first: Download (into /Downloads), Download As... (the file sheet, files.s) or
; Cancel; then Open, Unpack (an archive, beside it) and Show in Folder. An FTP folder has Upload a
; file here... (the file sheet: the file chosen sent there, HOST_NETPUT), and a file dropped on the
; window is sent there too. Backspace and Cmd+[
; go back, Cmd+R again; in the address the arrows, Home and End move, Delete too, and Cmd+C, X and V
; copy, cut and paste (the ROM's field, ROM_GUIFIELDKEY); the right button (or Ctrl+click) on a link
; has Open, Download As... and Copy Address, elsewhere Back, Reload and Copy Page Address; the wheel, the arrows, Page Up and Down,
; Home, End and Space scroll. The address shown is kept with the window.
;
; A web page's pictures are drawn in it (PNG, JPEG and GIF): each is a line of its own in the Markdown,
; [![what it shows](its address)](where a press on it goes), and the host fetches and reads it
; (HOST_NETPICTURE), a few at once while the page is read, made smaller to fit the text's width. Its
; pixels are made NovaOS's colours here (the cube's, the two nearest mixed by their place), the page
; is laid out again with it (markdown.s asks pic_hook at each picture's line), and what is seen stays
; where it is. Until it is there, and if it cannot be had, what it shows stands for it.
;
; Where the computer can lay a web page out as it looks (HOST_NETVIEW: a Mac's own WebKit, the page's scripts
; not run), Text | Page beside the buttons chooses how web pages are shown. A page as it looks is the host's
; picture of it: the rows seen are written by the host straight into the window's pixels as it is scrolled
; (HOST_NETVIEWROWS), and a press is the link at that place (HOST_NETVIEWLINK). It is laid out for the window's width, again when
; that has been another for a while. What cannot be shown so (a file, no answer) is fetched as text.
;
; Build:  rmac -p -m68040 -i../../../sdk -o browser.app browser.s

        include "nova68.i"
        include "../markdown.i"

W               equ     600                     ; its contents' size, at first
H               equ     380
BAR_H           equ     32                      ; its buttons and the address
BTN_Y           equ     5
BTN_H           equ     22
FIELD_X         equ     186                     ; the address: after the buttons …
SEG_X           equ     184                     ; … or after Text | Page
SEG_W           equ     44
VIEW_INFO       equ     8+NET_URL+256           ; what the host tells of it: width.w, rows.l, address, title
VIEW_WAIT       equ     30                      ; frames the window is another width before it is laid out for it
K_VIEW          equ     1                       ; in the keep block: 1 the page view chosen
FILE_MAX        equ     $200000                 ; a page's Markdown, at most
HIST_N          equ     32                      ; the way back: each an address and its scroll
HIST_SIZE       equ     (NET_URL+4)
QUERY_MAX       equ     400
K_URL           equ     4                       ; in the keep block: the address (no file before)
KEY_L           equ     $0F                     ; (the keys it uses beyond nova68.i's)
KEY_R           equ     $15
PICS_MAX        equ     40                      ; a page's pictures: so many are drawn …
PIC_MOSTW       equ     400                     ; … no larger than this across (or than the text is wide) …
PIC_MOSTH       equ     300                     ; … or down …
PIC_LEAST       equ     32                      ; … and none smaller than this (an ornament)
PIC_ROOM        equ     (PIC_MOSTW*PIC_MOSTH*4)+16 ; what the host puts one in: width.w, height.w, a long a pixel
PIC_BUDGET      equ     $800000                 ; their pixels, all together, at most
PIC_ATONCE      equ     4                       ; as many are waited for at once
PIC_TOOK        equ     4                       ; the frames a picture made NovaOS's colours counts as
CUBE_TAB        equ     64*256                  ; a table of pic_cube's: 64 places, 256 strengths
PIC_HOLD        equ     25                      ; frames between two times the page is laid out again
PIC_CUBE        equ     76                      ; NovaOS's colours for pictures: 76 + red·30 + green·5 + blue
PX_KEY          equ     0                       ; L  where its line is in the page's text
PX_PTR          equ     4                       ; L  its pixels (0: none)
PX_STATE        equ     8                       ; W  0 to be asked for, 1 asked for, 2 there, 3 there and
                                                ;    asked for again (another width), -1 not to be had
PX_W            equ     10                      ; W
PX_H            equ     12                      ; W
PX_ASKED        equ     14                      ; W  the width it was made to fit
PX_WANT         equ     16                      ; W  the width it is to fit now
PX_SIZE         equ     18

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (FILE_MAX+16)+MD_MEMORY+PIC_ROOM+(CUBE_TAB*3)
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    keep
        dc.l    APPF_SIZE|APPF_RIGHT|APPK_INTERNET

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     dropped
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: its memory shared out, its own page shown, or (NovaOS starting again) the page it had
open:   move.l  d1,d7
        lea     room,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX+16,a0
        bsr     md_init
        move.l  a0,picbuf
        add.l   #PIC_ROOM,a0
        move.l  a0,cube
        bsr     cube_tabs
        move.l  #pic_hook,md_pictures
        clr.w   n_pics
        clr.l   pics_bytes
        move.w  #W,win_w
        move.w  #H,win_h
        clr.w   hist_n
        clr.w   editing
        clr.w   loading
        clr.w   viewing
        clr.w   view_lost
        clr.w   view_skip
        clr.w   page_mode
        clr.w   view_can
        move.l  #FIELD_X,field_x
        clr.l   HOST+HOST_ARG0                  ; can pages be shown as they look here? (asked for none:
        move.l  #HOST_NETVIEW,HOST+HOST_CMD     ; a bad argument where they can)
        cmp.l   #ERR_BAD_ARG,HOST+HOST_RESULT
        bne.s   .views
        move.w  #1,view_can
        move.l  #SEG_X+(SEG_W*2)+8,field_x
        tst.l   d7                              ; (NovaOS starting again: the view it had)
        beq.s   .views
        cmp.b   #1,keep+K_VIEW
        bne.s   .views
        move.w  #1,page_mode
.views: move.b  page_mode+1,keep+K_VIEW
        tst.l   d7
        beq.s   .home
        tst.b   keep+K_URL
        beq.s   .home
        lea     keep+K_URL,a0
        lea     url,a1
        bsr     copy_str
        clr.b   keep                            ; (no file)
        clr.l   want_scroll
        sub.l   a1,a1
        bsr     fetch
        bra     none
.home:  clr.b   keep
        clr.b   keep+K_URL
        bsr     show_home
        bra     none

; ── Pages ───────────────────────────────────────────────────────────────────

; Its own page: where to start
show_home:
        movem.l a0-a1,-(sp)
        clr.b   url
        lea     txt_home,a0
        bsr     show_text
        lea     txt_title,a0
        bsr     set_title
        movem.l (sp)+,a0-a1
        rts

; The Markdown A0 shown (copied into fbuf), from its top
show_text:
        movem.l a0-a1,-(sp)
        move.l  fbuf,a1
        bsr     copy_str
        clr.b   (a1)
        clr.w   loading
        clr.w   viewing
        bsr     pics_forget
        bsr     layout
        clr.l   scroll
        movem.l (sp)+,a0-a1
        rts

; The page at url fetched, with the search's text A1 (or 0): the host fetches it while NovaOS goes on
fetch:  movem.l d0/a0,-(sp)
        tst.w   view_skip                       ; (it could not be shown as it looks: as text)
        bne     .text
        tst.w   page_mode                       ; the page as it looks, where that is chosen: asked for
        beq     .text                           ; first (a search's text goes with the text's fetch)
        move.l  a1,d0
        bne     .text
        move.l  #url,HOST+HOST_ARG0
        moveq   #0,d0
        move.w  win_w,d0
        sub.l   #SB_W,d0
        move.l  d0,HOST+HOST_ARG3
        move.l  #HOST_NETVIEW,HOST+HOST_CMD
        cmp.l   #1,HOST+HOST_RESULT
        bne     .text                           ; (no address of the web's: as text)
        move.w  d0,view_asked
        move.w  d0,view_want
        clr.w   view_wait
        move.w  #2,loading
        lea     txt_loading,a0
        bsr     set_title
        bra     .done
.text:  clr.w   view_skip
        move.l  #url,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #FILE_MAX,HOST+HOST_ARG2
        move.l  a1,HOST+HOST_ARG3
        move.l  #HOST_NETGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #1,d0
        beq.s   .started
        lea     txt_nonet,a0                    ; no net here (a web browser), or not an address
        cmp.l   #ERR_NO_NET,d0
        beq.s   .shown
        lea     txt_bad,a0
.shown: bsr     show_text
        lea     txt_title,a0
        bsr     set_title
        bra.s   .done
.started:
        move.w  #1,loading
        lea     txt_loading,a0
        bsr     set_title
.done:  movem.l (sp)+,d0/a0
        rts

; Each frame: the page asked for, if it is there
tick:   tst.w   loading
        beq     idle_tick
        cmp.w   #2,loading
        beq     view_tick
        move.l  #HOST_NETDONE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #1,d0
        beq     none                            ; (still coming)
        clr.w   loading
        clr.w   viewing
        tst.l   d0
        bmi     .fail
        move.l  d0,d7
        bsr     pics_forget
        bsr     layout
        move.l  want_scroll,scroll
        bsr     page_title
        lea     url,a0                          ; its address kept with the window, if it fits
        bsr     length
        clr.b   keep+K_URL
        cmp.l   #APP_KEEPSIZE-K_URL-1,d0
        bhs.s   .kept
        lea     keep+K_URL,a1
        bsr     copy_str
.kept:  cmp.l   #3,d7                           ; a file, kept by the host: its page asks what to do
        bne.s   .page
        lea     txt_t_file,a0
        bsr     set_title
        tst.w   save_as                         ; (Download As... from the link's menu: the sheet)
        beq     redraw
        clr.w   save_as
        bra     save_as_sheet
.page:  clr.w   save_as
        clr.w   secret
        cmp.l   #4,d7                           ; a text not to be shown (a password): as *s
        bne.s   .shown
        move.w  #1,secret
        moveq   #2,d7
.shown: cmp.l   #2,d7                           ; it asks for a text: the field asks for it
        bne     redraw
        move.w  #2,editing
        clr.b   field
        clr.l   fcur
        bra     redraw
.fail:  lea     txt_bad,a0
        bsr     show_text
        bra     redraw

; Nothing is asked for: a text's pictures; or a page as it looks had again, when the host has it no more
; (a state loaded) or the window has been another width for a while
idle_tick:
        tst.w   viewing
        beq     pics_tick
        tst.w   view_lost
        bne.s   .again
        moveq   #0,d0
        move.w  win_w,d0
        sub.w   #SB_W,d0
        cmp.w   view_asked,d0
        beq.s   .same
        cmp.w   view_want,d0                    ; (still being made another: not yet)
        beq.s   .waited
        move.w  d0,view_want
.same:  clr.w   view_wait
        bra     none
.waited:
        addq.w  #1,view_wait
        cmp.w   #VIEW_WAIT,view_wait
        blo     none
.again: clr.w   view_lost
        move.l  scroll,want_scroll
        sub.l   a1,a1
        bsr     fetch
        bra     redraw

; A page asked for as it looks: there, or not to be had so (then as text)
view_tick:
        move.l  #view_info,HOST+HOST_ARG1
        move.l  #VIEW_INFO,HOST+HOST_ARG2
        move.l  #HOST_NETVIEWDONE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #1,d0
        beq     none                            ; (still coming)
        tst.l   d0
        bmi     .text
        clr.w   loading
        bsr     pics_forget                     ; (the text's pictures go with the text)
        move.w  #1,viewing
        clr.w   view_lost
        clr.w   save_as
        clr.w   secret
        lea     view_info,a0
        move.w  (a0)+,view_w
        move.l  (a0)+,d0
        move.l  d0,view_rows
        sub.l   #MARGIN,d0                      ; (its end counted as the text's is)
        move.l  d0,total_h
        tst.b   (a0)                            ; its address, where it ended (none: too long, the one asked for)
        beq.s   .asked
        lea     url,a1
.addr:  move.b  (a0)+,(a1)+
        bne.s   .addr
        bra.s   .title
.asked: addq.l  #1,a0
.title: tst.b   (a0)                            ; its title, or its address
        bne.s   .named
        lea     url,a0
.named: bsr     set_title
        move.l  want_scroll,scroll
        bsr     clamp_scroll
        lea     url,a0                          ; its address kept with the window, if it fits
        bsr     length
        clr.b   keep+K_URL
        cmp.l   #APP_KEEPSIZE-K_URL-1,d0
        bhs     redraw
        lea     keep+K_URL,a1
        bsr     copy_str
        bra     redraw
.text:  move.w  #1,view_skip
        sub.l   a1,a1
        bsr     fetch
        bra     redraw

; To the address A0 (from a link, or typed), with the search's text A1 (or 0): where it was kept to
; come back to
go_to:  movem.l a0-a1,-(sp)
        bsr     hist_push
        movem.l (sp),a0-a1
        cmp.l   #url,a0
        beq.s   .same
        move.l  a1,-(sp)
        lea     url,a1
        bsr     copy_str
        move.l  (sp)+,a1
.same:  clr.l   want_scroll
        bsr     fetch
        movem.l (sp)+,a0-a1
        rts

; Home: its own page, where it was kept to come back to
go_home:
        bsr     hist_push
        bsr     show_home
        bra     redraw

; The way back: the address now (none: its own page) and the scroll kept
hist_push:
        movem.l d0/a0-a1,-(sp)
        cmp.w   #HIST_N,hist_n
        blo.s   .room
        lea     hist,a1                         ; (full: the oldest forgotten)
        lea     HIST_SIZE(a1),a0
        move.w  #((HIST_N-1)*HIST_SIZE)/4-1,d0
.down:  move.l  (a0)+,(a1)+
        dbf     d0,.down
        subq.w  #1,hist_n
.room:  move.w  hist_n,d0
        mulu.w  #HIST_SIZE,d0
        lea     hist,a1
        add.l   d0,a1
        move.l  scroll,(a1)+
        lea     url,a0
        bsr     copy_str
        addq.w  #1,hist_n
        movem.l (sp)+,d0/a0-a1
        rts

; Back: where it was before, fetched again at the scroll it had
back:   tst.w   hist_n
        beq     beep_none
        clr.w   editing
        subq.w  #1,hist_n
        move.w  hist_n,d0
        mulu.w  #HIST_SIZE,d0
        lea     hist,a0
        add.l   d0,a0
        move.l  (a0)+,want_scroll
        tst.b   (a0)
        bne.s   .page
        bsr     show_home
        move.l  want_scroll,scroll
        bra     redraw
.page:  lea     url,a1
        bsr     copy_str
        sub.l   a1,a1
        bsr     fetch
        bra     redraw

; Reload: the page fetched again, at the scroll it has
reload: clr.w   editing
        tst.b   url
        bne.s   .page
        bsr     show_home
        bra     redraw
.page:  move.l  scroll,want_scroll
        sub.l   a1,a1
        bsr     fetch
        bra     redraw

; Link D0 followed: a page's address, the browser's own (nova:…), or a file or folder on the
; drive ("/Downloads/…": opened)
follow: move.l  d0,d1
        mulu.w  #LINK_SIZE,d1
        move.l  links,a0
        add.l   d1,a0
        clr.w   editing
        cmp.b   #'/',(a0)
        beq.s   .file
        lea     txt_nova,a1
        bsr     starts
        beq     own_link
        sub.l   a1,a1
        bsr     go_to
        bra     redraw
.file:  lea     path_buf,a1                     ; (its %20s spaces again)
.unesc: move.b  (a0)+,d0
        beq.s   .open
        cmp.b   #'%',d0
        bne.s   .put
        cmp.b   #'2',(a0)
        bne.s   .put
        cmp.b   #'0',1(a0)
        bne.s   .put
        addq.l  #2,a0
        moveq   #' ',d0
.put:   move.b  d0,(a1)+
        bra.s   .unesc
.open:  clr.b   (a1)
        cmp.b   #'/',-1(a1)                     ; (a folder: without its last /)
        bne.s   .opened
        cmp.l   #path_buf+1,a1
        bls.s   .opened
        clr.b   -1(a1)
.opened:
        lea     path_buf,a0
        move.l  #APP_OPEN|APP_REDRAW,d0
        rts

; The browser's own links (A0 after nova:): what to do with a file the host keeps
own_link:
        lea     txt_l_download,a1
        bsr     starts
        beq.s   .download
        lea     txt_l_saveas,a1
        bsr     starts
        beq.s   .saveas
        lea     txt_l_unpack,a1
        bsr     starts
        beq     unpack
        lea     txt_l_upload,a1
        bsr     starts
        beq     upload_sheet
        lea     txt_l_cancel,a1                 ; Cancel: forgotten, and back
        bsr     starts
        bne     none
        clr.l   HOST+HOST_ARG0
        move.l  #HOST_NETSAVE,HOST+HOST_CMD
        bra     back
.download:                                      ; into /Downloads, a name of its own
        lea     txt_downloads,a0
        lea     saved_path,a1
        bsr     copy_str
        moveq   #2,d1
        bra     save_file
.saveas:
save_as_sheet:
        lea     txt_downloads,a0                ; where it would go, its name in the sheet
        lea     saved_path,a1
        bsr     copy_str
        move.l  #saved_path,HOST+HOST_ARG0
        clr.l   HOST+HOST_ARG1
        clr.l   HOST+HOST_ARG2
        move.l  #4,HOST+HOST_ARG3
        move.l  #HOST_NETSAVE,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi     beep_none
        moveq   #FS_SAVE,d0
        moveq   #1,d1
        lea     saved_path,a0
        sub.l   a1,a1
        lea     txt_t_saveas,a2
        bsr     fs_start
        bra     redraw

; The sheet's place chosen (A0, D1 what for): the file saved there (over one there: the sheet
; asked), or the file chosen sent into the FTP folder shown
fs_chosen:
        cmp.l   #2,d1
        beq     upload
        lea     saved_path,a1
        bsr     copy_str
        moveq   #1,d1
        bra     save_file

fs_cancelled:
        bra     redraw

; Z set if the page shown is an FTP or SFTP folder's (A0 kept)
ftp_shown:
        movem.l a0-a1,-(sp)
        lea     url,a0
        lea     txt_ftp,a1
        bsr     starts
        beq.s   .done
        lea     url,a0
        lea     txt_sftp,a1
        bsr     starts
.done:  movem.l (sp)+,a0-a1
        rts

; Upload a file here...: the file sheet, to choose it
upload_sheet:
        moveq   #FS_OPEN,d0
        moveq   #2,d1
        sub.l   a0,a0
        sub.l   a1,a1
        lea     txt_t_upload,a2
        bsr     fs_start
        bra     redraw

; A file dropped on the window (D1 its path, D2 = 1): sent into the FTP folder shown, if one is
dropped:
        move.l  d1,a0
        cmp.l   #1,d2
        bne     none
        tst.w   loading
        bne     beep_none
        bsr     length
        tst.l   d0
        beq     none
        cmp.b   #'/',-1(a0,d0.l)                ; (a folder: not)
        beq     beep_none
        bsr     ftp_shown
        bne     beep_none

; The file A0 of the drive sent into the FTP folder shown: the host sends it while NovaOS goes on,
; then its page comes (the folder, the file named at its top), as a page fetched does
upload: bsr     ftp_shown
        bne     beep_none
        move.l  #url,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #FILE_MAX,HOST+HOST_ARG2
        move.l  a0,HOST+HOST_ARG3
        move.l  #HOST_NETPUT,HOST+HOST_CMD
        cmp.l   #1,HOST+HOST_RESULT
        bne     beep_none
        move.w  #1,loading
        move.l  scroll,want_scroll
        lea     txt_sending,a0
        bsr     set_title
        bra     redraw

; The file the host keeps saved at saved_path (D1 HOST_NETSAVE's flags): the page after it shown
save_file:
        move.l  #saved_path,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #FILE_MAX,HOST+HOST_ARG2
        move.l  d1,HOST+HOST_ARG3
        move.l  #HOST_NETSAVE,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi     beep_none
        bsr     pics_forget
        bsr     layout
        clr.l   scroll
        lea     txt_t_saved,a0
        bsr     set_title
        move.l  #APP_RELOAD|APP_REDRAW,d0
        rts

; The file just saved unpacked beside it, in a folder of its own: the folder opened
unpack: lea     saved_path,a0
        lea     path_buf,a1
        bsr     copy_str
.back:  cmp.b   #'/',-(a1)                      ; (its folder)
        bne.s   .back
        clr.b   1(a1)
        cmp.l   #path_buf,a1
        beq.s   .top
        clr.b   (a1)
.top:   move.l  #saved_path,HOST+HOST_ARG0
        move.l  #path_buf,HOST+HOST_ARG1
        clr.l   HOST+HOST_ARG2
        move.l  #2,HOST+HOST_ARG3
        move.l  #HOST_ARCEXTRACT,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi     beep_none
        lea     path_buf,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts

; Z set if the text A0 starts with A1 → A0 after it if it does
starts: movem.l d0/a1-a2,-(sp)
        move.l  a0,a2
.cmp:   move.b  (a1)+,d0
        beq.s   .yes
        cmp.b   (a2)+,d0
        beq.s   .cmp
        bra.s   .done
.yes:   move.l  a2,a0
.done:  movem.l (sp)+,d0/a1-a2
        rts

; The window's title: the page's first heading, or its address without its scheme
page_title:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  fbuf,a0
        moveq   #40,d1                          ; (looked for in its first lines)
.line:  cmp.b   #10,(a0)
        bne.s   .text
        addq.l  #1,a0
        bra.s   .line
.text:  cmp.b   #'#',(a0)
        beq.s   .head
.skip:  move.b  (a0)+,d0                        ; the next line
        beq.s   .url
        cmp.b   #10,d0
        bne.s   .skip
        dbf     d1,.line
        bra.s   .url
.head:  cmp.b   #'#',(a0)
        bne.s   .sp
        addq.l  #1,a0
        bra.s   .head
.sp:    cmp.b   #' ',(a0)
        bne.s   .copy
        addq.l  #1,a0
        bra.s   .sp
.copy:  lea     title,a1
        moveq   #59,d1
.ch:    move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #10,d0
        beq.s   .end
        cmp.b   #92,d0                          ; (its \s left out)
        beq.s   .ch
        move.b  d0,(a1)+
        dbf     d1,.ch
.end:   clr.b   (a1)
        cmp.l   #title,a1
        bne.s   .done
.url:   lea     url,a0
.scheme:
        move.b  (a0)+,d0                        ; after ://
        beq.s   .whole
        cmp.b   #':',d0
        bne.s   .scheme
        cmp.b   #'/',(a0)
        bne.s   .scheme
        addq.l  #2,a0
        bra.s   .set
.whole: lea     url,a0
.set:   bsr     set_title
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; ── Pictures ────────────────────────────────────────────────────────────────

; The page's pictures let go: another text is laid out
pics_forget:
        movem.l d0-d1/a0/a2,-(sp)
        lea     pics,a2
        move.w  n_pics,d1
        bra.s   .test
.each:  move.l  PX_PTR(a2),d0
        beq.s   .next
        move.l  d0,a0
        rom     ROM_MEMFREE
.next:  lea     PX_SIZE(a2),a2
.test:  dbf     d1,.each
        clr.w   n_pics
        clr.w   pics_new
        clr.l   pics_bytes
        movem.l (sp)+,d0-d1/a0/a2
        rts

; markdown.s, laying the text out, at a picture's line: A1 = where the line is in the text, D1 = the most it
; may be across → D0 = 0 none (yet), else A1 = its pixels, D1 × D2. One met for the first time is kept, to be
; asked for; one that is wider than the text now, or was made to fit a narrower one, is asked for again
pic_hook:
        movem.l d3-d4/a2,-(sp)
        cmp.w   #PIC_MOSTW,d1
        bls.s   .wide
        move.w  #PIC_MOSTW,d1
.wide:  lea     pics,a2
        moveq   #0,d3
.each:  cmp.w   n_pics,d3
        bhs.s   .new
        cmp.l   PX_KEY(a2),a1
        beq.s   .found
        lea     PX_SIZE(a2),a2
        addq.w  #1,d3
        bra.s   .each
.new:   cmp.w   #PICS_MAX,n_pics
        bhs.s   .none
        move.l  a1,PX_KEY(a2)
        clr.l   PX_PTR(a2)
        clr.w   PX_STATE(a2)
        clr.w   PX_ASKED(a2)
        addq.w  #1,n_pics
.found: move.w  d1,PX_WANT(a2)
        tst.l   PX_PTR(a2)
        beq.s   .none
        move.w  PX_W(a2),d4
        cmp.w   d1,d4                           ; wider than the text is now
        bhi.s   .again
        cmp.w   PX_ASKED(a2),d1                 ; the text is wider than it was made to fit, and it was as wide
        bls.s   .have                           ;   as that: it may be larger
        move.w  PX_ASKED(a2),d3
        subq.w  #1,d3
        cmp.w   d3,d4
        blo.s   .have
.again: move.w  #3,PX_STATE(a2)
.have:  move.l  PX_PTR(a2),a1
        moveq   #0,d1
        move.w  PX_W(a2),d1
        moveq   #0,d2
        move.w  PX_H(a2),d2
        moveq   #1,d0
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d3-d4/a2
        rts

; Each frame while no page is coming: the pictures not there yet asked of the host, in their order, a few at
; once; one that has come is made NovaOS's colours (one a frame), and the page laid out again with those that
; have, not more often than every PIC_HOLD frames
pics_tick:
        movem.l d1-d3/a2,-(sp)
        tst.w   pics_hold
        beq.s   .ask
        subq.w  #1,pics_hold
.ask:   lea     pics,a2
        moveq   #0,d2
        moveq   #PIC_ATONCE,d3
.each:  cmp.w   n_pics,d2
        bhs.s   .asked
        move.w  PX_STATE(a2),d0
        bmi.s   .next
        cmp.w   #2,d0
        beq.s   .next
        bsr     pic_ask                         ; → D0 = 1: it has come
        tst.l   d0
        beq.s   .waits
        move.w  #1,pics_new
        cmp.w   #PIC_TOOK,pics_hold             ; (making it NovaOS's colours took a few frames)
        bhs.s   .took
        move.w  #PIC_TOOK,pics_hold
.took:  sub.w   #PIC_TOOK,pics_hold
        bra.s   .asked
.waits: move.w  PX_STATE(a2),d0
        cmp.w   #1,d0
        beq.s   .one
        cmp.w   #3,d0
        bne.s   .next
.one:   subq.w  #1,d3
        beq.s   .asked
.next:  lea     PX_SIZE(a2),a2
        addq.w  #1,d2
        bra.s   .each
.asked: tst.w   pics_new
        beq.s   .idle
        tst.w   pics_hold
        bne.s   .idle
        clr.w   pics_new
        move.w  #PIC_HOLD,pics_hold
        bsr     md_again
        movem.l (sp)+,d1-d3/a2
        bra     redraw
.idle:  movem.l (sp)+,d1-d3/a2
        bra     none

; The picture A2 asked of the host (its address from its line: ![…](here)), which fetches it while NovaOS goes
; on → D0 = 1 it has come, and is kept in NovaOS's colours; 0 not (yet, or it is not to be had)
pic_ask:
        movem.l d1-d4/a0-a1,-(sp)
        move.l  PX_KEY(a2),a0
.find:  move.b  (a0)+,d0
        beq     .bad
        cmp.b   #10,d0
        beq     .bad
        cmp.b   #']',d0
        bne.s   .find
        cmp.b   #'(',(a0)+
        bne     .bad
        lea     pic_url,a1
        move.w  #NET_URL-2,d1
.copy:  move.b  (a0)+,d0
        beq.s   .copied
        cmp.b   #')',d0
        beq.s   .copied
        cmp.b   #10,d0
        beq.s   .copied
        move.b  d0,(a1)+
        dbf     d1,.copy
.copied:
        clr.b   (a1)
        moveq   #0,d4
        move.w  PX_WANT(a2),d4                  ; D4 the width it is to fit
        move.l  d4,d0
        swap    d0
        move.w  #PIC_MOSTH,d0
        move.l  #pic_url,HOST+HOST_ARG0
        move.l  picbuf,HOST+HOST_ARG1
        move.l  #PIC_ROOM,HOST+HOST_ARG2
        move.l  d0,HOST+HOST_ARG3
        move.l  #HOST_NETPICTURE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #1,d0
        bne.s   .answered
        tst.w   PX_STATE(a2)                    ; (being fetched; one that is there stays as it is)
        bne     .not
        move.w  #1,PX_STATE(a2)
        bra     .not
.answered:
        tst.l   d0
        ble     .bad
        move.l  picbuf,a0
        cmp.w   #PIC_LEAST,(a0)
        blo     .bad
        cmp.w   #PIC_LEAST,2(a0)
        blo     .bad
        moveq   #0,d1
        move.w  (a0),d1
        mulu.w  2(a0),d1                        ; D1 its pixels
        move.l  d1,d3
        move.l  pics_bytes,d0
        add.l   d1,d0
        cmp.l   #PIC_BUDGET,d0
        bhi     .bad
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq     .bad
        move.l  d0,a1
        bsr     pic_cube
        add.l   d3,pics_bytes
        move.l  PX_PTR(a2),d1                   ; (the one it had, of another width)
        beq.s   .new
        moveq   #0,d2
        move.w  PX_W(a2),d2
        mulu.w  PX_H(a2),d2
        sub.l   d2,pics_bytes
        move.l  d0,-(sp)
        move.l  d1,a0
        rom     ROM_MEMFREE
        move.l  (sp)+,d0
.new:   move.l  d0,PX_PTR(a2)
        move.l  picbuf,a0
        move.w  (a0),PX_W(a2)
        move.w  2(a0),PX_H(a2)
        move.w  d4,PX_ASKED(a2)
        move.w  #2,PX_STATE(a2)
        moveq   #1,d0
        bra.s   .done
.bad:   tst.l   PX_PTR(a2)                      ; not to be had: the one it has stays, else what it shows does
        beq.s   .none
        move.w  #2,PX_STATE(a2)
        bra.s   .not
.none:  move.w  #-1,PX_STATE(a2)
.not:   moveq   #0,d0
.done:  movem.l (sp)+,d1-d4/a0-a1
        rts

; The picture the host put in picbuf (a long a pixel, $AARRGGBB) made NovaOS's colours at A1, a byte a pixel:
; what is not all there on the page's ground, and each colour the cube's, of the two steps it is between the
; one its place says (pic_bayer). By the tables cube_tabs makes: a pixel is three bytes looked up and added
pic_cube:
        movem.l d0-d7/a0-a4/a6,-(sp)
        move.l  VID+VID_PALETTE+(C_WHITE*4),d0  ; the ground: red, green, blue
        lea     pic_ground,a4
        move.l  d0,d1
        swap    d1
        and.w   #$FF,d1
        move.w  d1,(a4)+
        move.w  d0,d1
        lsr.w   #8,d1
        move.w  d1,(a4)+
        and.w   #$FF,d0
        move.w  d0,(a4)+
        move.l  cube,a2                         ; A2 red's table, A3 green's, A6 blue's
        lea     CUBE_TAB(a2),a3
        lea     CUBE_TAB(a3),a6
        move.l  picbuf,a0
        move.w  (a0)+,d6                        ; D6 across, D7 the rows left, D5 the row's place in the tables
        move.w  (a0)+,d7
        moveq   #0,d5
.row:   move.w  d6,d3                           ; D3 the pixels left in the row, D4 the pixel's place in them
        moveq   #0,d4
.px:    move.l  (a0)+,d0
        cmp.l   #$FF000000,d0
        blo.s   .clear
.whole: move.w  d5,d1                           ; D1 the place in a table: the row's and the pixel's eighth, then
        or.w    d4,d1                           ;   the colour
        move.b  d0,d1
        move.b  (a6,d1.w),d2
        lsr.l   #8,d0
        move.b  d0,d1
        add.b   (a3,d1.w),d2
        lsr.l   #8,d0
        move.b  d0,d1
        add.b   (a2,d1.w),d2
        move.b  d2,(a1)+
        add.w   #$100,d4
        and.w   #$700,d4
        subq.w  #1,d3
        bne.s   .px
        add.w   #$800,d5
        and.w   #$3800,d5
        subq.w  #1,d7
        bne.s   .row
        movem.l (sp)+,d0-d7/a0-a4/a6
        rts
.clear: movem.l d3-d5,-(sp)                     ; on the ground: D1 = 0 to 256 of it, D4 as much of the ground
        move.l  d0,d1
        rol.l   #8,d1
        and.w   #$FF,d1
        move.w  d1,d4
        lsr.w   #7,d4
        add.w   d4,d1
        move.w  #256,d4
        sub.w   d1,d4
        move.l  d0,d3
        swap    d3
        and.w   #$FF,d3                         ; D3 red
        mulu.w  d1,d3
        move.w  pic_ground,d5
        mulu.w  d4,d5
        add.l   d5,d3
        lsr.l   #8,d3
        move.w  d0,d2
        lsr.w   #8,d2                           ; D2 green
        mulu.w  d1,d2
        move.w  pic_ground+2,d5
        mulu.w  d4,d5
        add.l   d5,d2
        lsr.l   #8,d2
        and.l   #$FF,d0                         ; D0 blue
        mulu.w  d1,d0
        move.w  pic_ground+4,d5
        mulu.w  d4,d5
        add.l   d5,d0
        lsr.l   #8,d0
        and.l   #$FF,d0
        lsl.w   #8,d2
        or.w    d2,d0
        swap    d3
        clr.w   d3
        or.l    d3,d0                           ; D0 = $00RRGGBB
        movem.l (sp)+,d3-d5
        bra     .whole

; The tables pic_cube looks in, made once: for each of the 64 places a pixel may have (pic_bayer) and each of
; a colour's 256 strengths, what it adds to the cube's number: red's step × 30 (and the cube's first colour),
; green's × 5, blue's
cube_tabs:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  cube,a1                         ; A1 red's, A2 green's, A3 blue's
        lea     CUBE_TAB(a1),a2
        lea     CUBE_TAB(a2),a3
        lea     pic_bayer,a0
        moveq   #63,d4
.place: moveq   #0,d3
        move.b  (a0)+,d3                        ; D3 the place's part of a step
        moveq   #0,d2                           ; D2 the strength
.each:  move.w  d2,d0                           ; red and green: six steps
        mulu.w  #5,d0
        add.w   d3,d0
        lsr.w   #8,d0
        move.w  d0,d1
        mulu.w  #5,d1
        move.b  d1,(a2)+
        mulu.w  #30,d0
        add.w   #PIC_CUBE,d0
        move.b  d0,(a1)+
        move.w  d2,d0                           ; blue: five
        lsl.w   #2,d0
        add.w   d3,d0
        lsr.w   #8,d0
        move.b  d0,(a3)+
        addq.w  #1,d2
        cmp.w   #256,d2
        blo.s   .each
        dbf     d4,.place
        movem.l (sp)+,d0-d4/a0-a3
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   tst.w   viewing
        bne     view_draw
        bsr     md_size                         ; (another width: laid out again, at the same row)
        bsr     draw_bar
        bsr     md_draw
badge:  tst.w   loading
        beq     none
        moveq   #0,d1                           ; Loading…: at the top right of the page
        move.w  win_w,d1
        sub.l   #SB_W+86,d1
        moveq   #BAR_H+6,d2
        moveq   #76,d3
        moveq   #18,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        lea     txt_loading,a0
        addq.l  #8,d1
        addq.l  #4,d2
        move.l  #C_ONACCENT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        bra     none

; A page as it looks: the rows seen, written by the host straight into the window's pixels (it keeps the
; page; HOST_NETVIEWROWS), white where the page is not (beyond its end, the window made wider since), and
; where it is in it
view_draw:
        move.w  d1,win_w
        move.w  d2,win_h
        bsr     clamp_scroll
        bsr     draw_bar
        moveq   #0,d1                           ; the window's pixels, their bytes a line
        rom     ROM_GFXCANVASGET
        move.l  d0,view_at
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,view_line
        moveq   #2,d1                           ; the pixels of a row: the window's, less its bar at the right
        rom     ROM_GFXCANVASGET
        moveq   #0,d3
        move.w  win_w,d3
        cmp.l   d0,d3
        bls     .wide
        move.l  d0,d3
.wide:  subq.l  #SB_W,d3
        ble     .drawn
        move.l  d3,view_px
        moveq   #3,d1                           ; the rows: the window's, under its buttons
        rom     ROM_GFXCANVASGET
        moveq   #0,d4
        move.w  win_h,d4
        cmp.l   d0,d4
        bls     .high
        move.l  d0,d4
.high:  sub.l   #BAR_H,d4
        ble     .drawn
        move.l  view_line,d0                    ; where: under the buttons
        mulu.w  #BAR_H,d0
        add.l   view_at,d0
        move.l  scroll,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  d4,HOST+HOST_ARG2
        move.l  view_line,d0                    ; bytes a line << 16 | pixels a row
        swap    d0
        clr.w   d0
        or.l    view_px,d0
        move.l  d0,HOST+HOST_ARG3
        move.l  #HOST_NETVIEWROWS,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bpl     .drawn
        move.w  #1,view_lost                    ; (the host has it no more: had again, by the tick; white
        moveq   #0,d1                           ; until then)
        moveq   #BAR_H,d2
        move.l  view_px,d3
        move.l  #C_ONACCENT,d5
        rom     ROM_GFXFILL
.drawn: bsr     draw_place
        bra     badge

; Its buttons, Text | Page where both can be had, the address (or what is typed), a line under them
draw_bar:
        moveq   #2,d7
.btn:   bsr     button_place                    ; → D1 … D4, A0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        dbf     d7,.btn
        tst.w   view_can
        beq.s   .oneview
        lea     txt_views,a0
        move.l  #SEG_X,d1
        moveq   #BTN_Y,d2
        moveq   #SEG_W,d3
        moveq   #BTN_H,d4
        moveq   #0,d5
        move.w  page_mode,d5
        rom     ROM_GUISEGMENTS
.oneview:
        lea     url,a0                          ; the address, or what is typed: as much of its end
        moveq   #-1,d6                          ; as fits
        tst.w   editing
        beq.s   .shown
        lea     field,a0
        moveq   #0,d6
        cmp.w   #2,editing                      ; a password: a * for each of its letters
        bne.s   .shown
        tst.w   secret
        beq.s   .shown
        bsr     letters                         ; → D0
        lea     mask_buf,a0
        bra.s   .mt
.mask:  move.b  #'*',(a0)+
.mt:    subq.l  #1,d0
        bpl.s   .mask
        clr.b   (a0)
        lea     mask_buf,a0
.shown: bsr     field_w                         ; → D3
        tst.l   d6                              ; (editing: the ROM shows the cursor's part)
        bpl.s   .fits
        move.l  d3,d2
        sub.l   #12,d2
.fit:   moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.l   d2,d0
        ble.s   .fits
.next:  addq.l  #1,a0                           ; (a letter, not part of one)
        move.b  (a0),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .next
        bra.s   .fit
.fits:  move.l  field_x,d1
        moveq   #BTN_Y,d2
        moveq   #BTN_H,d4
        move.l  d6,d5
        bmi.s   .nocur
        bsr     letters                         ; → D0: the cursor no further than its end
        move.l  fcur,d5
        bmi.s   .atend
        cmp.l   d0,d5
        bls.s   .nocur
.atend: move.l  d0,d5
.nocur: rom     ROM_GUIFIELD
        bsr     hint                            ; → A0, or 0: nothing typed, what to type
        cmp.l   #0,a0
        beq.s   .line
        move.l  field_x,d1
        addq.l  #6,d1
        moveq   #BTN_Y+6,d2
        tst.w   editing
        beq.s   .at
        add.l   #4,d1
.at:    moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.line:  moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; → A0: what to type, dim in the empty field (0: something is in it)
hint:   sub.l   a0,a0
        cmp.w   #2,editing
        bne.s   .addr
        tst.b   field
        bne.s   .done
        lea     txt_hint_query,a0
        rts
.addr:  tst.w   editing
        beq.s   .url
        tst.b   field
        bne.s   .done
        lea     txt_hint_url,a0
        rts
.url:   tst.b   url
        bne.s   .done
        lea     txt_hint_url,a0
.done:  rts

; → D3: the address field's width
field_w:
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   field_x,d3
        subq.l  #8,d3
        rts

; Button D7 (0 Home, 1 Back, 2 Reload) → D1 … D4 its place, A0 its label
button_place:
        lea     buttons,a0
        move.w  d7,d0
        lsl.w   #3,d0
        moveq   #0,d1
        move.w  (a0,d0.w),d1
        moveq   #BTN_Y,d2
        moveq   #0,d3
        move.w  2(a0,d0.w),d3
        moveq   #BTN_H,d4
        move.l  4(a0,d0.w),a0
        rts

; ── Pressed, typed, scrolled ───────────────────────────────────────────────

; Pressed at D1, D2 (D3 the keys held): a button, the address, or a link; the right button a menu
press:  move.l  d1,d5
        move.l  d2,d6
        btst    #5,d3                           ; (MOD_RIGHT)
        bne     right_press
        cmp.l   #BAR_H,d6
        bge     .link
        moveq   #2,d7
.btn:   bsr     button_place
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .button
        dbf     d7,.btn
        tst.w   view_can                        ; Text | Page: the other view
        beq.s   .field
        moveq   #1,d7
.seg:   move.w  d7,d1
        mulu.w  #SEG_W,d1
        add.l   #SEG_X,d1
        moveq   #BTN_Y,d2
        moveq   #SEG_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .view
        dbf     d7,.seg
.field: move.l  field_x,d1                      ; the address: edited
        moveq   #BTN_Y,d2
        bsr     field_w
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        tst.w   editing
        beq     edit_url
        lea     field,a0                        ; being typed: its cursor where it is pressed (a
        cmp.w   #2,editing                      ; password as its *s are drawn)
        bne.s   .typed
        tst.w   secret
        beq.s   .typed
        lea     mask_buf,a0
.typed: move.l  field_x,d1
        move.l  d5,d2
        bsr     field_w
        move.l  fcur,d5                         ; (as it is drawn: −1 at its end)
        bpl.s   .hit
        move.l  #$7FFF,d5
.hit:   rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        bra     redraw
.button:
        tst.w   d7
        beq     go_home
        cmp.w   #1,d7
        beq     back
        bra     reload
.view:  cmp.w   page_mode,d7                    ; the other view chosen: the page had again, in it
        beq     none
        move.w  d7,page_mode
        move.b  d7,keep+K_VIEW
        clr.w   editing
        tst.b   url                             ; (its own page is the same in both)
        beq     redraw
        clr.l   want_scroll
        sub.l   a1,a1
        bsr     fetch
        bra     redraw
.link:  tst.w   viewing
        bne.s   .place
        bsr     md_link_at
        tst.l   d0
        bpl     follow
.nolink:
        cmp.w   #1,editing                      ; (elsewhere: the address left as it was)
        bne     none
        clr.w   editing
        bra     redraw
.place: move.l  d5,HOST+HOST_ARG0               ; a page as it looks: the link at that place in it
        move.l  #view_link,HOST+HOST_ARG1
        move.l  #NET_URL,HOST+HOST_ARG2
        move.l  d6,d0
        sub.l   #BAR_H,d0
        add.l   scroll,d0
        move.l  d0,HOST+HOST_ARG3
        move.l  #HOST_NETVIEWLINK,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .nolink
        clr.w   editing
        lea     view_link,a0
        sub.l   a1,a1
        bsr     go_to
        bra     redraw

; The right button (or Ctrl+click): a link's menu (Open, Download As..., Copy Address), or the page's
right_press:
        moveq   #-1,d0                          ; (a page as it looks: the page's menu)
        tst.w   viewing
        bne.s   .have
        bsr     md_link_at                      ; → D0
.have:  move.w  d0,menu_link
        lea     popup_link,a0
        tst.l   d0
        bpl.s   .popup
        lea     popup_page,a0
.popup: move.l  #APP_POPUP,d0
        rts

; An item of its menu chosen (D1)
menu_chosen:
        move.w  menu_link,d0
        cmp.w   #M_OPEN,d1
        beq     follow
        cmp.w   #M_SAVEAS,d1                    ; Download As...: fetched, then the sheet at once
        bne.s   .notsave
        move.w  #1,save_as
        bra     follow
.notsave:
        cmp.w   #M_BACK,d1
        beq     back
        cmp.w   #M_RELOAD,d1
        beq     reload
        lea     url,a0                          ; Copy Address: the page's …
        cmp.w   #M_COPYPAGE,d1
        beq.s   .copy
        cmp.w   #M_COPY,d1
        bne     none
        ext.l   d0                              ; … or the link's
        mulu.w  #LINK_SIZE,d0
        move.l  links,a0
        add.l   d0,a0
.copy:  bsr     length
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bra     none

; The address edited, from what it is
edit_url:
        lea     url,a0
        lea     field,a1
        bsr     copy_str
        move.l  #-1,fcur                        ; (the cursor at its end)
        move.w  #1,editing
        bra     redraw

; The wheel
wheel:  bsr     md_wheel
        bra     redraw

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    btst    #3,d3                           ; with Cmd: L the address, R again, [ back (a key, or
        beq.s   .plain                          ; the letter where the host gives it), and while
        tst.l   d1                              ; editing the field's: C, X, V, the arrows
        beq.s   .cmdkey
        move.l  d1,d0
        or.b    #$20,d0
        cmp.b   #'l',d0
        beq     edit_url
        cmp.b   #'r',d0
        beq     reload
        cmp.b   #'[',d1
        beq     back
        bra.s   .cmdfield
.cmdkey:
        cmp.w   #KEY_L,d2
        beq     edit_url
        cmp.w   #KEY_R,d2
        beq     reload
        cmp.w   #KEY_LBRACKET,d2
        beq     back
.cmdfield:
        tst.w   editing
        beq     none
        bra.s   .field
.plain: tst.w   editing
        bne.s   .typed
        bsr     md_key                          ; not editing: the keys that scroll …
        tst.l   d0
        bne     redraw
        tst.l   d1
        bne.s   .char
        cmp.w   #KEY_BACKSPACE,d2               ; … Backspace back
        beq     back
        bra     none
.char:  cmp.l   #32,d1                          ; … a letter: an address typed afresh
        bls     none
        clr.b   field
        clr.l   fcur
        move.w  #1,editing
.typed: tst.l   d1
        bne.s   .field
        cmp.w   #KEY_ESC,d2                     ; Esc: the address as it was
        bne.s   .notesc
        clr.w   editing
        bra     redraw
.notesc:
        cmp.w   #KEY_RETURN,d2
        beq.s   .return
        cmp.w   #KEY_ENTER,d2
        beq.s   .return
.field: lea     field,a0                        ; the field's keys (the ROM's): letters at the cursor,
        move.l  #QUERY_MAX+1,d4                 ; the arrows, Backspace, Delete, Cmd+C, X and V
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi.s   .scroll
        and.l   #$FFFF,d0
        move.l  d0,fcur
        bra     redraw
.return:
        move.w  editing,d0
        clr.w   editing
        cmp.w   #2,d0                           ; a search's text: sent to the page that asked
        beq.s   .query
        tst.b   field                           ; an address: gone to
        beq     redraw
        lea     field,a0
        sub.l   a1,a1
        bsr     go_to
        bra     redraw
.query: lea     url,a0
        lea     field,a1
        bsr     go_to
        bra     redraw
.scroll:
        tst.l   d1                              ; (the other keys scroll)
        bne     none
        bsr     md_key
        tst.l   d0
        bne     redraw
        bra     none

; ── Small things ────────────────────────────────────────────────────────────

; → D0: the letters (not bytes) of the UTF-8 text A0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; The character D0 as UTF-8 at A1, A1 after it
utf8:   cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a1)+
        rts
.two:   movem.l d0-d1,-(sp)
        cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a1)+
        bra.s   .last
.three: move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        or.b    #$E0,d1
        move.b  d1,(a1)+
        move.l  d0,d1
        lsr.l   #6,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a1)+
.last:  and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
        movem.l (sp)+,d0-d1
        rts

; The window's title: A0, 60 bytes at most
set_title:
        movem.l d0/a0-a1,-(sp)
        lea     title,a1
        moveq   #59,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   (a1)
        movem.l (sp)+,d0/a0-a1
        rts

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

; → D0: the bytes of the text A0
length: move.l  a0,-(sp)
        moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .byte
        move.l  (sp)+,a0
        rts

beep_none:
        bsr     beep
        bra     redraw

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

        include "../markdown.s"
        include "../files.s"

        data

; Its menus at the pointer (APP_POPUP): id.w, text.l …, −1.w
M_OPEN          equ     1
M_SAVEAS        equ     2
M_COPY          equ     3
M_BACK          equ     4
M_RELOAD        equ     5
M_COPYPAGE      equ     6
        even
popup_link:
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    -1
popup_page:
        dc.w    M_BACK
        dc.l    txt_m_back
        dc.w    M_RELOAD
        dc.l    txt_m_reload
        dc.w    0
        dc.l    0
        dc.w    M_COPYPAGE
        dc.l    txt_m_copypage
        dc.w    -1

; Its buttons: x.w, width.w, label.l
txt_views:      dc.b    "Text",0,"Page",0,0
                even
buttons:
        dc.w    8,56
        dc.l    txt_b_home
        dc.w    68,52
        dc.l    txt_b_back
        dc.w    124,56
        dc.l    txt_b_reload

title:          dc.b    "Browser",0
                ds.b    64
txt_title:      dc.b    "Browser",0
txt_loading:    dc.b    "Loading...",0
txt_b_home:     dc.b    "Home",0
txt_b_back:     dc.b    "Back",0
txt_b_reload:   dc.b    "Reload",0
txt_hint_url:   dc.b    "An address: a web page's, or gemini://..., gopher://..., ftp://...",0
txt_hint_query: dc.b    "What to look for, then Return",0
txt_home:       dc.b    "# Browser",10,10
                dc.b    "Pages from **the web**, from **Gemini** and **Gopher**, the small webs of text, and **FTP** "
                dc.b    "folders, fetched by the computer Nova 68 runs on. Type an address at the top (without a "
                dc.b    "gemini://, gopher:// or ftp:// it is taken as a web page's), or start here:",10,10
                dc.b    "## The web",10,10
                dc.b    "A web page is read as its text and its pictures: its headings, its paragraphs and its links, "
                dc.b    "the menus after the text. No scripts are run, so a page that is made by them is empty here. "
                dc.b    "Where **Text** and **Page** are at the top, **Page** shows a web page as it looks.",10,10
                dc.b    "- [Search the web (DuckDuckGo)...](https://lite.duckduckgo.com/lite/#nova-ask=q)",10
                dc.b    "- [Wikipedia](https://en.wikipedia.org/wiki/Main_Page)",10
                dc.b    "- [Search Wikipedia...](https://en.wikipedia.org/w/index.php#nova-ask=search)",10
                dc.b    "- [68k.news: the news, for old computers](http://68k.news/)",10
                dc.b    "- [The first web page of all (CERN)](http://info.cern.ch/hypertext/WWW/TheProject.html)",10,10
                dc.b    "## Gemini",10,10
                dc.b    "- [Project Gemini](gemini://geminiprotocol.net/)",10
                dc.b    "- [Kennedy: search Geminispace](gemini://kennedy.gemi.dev/)",10
                dc.b    "- [Antenna: what is new](gemini://warmedal.se/~antenna/)",10,10
                dc.b    "## Gopher",10,10
                dc.b    "- [Floodgap](gopher://gopher.floodgap.com/)",10
                dc.b    "- [Veronica-2: search Gopherspace](gopher://gopher.floodgap.com/7/v2/vs)",10
                dc.b    "- [SDF](gopher://sdf.org/)",10,10
                dc.b    "## FTP",10,10
                dc.b    "- [Aminet: the Amiga's archive](ftp://ftp.aminet.net/)",10
                dc.b    "- [Aminet's modules](ftp://ftp.aminet.net/mods/)",10
                dc.b    "- [scene.org: demos, music, parties](ftp://ftp.scene.org/pub/)",10,10
                dc.b    "## Keys",10,10
                dc.b    "- Cmd+L, or a letter typed: the address; Return goes there, Esc leaves it",10
                dc.b    "- Backspace or Cmd+[ back, Cmd+R again, Cmd+V pastes an address",10
                dc.b    "- A link to a file that is no page asks first: Download, Download As..., Cancel",10,0
txt_nonet:      dc.b    "# No net here",10,10
                dc.b    "The browser's pages are fetched by the computer Nova 68 runs on, and a web browser "
                dc.b    "cannot reach Gemini's, Gopher's and FTP's servers. Run Nova 68 on a Mac, Windows or Linux "
                dc.b    "to read them.",10,0
txt_nova:       dc.b    "nova:",0
txt_m_open:     dc.b    "Open",0
txt_m_saveas:   dc.b    "Download As...",0
txt_m_copy:     dc.b    "Copy Address",0
txt_m_back:     dc.b    "Back",0
txt_m_reload:   dc.b    "Reload",0
txt_m_copypage: dc.b    "Copy Page Address",0
txt_l_download: dc.b    "download",0
txt_l_upload:   dc.b    "upload",0
txt_t_upload:   dc.b    "Upload a File Here",0
txt_sending:    dc.b    "Sending...",0
txt_ftp:        dc.b    "ftp://",0
txt_sftp:       dc.b    "sftp://",0
txt_l_saveas:   dc.b    "saveas",0
txt_l_cancel:   dc.b    "cancel",0
txt_l_unpack:   dc.b    "unpack",0
txt_downloads:  dc.b    "/Downloads/",0
txt_t_file:     dc.b    "A file",0
txt_t_saved:    dc.b    "Saved",0
txt_t_saveas:   dc.b    "Download As",0
txt_bad:        dc.b    "# Not fetched",10,10
                dc.b    "That address could not be asked for.",10,0
        even
icon_pic:       incbin  "browser_icon.bin"
; Where in a step between two of the cube's colours a pixel is the upper one: by its place, eight by eight
pic_bayer:      dc.b    5,128,32,160,8,136,40,168,192,64,224,96,200,72,232,104
                dc.b    48,176,16,144,56,184,24,152,240,112,208,80,248,120,216,88
                dc.b    12,140,44,172,5,132,36,164,204,76,236,108,196,68,228,100
                dc.b    60,188,28,156,52,180,20,148,252,124,220,92,244,116,212,84
                even

        bss

loading:        ds.w    1                       ; a page asked for, not yet there: 1 as text, 2 as it looks
view_can:       ds.w    1                       ; this computer can show a page as it looks
page_mode:      ds.w    1                       ; 1: web pages are shown as they look (Text | Page)
viewing:        ds.w    1                       ; what is shown is a page as it looks
view_skip:      ds.w    1                       ; the next fetch is the text's
view_lost:      ds.w    1                       ; the host has the page no more: to be had again
view_w:         ds.w    1                       ; the page's width …
view_asked:     ds.w    1                       ; … the width it was asked for …
view_want:      ds.w    1                       ; … the width the window has had …
view_wait:      ds.w    1                       ; … for so many frames
view_rows:      ds.l    1                       ; its rows
view_at:        ds.l    1                       ; the window's pixels, their bytes a line, the pixels of a row
view_line:      ds.l    1
view_px:        ds.l    1
field_x:        ds.l    1                       ; where the address is
view_info:      ds.b    VIEW_INFO
view_link:      ds.b    NET_URL
editing:        ds.w    1                       ; 1 the address, 2 a search's text typed
secret:         ds.w    1                       ; what is typed for the page not shown (a password)
hist_n:         ds.w    1
menu_link:      ds.w    1                       ; the link its menu is for
save_as:        ds.w    1                       ; the file coming to be saved where the sheet says
want_scroll:    ds.l    1                       ; the scroll the page coming is shown at
url:            ds.b    NET_URL                 ; the page's address ("": its own)
field:          ds.b    NET_URL                 ; what is typed
        even
fcur:           ds.l    1                       ; its cursor: before its letter fcur (−1 at its end)
mask_buf:       ds.b    NET_URL                 ; … shown as *s (a password)
path_buf:       ds.b    LINK_SIZE+8
saved_path:     ds.b    264                     ; the file the host keeps: where it is saved
keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: no file, then the address
hist:           ds.b    HIST_N*HIST_SIZE
        even
cube:           ds.l    1                       ; pic_cube's three tables, CUBE_TAB bytes each, of its memory
picbuf:         ds.l    1                       ; where the host puts a picture: PIC_ROOM bytes of its memory
pics_bytes:     ds.l    1                       ; the pictures' pixels, all together
n_pics:         ds.w    1                       ; the page's pictures: how many are known …
pics_new:       ds.w    1                       ; … one has come since the page was laid out …
pics_hold:      ds.w    1                       ; … and the frames until it is laid out again
pic_ground:     ds.w    3                       ; the page's ground: red, green, blue
pics:           ds.b    PICS_MAX*PX_SIZE
pic_url:        ds.b    NET_URL                 ; the address of the one asked for
        even
room:           ds.l    1                       ; the last: APP_MEMORY bytes from here are its
