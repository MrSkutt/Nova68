; Nova 68 – system ROM: memory asked for while a program runs (MemAlloc, MemFree). A program's
; blocks come from the top of its free RAM down, under its stack's room, so that the RAM right after
; its BSS stays its own as before; each is kept in a table by its address. A program that starts has
; none. NovaOS gives its apps theirs from its own pool instead (MemHook), each freed with its app.

AM_TABLE        equ     $00049000               ; the blocks: address, size (longs), by address
AM_MAX          equ     512

; 50 MemAlloc: D1 = bytes (−1: → D0 = the most there is in one block), D2 bit 0 = cleared to 0
;   → D0 = its address (on 16 bytes), 0 if there is not room
f_mem_alloc:
        move.l  (sv_memhook).w,d0               ; NovaOS's, for its apps
        beq     .rom
        move.l  d0,a1
        moveq   #0,d0
        jmp     (a1)
.rom:   move.l  (sv_progend).w,d3               ; from after the program's BSS …
        add.l   #15,d3
        and.b   #$F0,d3
        move.l  #PROGRAM_STACK-STACK_RESERVE,d4 ; … up to its stack's room
        moveq   #0,d5
        move.w  (sv_memcount).w,d5
        cmp.l   #-1,d1
        beq     .most
        add.l   #15,d1
        and.b   #$F0,d1
        tst.l   d1
        bne     .sized
        moveq   #16,d1
.sized: cmp.w   #AM_MAX,d5
        bhs     .none
        lea     AM_TABLE,a0                     ; after the last block, then before each, down
        move.l  d5,d0
        lsl.l   #3,d0
        add.l   d0,a0
.gap:   move.l  d3,d6                           ; the gap under D4: from the end of the block before
        cmp.l   #AM_TABLE,a0
        bls     .start
        move.l  -8(a0),d6
        add.l   -4(a0),d6
.start: move.l  d4,d0
        sub.l   d6,d0
        cmp.l   d1,d0
        bge     .here
        cmp.l   #AM_TABLE,a0
        bls     .none
        subq.l  #8,a0
        move.l  (a0),d4
        bra     .gap
.here:  sub.l   d1,d4                           ; at the gap's top
        lea     AM_TABLE,a1                     ; the blocks above it one further on
        move.l  d5,d0
        lsl.l   #3,d0
        add.l   d0,a1
.shift: cmp.l   a0,a1
        bls     .put
        subq.l  #8,a1
        move.l  (a1),8(a1)
        move.l  4(a1),12(a1)
        bra     .shift
.put:   move.l  d4,(a0)
        move.l  d1,4(a0)
        addq.w  #1,(sv_memcount).w
        move.l  d4,a0
        btst    #0,d2
        beq     .given
        move.l  d1,d0                           ; cleared
        lsr.l   #4,d0
        bra     .ct
.clear: clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
.ct:    subq.l  #1,d0
        bpl     .clear
.given: move.l  d4,d0
        rts
.none:  moveq   #0,d0
        rts
; The largest gap: before each block, and after the last
.most:  lea     AM_TABLE,a0
        moveq   #0,d1
        bra     .mt
.mgap:  move.l  (a0),d0
        sub.l   d3,d0
        cmp.l   d1,d0
        ble     .mnext
        move.l  d0,d1
.mnext: move.l  (a0)+,d3
        add.l   (a0)+,d3
.mt:    dbf     d5,.mgap
        move.l  d4,d0
        sub.l   d3,d0
        cmp.l   d1,d0
        ble     .mdone
        move.l  d0,d1
.mdone: move.l  d1,d0
        and.b   #$F0,d0
        rts

; 51 MemFree: A0 = an address MemAlloc gave → D0 = 0, or −1 if it is not one
f_mem_free:
        move.l  (sv_memhook).w,d0
        beq     .rom
        move.l  d0,a1
        moveq   #1,d0
        jmp     (a1)
.rom:   lea     AM_TABLE,a1
        move.w  (sv_memcount).w,d1
        bra     .next
.find:  cmp.l   (a1),a0
        beq     .found
        addq.l  #8,a1
.next:  dbf     d1,.find
        moveq   #-1,d0
        rts
.found: bra     .tail                           ; the blocks after it one back
.move:  move.l  8(a1),(a1)
        move.l  12(a1),4(a1)
        addq.l  #8,a1
.tail:  dbf     d1,.move
        subq.w  #1,(sv_memcount).w
        moveq   #0,d0
        rts

; 52 MemHook: A0 = what gives memory instead of the ROM (NovaOS), 0 none: called with D0 = 0 for
;   MemAlloc (D1, D2) and 1 for MemFree (A0), it answers as they do
f_mem_hook:
        move.l  a0,(sv_memhook).w
        moveq   #0,d0
        rts

; ── An app's own windows: NovaOS's (AppWinHook), none without it ─────────────

; 57 AppWindow: D1 = the window's number in the app (1–15; 0 is its first), D2 × D3 = its contents'
;   size, A0 = its title (the app's text, read each time it is drawn; 0: the app's name), D4 = 1 the
;   app's other windows wait while it is open → D0 = 0, −1 if it cannot (no NovaOS, no window free)
f_app_window:
        moveq   #0,d0
        bra     app_win

; 58 AppWinClose: D1 = the window's number in the app (0: all of them, the app ends) → D0 = 0 or −1
f_app_winclose:
        moveq   #1,d0
app_win:
        move.l  (sv_appwinhook).w,d5
        beq     .none
        move.l  d5,a1
        jmp     (a1)
.none:  moveq   #-1,d0
        rts

; 59 AppWinHook: A0 = what opens and closes an app's own windows (NovaOS's), 0 none: called with
;   D0 = 0 for AppWindow (D1–D4, A0) and 1 for AppWinClose (D1), it answers as they do
f_app_winhook:
        move.l  a0,(sv_appwinhook).w
        moveq   #0,d0
        rts
