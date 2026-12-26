; Nova 68 Basic – the runtime library.
;
; The Basic compiler (src/Nova68.Basic) turns a program into 68k assembler that calls
; these routines, and includes this file at the end. It needs nova68.i.
;
; Conventions:
; - Numbers: whole numbers (%) in D0, decimal numbers in FP0 (double), strings in A0.
; - Every routine may change D0–D2, A0–A2 and FP0–FP1; the others are kept.
; - A string is a pointer to [owner.l][length.l][UTF-8 bytes, padded to even], or 0 for "".
;   The owner is the address of the variable that holds it, 0 for a temporary string,
;   or −1 for a constant in the program. Strings live in their own heap, which is
;   compacted at statement boundaries: live strings are found through their owners.
; - Arrays and loaded files come from the free RAM after the program, upwards.

RT_HEAP_BASE    equ     $05000000       ; strings: 32 MB (an app's: in its room, rt_heap_base …)
RT_HEAP_END     equ     $07000000       ; below it the stack, from $08000000 down
RT_GC_RESERVE   equ     1024*1024       ; compact when less than this is free
RT_TAB          equ     14              ; PRINT's tab stops
RT_CBUF         equ     512             ; text buffer for printing and paths
RT_APP_TITLE    equ     120             ; an app's title, with its 0

        text

; ── Start and end ─────────────────────────────────────────────────

; A1 = the first free address after the program.
rt_init:
        move.l  a1,d0
        addq.l  #3,d0
        and.b   #$FC,d0
        move.l  d0,rt_perm
        move.l  #RT_HEAP_BASE,rt_heap
        move.l  #RT_HEAP_BASE,rt_heap_base
        move.l  #RT_HEAP_END,rt_heap_end
        move.l  SYS+SYS_FRAME_COUNT,d0
        move.l  d0,rt_frame0
        eor.l   #$2545F491,d0
        bne.s   .seed
        moveq   #1,d0
.seed:  move.l  d0,rt_seed
        move.l  #14,rt_fg
        clr.l   rt_bg
        move.l  #1,rt_loop
        bsr     rt_ginit
        bra     rt_cls

; The end of the program: the screen stays as it is (stop or reset the machine to leave). An app's
; window closes instead (sdk/basic/app.s)
rt_end: sub.l   a0,a0                   ; (what LPRINT sent: printed)
        bsr     rt_lprint_end
        tst.l   rt_app
        bne     rt_app_end
        bsr     rt_show
.wait:  rom     ROM_WAITVBL
        if      NB_ANIM
        bsr     rt_anim_tick            ; (the sprites that play a tag play on)
        endif
        bra.s   .wait

; A0 = the message (zero-terminated). Shows it with the line and ends the program.
; It uses no strings, so that it also works when the string heap is full.
rt_error:
        clr.l   rt_outh                 ; not into a file
        tst.l   rt_errmode
        beq.s   .stop
        tst.l   rt_inerr
        bne.s   .stop                   ; an error while handling one stops the program
        move.l  a0,rt_errmsg
        move.l  rt_line,rt_errline
        move.l  rt_stmtsp,sp
        move.l  sp,rt_errsp
        move.l  rt_stmtpc,rt_errpc
        move.l  rt_stmtnext,rt_errnext
        cmp.l   #1,rt_errmode
        beq.s   .next
        move.l  #1,rt_inerr
        move.l  rt_onerr,a0
        jmp     (a0)
.next:  move.l  rt_errnext,a0
        jmp     (a0)
.stop:  tst.l   rt_app                  ; an app: the error in its title, and it stops
        bne     rt_app_fail
        move.l  a0,-(sp)
        move.l  #9,rt_fg                ; red
        tst.l   rt_ccol
        beq.s   .col
        bsr     rt_pnl
.col:   lea     rt_txt_error,a0
        bsr     rt_pcstr
        move.l  rt_line,d0
        bsr     rt_pint
        lea     rt_txt_colon,a0
        bsr     rt_pcstr
        move.l  (sp)+,a0
        bsr     rt_pcstr
        bra     rt_end

; ── A program that is an app (APP, sdk/basic/app.s): END and errors go back to NovaOS ──

; END: its window closes (from another of its windows: all of them, ROM_APPWINCLOSE 0)
rt_app_end:
        move.l  rt_app_sp,sp
        tst.w   rt_curwin
        beq.s   .first
        moveq   #0,d1
        rom     ROM_APPWINCLOSE
        moveq   #0,d0
        rts
.first: moveq   #APP_CLOSE,d0
        rts

; An error (A0 its message): "Line 12: Division by zero" in its title, and nothing more is done
rt_app_fail:
        move.l  a0,a2
        lea     rt_app_title,a1
        lea     rt_app_txt_line,a0
.cp1:   move.b  (a0)+,(a1)+
        bne.s   .cp1
        subq.l  #1,a1
        move.l  rt_line,d0                      ; its line, in digits
        lea     rt_app_title+96,a0
        clr.b   -(a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
.cp2:   move.b  (a0)+,(a1)+
        bne.s   .cp2
        subq.l  #1,a1
        move.b  #':',(a1)+
        move.b  #' ',(a1)+
        moveq   #RT_APP_TITLE-24,d0
.cp3:   move.b  (a2)+,(a1)+
        dbeq    d0,.cp3
        clr.b   (a1)
        move.l  #1,rt_app_dead
        move.l  rt_app_sp,sp
        move.l  #APP_REDRAW|APP_REDRAWALL,d0    ; (the title in its first window)
        rts

rt_err_strings: lea     rt_e_strings,a0
        bra     rt_error
rt_err_index:   lea     rt_e_index,a0
        bra     rt_error
rt_err_noarray: lea     rt_e_noarray,a0
        bra     rt_error
rt_err_div:     lea     rt_e_div,a0
        bra     rt_error
rt_err_data:    lea     rt_e_data,a0
        bra     rt_error
rt_err_memory:  lea     rt_e_memory,a0
        bra     rt_error
rt_err_load:    lea     rt_e_load,a0
        bra     rt_error
rt_err_nosong:  lea     rt_e_nosong,a0
        bra     rt_error
rt_err_dim:     lea     rt_e_dim,a0
        bra     rt_error
rt_err_type:    lea     rt_e_type,a0
        bra     rt_error
rt_err_nobank:  lea     rt_e_nobank,a0
        bra     rt_error
rt_err_nofont:  lea     rt_e_nofont,a0
        bra     rt_error
rt_err_screen:  lea     rt_e_screen,a0
        bra     rt_error
rt_err_layer:   lea     rt_e_layer,a0
        bra     rt_error
rt_err_bob:     lea     rt_e_bob,a0
        bra     rt_error
rt_err_getimg:  lea     rt_e_getimg,a0
        bra     rt_error
rt_err_mchannel: lea    rt_e_mchannel,a0
        bra     rt_error
rt_err_mfx:     lea     rt_e_mfx,a0
        bra     rt_error
rt_err_mlong:   lea     rt_e_mlong,a0
        bra     rt_error
rt_err_mnote:   lea     rt_e_mnote,a0
        bra     rt_error
rt_err_groups:  lea     rt_e_groups,a0
        bra     rt_error
rt_err_channel: lea     rt_e_channel,a0
        bra     rt_error
rt_err_isopen:  lea     rt_e_isopen,a0
        bra     rt_error
rt_err_notfound: lea    rt_e_notfound,a0
        bra     rt_error
rt_err_open:    lea     rt_e_open,a0
        bra     rt_error
rt_err_notopen: lea     rt_e_notopen,a0
        bra     rt_error
rt_err_notout:  lea     rt_e_notout,a0
        bra     rt_error
rt_err_notin:   lea     rt_e_notin,a0
        bra     rt_error
rt_err_fio:     lea     rt_e_fio,a0
        bra     rt_error
rt_err_fname:   lea     rt_e_fname,a0
        bra     rt_error
rt_err_nonet:   lea     rt_e_nonet,a0
        bra     rt_error
rt_err_netaddr: lea     rt_e_netaddr,a0
        bra     rt_error
; D0 = what a connection gave (READ, WRITE): its error
rt_err_link:    lea     rt_e_closed,a0
        cmp.l   #ERR_CLOSED,d0
        beq     rt_error
        lea     rt_e_noanswer,a0
        cmp.l   #ERR_NOT_FOUND,d0
        beq     rt_error
        lea     rt_e_cert,a0
        cmp.l   #ERR_ACCESS,d0
        beq     rt_error
        lea     rt_e_broke,a0
        bra     rt_error
rt_err_nomap:   lea     rt_e_nomap,a0
        bra     rt_error
rt_err_mapsize: lea     rt_e_mapsize,a0
        bra     rt_error

; ── ON ERROR and RESUME ───────────────────────────────────────────
; With ON ERROR each statement notes where it starts (rt_stmtpc), where the next one
; starts (rt_stmtnext) and the stack between statements (rt_stmtsp). An error goes back to
; that stack and on from there.

; Out: A0 = ERR$, the message of the last error ("" if none)
rt_errstr:
        move.l  rt_errmsg,d0
        bne.s   .have
        lea     rt_txt_empty,a2
        moveq   #0,d0
        move.l  a2,a0
        bra     rt_snew
.have:  move.l  d0,a0
        move.l  a0,a1
        moveq   #-1,d0
.len:   addq.l  #1,d0
        tst.b   (a1)+
        bne.s   .len
        bra     rt_snew

; RESUME: the statement with the error again
rt_resume:
        clr.l   rt_inerr
        move.l  rt_errsp,sp
        move.l  rt_errpc,a0
        jmp     (a0)

; RESUME NEXT: the statement after it
rt_resume_next:
        clr.l   rt_inerr
        move.l  rt_errsp,sp
        move.l  rt_errnext,a0
        jmp     (a0)

; RESUME label: called, and the program goes on at the label
rt_resume_at:
        move.l  (sp)+,a0
        clr.l   rt_inerr
        move.l  rt_errsp,sp
        jmp     (a0)

; ── Files ─────────────────────────────────────────────────────────
; Channels 1–10. Per channel: [the ROM's handle + 1 (0 = closed).l][mode.l]
; [a byte looked at by EOF.l: −1 none, −2 the end]. Names are on the machine's drive.
; A connection (OPEN NET: tcp:// or tls://) has the mode RT_NET; it is read and written.

RT_FILES        equ     10
RT_NET          equ     4

; D0 = the channel → A1 = its entry
rt_fchan:
        subq.l  #1,d0
        cmp.l   #RT_FILES,d0
        bhs     rt_err_channel
        mulu.l  #12,d0
        lea     rt_files,a1
        add.l   d0,a1
        rts

; OPEN: D0 = the channel, D1 = MODE_READ / MODE_WRITE / MODE_APPEND, A0 = the name
rt_open:
        movem.l d3/a3,-(sp)
        move.l  d1,d3
        move.l  a0,-(sp)
        bsr     rt_fchan
        move.l  a1,a3
        move.l  (sp)+,a0
        tst.l   (a3)
        bne     rt_err_isopen
        bsr     rt_bytes
        cmp.l   #RT_CBUF-1,d0
        bhs     rt_err_fname
        lea     rt_ibuf,a0
        bra.s   .t
.c:     move.b  (a2)+,(a0)+
.t:     subq.l  #1,d0
        bpl.s   .c
        clr.b   (a0)
        lea     rt_ibuf,a0
        move.l  d3,d1
        cmp.l   #RT_NET,d1
        bne.s   .rom
        moveq   #0,d1                   ; (a connection: its certificate one the computer trusts)
.rom:   rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        addq.l  #1,d0
        move.l  d0,(a3)
        move.l  d3,4(a3)
        move.l  #-1,8(a3)
        movem.l (sp)+,d3/a3
        rts
.fail:  cmp.l   #RT_NET,d3
        beq.s   .net
        cmp.l   #ERR_NOT_FOUND,d0
        beq     rt_err_notfound
        bra     rt_err_open
.net:   cmp.l   #ERR_NO_NET,d0
        beq     rt_err_nonet
        cmp.l   #ERR_BAD_ARG,d0
        beq     rt_err_netaddr
        bra     rt_err_open

; CLOSE: D0 = the channel, or −1 for all of them
rt_close:
        tst.l   d0
        bmi.s   .all
        bsr     rt_fchan
        bra.s   rt_fclose1
.all:   moveq   #RT_FILES,d0
.l:     move.l  d0,-(sp)
        bsr     rt_fchan
        bsr.s   rt_fclose1
        move.l  (sp)+,d0
        subq.l  #1,d0
        bne.s   .l
        rts

; A1 = an entry: closes it if it is open
rt_fclose1:
        move.l  (a1),d1
        beq.s   .no
        clr.l   (a1)
        subq.l  #1,d1
        rom     ROM_CLOSE
.no:    rts

; PRINT #: D0 = the channel. The printing goes to it until rt_outh is cleared.
rt_pfile:
        bsr     rt_fchan
        move.l  (a1),d0
        beq     rt_err_notopen
        tst.l   4(a1)
        beq     rt_err_notout           ; MODE_READ
        move.l  d0,rt_outh
        clr.l   rt_outnet
        cmp.l   #RT_NET,4(a1)
        seq     rt_outnet+3
        rts

; D0 bytes at A2 into the file of PRINT #
rt_fbytes:
        move.l  d0,d2
        beq.s   .none
        cmp.l   #-1,rt_outh                     ; LPRINT: to the printer
        beq.s   .printer
        move.l  a2,a0
.more:  move.l  rt_outh,d1
        subq.l  #1,d1
        rom     ROM_WRITE
        tst.l   d0
        bmi.s   .fail
        add.l   d0,a0
        sub.l   d0,d2
        beq.s   .none
        rom     ROM_WAITVBL             ; a connection with much still to send: the rest a frame later
        bra.s   .more
.fail:  tst.l   rt_outnet
        bne     rt_err_link
        bra     rt_err_fio
.none:  rts
.printer:
        move.l  a2,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        move.l  #1,rt_lprinted
        rts

; LPRINT END: what LPRINT sent printed (/Printouts/name.pdf), A0 its name or 0 ("Printout"); the program's end does it too
rt_lprint_end:
        tst.l   rt_lprinted
        beq.s   .none
        clr.l   rt_lprinted
        clr.l   HOST+HOST_ARG1
        tst.l   rt_app                  ; an app: named as its window (without a name), and watched
        beq.s   .end                    ; in the Printer after this event (rt_app_answer)
        cmpa.l  #0,a0
        bne.s   .named
        lea     rt_app_title,a0
.named: move.l  #rt_lprn_path,HOST+HOST_ARG1
.end:   move.l  a0,HOST+HOST_ARG0
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        tst.l   rt_app
        beq.s   .none
        tst.l   HOST+HOST_RESULT
        bmi.s   .none
        lea     rt_lprn_path,a0         ; (its .prn beside the PDF)
.find:  tst.b   (a0)+
        bne.s   .find
        move.b  #'p',-4(a0)
        move.b  #'r',-3(a0)
        move.b  #'n',-2(a0)
        move.l  #1,rt_lprn_open
.none:  rts

; The character D0 (0–255) into the file of PRINT #; a line's end into a connection is CR LF, as the net's protocols have it
rt_fputc:
        cmp.l   #10,d0
        bne.s   .one
        cmp.l   #-1,rt_outh             ; (LPRINT: the printer's own)
        beq.s   .one
        tst.l   rt_outnet
        beq.s   .one
        lea     rt_crlf,a2
        moveq   #2,d0
        bra     rt_fbytes
.one:   lea     rt_fbyte,a2
        move.b  d0,(a2)
        moveq   #1,d0
        bra     rt_fbytes

; A4 = an entry → D0 = its next byte, or −1 at the end
rt_fgetc:
        move.l  8(a4),d0
        cmp.l   #-1,d0
        beq.s   .read
        cmp.l   #-2,d0
        beq.s   .end
        move.l  #-1,8(a4)               ; the byte EOF looked at
        rts
.read:  move.l  (a4),d1
        subq.l  #1,d1
        lea     rt_fbyte,a0
        moveq   #1,d2
        rom     ROM_READ
        tst.l   d0
        bmi.s   .fail
        beq.s   .none
        moveq   #0,d0
        move.b  rt_fbyte,d0
        rts
.none:  cmp.l   #RT_NET,4(a4)
        bne.s   .eof
        rom     ROM_WAITVBL             ; a connection: nothing has come yet, so a frame later
        bra.s   .read
.fail:  cmp.l   #RT_NET,4(a4)
        bne     rt_err_fio
        cmp.l   #ERR_CLOSED,d0
        bne     rt_err_link
.eof:   move.l  #-2,8(a4)
.end:   moveq   #-1,d0
        rts

; D0 = a channel opened with OPEN IN → A4 = its entry
rt_fin: bsr     rt_fchan
        move.l  a1,a4
        tst.l   (a4)
        beq     rt_err_notopen
        move.l  4(a4),d0
        beq.s   .in
        cmp.l   #RT_NET,d0
        bne     rt_err_notin
.in:    rts

; INPUT #: D0 = the channel → A0 = the next line, without its line end ("" at the end)
rt_finput:
        movem.l a3-a4,-(sp)
        bsr.s   rt_fin
        lea     rt_ibuf,a3
.next:  bsr     rt_fgetc
        tst.l   d0
        bmi.s   .end
        cmp.b   #10,d0
        beq.s   .end
        cmp.b   #13,d0
        beq.s   .next
        cmp.l   #rt_ibuf+RT_CBUF,a3
        bhs.s   .next                   ; longer than the buffer: the rest is left out
        move.b  d0,(a3)+
        bra.s   .next
.end:   lea     rt_ibuf,a0
        move.l  a3,d0
        sub.l   a0,d0
        movem.l (sp)+,a3-a4
        bra     rt_snew

; EOF: D0 = the channel → D0 = −1 at the end of the file (and for one being written), else 0
rt_eof: move.l  a4,-(sp)
        bsr     rt_fchan
        move.l  a1,a4
        tst.l   (a4)
        beq     rt_err_notopen
        moveq   #-1,d0
        cmp.l   #RT_NET,4(a4)
        beq.s   .net
        tst.l   4(a4)
        bne.s   .done
        bsr     rt_fgetc
        tst.l   d0
        bmi.s   .yes
        move.l  d0,8(a4)                ; put back for the next read
        moveq   #0,d0
        bra.s   .done
.yes:   moveq   #-1,d0
.done:  move.l  (sp)+,a4
        rts
.net:   move.l  8(a4),d1                ; a connection: at its end when it is closed (or broke) and all is read
        cmp.l   #-2,d1
        beq.s   .done
        moveq   #0,d0
        tst.l   d1
        bpl.s   .done                   ; (a byte looked at)
        bsr.s   rt_netstate
        tst.l   d0
        bmi.s   .yes
        cmp.l   #NET_CLOSED<<24,d0
        bne.s   .not
        moveq   #-1,d0
        bra.s   .done
.not:   moveq   #0,d0
        bra.s   .done

; A4 = a connection's entry → D0 = HOST_NETSTATE's answer
rt_netstate:
        move.l  (a4),d0
        subq.l  #1,d0
        move.l  d0,HOST+HOST_ARG0
        move.l  #HOST_NETSTATE,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        rts

; LOC: D0 = the channel → D0 = a connection's bytes that have come and are not read (0 if it broke);
; a file's place in it
rt_loc: move.l  a4,-(sp)
        bsr     rt_fchan
        move.l  a1,a4
        tst.l   (a4)
        beq     rt_err_notopen
        cmp.l   #RT_NET,4(a4)
        bne.s   .file
        bsr.s   rt_netstate
        tst.l   d0
        bpl.s   .n
        moveq   #0,d0
.n:     and.l   #$FFFFFF,d0
        bra.s   .held
.file:  move.l  (a4),d1
        subq.l  #1,d1
        moveq   #0,d2
        moveq   #SEEK_CUR,d3
        move.l  d3,-(sp)
        rom     ROM_SEEK
        move.l  (sp)+,d3
        tst.l   d0
        bmi     rt_err_fio
        tst.l   8(a4)
        bmi.s   .done
        subq.l  #1,d0                   ; (the byte EOF looked at is not read yet)
        bra.s   .done
.held:  tst.l   8(a4)
        bmi.s   .done
        addq.l  #1,d0
.done:  move.l  (sp)+,a4
        rts

; ── The string heap ───────────────────────────────────────────────

; D0 = length in bytes. Out: A0 = a new temporary string (bytes not filled in).
rt_alloc:
        move.l  d0,d1
        add.l   #9,d1
        and.b   #$FE,d1                 ; 8 + the length, even
        move.l  rt_heap,a0
        add.l   a0,d1
        bcs     rt_err_strings
        cmp.l   rt_heap_end,d1
        bhi     rt_err_strings
        move.l  d1,rt_heap
        clr.l   (a0)
        move.l  d0,4(a0)
        rts

; At a statement boundary: compacts the heap when it is nearly full.
rt_gc:  move.l  rt_heap_end,d0
        sub.l   rt_heap,d0
        cmp.l   #RT_GC_RESERVE,d0
        bhs.s   .ok
        bsr     rt_compact
.ok:    rts

; Moves the live strings to the bottom of the heap. A string is live when its owner
; still points at it; the owner is updated with the new address.
rt_compact:
        movem.l d2-d3/a2-a4,-(sp)
        move.l  rt_heap_base,a2         ; reads
        move.l  a2,a3                   ; writes
        move.l  rt_heap,a4
.next:  cmp.l   a4,a2
        bhs.s   .done
        move.l  4(a2),d3
        add.l   #9,d3
        and.b   #$FE,d3                 ; the block's size
        move.l  (a2),d0
        beq.s   .skip
        move.l  d0,a0
        cmp.l   (a0),a2                 ; does the owner still point here?
        bne.s   .skip
        move.l  a3,(a0)
        cmp.l   a2,a3
        beq.s   .stay
        movem.l a2-a3,-(sp)
        move.l  a2,a1
        move.l  a3,a2
        move.l  d3,d0
        bsr     rt_copy                 ; down, so copying forwards is safe
        movem.l (sp)+,a2-a3
.stay:  add.l   d3,a3
.skip:  add.l   d3,a2
        bra.s   .next
.done:  move.l  a3,rt_heap
        movem.l (sp)+,d2-d3/a2-a4
        rts

; Copies D0 bytes from A1 to A2, four at a time (the 68040 allows any alignment).
; A1 and A2 move on. Changes D0 and D1.
rt_copy:
        move.l  d0,d1
        lsr.l   #2,d1
        beq.s   .bytes
.long:  move.l  (a1)+,(a2)+
        subq.l  #1,d1
        bne.s   .long
.bytes: and.w   #3,d0
        bra.s   .bt
.byte:  move.b  (a1)+,(a2)+
.bt:    dbf     d0,.byte
        rts

; A0 = a string (not 0). Out: A0 = a temporary copy.
rt_scopy:
        move.l  a2,-(sp)
        move.l  a0,a2
        move.l  4(a2),d0
        bsr     rt_alloc
        move.l  4(a2),d0
        lea     8(a2),a1
        lea     8(a0),a2
        bsr     rt_copy
        move.l  (sp)+,a2
        rts

; A0 = the value, A1 = the variable (or array place). The variable takes the string:
; a temporary one becomes its own, any other is copied. The old string is let go.
rt_sassign:
        move.l  (a1),d2                 ; the old string
        cmp.l   d2,a0
        beq.s   .done
        move.l  a0,d0
        beq.s   .store
        tst.l   (a0)
        beq.s   .adopt
        move.l  a1,-(sp)
        move.l  d2,-(sp)
        bsr     rt_scopy
        move.l  (sp)+,d2
        move.l  (sp)+,a1
.adopt: move.l  a1,(a0)
.store: move.l  a0,(a1)
        tst.l   d2
        beq.s   .done
        move.l  d2,a0
        cmp.l   (a0),a1
        bne.s   .done
        clr.l   (a0)                    ; the old string is garbage now
.done:  rts

; A0 = a string that was just pushed, A1 = its place on the stack. Makes the stack
; place its owner, so that it survives a compaction during a function call. Out: A0.
rt_spin:
        move.l  a0,d0
        beq.s   .done
        move.l  (a0),d0
        beq.s   .own
        cmp.l   #-1,d0
        beq.s   .done                   ; a constant stays where it is
        move.l  a1,-(sp)
        bsr     rt_scopy
        move.l  (sp)+,a1
.own:   move.l  a1,(a0)
.done:  rts

; A0 = a string taken back from the stack: temporary again.
rt_sunpin:
        move.l  a0,d0
        beq.s   .done
        cmp.l   #-1,(a0)
        beq.s   .done
        clr.l   (a0)
.done:  rts

; A0 = a string. Out: A0 = a temporary string with the same text (for function results).
rt_stemp:
        move.l  a0,d0
        beq.s   .done
        tst.l   (a0)
        beq.s   .done
        bra     rt_scopy
.done:  rts

; Lets the string in the variable at A1 go, and empties the variable.
rt_sclear:
        move.l  (a1),d0
        beq.s   .done
        move.l  d0,a0
        cmp.l   (a0),a1
        bne.s   .empty
        clr.l   (a0)
.empty: clr.l   (a1)
.done:  rts

; Out: D0 = the length of A0 in bytes, A2 = its first byte. A0 is kept.
rt_bytes:
        move.l  a0,d0
        beq.s   .empty
        move.l  4(a0),d0
        lea     8(a0),a2
        rts
.empty: moveq   #0,d0
        lea     rt_txt_empty,a2
        rts

; A0 + A1 → A0, a new string.
rt_concat:
        movem.l d3-d4/a3-a4,-(sp)
        bsr     rt_bytes
        move.l  d0,d3
        move.l  a2,a3
        move.l  a1,a0
        bsr     rt_bytes
        move.l  d0,d4
        move.l  a2,a4
        move.l  d3,d0
        add.l   d4,d0
        bsr     rt_alloc
        move.l  a0,-(sp)
        lea     8(a0),a2
        move.l  a3,a1
        move.l  d3,d0
        bsr     rt_copy
        move.l  a4,a1
        move.l  d4,d0
        bsr     rt_copy
        move.l  (sp)+,a0
        movem.l (sp)+,d3-d4/a3-a4
        rts

; A0 compared with A1, byte by byte. Out: D0 = −1, 0 or 1.
rt_scmp:
        movem.l d3/a3,-(sp)
        bsr     rt_bytes
        move.l  d0,d3
        move.l  a2,a3
        move.l  a1,a0
        bsr     rt_bytes                ; D0/A2 = the right one
.loop:  tst.l   d3
        beq.s   .lend
        tst.l   d0
        beq.s   .greater
        move.b  (a3)+,d1
        cmp.b   (a2)+,d1
        bhi.s   .greater
        blo.s   .less
        subq.l  #1,d3
        subq.l  #1,d0
        bra.s   .loop
.lend:  tst.l   d0
        bne.s   .less
        moveq   #0,d0
        bra.s   .done
.less:  moveq   #-1,d0
        bra.s   .done
.greater:
        moveq   #1,d0
.done:  movem.l (sp)+,d3/a3
        rts

; A0 = bytes, D0 = how many. Out: A0 = a new string with them.
rt_snew:
        move.l  a0,-(sp)
        move.l  d0,-(sp)
        bsr     rt_alloc
        move.l  (sp)+,d0
        move.l  (sp)+,a1
        move.l  a0,-(sp)
        lea     8(a0),a2
        bsr     rt_copy
        move.l  (sp)+,a0
        rts

; ── Numbers as text ───────────────────────────────────────────────

; D0 → A0, the number in decimal.
rt_istr:
        lea     rt_cbuf+16,a0
        move.l  d0,d1
        bpl.s   .pos
        neg.l   d1
.pos:   move.l  d1,d2
.digit: moveq   #0,d1
        divul.l #10,d1:d2               ; d2 = quotient, d1 = remainder
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d2
        bne.s   .digit
        tst.l   d0
        bpl.s   .make
        move.b  #'-',-(a0)
.make:  lea     rt_cbuf+16,a1
        move.l  a1,d0
        sub.l   a0,d0
        bra     rt_snew

; FP0 → A0, the number as text: up to 15 significant digits, whole numbers without
; decimals, and powers of ten for very large or small numbers (1.5E+20).
rt_fstr:
        movem.l d3-d6/a3,-(sp)
        fmove.x fp2,-(sp)
        fmove.x fp3,-(sp)
        lea     rt_cbuf,a3              ; the text is built here
        fmove.x fp0,fp2
        fcmp.x  fp2,fp2
        fbun    .nan
        ftst.x  fp2
        fbeq    .zero
        fboge   .notneg
        move.b  #'-',(a3)+
        fneg.x  fp2,fp2
.notneg:
        fcmp.d  #1e300,fp2
        fbgt    .inf
        ; e = floor(log10(v)), m = round(v · 10^(14 − e)): fifteen digits
        flog10.x fp2,fp1
        fintrz.x fp1,fp0
        fcmp.x  fp0,fp1
        fbge    .eok
        fsub.l  #1,fp0                  ; floor for negative exponents
.eok:   fmove.l fp0,d4                  ; d4 = e
        moveq   #14,d0
        sub.l   d4,d0
        fmove.l d0,fp1
        ftentox.x fp1,fp1
        fmul.x  fp2,fp1
        fint.x  fp1,fp3                 ; m, rounded to nearest
        fcmp.d  #1e15,fp3
        fblt    .mlow
        addq.l  #1,d4                   ; it rounded up to 10^15
        fdiv.l  #10,fp3
        fint.x  fp3,fp3
        bra.s   .mok
.mlow:  fcmp.d  #1e14,fp3
        fbge    .mok
        subq.l  #1,d4                   ; log10 was a little too high
        fmul.l  #10,fp3
.mok:   ; The fifteen digits in rt_digits, last first
        lea     rt_digits+15,a0
        moveq   #14,d1
.dig:   fmove.x fp3,fp1
        fdiv.l  #10,fp1
        fintrz.x fp1,fp1                ; q = m div 10
        fmove.x fp1,fp0
        fmul.l  #10,fp0
        fsub.x  fp0,fp3                 ; m − 10q: the digit
        fmove.l fp3,d2
        add.b   #'0',d2
        move.b  d2,-(a0)
        fmove.x fp1,fp3
        dbf     d1,.dig
        moveq   #15,d6                  ; d6 = significant digits
        lea     rt_digits,a1
.trim:  cmp.b   #'0',-1(a1,d6.w)
        bne.s   .trimmed
        subq.w  #1,d6
        bra.s   .trim
.trimmed:
        lea     rt_digits,a0
        cmp.l   #15,d4
        bge     .sci
        cmp.l   #-5,d4
        blt     .sci
        tst.l   d4
        bmi.s   .small
        ; 0 ≤ e < 15: e + 1 digits before the point
        move.l  d4,d0
.ip:    move.b  (a0)+,(a3)+
        subq.w  #1,d6
        dbf     d0,.ip
        tst.w   d6
        ble     .make
        move.b  #'.',(a3)+
        subq.w  #1,d6
.fp:    move.b  (a0)+,(a3)+
        dbf     d6,.fp
        bra     .make
.small: ; e < 0: 0.000ddd
        move.b  #'0',(a3)+
        move.b  #'.',(a3)+
        move.l  d4,d0
        not.l   d0                      ; −e − 1 zeros
        bra.s   .zt
.zl:    move.b  #'0',(a3)+
.zt:    dbf     d0,.zl
        subq.w  #1,d6
.sl:    move.b  (a0)+,(a3)+
        dbf     d6,.sl
        bra     .make
.sci:   ; d.ddddE+xx
        move.b  (a0)+,(a3)+
        subq.w  #1,d6
        ble.s   .exp
        move.b  #'.',(a3)+
        subq.w  #1,d6
.sc:    move.b  (a0)+,(a3)+
        dbf     d6,.sc
.exp:   move.b  #'E',(a3)+
        move.b  #'+',(a3)+
        move.l  d4,d0
        bpl.s   .ep
        move.b  #'-',-1(a3)
        neg.l   d0
.ep:    bsr.s   .digits
        bra.s   .make

.zero:  move.b  #'0',(a3)+
        bra.s   .make
.nan:   move.b  #'N',(a3)+
        move.b  #'a',(a3)+
        move.b  #'N',(a3)+
        bra.s   .make
.inf:   move.b  #'I',(a3)+
        move.b  #'n',(a3)+
        move.b  #'f',(a3)+

.make:  lea     rt_cbuf,a0
        move.l  a3,d0
        sub.l   a0,d0
        bsr     rt_snew
        fmove.x (sp)+,fp3
        fmove.x (sp)+,fp2
        movem.l (sp)+,d3-d6/a3
        rts

; D0 (unsigned) → decimal digits at A3, without leading zeros.
.digits:
        lea     rt_digits+24,a0
.dl:    moveq   #0,d1
        divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .dl
.dc:    move.b  (a0)+,(a3)+
        cmp.l   #rt_digits+24,a0
        bne.s   .dc
        rts

; A0 = text → FP0, the number at its start: spaces, a sign, digits with a decimal
; point and an exponent, or $hex / %binary. Text that is not a number gives 0.
rt_val:
        movem.l d3-d4,-(sp)
        fmove.x fp2,-(sp)
        bsr     rt_bytes                ; D0 bytes at A2
        fmove.l #0,fp0
        moveq   #0,d3                   ; minus
.sp:    subq.l  #1,d0
        bmi     .done
        move.b  (a2)+,d1
        cmp.b   #' ',d1
        beq.s   .sp
        cmp.b   #'-',d1
        bne.s   .plus
        moveq   #1,d3
        bra.s   .first
.plus:  cmp.b   #'+',d1
        beq.s   .first
        bra.s   .have
.first: subq.l  #1,d0
        bmi     .done
        move.b  (a2)+,d1
.have:  cmp.b   #'$',d1
        beq     .hex
        cmp.b   #'%',d1
        beq     .bin
        ; whole part
        fmove.l #10,fp1
.int:   sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .notdigit
        fmul.x  fp1,fp0
        ext.w   d1
        ext.l   d1
        fadd.l  d1,fp0
        subq.l  #1,d0
        bmi     .sign
        move.b  (a2)+,d1
        bra.s   .int
.notdigit:
        add.b   #'0',d1
        cmp.b   #'.',d1
        bne.s   .exp
        ; decimals
        fmove.l #1,fp1
.dec:   subq.l  #1,d0
        bmi.s   .sign
        move.b  (a2)+,d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .decend
        fdiv.l  #10,fp1
        ext.w   d1
        ext.l   d1
        fmove.l d1,fp2
        fmul.x  fp1,fp2
        fadd.x  fp2,fp0
        bra.s   .dec
.decend:
        add.b   #'0',d1
.exp:   or.b    #$20,d1
        cmp.b   #'e',d1
        bne.s   .sign
        moveq   #0,d4                   ; the exponent
        moveq   #0,d2                   ; its sign
        subq.l  #1,d0
        bmi.s   .sign
        move.b  (a2)+,d1
        cmp.b   #'-',d1
        bne.s   .eplus
        moveq   #1,d2
        bra.s   .enext
.eplus: cmp.b   #'+',d1
        bne.s   .edig
.enext: subq.l  #1,d0
        bmi.s   .eapply
        move.b  (a2)+,d1
.edig:  sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .eapply
        mulu.w  #10,d4
        ext.w   d1
        ext.l   d1
        add.l   d1,d4
        bra.s   .enext
.eapply:
        tst.l   d2
        beq.s   .epos
        neg.l   d4
.epos:  fmove.l d4,fp1
        ftentox.x fp1,fp1
        fmul.x  fp1,fp0
.sign:  tst.l   d3
        beq.s   .done
        fneg.x  fp0,fp0
.done:  fmove.x (sp)+,fp2
        movem.l (sp)+,d3-d4
        rts
.hex:   moveq   #0,d4
.hl:    subq.l  #1,d0
        bmi.s   .hdone
        move.b  (a2)+,d1
        cmp.b   #'9',d1
        bhi.s   .hletter
        sub.b   #'0',d1
        bcs.s   .hdone
        bra.s   .hd
.hletter:
        or.b    #$20,d1
        cmp.b   #'a',d1
        blo.s   .hdone
        cmp.b   #'f',d1
        bhi.s   .hdone
        sub.b   #'a'-10,d1
.hd:    lsl.l   #4,d4
        or.b    d1,d4
        bra.s   .hl
.hdone: fmove.l d4,fp0
        bra.s   .sign
.bin:   moveq   #0,d4
.bl:    subq.l  #1,d0
        bmi.s   .hdone
        move.b  (a2)+,d1
        sub.b   #'0',d1
        cmp.b   #1,d1
        bhi.s   .hdone
        add.l   d4,d4
        or.b    d1,d4
        bra.s   .bl

; ── Printing ──────────────────────────────────────────────────────
; Basic has its own text console (graphics.s): it prints with the ROM's font in the
; screen being drawn, whatever its size, and also when double buffering.

; Prints the string at A0.
rt_pstr:
        bsr     rt_bytes                ; D0 bytes at A2
        bra.s   rt_pbytes

; Prints the zero-terminated UTF-8 text at A0.
rt_pcstr:
        move.l  a0,a2
        moveq   #0,d0
.len:   tst.b   (a0)+
        beq.s   rt_pbytes
        addq.l  #1,d0
        bra.s   .len

; Prints D0 bytes of UTF-8 at A2.
rt_pbytes:
        tst.l   rt_outh
        bne     rt_fbytes               ; PRINT #: the bytes as they are
        movem.l d3/a3,-(sp)
        move.l  d0,d3
        move.l  a2,a3
.next:  subq.l  #1,d3
        bmi.s   .done
        moveq   #0,d0
        move.b  (a3)+,d0
        cmp.b   #$C0,d0
        blo.s   .put
        moveq   #0,d1                   ; a character of several bytes
        cmp.b   #$E0,d0
        bhs.s   .c3
        and.b   #$1F,d0
        moveq   #1,d1
        bra.s   .cont
.c3:    cmp.b   #$F0,d0
        bhs.s   .c4
        and.b   #$0F,d0
        moveq   #2,d1
        bra.s   .cont
.c4:    and.b   #$07,d0
        moveq   #3,d1
.cont:  tst.l   d3
        beq.s   .put
        lsl.l   #6,d0
        move.b  (a3)+,d2
        subq.l  #1,d3
        and.b   #$3F,d2
        or.b    d2,d0
        subq.l  #1,d1
        bne.s   .cont
.put:   bsr     rt_putc
        bra.s   .next
.done:  movem.l (sp)+,d3/a3
        rts

; Prints D0 in decimal (without using the string heap).
rt_pint:
        lea     rt_cbuf+16,a2
        move.l  d0,d1
        bpl.s   .pos
        neg.l   d1
.pos:   move.l  d1,d2
.digit: moveq   #0,d1
        divul.l #10,d1:d2
        add.b   #'0',d1
        move.b  d1,-(a2)
        tst.l   d2
        bne.s   .digit
        tst.l   d0
        bpl.s   .print
        move.b  #'-',-(a2)
.print: lea     rt_cbuf+16,a0
        move.l  a0,d0
        sub.l   a2,d0
        bra     rt_pbytes

rt_pfloat:
        bsr     rt_fstr
        bra     rt_pstr

rt_pnl: moveq   #10,d0
        bra     rt_putc

; Spaces to the next tab stop.
rt_ptab:
        tst.l   rt_outh
        beq.s   .sp
        moveq   #9,d0                   ; into a file: a tab character
        bra     rt_fputc
.sp:    moveq   #' ',d0
        bsr     rt_putc
        move.l  rt_ccol,d0
        divu.w  #RT_TAB,d0
        swap    d0
        tst.w   d0
        bne.s   .sp
        rts

; D0 = row, D1 = column, both from 1.
rt_locate:
        subq.l  #1,d0
        bpl.s   .r
        moveq   #0,d0
.r:     cmp.l   rt_crows,d0
        blo.s   .rok
        move.l  rt_crows,d0
        subq.l  #1,d0
.rok:   move.l  d0,rt_crow
        subq.l  #1,d1
        bpl.s   .c
        moveq   #0,d1
.c:     cmp.l   rt_ccols,d1
        bls.s   .cok
        move.l  rt_ccols,d1
.cok:   move.l  d1,rt_ccol
        rts

rt_ink: move.l  d0,rt_fg
        rts
rt_paper:
        move.l  d0,rt_bg
        rts

; ── Input ─────────────────────────────────────────────────────────

; Reads a line typed on the keyboard, with backspace. Out: A0 = the text.
rt_input:
        movem.l d3/a3,-(sp)
        bsr     rt_show                 ; with double buffering, show what has been drawn
        lea     rt_ibuf,a3
.key:   moveq   #1,d1
        rom     ROM_GETCHAR
        cmp.l   #10,d0
        beq.s   .enter
        cmp.l   #13,d0
        beq.s   .enter
        cmp.l   #8,d0
        beq.s   .bs
        cmp.l   #32,d0
        blo.s   .key
        cmp.l   #rt_ibuf+RT_CBUF-8,a3
        bhs.s   .key
        move.l  d0,d3
        bsr     rt_putc
        move.l  d3,d0
        move.l  a3,a0
        bsr     rt_utf8
        move.l  a0,a3
        bra.s   .key
.bs:    cmp.l   #rt_ibuf,a3
        beq.s   .key
.bsl:   move.b  -(a3),d0                ; take away a whole UTF-8 character
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .bsl
        tst.l   rt_ccol
        beq.s   .key
        subq.l  #1,rt_ccol
        moveq   #' ',d0
        bsr     rt_putc
        subq.l  #1,rt_ccol
        bra.s   .key
.enter: bsr     rt_pnl
        lea     rt_ibuf,a0
        move.l  a3,d0
        sub.l   a0,d0
        bsr     rt_snew
        movem.l (sp)+,d3/a3
        rts

; D0 = a Unicode character → its UTF-8 bytes at A0, which moves on.
rt_utf8:
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a0)+
        rts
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
        moveq   #18,d2
        lsr.l   d2,d1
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
.last1: move.l  d0,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a0)+
        rts

; INKEY$: the character typed, or "".
rt_inkey:
        moveq   #0,d1
        rom     ROM_GETCHAR
        tst.l   d0
        bne.s   rt_chr
        sub.l   a0,a0
        rts

; D0 = a Unicode character → A0, a string with it (CHR$).
rt_chr: lea     rt_cbuf,a0
        bsr     rt_utf8
        move.l  a0,d0
        lea     rt_cbuf,a0
        sub.l   a0,d0
        bra     rt_snew

; ── String functions ──────────────────────────────────────────────

; A0 → D0, the number of characters (UTF-8 continuation bytes are not counted).
rt_len: bsr     rt_bytes
        moveq   #0,d1
        bra.s   .t
.l:     move.b  (a2)+,d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        beq.s   .t
        addq.l  #1,d1
.t:     subq.l  #1,d0
        bpl.s   .l
        move.l  d1,d0
        rts

; A0 = a string, D0 = a character index from 0 → D0 = its byte offset (at most the length).
rt_charoff:
        movem.l d3-d4,-(sp)
        move.l  d0,d3
        bsr     rt_bytes
        move.l  d0,d4                   ; the length
        moveq   #0,d0                   ; the offset
        tst.l   d3
        ble.s   .done
.l:     cmp.l   d4,d0
        bhs.s   .done
        addq.l  #1,d0
.cont:  cmp.l   d4,d0
        bhs.s   .count
        move.b  (a2,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .count
        addq.l  #1,d0
        bra.s   .cont
.count: subq.l  #1,d3
        bne.s   .l
.done:  movem.l (sp)+,d3-d4
        rts

; A0 = a string, D0..D1 = byte offsets → A0, the bytes in between.
rt_sub: cmp.l   d0,d1
        bls.s   .empty
        sub.l   d0,d1
        lea     8(a0,d0.l),a0
        move.l  d1,d0
        bra     rt_snew
.empty: sub.l   a0,a0
        rts

; LEFT$(A0, D0)
rt_left:
        move.l  a0,-(sp)
        bsr     rt_charoff
        move.l  d0,d1
        moveq   #0,d0
        move.l  (sp)+,a0
        bra.s   rt_sub

; RIGHT$(A0, D0)
rt_right:
        movem.l d3/a3,-(sp)
        move.l  a0,a3
        move.l  d0,d3
        bsr     rt_len
        sub.l   d3,d0
        bpl.s   .ok
        moveq   #0,d0
.ok:    move.l  a3,a0
        bsr     rt_charoff
        move.l  a3,a0
        move.l  d0,-(sp)
        bsr     rt_bytes
        move.l  d0,d1
        move.l  (sp)+,d0
        movem.l (sp)+,d3/a3
        bra.s   rt_sub

; MID$(A0, D0 = start from 1, D1 = count, or −1 for the rest)
rt_mid: movem.l d3-d4/a3,-(sp)
        move.l  a0,a3
        move.l  d1,d4
        subq.l  #1,d0
        bpl.s   .s
        moveq   #0,d0
.s:     move.l  d0,d3
        bsr     rt_charoff
        exg     d0,d3                   ; d3 = start offset, d0 = start index
        tst.l   d4
        bmi.s   .rest
        add.l   d4,d0
        move.l  a3,a0
        bsr     rt_charoff
        move.l  d0,d1
        bra.s   .cut
.rest:  move.l  a3,a0
        bsr     rt_bytes
        move.l  d0,d1
.cut:   move.l  d3,d0
        move.l  a3,a0
        movem.l (sp)+,d3-d4/a3
        bra     rt_sub

; ASC(A0) → D0, the first character's code, 0 for "".
rt_asc: bsr     rt_bytes
        tst.l   d0
        beq.s   .done
        moveq   #0,d0
        move.b  (a2)+,d0
        cmp.b   #$C0,d0
        blo.s   .done
        moveq   #0,d1                   ; continuation bytes
        cmp.b   #$E0,d0
        bhs.s   .three
        and.b   #$1F,d0
        moveq   #1,d1
        bra.s   .cont
.three: cmp.b   #$F0,d0
        bhs.s   .four
        and.b   #$0F,d0
        moveq   #2,d1
        bra.s   .cont
.four:  and.b   #$07,d0
        moveq   #3,d1
.cont:  lsl.l   #6,d0
        move.b  (a2)+,d2
        and.b   #$3F,d2
        or.b    d2,d0
        subq.l  #1,d1
        bne.s   .cont
.done:  rts

; UPPER$ and LOWER$: A-Z and the Latin-1 letters such as å, ä, ö.
rt_upper:
        moveq   #1,d2
        bra.s   rt_case
rt_lower:
        moveq   #0,d2
rt_case:
        move.l  d2,-(sp)
        move.l  a0,d0
        beq     .none
        bsr     rt_scopy
        move.l  (sp)+,d2
        move.l  4(a0),d0
        lea     8(a0),a1
        bra.s   .t
.l:     move.b  (a1)+,d1
        cmp.b   #$C3,d1                 ; Latin-1 letters: C3 80–9E ↔ C3 A0–BE
        bne.s   .ascii
        tst.l   d0
        beq.s   .t
        move.b  (a1),d1
        tst.l   d2
        beq.s   .ldown
        cmp.b   #$A0,d1
        blo.s   .nx
        cmp.b   #$BE,d1
        bhi.s   .nx
        cmp.b   #$B7,d1                 ; ÷
        beq.s   .nx
        sub.b   #$20,(a1)
        bra.s   .nx
.ldown: cmp.b   #$80,d1
        blo.s   .nx
        cmp.b   #$9E,d1
        bhi.s   .nx
        cmp.b   #$97,d1                 ; ×
        beq.s   .nx
        add.b   #$20,(a1)
.nx:    addq.l  #1,a1
        subq.l  #1,d0
        bra.s   .t
.ascii: tst.l   d2
        beq.s   .adown
        cmp.b   #'a',d1
        blo.s   .t
        cmp.b   #'z',d1
        bhi.s   .t
        sub.b   #32,-1(a1)
        bra.s   .t
.adown: cmp.b   #'A',d1
        blo.s   .t
        cmp.b   #'Z',d1
        bhi.s   .t
        add.b   #32,-1(a1)
.t:     subq.l  #1,d0
        bpl.s   .l
        rts
.none:  addq.l  #4,sp
        rts

; INSTR(A0 in, A1 find, D0 = start from 1) → D0 = the place from 1, 0 if not found.
rt_instr:
        movem.l d3-d6/a3-a4,-(sp)
        move.l  a0,a4
        move.l  a1,-(sp)
        subq.l  #1,d0
        bpl.s   .s
        moveq   #0,d0
.s:     move.l  d0,d6                   ; the character index we start at
        bsr     rt_charoff
        move.l  d0,d3                   ; byte offset
        move.l  (sp)+,a0
        bsr     rt_bytes
        move.l  d0,d4                   ; the length of find
        move.l  a2,a3
        move.l  a4,a0
        bsr     rt_bytes
        move.l  d0,d5                   ; the length of in
.try:   move.l  d5,d0
        sub.l   d3,d0
        cmp.l   d4,d0
        blt.s   .none
        moveq   #0,d0
.cmp:   cmp.l   d4,d0
        beq.s   .found
        move.l  d3,d1
        add.l   d0,d1
        move.b  (a2,d1.l),d1
        cmp.b   (a3,d0.l),d1
        bne.s   .advance
        addq.l  #1,d0
        bra.s   .cmp
.advance:
        addq.l  #1,d3                   ; next character
        addq.l  #1,d6
.cont:  cmp.l   d5,d3
        bhs.s   .none
        move.b  (a2,d3.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .try
        addq.l  #1,d3
        bra.s   .cont
.found: move.l  d6,d0
        addq.l  #1,d0
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d3-d6/a3-a4
        rts

; FINDLAST(A0, A1) → D0, the last place from 0, −1 if not found.
rt_findlast:
        movem.l d3-d4/a3-a4,-(sp)
        move.l  a0,a3
        move.l  a1,a4
        moveq   #-1,d3
        moveq   #1,d4
.l:     move.l  a3,a0
        move.l  a4,a1
        move.l  d4,d0
        bsr     rt_instr
        tst.l   d0
        beq.s   .done
        move.l  d0,d3
        subq.l  #1,d3
        move.l  d0,d4
        addq.l  #1,d4
        bra.s   .l
.done:  move.l  d3,d0
        movem.l (sp)+,d3-d4/a3-a4
        rts

; HEX(D0) → A0, without leading zeros.
rt_hex: lea     rt_cbuf+16,a0
.l:     move.l  d0,d1
        and.b   #15,d1
        add.b   #'0',d1
        cmp.b   #'9',d1
        bls.s   .d
        addq.b  #'A'-'9'-1,d1
.d:     move.b  d1,-(a0)
        lsr.l   #4,d0
        bne.s   .l
        lea     rt_cbuf+16,a1
        move.l  a1,d0
        sub.l   a0,d0
        bra     rt_snew

; REPEAT$(A0, D0) → A0, the text D0 times.
rt_repeat:
        movem.l d3-d4/a3,-(sp)
        move.l  a0,a3
        move.l  d0,d3
        bgt.s   .ok
        moveq   #0,d3
.ok:    bsr     rt_bytes
        move.l  d0,d4
        mulu.l  d3,d0
        bsr     rt_alloc
        move.l  a0,-(sp)
        lea     8(a0),a2
        cmp.l   #1,d4
        beq.s   .fill
        bra.s   .times
.copy:  move.l  a3,d0
        beq.s   .times
        lea     8(a3),a1
        move.l  d4,d0
        bsr     rt_copy
.times: subq.l  #1,d3
        bpl.s   .copy
        bra.s   .done
.fill:  ; one character: four at a time
        move.b  8(a3),d0
        move.b  d0,d1
        lsl.w   #8,d1
        move.b  d0,d1
        move.w  d1,d0
        swap    d1
        move.w  d0,d1
        move.l  d3,d0
        lsr.l   #2,d0
        beq.s   .fb
.fl:    move.l  d1,(a2)+
        subq.l  #1,d0
        bne.s   .fl
.fb:    and.w   #3,d3
        bra.s   .ft
.fbl:   move.b  d1,(a2)+
.ft:    dbf     d3,.fbl
.done:  move.l  (sp)+,a0
        movem.l (sp)+,d3-d4/a3
        rts

; SPACE$(D0)
rt_space:
        lea     rt_txt_space,a0
        bra.s   rt_repeat

; STRING$(D0 times, A0 = a text whose first character is repeated)
rt_string:
        movem.l d3/a3,-(sp)
        move.l  d0,d3
        move.l  a0,a3
        moveq   #1,d0
        bsr     rt_left
        move.l  d3,d0
        movem.l (sp)+,d3/a3
        bra     rt_repeat

; TRIM$(A0): without spaces at the start and the end.
rt_trim:
        move.l  a0,d0
        beq.s   .none
        bsr     rt_bytes
        moveq   #0,d1                   ; start
        move.l  d0,d2                   ; end
.s:     cmp.l   d2,d1
        bhs.s   .cut
        cmp.b   #' ',(a2,d1.l)
        bne.s   .e
        addq.l  #1,d1
        bra.s   .s
.e:     cmp.b   #' ',-1(a2,d2.l)
        bne.s   .cut
        subq.l  #1,d2
        bra.s   .e
.cut:   move.l  d1,d0
        move.l  d2,d1
        bra     rt_sub
.none:  rts

; REPLACE$(A0 text, A1 old, A2 new) → A0
rt_replace:
        movem.l d3-d7/a3-a5,-(sp)
        move.l  a0,a3                   ; text
        move.l  a2,a5                   ; new
        move.l  a1,a0
        bsr     rt_bytes
        move.l  d0,d4                   ; old's length
        beq     .copy
        move.l  a2,a4                   ; old's bytes
        move.l  a5,a0
        bsr     rt_bytes
        move.l  d0,d5                   ; new's length
        move.l  a2,a5                   ; new's bytes
        move.l  a3,a0
        bsr     rt_bytes
        move.l  d0,d6                   ; text length
        move.l  a2,a3                   ; text bytes
        ; first count, then build (d7 = 0: count, 1: build)
        moveq   #0,d7
.pass:  moveq   #0,d3                   ; read offset
        moveq   #0,d2                   ; result length
.scan:  move.l  d6,d0
        sub.l   d3,d0
        cmp.l   d4,d0
        blt.s   .tail
        moveq   #0,d0
.m:     cmp.l   d4,d0
        beq.s   .hit
        move.l  d3,d1
        add.l   d0,d1
        move.b  (a3,d1.l),d1
        cmp.b   (a4,d0.l),d1
        bne.s   .miss
        addq.l  #1,d0
        bra.s   .m
.hit:   tst.l   d7
        beq.s   .hc
        moveq   #0,d0
        bra.s   .ht
.hl:    move.b  (a5,d0.l),(a1)+
        addq.l  #1,d0
.ht:    cmp.l   d5,d0
        blo.s   .hl
.hc:    add.l   d5,d2
        add.l   d4,d3
        bra.s   .scan
.miss:  tst.l   d7
        beq.s   .mc
        move.b  (a3,d3.l),(a1)+
.mc:    addq.l  #1,d2
        addq.l  #1,d3
        bra.s   .scan
.tail:  cmp.l   d6,d3
        bhs.s   .end
        tst.l   d7
        beq.s   .tc
        move.b  (a3,d3.l),(a1)+
.tc:    addq.l  #1,d2
        addq.l  #1,d3
        bra.s   .tail
.end:   tst.l   d7
        bne.s   .done
        move.l  d2,d0
        bsr     rt_alloc
        move.l  a0,-(sp)
        lea     8(a0),a1
        moveq   #1,d7
        bra     .pass
.done:  move.l  (sp)+,a0
        movem.l (sp)+,d3-d7/a3-a5
        rts
.copy:  move.l  a3,a0
        movem.l (sp)+,d3-d7/a3-a5
        bra     rt_stemp

; WORD$(A0, D0): word number D0 (from 1), separated by spaces.
rt_word:
        movem.l d3-d4,-(sp)
        move.l  d0,d3
        move.l  a0,a1
        bsr     rt_bytes
        move.l  d0,d4                   ; length
        moveq   #0,d1                   ; position
.word:  cmp.l   d4,d1                   ; skip spaces
        bhs.s   .none
        cmp.b   #' ',(a2,d1.l)
        bne.s   .start
        addq.l  #1,d1
        bra.s   .word
.start: move.l  d1,d0
.in:    cmp.l   d4,d1
        bhs.s   .end
        cmp.b   #' ',(a2,d1.l)
        beq.s   .end
        addq.l  #1,d1
        bra.s   .in
.end:   subq.l  #1,d3
        bgt.s   .word
        bmi.s   .none
        move.l  a1,a0
        movem.l (sp)+,d3-d4
        bra     rt_sub
.none:  sub.l   a0,a0
        movem.l (sp)+,d3-d4
        rts

; ── Numbers ───────────────────────────────────────────────────────

; FP0 → FP0 rounded down (INT).
rt_floor:
        fintrz.x fp0,fp1
        fcmp.x  fp1,fp0
        fbge    .ok
        fsub.l  #1,fp1
.ok:    fmove.x fp1,fp0
        rts

; FP0 ^ FP1 → FP0. Whole powers are multiplied out, so 2^10 is exactly 1024.
rt_pow: fmove.x fp2,-(sp)
        fintrz.x fp1,fp2
        fcmp.x  fp1,fp2
        fbne    .general
        fmove.l fp2,d0
        move.l  d0,d1
        bpl.s   .pos
        neg.l   d1
.pos:   cmp.l   #1024,d1
        bhi.s   .general
        fmove.x fp0,fp2                 ; the base
        fmove.l #1,fp0
.loop:  tst.l   d1
        beq.s   .whole
        btst    #0,d1
        beq.s   .square
        fmul.x  fp2,fp0
.square:
        fmul.x  fp2,fp2
        lsr.l   #1,d1
        bra.s   .loop
.whole: tst.l   d0
        bpl.s   .done
        fmove.l #1,fp2
        fdiv.x  fp0,fp2
        fmove.x fp2,fp0
        bra.s   .done
.general:
        flogn.x fp0,fp0                 ; e^(y · ln x)
        fmul.x  fp1,fp0
        fetox.x fp0,fp0
.done:  fmove.x (sp)+,fp2
        rts

; RND(FP0) → FP0, from 0 up to (not including) the number.
rt_rnd: move.l  rt_seed,d0              ; xorshift32
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,d1
        moveq   #17,d2
        lsr.l   d2,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,rt_seed
        lsr.l   #8,d0                   ; 24 bits
        fmove.l d0,fp1
        fdiv.l  #16777216,fp1
        fmul.x  fp1,fp0
        rts

; RANDOMIZE D0
rt_randomize:
        tst.l   d0
        bne.s   .ok
        moveq   #1,d0
.ok:    move.l  d0,rt_seed
        rts

; MILLIS() → D0, from the frame counter.
rt_millis:
        move.l  SYS+SYS_FRAME_COUNT,d0
        sub.l   rt_frame0,d0
        mulu.l  #1000,d0
        divu.l  #60,d0
        rts

; WAIT D0 milliseconds (in whole frames).
rt_wait:
        mulu.l  #60,d0
        add.l   #999,d0
        divu.l  #1000,d0
        move.l  d0,-(sp)
        bra.s   .t
.l:     rom     ROM_WAITVBL
        if      NB_ANIM
        bsr     rt_anim_tick
        endif
.t:     subq.l  #1,(sp)
        bpl.s   .l
        addq.l  #4,sp
        rts

; ── Arrays ────────────────────────────────────────────────────────
; An array: [dimensions.l][element size.l][count per dimension.l …][elements].

; D0 = element size, D1 = dimensions; the highest indices are on the stack, the
; first pushed first. Out: A0 = a new array, all zero.
rt_dim: movem.l d3-d5,-(sp)
        move.l  d0,d3
        move.l  d1,d4
        ; the size: element size × the product of (index + 1)
        move.l  d3,d5
        lea     16(sp),a1               ; the last pushed index (after the return address)
        move.l  d4,d0
.size:  move.l  (a1)+,d1
        bmi     rt_err_index
        addq.l  #1,d1
        mulu.l  d1,d5
        subq.l  #1,d0
        bne.s   .size
        move.l  d4,d0
        lsl.l   #2,d0
        addq.l  #8,d0
        add.l   d0,d5                   ; plus the header
        move.l  rt_perm,a0
        move.l  a0,d0
        add.l   d5,d0
        bcs     rt_err_memory
        cmp.l   rt_heap_base,d0
        bhi     rt_err_memory
        addq.l  #3,d0
        and.b   #$FC,d0
        move.l  d0,rt_perm
        ; clear it
        move.l  a0,a1
        move.l  d5,d0
.clr:   clr.b   (a1)+
        subq.l  #1,d0
        bne.s   .clr
        move.l  d4,(a0)
        move.l  d3,4(a0)
        ; the counts, first dimension first: they are on the stack in reverse
        lea     16(sp),a1
        add.l   d4,a1
        add.l   d4,a1
        add.l   d4,a1
        add.l   d4,a1
        lea     8(a0),a2
        move.l  d4,d0
.cnt:   move.l  -(a1),d1
        addq.l  #1,d1
        move.l  d1,(a2)+
        subq.l  #1,d0
        bne.s   .cnt
        movem.l (sp)+,d3-d5
        rts

; A0 = the array, D1 = the number of indices, which are on the stack (the first
; pushed first). Out: A0 = the element's address.
rt_aelem:
        move.l  a0,d0
        beq     rt_err_noarray
        cmp.l   (a0),d1
        bne     rt_err_index
        movem.l d3-d4,-(sp)
        moveq   #0,d3                   ; the flat index
        lea     12(sp),a1
        add.l   d1,a1
        add.l   d1,a1
        add.l   d1,a1
        add.l   d1,a1                   ; past the first index
        lea     8(a0),a2                ; the counts
.l:     move.l  -(a1),d0                ; the next index
        move.l  (a2)+,d4
        cmp.l   d4,d0
        bhs     rt_err_index            ; also negative
        mulu.l  d4,d3
        add.l   d0,d3
        subq.l  #1,d1
        bne.s   .l
        mulu.l  4(a0),d3
        add.l   d3,a2                   ; a2 is now at the elements
        move.l  a2,a0
        movem.l (sp)+,d3-d4
        rts

; ── DATA ──────────────────────────────────────────────────────────
; Items: [type.w: 0 whole, 1 decimal, 2 text, −1 end][value: .l, .d or a string pointer]

rt_read_next:
        move.l  rt_dptr,a1
        move.w  (a1)+,d1
        bmi     rt_err_data
        rts

rt_read_int:
        bsr.s   rt_read_next
        cmp.w   #1,d1
        beq.s   .float
        bhi     rt_err_type
        move.l  (a1)+,d0
        move.l  a1,rt_dptr
        rts
.float: fmove.d (a1)+,fp0
        move.l  a1,rt_dptr
        fintrz.x fp0,fp0
        fmove.l fp0,d0
        rts

rt_read_float:
        bsr.s   rt_read_next
        cmp.w   #1,d1
        beq.s   .float
        bhi     rt_err_type
        fmove.l (a1)+,fp0
        move.l  a1,rt_dptr
        rts
.float: fmove.d (a1)+,fp0
        move.l  a1,rt_dptr
        rts

rt_read_str:
        bsr.s   rt_read_next
        cmp.w   #2,d1
        beq.s   .str
        cmp.w   #1,d1
        beq.s   .float
        move.l  (a1)+,d0
        move.l  a1,rt_dptr
        bra     rt_istr
.float: fmove.d (a1)+,fp0
        move.l  a1,rt_dptr
        bra     rt_fstr
.str:   move.l  (a1)+,a0
        move.l  a1,rt_dptr
        rts

; ── An alert ──────────────────────────────────────────────────────

; MSGBOX: A0 = the message, A1 = the buttons ("" OK), A2 = the title ("" none), D0 = the icon (0–4)
; → D0 = the button pressed (1 the first). In a program the ROM draws it; in an app, NovaOS.
rt_msgbox:
        movem.l d1/a1-a4,-(sp)
        move.l  d0,-(sp)
        move.l  a1,a3
        move.l  a2,a4
        lea     rt_mbuf,a1                      ; each with a zero at its end
        bsr.s   .copy
        move.l  a3,a0
        lea     rt_mbuf+RT_CBUF,a1
        bsr.s   .copy
        move.l  a4,a0
        lea     rt_mbuf+2*RT_CBUF,a1
        bsr.s   .copy
        lea     rt_mbuf,a0
        lea     rt_mbuf+RT_CBUF,a1
        lea     rt_mbuf+2*RT_CBUF,a2
        tst.b   (a2)
        bne.s   .titled
        sub.l   a2,a2
.titled:
        tst.l   rt_app                          ; a program: on the screen shown (an app's: NovaOS's)
        bne.s   .shown
        movem.l d1-d3/a0,-(sp)
        move.l  rt_front,a0
        move.l  rt_gw,d1
        move.l  d1,d2
        move.l  rt_gh,d3
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d1-d3/a0
.shown: move.l  (sp)+,d1
        rom     ROM_ALERT
        movem.l (sp)+,d1/a1-a4
        rts
; The string A0 into A1, as much of it as fits, a zero after it
.copy:  move.l  a1,-(sp)
        bsr     rt_bytes
        move.l  (sp)+,a1
        cmp.l   #RT_CBUF-1,d0
        bls.s   .t
        move.l  #RT_CBUF-1,d0
        bra.s   .t
.l:     move.b  (a2)+,(a1)+
.t:     subq.l  #1,d0
        bpl.s   .l
        clr.b   (a1)
        rts

; ── Music ─────────────────────────────────────────────────────────

; Copies the string at A0 to rt_cbuf with a zero at the end. Out: A0 = rt_cbuf.
rt_cstring:
        bsr     rt_bytes
        lea     rt_cbuf,a0
        cmp.l   #RT_CBUF-1,d0
        bls.s   .t
        move.l  #RT_CBUF-1,d0
        bra.s   .t
.l:     move.b  (a2)+,(a0)+
.t:     subq.l  #1,d0
        bpl.s   .l
        clr.b   (a0)
        lea     rt_cbuf,a0
        rts

; TRACK LOAD A0: a song into the free RAM: an .n68s, or a tracker song (.amostrk), a MOD or an XM,
; which the host makes one
rt_track_load:
        bsr     rt_cstring
        move.l  rt_perm,a1
        move.l  rt_heap_base,d1
        sub.l   a1,d1
        move.l  a0,HOST+HOST_ARG0
        move.l  a1,HOST+HOST_ARG1
        move.l  d1,HOST+HOST_ARG2
        move.l  #HOST_SONG,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     rt_err_load
        cmp.l   d1,d0                           ; (more than the memory free)
        bhi     rt_err_load
        move.l  rt_perm,a0
        move.l  a0,rt_song
        add.l   d0,a0
        move.l  a0,d0
        addq.l  #3,d0
        and.b   #$FC,d0
        move.l  d0,rt_perm
        rts

rt_track_play:
        move.l  rt_song,d0
        beq     rt_err_nosong
        move.l  d0,a0
        move.l  rt_loop,d1
        rom     ROM_MUSICPLAY
        rts

rt_track_stop:
        rom     ROM_MUSICSTOP
        rts

; → D0 = 1 while a song is playing
rt_track_playing:
        rom     ROM_MUSICPOS
        addq.l  #1,d0
        beq.s   .no
        moveq   #1,d0
.no:    rts

; D0 = an instrument (1–255), or a drum kit's pad (1–16; rt_track_pad) → D0 = 1 if the song has struck it since this was
; last asked, else 0
rt_track_pad:
        moveq   #16,d1
        subq.l  #1,d0
        cmp.l   d1,d0
        bhs.s   rt_track_never
        add.l   #SYNC_PAD+1,d0
        bra.s   rt_track_new
rt_track_hit:
        move.l  #255,d1
        subq.l  #1,d0
        cmp.l   d1,d0
        bhs.s   rt_track_never
        addq.l  #1,d0
rt_track_new:
        move.l  d0,a0
        move.l  d0,d1
        rom     ROM_MUSICSYNC
        add.l   a0,a0
        add.l   #rt_track_seen,a0
        move.l  d0,d1                           ; D1: the rest of the answer
        swap    d0
        cmp.w   (a0),d0
        beq.s   rt_track_never
        move.w  d0,(a0)
        tst.w   d0                              ; (none: a song begun anew)
        beq.s   rt_track_never
        moveq   #1,d0
        rts
rt_track_never:
        moveq   #0,d0
        rts

; → D0 = the marker (Sxx) the song has passed since this was last asked, or −1
rt_track_sync:
        moveq   #0,d0
        bsr.s   rt_track_new
        tst.l   d0
        beq.s   .none
        moveq   #0,d0
        move.w  d1,d0
        rts
.none:  moveq   #-1,d0
        rts

; → D0 = the position in the order list, or the row (D1 = 0 / 1)
rt_track_where:
        move.l  d1,-(sp)
        rom     ROM_MUSICPOS
        move.l  (sp)+,d1
        tst.l   d0
        bmi.s   .none
        tst.l   d1
        bne.s   .row
        swap    d0
.row:   ext.l   d0
        and.l   #$FFFF,d0
        rts
.none:  moveq   #0,d0
        rts

        data

rt_txt_error:   dc.b    10,"Error in line ",0
rt_txt_colon:   dc.b    ": ",0
rt_app_txt_line:
        dc.b    "Line ",0
rt_e_strings:   dc.b    "out of string space",0
rt_e_index:     dc.b    "index outside the array",0
rt_e_noarray:   dc.b    "the array has not been created with DIM",0
rt_e_div:       dc.b    "division by zero",0
rt_e_data:      dc.b    "no more DATA to READ",0
rt_e_memory:    dc.b    "out of memory",0
rt_e_load:      dc.b    "the file could not be loaded",0
rt_e_nosong:    dc.b    "no song has been loaded with TRACK LOAD",0
rt_e_dim:       dc.b    "the array already exists",0
rt_e_type:      dc.b    "the DATA is text, not a number",0
rt_e_nobank:    dc.b    "no image has been loaded into that bank with IMAGE LOAD",0
rt_e_nofont:    dc.b    "no font has that number: FONT LOAD 1 to 15 first (FONT 0 is the ROM's)",0
rt_e_screen:    dc.b    "SCREEN can be 320, 180 or 640, 360 or 1280, 720 (16:9), or 320, 240 or 640, 480 (4:3)",0
rt_e_layer:     dc.b    "the tile layers are 1 and 2 (choose one with SCREEN SELECT)",0
rt_e_mchannel:  dc.b    "the music channels are 1 to 8",0
rt_e_mfx:       dc.b    "an effect in braces is written like {VIBRATO 20, 6} or {WAVE PULSE; PULSE 12}",0
rt_e_mlong:     dc.b    "the melody is too long (at most 2047 notes)",0
rt_e_mnote:     dc.b    "a note is written as name, octave and length, like C5:8, R:4 or BD on a drum channel",0
rt_e_groups:    dc.b    "there are at most 32 sprite groups",0
rt_e_channel:   dc.b    "the file channels are 1 to 10",0
rt_e_isopen:    dc.b    "that channel is already open (CLOSE it first)",0
rt_e_notfound:  dc.b    "the file was not found",0
rt_e_open:      dc.b    "the file cannot be opened",0
rt_e_notopen:   dc.b    "that channel is not open (use OPEN first)",0
rt_e_notout:    dc.b    "that channel is open for reading: PRINT # needs OPEN OUT or OPEN APPEND",0
rt_e_notin:     dc.b    "that channel is open for writing: INPUT # needs OPEN IN",0
rt_e_fio:       dc.b    "the file could not be read or written",0
rt_e_nonet:     dc.b    "there is no net to reach from here",0
rt_e_netaddr:   dc.b    "OPEN NET needs an address as tcp://host:port or tls://host:port",0
rt_e_closed:    dc.b    "the connection is closed",0
rt_e_noanswer:  dc.b    "no computer answers at that address",0
rt_e_cert:      dc.b    "the computer's certificate is not one to trust",0
rt_e_broke:     dc.b    "the connection could not be made, or broke",0
rt_crlf:        dc.b    13,10
rt_e_fname:     dc.b    "the file name is too long",0
rt_e_bob:       dc.b    "the bobs are 0 to 63",0
rt_e_getimg:    dc.b    "GET IMAGE needs a part of the screen: the corner to the right and below comes second",0
rt_e_nomap:     dc.b    "the layer has no map yet: use TILE MAP first",0
rt_e_mapsize:   dc.b    "the map is too big for the chip (at most 256 hardware tiles of 8 or 16 pixels each way)",0
        even
rt_txt_empty:   dc.l    0
rt_txt_space:   dc.l    -1,1
                dc.b    " ",0
        even

        bss

rt_perm:        ds.l    1
rt_track_seen:  ds.w    SYNC_PAD+16+1           ; how many notes and markers had been when they were last asked for
                even
rt_heap:        ds.l    1
rt_heap_base:   ds.l    1               ; the string heap: where it starts …
rt_heap_end:    ds.l    1               ; … and ends
rt_app:         ds.l    1               ; 1: the program is an app (APP), NovaOS calls it
rt_app_sp:      ds.l    1               ; NovaOS's stack when it called the app: END goes back to it
rt_app_dead:    ds.l    1               ; an error: nothing more is done
rt_curwin:      ds.w    1               ; an app: the window whose event it is (0 its first)
        even
rt_app_title:   ds.b    RT_APP_TITLE    ; its window's title
rt_line:        ds.l    1
rt_seed:        ds.l    1
rt_frame0:      ds.l    1
rt_fg:          ds.l    1
rt_bg:          ds.l    1
rt_dptr:        ds.l    1
rt_song:        ds.l    1
rt_loop:        ds.l    1
rt_digits:      ds.b    24
rt_cbuf:        ds.b    RT_CBUF
rt_mbuf:        ds.b    3*RT_CBUF               ; MSGBOX's message, buttons and title
rt_ibuf:        ds.b    RT_CBUF
        even

        text

        include "graphics.s"
