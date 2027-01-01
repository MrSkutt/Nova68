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
        jsr     disk_out                        ; (drive A's folder is made anew)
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
        move.l  (a0,d0.w),a0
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

txt_rd_title:   dc.b    "Real Disk",0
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
