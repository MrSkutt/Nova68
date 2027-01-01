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

; Z set if there is room for the folder A0's path in a window (one longer is not opened: cut short it
; would be another folder's)
path_fits:
        movem.l d0/a0,-(sp)
        move.w  #PATH_MAX-1,d0
.byte:  tst.b   (a0)+
        dbeq    d0,.byte
        movem.l (sp)+,d0/a0
        rts

; Opens a window on the folder A0 (from the drive's top, "" or "asm/"), or brings its window forward
open_window:
        bsr     path_fits
        beq.s   .fits
        jmp     beep
.fits:  movem.l d0-d3/a0-a2,-(sp)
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
        cmp.w   #HIDDEN,W_MINI(a0)              ; (or off the screen, as its app asked: APP_HIDE)
        beq.s   .hidden
        jsr     restore
        bra.s   .done
.hidden:
        clr.w   W_MINI(a0)
        bsr     push_front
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
        bsr     win_ptr                         ; an app: told first, unless ask_close has
        cmp.w   #KIND_APP,W_KIND(a0)
        bne.s   .notapp
        tst.w   W_FLAGS(a0)
        beq.s   .notapp
        tst.w   app_told
        bne.s   .notapp
        move.l  a3,-(sp)
        move.l  a0,a3
        moveq   #EV_CLOSE,d0
        bsr     app_event
        move.l  (sp)+,a3
        move.l  (sp),d0
.notapp:
        clr.w   app_told
        cmp.w   edit_win,d0                     ; a name edited in it: no longer
        bne.s   .notedit
        move.w  #-1,edit_win
.notedit:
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
        move.l  a3,-(sp)                        ; (its app's blocks: free)
        move.l  a0,a3
        bsr     blk_free_all
        jsr     close_later                     ; (an app's first: its other windows too)
        move.l  (sp)+,a3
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
        lea     ic_kind,a1                      ; (the apps' icons read again: an app may be new)
        moveq   #ICONS_KEPT-1,d0
.forget:
        clr.b   (a1)+
        dbf     d0,.forget
        exg     a0,a3                           ; (its entries new: none chosen with W_SEL)
        bsr     clear_marks
        exg     a0,a3
        lea     W_PATH(a0),a1                   ; what is in it now (folder_watch sees when that changes)
        move.l  a1,HOST+HOST_ARG0
        move.l  #1,HOST+HOST_ARG1
        move.l  #HOST_DIRSTAMP,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,W_STAMP(a0)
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
        bsr     sort_entries
        tst.l   d0                              ; N: not there
        movem.l (sp)+,d0-d2/a1-a2
        rts

; Window A0's entries in its order (W_SORT): the folders first, then the files, each in the drive's
; order (by name, A first), the largest first or the newest first (the folders by name when by
; size); SORT_REVERSE each the other way round. Equals stay as they were
sort_entries:
        movem.l d0-d7/a1-a4,-(sp)
        move.l  W_ENT(a0),a1
        moveq   #0,d6
        move.w  W_COUNT(a0),d6
        moveq   #0,d7                           ; the folders, first: how many
.folders:
        cmp.l   d6,d7
        bhs.s   .counted
        move.l  d7,d0
        lsl.l   #6,d0                           ; (ENTRY bytes each)
        tst.l   (a1,d0.l)
        bpl.s   .counted
        addq.l  #1,d7
        bra.s   .folders
.counted:
        move.w  W_SORT(a0),d5
        moveq   #0,d2                           ; the folders: by date, or by name
        move.l  d7,d3
        moveq   #4,d4                           ; (their times)
        moveq   #3,d0
        and.w   d5,d0
        cmp.w   #SORT_DATE,d0
        beq.s   .fdate
        btst    #2,d5
        beq.s   .files
        bsr     reverse_range
        bra.s   .files
.fdate: bsr     sort_range
.files: move.l  d7,d2                           ; the files: by name, size or date
        move.l  d6,d3
        moveq   #3,d0
        and.w   d5,d0
        bne.s   .bykey
        btst    #2,d5
        beq.s   .done
        bsr     reverse_range
        bra.s   .done
.bykey: moveq   #0,d4                           ; (their sizes, or their times)
        cmp.w   #SORT_SIZE,d0
        beq.s   .sized
        moveq   #4,d4
.sized: bsr     sort_range
.done:  movem.l (sp)+,d0-d7/a1-a4
        rts

; Entries D2 up to D3 of A1 in the order of their long at D4 (their size 0, their time 4): the largest
; first, or with D5 bit 2 (SORT_REVERSE) the smallest; equals stay as they were
sort_range:
        movem.l d0-d7/a2-a4,-(sp)
        move.l  d2,d7                           ; the first
        move.l  d2,d6
        addq.l  #1,d6                           ; this one: in among those before it
.outer: cmp.l   d3,d6
        bhs     .done
        move.l  d6,d0
        lsl.l   #6,d0
        lea     (a1,d0.l),a2
        lea     sort_tmp,a3
        moveq   #ENTRY/4-1,d0
.keep:  move.l  (a2)+,(a3)+
        dbf     d0,.keep
        lea     sort_tmp,a3
        move.l  (a3,d4.w),d1                    ; its key
        move.l  d6,d2                           ; where it goes
.inner: cmp.l   d7,d2
        bls     .place
        move.l  d2,d0
        subq.l  #1,d0
        lsl.l   #6,d0
        lea     (a1,d0.l),a2                    ; the one before it
        move.l  (a2,d4.w),d0
        btst    #2,d5
        bne.s   .up
        cmp.l   d0,d1                           ; the largest first: past it if larger
        bls     .place
        bra.s   .past
.up:    cmp.l   d0,d1                           ; the smallest first: past it if smaller
        bhs     .place
.past:  lea     ENTRY(a2),a4                    ; the one before it one further on
        moveq   #ENTRY/4-1,d0
.move:  move.l  (a2)+,(a4)+
        dbf     d0,.move
        subq.l  #1,d2
        bra     .inner
.place: move.l  d2,d0
        lsl.l   #6,d0
        lea     (a1,d0.l),a2
        lea     sort_tmp,a3
        moveq   #ENTRY/4-1,d0
.put:   move.l  (a3)+,(a2)+
        dbf     d0,.put
        addq.l  #1,d6
        bra     .outer
.done:  movem.l (sp)+,d0-d7/a2-a4
        rts

; Entries D2 up to D3 of A1 the other way round
reverse_range:
        movem.l d0-d3/a2-a3,-(sp)
        subq.l  #1,d3                           ; the last
.swap:  cmp.l   d3,d2
        bge.s   .done
        move.l  d2,d0
        lsl.l   #6,d0
        lea     (a1,d0.l),a2
        move.l  d3,d0
        lsl.l   #6,d0
        lea     (a1,d0.l),a3
        moveq   #ENTRY/4-1,d1
.sw:    move.l  (a2),d0
        move.l  (a3),(a2)+
        move.l  d0,(a3)+
        dbf     d1,.sw
        addq.l  #1,d2
        subq.l  #1,d3
        bra.s   .swap
.done:  movem.l (sp)+,d0-d3/a2-a3
        rts

; Window A3, a folder, in order D0 (SORT_…): read again in it, drawn
sort_folder:
        movem.l d0/a0,-(sp)
        cmp.w   W_SORT(a3),d0
        beq.s   .done
        move.w  d0,W_SORT(a3)
        st      cfg_dirty
        move.l  a3,a0
        bsr     load_folder
        move.w  #-1,W_SEL(a3)
        bsr     render_window
        st      dirty
.done:  movem.l (sp)+,d0/a0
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
        cmp.w   #KIND_APP,W_KIND(a3)            ; (an app's: its contents made white as it draws)
        beq.s   .white
        bsr     fill_rect
.white:
        jsr     draw_bar                        ; the title bar, in the look's shapes (far: frames.s)
        move.w  W_W(a3),d2
        move.w  W_H(a3),d3
        moveq   #0,d0
        moveq   #0,d1
        bsr     round_corners
        ; the contents
        cmp.w   #KIND_ALERT,W_KIND(a3)
        bne.s   .notalert
        bsr     render_alert
        bra     .done
.notalert:
        cmp.w   #KIND_PANEL,W_KIND(a3)
        bne.s   .notpanel
        jsr     render_panel                    ; (far: panel.s)
        bra     .done
.notpanel:
        cmp.w   #KIND_INFO,W_KIND(a3)
        bne.s   .notinfo
        jsr     render_info                     ; (far: info.s)
        bra     .done
.notinfo:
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
        cmp.w   #KIND_APP,W_KIND(a3)
        bne.s   .notapp
        bsr     render_app
        bsr     app_flags                       ; (one that is sized: its corner)
        btst    #0,d0
        bne.s   .grip
        bra     .done
.notapp:
        tst.w   W_VIEW(a3)
        beq.s   .icons
        bsr     render_list
        bra.s   .grip
.icons: bsr     render_folder
.grip:  cmp.w   #KIND_ABOUT,W_KIND(a3)
        beq.s   .done
        bsr     draw_grip
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Window A3's sizing corner, on its picture (the canvas): three short diagonals
draw_grip:
        movem.l d0-d7,-(sp)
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
        movem.l (sp)+,d0-d7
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
        tst.w   look_frame                      ; (a look with square ones)
        bne.s   .done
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
        cmp.w   #KIND_APP,W_KIND(a3)            ; an app: the name it gives (a later window: its own)
        bne.s   .notapp
        move.l  W_SUBTITLE(a3),a0
        tst.w   W_SUB(a3)
        beq.s   .apptitle
        cmp.w   #0,a0
        bne     .done
.apptitle:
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
        cmp.w   #ALERT_APP,W_VIEW(a3)            ; an app's: its name
        bne.s   .notapp_alert
        move.l  alert_title,a0
        bra     .done
.notapp_alert:
        cmp.w   #ALERT_PRINT,W_VIEW(a3)          ; Print's sheet
        bne.s   .notprint
        lea     txt_ps_title,a0
        bra     .done
.notprint:
        cmp.w   #ALERT_COPY,W_VIEW(a3)           ; a copy's box
        bne.s   .notcopy
        lea     txt_cp_title,a0
        bra     .done
.notcopy:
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
        jsr     disk_title                      ; (a disk's top: A:, CD:)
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
        cmp.w   clip_y1,d1
        bge     .nexte
        move.w  d1,d2
        add.w   #CELL_H,d2
        cmp.w   clip_y0,d2
        ble     .nexte
        bsr     draw_cell
.nexte: addq.w  #1,d7
        bra     .entry
        ; the scroll bar at the right, and its thumb when there is more than shows
.bar:   addq.l  #8,sp
        bsr     scroll_bar
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Entry D7 of window A3, a folder as icons, drawn at D0, D1 (cell_place's) on its canvas: its icon, lit if it
; is chosen, and its name under it
draw_cell:
        movem.l d0-d4/a0-a2,-(sp)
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
        lea     8(a2),a0                        ; (an app's own, if it has one)
        lea     W_PATH(a3),a1
        bsr     file_icon
        movem.w (sp),d0-d1
        add.w   #(CELL_W-32)/2,d0
        moveq   #32,d2
        moveq   #32,d3
        bsr     draw_pic
        bsr     is_cut                          ; cut, not yet pasted: faded
        bne.s   .whole
        bsr     fade_rect
.whole: bsr     editing                         ; its name being edited: in a box instead
        bne.s   .label
        movem.w (sp)+,d0-d1
        add.w   #CELL_W/2,d0
        add.w   #38,d1
        moveq   #1,d2
        bsr     draw_edit
        bra     .done 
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
        bsr     is_cut                          ; (cut: dim)
        bne.s   .uncut
        moveq   #C_TEXTDIM,d2
.uncut: bsr     is_chosen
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
        move.l  #C_ONACCENT,d2
.name:  moveq   #0,d3
        bsr     draw_text
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; What is chosen in window A3 kept in mind, and how far it is scrolled: render_chosen then draws only what changed
keep_marks:
        movem.l d0-d1/d7/a0,-(sp)
        move.l  a3,was_win
        move.l  W_SCROLL(a3),was_scroll
        move.w  W_COUNT(a3),was_count
        lea     was_marks,a0
        moveq   #MAX_ENTRIES/32-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        lea     was_marks,a0
        moveq   #0,d7
.each:  cmp.w   W_COUNT(a3),d7
        bhs.s   .done
        bsr     is_chosen
        bne.s   .next
        move.w  d7,d0
        move.w  d7,d1
        lsr.w   #3,d1
        and.w   #7,d0
        bset    d0,(a0,d1.w)
.next:  addq.w  #1,d7
        bra.s   .each
.done:  movem.l (sp)+,d0-d1/d7/a0
        rts

; Window A3 drawn again after another choice in it. A folder, as keep_marks saw it and not scrolled since:
; only the icons (or a list's rows) that are chosen now and were not, or the other way (a click in a folder of a hundred
; icons draws two of them, where drawing them all takes several frames). Any other window: all of it
render_chosen:
        movem.l d0-d7/a0-a2,-(sp)
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne     .all
        cmp.l   was_win,a3
        bne     .all
        move.l  W_SCROLL(a3),d0
        cmp.l   was_scroll,d0
        bne     .all
        move.w  W_COUNT(a3),d0
        cmp.w   was_count,d0
        bne     .all
        bsr     blt_wait
        move.l  W_BUF(a3),a0
        move.w  W_W(a3),d0
        move.w  W_W(a3),d1
        move.w  W_H(a3),d2
        bsr     use_canvas
        bsr     content_box
        tst.w   W_VIEW(a3)
        beq.s   .box
        bsr     list_columns                    ; a list: its rows, under the header
        add.w   #LIST_HEAD,d1
.box:   add.w   d0,d2
        add.w   d1,d3
        bsr     set_clip
        moveq   #0,d7
.each:  cmp.w   W_COUNT(a3),d7
        bhs     .done
        moveq   #1,d5                           ; chosen now?
        bsr     is_chosen
        beq.s   .now
        moveq   #0,d5
.now:   move.w  d7,d0                           ; and before?
        move.w  d7,d1
        lsr.w   #3,d1
        and.w   #7,d0
        lea     was_marks,a0
        moveq   #0,d4
        btst    d0,(a0,d1.w)
        beq.s   .was
        moveq   #1,d4
.was:   cmp.w   d4,d5
        beq.s   .next
        bsr     cell_place                      ; → D0, D1
        cmp.w   clip_y1,d1
        bge.s   .next
        tst.w   W_VIEW(a3)
        beq.s   .cell
        move.w  d1,d2                           ; a list's row: white again, then the row
        add.w   #LIST_ROW,d2
        cmp.w   clip_y0,d2
        ble.s   .next
        move.w  list_x,d0
        move.w  list_w,d2
        moveq   #LIST_ROW,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        bsr     draw_row
        bra.s   .next
.cell:  move.w  d1,d2
        add.w   #CELL_H,d2
        cmp.w   clip_y0,d2
        ble.s   .next
        movem.w d0-d1,-(sp)                     ; its cell white again (from the lit square's top), then the icon
        subq.w  #3,d1
        moveq   #CELL_W,d2
        moveq   #CELL_H,d3
        moveq   #C_WHITE,d4
        bsr     fill_rect
        movem.w (sp)+,d0-d1
        bsr     draw_cell
.next:  addq.w  #1,d7
        bra     .each
.all:   move.l  a3,a0
        bsr     render_window
.done:  clr.l   was_win                         ; (kept for one choice only)
        movem.l (sp)+,d0-d7/a0-a2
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
        bne.s   .no
        move.w  d0,d4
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
        rts

; A press at D0, D1 in window A3: on a folder's list's header, the folder in that column's order
; (Z set); else Z clear
head_press:
        movem.l d0-d5,-(sp)
        cmp.w   #KIND_FOLDER,W_KIND(a3)
        bne.s   .no
        tst.w   W_VIEW(a3)
        beq.s   .no
        move.w  d0,d4
        move.w  d1,d5
        bsr     content_box
        sub.w   d1,d5
        bmi.s   .no
        cmp.w   #LIST_HEAD,d5
        bge.s   .no
        moveq   #SORT_DATE,d0                   ; its column: the date's, the size's, the name's
        move.w  list_date,d1
        subq.w  #4,d1
        cmp.w   d1,d4
        bge.s   .sort
        moveq   #SORT_SIZE,d0
        move.w  list_size,d1
        sub.w   #50,d1
        cmp.w   d1,d4
        bge.s   .sort
        moveq   #SORT_NAME,d0
.sort:  moveq   #3,d1                           ; (its column already: the other way round)
        and.w   W_SORT(a3),d1
        cmp.w   d1,d0
        bne.s   .order
        move.w  W_SORT(a3),d0
        eor.w   #SORT_REVERSE,d0
.order: bsr     sort_folder
        cmp.w   d0,d0                           ; (Z set)
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d5
        rts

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
