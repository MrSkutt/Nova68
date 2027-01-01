; ════════════════════════════════════════════════════════════════════════
; A real disk, in a real drive
; ════════════════════════════════════════════════════════════════════════
; The disk in a real drive on the host (a Greaseweazle on a USB port: HOST_FLOPPYREAD): a PC's of 720 KB or
; 1.44 MB, an Atari ST's, an Amiga's. Nothing is written to it.
; File → Show Real Disk: only what tells of its files is read (a few tracks), and it is in drive A at once, its
; files listed; a file's own bytes are read from the disk when it is first used (the host does that: opened,
; or copied, when the copy's box tells how far the drive is).
; File → Read Real Disk to an Image...: all of it is read into an image in the folder Disks, and that image put
; in drive A.
; A real disk shown in drive A has Create Image in its icon's menu: the rest of it is read (what was read of it
; for its list and its files is not read again) and its image is put in the folder Disks; drive A stays as it is.
; The host reads in the background; the copy's box tells how far it is (whose disk it is, the track of how
; many, the sectors that could not be read), with Stop (Esc).
; With the real drive watched (the Control Panel's Drives: A Real Disk Is Read: When Put In), the host looks
; every few seconds whether a disk is in it (disk_watch): one put in is shown at once, and when it is taken
; out again it is taken out of drive A too.
; At the end of the code, as the copy's box is: called by jsr.

show_disk:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #1,d6                           ; D6 = 1: only its list of files
        moveq   #0,d4
        jsr     disk_keep                       ; (an image's disk in the drive: written first, if that is wanted)
        beq.s   .free
        movem.l (sp)+,d0-d7/a0-a6
        rts
.free:  jsr     disk_out                        ; (drive A's folder is made anew)
        jsr     render_desktop
        st      dirty
        jsr     disk_top
        move.l  a0,HOST+HOST_ARG0
        bra.s   rd_go
image_disk:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #2,d6                           ; D6 = 2: an image of the disk shown; drive A left as it is
        move.l  #txt_rd_folder,HOST+HOST_ARG0
        bra.s   rd_go
read_disk:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #0,d6                           ; D6 = 0: its image, and that put in drive A
        move.l  #txt_rd_folder,HOST+HOST_ARG0
rd_go:  jsr     copy_clear
        moveq   #0,d5                           ; D5 = 1: only its list of files is read
        cmp.w   #1,d6
        bne.s   .whole
        moveq   #1,d5
.whole: move.l  d5,HOST+HOST_ARG1
        move.l  #HOST_FLOPPYREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        beq.s   .begun
        moveq   #10,d1                          ; (no real drive can be had here)
        bra     .why
.begun: move.w  #1,cp_real
        move.w  d5,rd_list
        lea     rd_state,a0
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
.step:  move.l  #rd_state,HOST+HOST_ARG0
        move.l  #src_buf,HOST+HOST_ARG1
        move.l  #HOST_FLOPPYSTEP,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .failed
        beq.s   .read
        jsr     cp_show
        jsr     cp_frame                        ; → D0 = 1 Stop
        cmp.w   #1,d0
        bne.s   .step
        move.l  #HOST_FLOPPYSTOP,HOST+HOST_CMD
        jsr     copy_done
        bra     .done
.failed:
        jsr     copy_done
        move.l  rd_state+16,d1                  ; why: 1–5 → 5–9
        bne.s   .told
        moveq   #5,d1
.told:  addq.w  #4,d1
        bra     .why
.read:  move.l  rd_state+8,d7                   ; D7 = the sectors that could not be read
        jsr     copy_done
        moveq   #0,d4
        tst.w   d6
        beq.s   .image
        cmp.w   #2,d6
        beq.s   .made
        jsr     disk_flag                       ; shown: its files are listed in drive A's folder already
        move.w  #1,(a1)
        move.w  #1,rd_real
        jsr     disk_look                       ; (its own icon, if it has one: read from the disk)
        jsr     render_desktop
        jsr     disk_dir
        jsr     open_window
        st      dirty
        bra     .done
.made:  tst.l   d7                              ; an image of the disk shown: the folder it is in opened
        bne.s   .sectors                        ; (or told of, with the sectors that could not be read)
        lea     txt_rd_disks,a0
        jsr     open_window
        st      dirty
        bra     .done
.image:
        jsr     disk_put                        ; its image: into drive A
        tst.w   disk_in
        beq.s   .sectors
        move.w  #2,rd_real                      ; (drive A's disk is the real drive's, by its image)
.sectors:
        tst.l   d7
        beq.s   .done
        tst.w   disk_why                        ; (the image could not be put there: that is said)
        bne.s   .done
        lea     rd_text,a1                      ; "3 of the disk's sectors could not be read …"
        move.l  d7,d0
        jsr     put_number
        lea     txt_rd_bad,a0
        jsr     copy_str
        moveq   #11,d1
.why:   move.w  d1,disk_why
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; Write to Real Disk..., in the menu on a disk's image (window A3's chosen entry), writes that image to the disk
; in the real drive; File → Format Real Disk... an empty disk of the kind chosen. ALL that is on the disk is
; gone, so it is asked first (the question's buttons are the kinds to format). The host writes in the
; background, each track read back and checked (HOST_FLOPPYWRITE); the box tells the track, with Stop, which
; leaves the disk half written: that is said. A real disk shown in drive A leaves it first: it is another
; disk after this. What is wrong is said in a box (no disk, a write-protected one, a track that does not
; read back as written), and that it is done
write_disk:
        movem.l d0-d7/a0-a6,-(sp)
        move.w  W_SEL(a3),d0
        bmi     wd_done
        jsr     entry_source                    ; → src_buf its path, D3 = 1 a folder
        tst.w   d3
        bne     wd_done
        lea     rd_text,a1                      ; "… is replaced by what is in Work.img …"
        lea     txt_rw_ask1,a0
        jsr     copy_str
        lea     name_buf,a0
        jsr     copy_str
        lea     txt_rw_ask2,a0
        jsr     copy_str
        lea     rd_text,a0
        lea     txt_rw_buttons,a1
        lea     txt_rd_title,a2
        moveq   #ALERT_WARNING,d1
        rom     ROM_ALERT
        cmp.l   #1,d0
        bne     wd_done
        moveq   #0,d5                           ; D5 = 0: the image at src_buf
        bra.s   wd_go
format_disk:
        movem.l d0-d7/a0-a6,-(sp)
        lea     txt_rf_ask,a0
        lea     txt_rf_buttons,a1
        lea     txt_rd_title,a2
        moveq   #ALERT_WARNING,d1
        rom     ROM_ALERT
        tst.l   d0
        beq     wd_done
        cmp.l   #3,d0                           ; (Cancel, the last)
        bhi     wd_done
        lea     rf_kinds,a0
        moveq   #0,d5
        move.b  -1(a0,d0.w),d5                  ; D5 = the kind + 1: an empty disk of it
wd_go:  tst.w   rd_real                         ; a real disk shown in drive A: out of it
        beq.s   .free
        moveq   #0,d4
        jsr     eject_drive
.free:  jsr     copy_clear
        move.l  #src_buf,HOST+HOST_ARG0
        tst.w   d5
        beq.s   .image
        clr.l   HOST+HOST_ARG0
.image: move.l  d5,HOST+HOST_ARG1
        move.l  #HOST_FLOPPYWRITE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        beq.s   .begun
        moveq   #14,d1                          ; not an image that is written …
        cmp.l   #ERR_NOT_ARCHIVE,d0
        beq     wd_why
        moveq   #10,d1                          ; … no real drive can be had here …
        cmp.l   #ERR_BAD_CMD,d0
        beq     wd_why
        moveq   #17,d1                          ; … or the image could not be read
        bra     wd_why
.begun: move.w  #2,cp_real                      ; (2: it is written)
        clr.w   rd_list
        lea     rd_state,a0
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
.step:  move.l  #rd_state,HOST+HOST_ARG0
        move.l  #dst_buf,HOST+HOST_ARG1
        move.l  #HOST_FLOPPYSTEP,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .failed
        beq.s   .written
        jsr     cp_show
        jsr     cp_frame                        ; → D0 = 1 Stop
        cmp.w   #1,d0
        bne.s   .step
        move.l  #HOST_FLOPPYSTOP,HOST+HOST_CMD
        jsr     copy_done
        moveq   #15,d1                          ; stopped: the disk is half written
        bra.s   wd_why
.failed:
        jsr     copy_done
        move.l  rd_state+16,d0                  ; why: 6 write-protected → 12, 7 a track not as written → 13,
        moveq   #12,d1                          ;   3 no disk → 7, 1 and 2 (no device, no drive) → 5 and 6,
        cmp.l   #6,d0                           ;   else → 16 (the device gave up)
        beq.s   wd_why
        moveq   #13,d1
        cmp.l   #7,d0
        beq.s   wd_why
        moveq   #16,d1
        tst.l   d0
        beq.s   wd_why
        cmp.l   #3,d0
        bhi.s   wd_why
        move.l  d0,d1
        addq.w  #4,d1
        bra.s   wd_why
.written:
        jsr     copy_done
        lea     txt_rw_done,a0
        sub.l   a1,a1                           ; (OK)
        lea     txt_rd_title,a2
        moveq   #ALERT_INFO,d1
        rom     ROM_ALERT
        bra.s   wd_done
wd_why: move.w  d1,disk_why
wd_done:
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Each frame, from the main loop: the real drive watched, if that is asked for. The host is asked now and then:
; a disk has been put in (it is read, as Read Real Disk does), or the disk has been taken out (out of drive A
; too, if that is the one there). Not while a menu is open or the mouse's button is held
disk_watch:
        btst    #3,disk_set
        bne.s   .on
        tst.w   rd_real                         ; (not watched, but shown: the host tells if a file could not be
        bne.s   .on                             ; read because the disk is not there any more)
        tst.w   rd_watch                        ; (not any more: the host told so, once)
        beq.s   .off
        clr.w   rd_watch
        clr.l   HOST+HOST_ARG0
        move.l  #HOST_FLOPPYWATCH,HOST+HOST_CMD
.off:   rts
.on:    movem.l d0/d4,-(sp)
        move.l  frame,d0
        and.w   #31,d0
        bne.s   .done
        tst.w   menu_open                       ; (−1: none is)
        bpl.s   .done
        tst.w   dragging
        bne.s   .done
        btst    #0,INP+INP_MOUSE_BTN+1
        bne.s   .done
        moveq   #0,d0
        btst    #3,disk_set
        beq.s   .ask
        moveq   #1,d0
.ask:   move.w  d0,rd_watch
        move.l  d0,HOST+HOST_ARG0
        move.l  #HOST_FLOPPYWATCH,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        cmp.l   #1,d0
        bne.s   .gone
        bsr     show_disk
        bra.s   .done
.gone:  cmp.l   #2,d0
        bne.s   .done
        tst.w   rd_real
        beq.s   .done
        moveq   #0,d4
        jsr     eject_drive
.done:  movem.l (sp)+,d0/d4
        rts

; The box drawn while a real disk is read, on its window A3's inside (cp_draw's)
rd_draw:
        movem.l d0-d7/a0-a2,-(sp)
        jsr     app_canvas
        move.l  rd_state+12,d0                  ; whose disk it is, once that is known
        cmp.l   #3,d0
        bls.s   .kind
        moveq   #0,d0
.kind:  lsl.w   #2,d0
        lea     rd_kinds,a0
        cmp.w   #2,cp_real                      ; (or which kind of disk is written)
        bne.s   .kinds
        lea     rw_kinds,a0
.kinds: move.l  (a0,d0.w),a0
        moveq   #CP_X,d0
        moveq   #CP_NAME_Y,d1
        moveq   #C_TEXT,d2
        moveq   #1,d3
        jsr     draw_text
        tst.w   rd_list                         ; only its list of files: "Its list of files: 3 tracks read"
        beq.s   .whole
        lea     cp_text,a1
        lea     txt_rd_list,a0
        jsr     copy_str
        move.l  rd_state,d0
        jsr     put_number
        lea     txt_rd_tracks,a0
        jsr     copy_str
        lea     cp_text,a0
        moveq   #CP_X,d0
        moveq   #CP_BAR_Y+1,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        jsr     draw_text
        bra     .device
.whole: bsr     cp_far                          ; → D0 = how far
        move.l  d0,d6
        bsr     cp_bar
        tst.l   rd_state                        ; "Track 37 of 160", once the first is read
        beq     .device
        lea     cp_text,a1
        lea     txt_rd_track,a0
        jsr     copy_str
        move.l  rd_state,d0
        jsr     put_number
        lea     txt_cp_of,a0
        jsr     copy_str
        move.l  rd_state+4,d0
        jsr     put_number
        lea     cp_text,a0
        moveq   #CP_X,d0
        moveq   #CP_FILE_Y,d1
        moveq   #C_TEXT,d2
        moveq   #0,d3
        jsr     draw_text
        lea     txt_rw_back,a0                  ; (written: each track is read back)
        cmp.w   #2,cp_real
        beq.s   .bad
        lea     txt_rd_all,a0                   ; the sectors that could not be read
        move.l  rd_state+8,d0
        beq.s   .bad
        lea     cp_text,a1
        jsr     put_number
        lea     txt_rd_one,a0
        cmp.l   #1,rd_state+8
        beq.s   .one
        lea     txt_rd_some,a0
.one:   jsr     copy_str
        lea     cp_text,a0
.bad:   moveq   #CP_X,d0
        moveq   #CP_SIZE_Y,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
.device:
        move.l  #cp_name,HOST+HOST_ARG0         ; what the drive is on, beside Stop
        move.l  #40,HOST+HOST_ARG1              ; (as much as there is room for)
        move.l  #HOST_FLOPPYINFO,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .stop
        lea     cp_name,a0
        moveq   #CP_X,d0
        moveq   #CP_BTN_Y+5,d1
        moveq   #C_TEXTDIM,d2
        moveq   #0,d3
        jsr     draw_text
.stop:  lea     txt_cp_stop,a0
        move.l  #CP_BTN_X,d1
        moveq   #CP_BTN_Y,d2
        moveq   #CP_BTN_W,d3
        moveq   #CP_BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        movem.l (sp)+,d0-d7/a0-a2
        rts

rd_kinds:       dc.l    txt_rd_look,txt_rd_amiga,txt_rd_st,txt_rd_pc
rd_whys:        dc.l    txt_rd_nodev,txt_rd_nodrive,txt_rd_nodisk,txt_rd_unknown,txt_rd_gaveup,txt_rd_nohost,rd_text
                dc.l    txt_rw_protected,txt_rw_wrong,txt_rw_kind,txt_rw_stopped,txt_rw_gaveup,txt_rw_noimage
rw_kinds:       dc.l    txt_rw_look,txt_rw_amiga,txt_rw_st,txt_rw_pc
rf_kinds:       dc.b    DISK_PC1440+1,DISK_PC720+1,DISK_AMIGA+1,0

txt_rd_title:   dc.b    "Real Disk",0
txt_rd_write:   dc.b    "Write to Real Disk...",0
txt_rd_format:  dc.b    "Format Real Disk...",0
txt_rw_ask1:    dc.b    "All that is on the disk in the real drive is replaced by what is in ",0
txt_rw_ask2:    dc.b    ". Nothing of what was on the disk can be had back.",0
txt_rw_buttons: dc.b    "Write|Cancel",0
txt_rf_ask:     dc.b    "Format the disk in the real drive? All that is on it is gone, and nothing of it can be had back. (An Atari ST reads a PC's disk of 720 KB.)",0
txt_rf_buttons: dc.b    "PC, 1.44 MB|PC, 720 KB|Amiga, 880 KB|Cancel",0
txt_rw_look:    dc.b    "Looking for the disk",0
txt_rw_amiga:   dc.b    "Writing an Amiga disk",0
txt_rw_st:      dc.b    "Writing an Atari ST disk",0
txt_rw_pc:      dc.b    "Writing a PC disk",0
txt_rw_back:    dc.b    "Each track is read back and checked",0
txt_rw_done:    dc.b    "The disk is written. Every track of it was read back and is as it should be.",0
txt_rw_protected: dc.b  "The disk is write-protected: nothing was written. Close the tab in its corner and try once more.",0
txt_rw_wrong:   dc.b    "A track did not read back as it was written, three times over. The disk is worn out, or of the wrong kind (a disk of 1.44 MB has a second hole, one of 720 KB does not). What is on it now is part old, part new.",0
txt_rw_kind:    dc.b    "This image is of no disk that is written to a real one. A PC's of 720 KB and 1.44 MB, an Atari ST's of 720 KB and an Amiga's of 880 KB are (.img, .st, .adf).",0
txt_rw_noimage: dc.b    "The image could not be read, so nothing was written to the disk.",0
txt_rw_stopped: dc.b    "The writing was stopped. What is on the disk now is part old, part new: write it or format it again before it is used.",0
txt_rw_gaveup:  dc.b    "The disk could not be written: the Greaseweazle did not answer as it should. Plug it in again and try once more. What is on the disk now may be part old, part new.",0
txt_rd_show:    dc.b    "Show Real Disk",0
txt_rd_image:   dc.b    "Read Real Disk to an Image...",0
txt_rd_list:    dc.b    "Its list of files: ",0
txt_rd_tracks:  dc.b    " tracks read",0
txt_rd_folder:  dc.b    "/Disks",0
txt_rd_disks:   dc.b    "Disks/",0
txt_rd_make:    dc.b    "Create Image",0
txt_rd_look:    dc.b    "Looking for the disk",0
txt_rd_amiga:   dc.b    "Reading an Amiga disk",0
txt_rd_st:      dc.b    "Reading an Atari ST disk",0
txt_rd_pc:      dc.b    "Reading a PC disk",0
txt_rd_track:   dc.b    "Track ",0
txt_rd_all:     dc.b    "Every sector read so far",0
txt_rd_one:     dc.b    " sector could not be read",0
txt_rd_some:    dc.b    " sectors could not be read",0
txt_rd_bad:     dc.b    " of the disk's sectors could not be read. They are empty in its image, which is in the folder Disks.",0
txt_rd_nodev:   dc.b    "No Greaseweazle is plugged in. A real disk is read in a disk drive on a Greaseweazle, on one of the computer's USB ports.",0
txt_rd_nodrive: dc.b    "The Greaseweazle finds no disk drive. Look at the drive's cable and its power.",0
txt_rd_nodisk:  dc.b    "There is no disk in the drive.",0
txt_rd_unknown: dc.b    "NovaOS finds no files on this disk. It reads a PC's disks of 720 KB and 1.44 MB, an Atari ST's and an Amiga's; this one may be unformatted, or load its own way, as many a game's disk does.",0
txt_rd_gaveup:  dc.b    "The disk could not be read: the Greaseweazle did not answer as it should. Plug it in again and try once more.",0
txt_rd_nohost:  dc.b    "There is no real disk drive to read a disk in here.",0
        even
