; Write's spelling (write.s includes this). A word list is a text file in /system/words, a word a line, sorted
; by its bytes (UTF-8), lines beginning with # at its top left alone. After a word there may be marks (SM_ below):
; a ? after a rarer one. Its file's name is the language's (English.txt): the menu Write → Spelling has them
; all. Own words are in "My Words.txt" there, in any order. The language in use is kept in /system/write.cfg.
;
; With the line #compounds at its top (Svenska.txt) words are known that are put together of two to SP_PARTS in the
; list: a first one (<), more of them, of three letters or more, and a last one (>); where a letter would be there
; three times it is written twice. Then what a word may be is looked for in its parts, too.
;
; With a language in use a word that is not in its list, nor in the user's, is underlined in red, but not
; while it is typed. Cmd+K goes to the next one and shows the bar: the words it may be (1–5, Return the first), Next
; (Tab), Ignore (not marked in this window), Learn (one of the user's own words). The right button on
; such a word has the same. Left alone: letters alone, words all in capitals, and what has a digit, @, / or a
; full stop in it. A word is known with a capital first where the list has it small, and with 's after it.
;
; In here a letter is a byte, Latin-1: the list is made so as it is read (as each letter's order is the same,
; it is still sorted), and a word with other letters is left alone.

SP_WORD         equ     48                      ; a word: its letters at most, its 0 too
SP_SUGS         equ     5                       ; words suggested, at most; each:
SG_RANK         equ     0                       ;   W how unlike it is (the least first)
SG_TEXT         equ     2                       ;   its letters (Latin-1), 0 after them
SG_SIZE         equ     (SG_TEXT+SP_WORD)
SM_RARE         equ     0                       ; a word's marks, bits:   ? suggested after the others
SM_HIDE         equ     1                       ;   ! never suggested
SM_S            equ     2                       ;   = it may have an s after it
SM_FIRST        equ     3                       ;   < the first part of a word, or one in the middle
SM_LAST         equ     4                       ;   > the last part
SM_PART         equ     5                       ;   ; only a part, or before a hyphen (or after one)
SM_WRONG        equ     6                       ;   / no word, though it could be put together
SP_PARTS        equ     4                       ; the parts of a word at most
SP_PART         equ     3                       ; … one not the first: its letters at least
SP_LANGS        equ     12                      ; languages listed, at most, their names' bytes
SP_NAME         equ     32
SP_OWN_MAX      equ     $8000                   ; the user's own words, those ignored: their bytes at most
SP_SKIP_MAX     equ     $1000
SP_WAIT         equ     4                       ; the frame the list is read in, the window opened
SP_CACHE        equ     2048                    ; words looked up are remembered (a power of two)
SP_FAR          equ     8                       ; suggested: no more unlike than this (a letter is 4)
SP_BIG          equ     $40
SP_BY           equ     2                       ; the bar's buttons, below the status line's top
SP_BH           equ     14
SP_NEXTW        equ     40
SP_IGNW         equ     50
SP_LEARNW       equ     46
SP_RIGHT        equ     (SP_NEXTW+SP_IGNW+SP_LEARNW+26) ; (left of the window's corner)

; Opened: the languages there are, the one used last
spell_open:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  #txt_sp_menu,sp_menu
        lea     sp_small,a0                     ; each letter as a small one
        moveq   #0,d0
.small: move.b  d0,d1
        cmp.b   #'A',d0
        blo.s   .put
        cmp.b   #'Z',d0
        bls.s   .lower
        cmp.b   #$C0,d0
        blo.s   .put
        cmp.b   #$DE,d0
        bhi.s   .put
        cmp.b   #$D7,d0
        beq.s   .put
.lower: add.b   #32,d1
.put:   move.b  d1,(a0)+
        addq.b  #1,d0
        bne.s   .small
        lea     txt_sp_vowels,a0                ; the vowels
        lea     sp_vowel,a1
.vowel: move.b  (a0)+,d0
        beq.s   .vowels
        st      (a1,d0.w)
        bra.s   .vowel
.vowels:
        bsr     sp_list
        move.w  #-1,sp_lang
        move.w  #-1,sp_wait
        lea     txt_sp_cfg,a0                   ; "1English" (0: known, not in use)
        lea     sp_cfg,a1
        moveq   #SP_NAME,d1
        rom     ROM_LOAD
        cmp.l   #2,d0
        blt.s   .menu
        clr.b   (a1,d0.l)
        lea     sp_cfg+1,a0
        bsr     sp_find_lang
        move.w  d0,sp_last
        cmp.b   #'1',sp_cfg
        bne.s   .menu
        move.w  d0,sp_wait                      ; (its list read when the window is there)
.menu:  bsr     sp_menus
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Once a frame, soon after the window opened: the list of the language in use read → Z set if there was none to read
spell_tick:
        movem.l d0,-(sp)
        moveq   #0,d0
        tst.w   sp_wait
        bmi.s   .done
        cmp.l   #SP_WAIT,frames
        blo.s   .done
        move.w  sp_wait,d0
        bsr     sp_use
        bsr     sp_menus
        moveq   #1,d0
.done:  tst.w   d0
        movem.l (sp)+,d0
        rts

; The word lists in /system/words → sp_langs their names (without .txt), sp_nlangs
sp_list:
        movem.l d0-d2/d7/a0-a2,-(sp)
        clr.w   sp_nlangs
        moveq   #0,d7
.entry: cmp.w   #SP_LANGS,sp_nlangs
        bhs     .done
        move.l  #txt_sp_dir,HOST+HOST_ARG0
        move.l  d7,HOST+HOST_ARG1
        move.l  #sym_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d7
        tst.l   sym_ent
        bmi.s   .entry                          ; (a folder)
        lea     sym_ent+8,a0
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #5,a1                           ; A1 its last four letters
        cmp.l   a0,a1
        bls.s   .entry
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #SP_NAME-1,d0
        bhs.s   .entry
        move.l  (a1),d0
        or.l    #$00202020,d0
        cmp.l   #$2E747874,d0                   ; ".txt"
        bne.s   .entry
        clr.b   (a1)
        lea     txt_sp_mine,a1                  ; (the user's own words)
        jsr     same_text
        beq     .entry
        move.w  sp_nlangs,d0
        mulu.w  #SP_NAME,d0
        lea     sp_langs,a1
        add.l   d0,a1
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        addq.w  #1,sp_nlangs
        bra     .entry
.done:  movem.l (sp)+,d0-d2/d7/a0-a2
        rts

; The language named A0 → D0 its number, −1 none
sp_find_lang:
        movem.l d1/a1,-(sp)
        moveq   #0,d0
        lea     sp_langs,a1
.each:  cmp.w   sp_nlangs,d0
        bhs.s   .none
        jsr     same_text
        beq.s   .done
        lea     SP_NAME(a1),a1
        addq.w  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a1
        rts

; The menu Spelling: Off and the languages, the one in use ticked
sp_menus:
        movem.l d0-d2/a0-a1,-(sp)
        lea     sp_menu+4,a1
        moveq   #M_SPELLOFF,d0
        move.w  sp_wait,d2
        bpl.s   .off
        move.w  sp_lang,d2
        bpl.s   .off
        or.w    #MENU_CHECKED,d0
.off:   move.w  d0,(a1)+
        move.l  #txt_sp_off,(a1)+
        moveq   #0,d1
        lea     sp_langs,a0
.each:  cmp.w   sp_nlangs,d1
        bhs.s   .end
        move.w  d1,d0
        add.w   #M_SPELLOFF+1,d0
        cmp.w   d1,d2
        bne.s   .put
        or.w    #MENU_CHECKED,d0
.put:   move.w  d0,(a1)+
        move.l  a0,(a1)+
        lea     SP_NAME(a0),a0
        addq.w  #1,d1
        bra.s   .each
.end:   move.w  #-1,(a1)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Language D0 in use (−1 none), its list read (if it cannot be: none in use)
sp_use: movem.l d0-d2/a0-a1,-(sp)
        move.w  d0,d2
        move.w  #-1,sp_wait
        bsr     sp_drop
        move.w  #-1,sp_lang
        tst.w   d2
        bmi     .off
        lea     sp_path,a1
        lea     txt_sp_dir,a0
        bsr     sp_append
        move.b  #'/',(a1)+
        move.w  d2,d0
        mulu.w  #SP_NAME,d0
        lea     sp_langs,a0
        add.l   d0,a0
        bsr     sp_append
        lea     txt_sp_ext,a0
        bsr     sp_append
        lea     sp_path,a0
        jsr     wp_load                         ; → wp_file, D0 its bytes
        bmi.s   .not
        move.l  wp_file,a0
        clr.l   wp_file
        move.l  a0,sp_mem
        bsr     sp_latin
        move.l  a1,sp_to
        clr.w   sp_joins
.top:   move.l  a0,sp_from                      ; (the lines at its top with a #)
        cmp.l   sp_to,a0
        bhs.s   .read
        cmp.b   #'#',(a0)
        bne.s   .read
        cmp.b   #'c',1(a0)                      ; (#compounds)
        bne.s   .line
        move.w  #1,sp_joins
.line:  cmp.b   #10,(a0)+
        bne.s   .line
        bra.s   .top
.read:  move.w  d2,sp_lang
        move.w  d2,sp_last
        bsr     sp_own
.off:   movem.l (sp)+,d0-d2/a0-a1
        rts
.not:   move.l  #txt_sp_notread,msg
        bra.s   .off
sp_drop:                                        ; (the list in use given back)
        movem.l d0/a0,-(sp)
        move.l  sp_mem,d0
        beq.s   .none
        clr.l   sp_mem
        move.l  d0,a0
        rom     ROM_MEMFREE
.none:  movem.l (sp)+,d0/a0
        rts

; The text A0 at A1, its 0 too → A1 on that 0
sp_append:
        move.b  (a0)+,(a1)+
        bne.s   sp_append
        subq.l  #1,a1
        rts

; D0 bytes of UTF-8 at A0 made Latin-1 where they are, a 10 last → A1 their end
; (there must be room for a byte more)
sp_latin:
        movem.l d0-d3/a0/a2-a3,-(sp)
        move.l  a0,a1
        lea     (a0,d0.l),a2
        lea     -8(a2),a3
        move.l  #$80808080,d3
.eight: cmp.l   a3,a0                           ; (eight letters at a time, while they are ASCII)
        bhi.s   .each
        move.l  (a0)+,d1
        move.l  (a0)+,d2
        move.l  d1,d0
        or.l    d2,d0
        and.l   d3,d0
        bne.s   .apart
        move.l  d1,(a1)+
        move.l  d2,(a1)+
        bra.s   .eight
.apart: subq.l  #8,a0
.each:  cmp.l   a2,a0
        bhs.s   .end
        move.b  (a0)+,d1
        bmi.s   .more
        move.b  d1,(a1)+
        bra.s   .each
.more:  moveq   #0,d2                           ; $C2, $C3: Latin-1's own; anything else a letter not in it ($FF
        cmp.b   #$C0,d1                         ; … no word looked up has)
        blo.s   .each
        cmp.b   #$C4,d1
        bhs.s   .other
        cmp.l   a2,a0
        bhs.s   .end
        move.b  (a0)+,d2
        and.b   #$3F,d2
        lsl.b   #6,d1
        or.b    d2,d1
        move.b  d1,(a1)+
        bra.s   .eight
.other: move.b  #$FF,(a1)+
        bra.s   .each
.end:   move.l  4*4(sp),a0                      ; (its start)
        cmp.l   a0,a1
        beq.s   .last
        cmp.b   #10,-1(a1)
        beq.s   .done
.last:  move.b  #10,(a1)+
.done:  movem.l (sp)+,d0-d3/a0/a2-a3
        rts

; The user's own words read again
sp_own: movem.l d0-d1/a0-a1,-(sp)
        clr.l   sp_ownlen
        lea     txt_sp_own,a0
        lea     sp_ownbuf,a1
        move.l  #SP_OWN_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .none
        lea     sp_ownbuf,a0
        bsr     sp_latin
        sub.l   a0,a1
        move.l  a1,sp_ownlen
.none:  bsr.s   sp_forget
        movem.l (sp)+,d0-d1/a0-a1
        rts

; What was looked up forgotten
sp_forget:
        movem.l d0/a0,-(sp)
        lea     sp_cache,a0
        move.w  #SP_CACHE-1,d0
.each:  clr.l   (a0)+
        dbf     d0,.each
        movem.l (sp)+,d0/a0
        rts

; What is in use kept in its file
sp_keep:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  sp_last,d0
        bmi.s   .done
        lea     sp_cfg,a1
        moveq   #'1',d1
        tst.w   sp_lang
        bpl.s   .on
        moveq   #'0',d1
.on:    move.b  d1,(a1)+
        mulu.w  #SP_NAME,d0
        lea     sp_langs,a0
        add.l   d0,a0
        bsr     sp_append
        move.l  a1,d2
        sub.l   #sp_cfg,d2
        lea     txt_sp_cfg,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d3
        move.l  d3,d1
        lea     sp_cfg,a0
        rom     ROM_WRITE
        move.l  d3,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; ── Words in the text ───────────────────────────────────────────────────────

; The letter at A0 (UTF-8) → D0 its Latin-1, $27 an apostrophe (' or ’), 0 no letter, −1 a letter Latin-1
; has not; A0 after it
sp_letter:
        moveq   #0,d0
        move.b  (a0)+,d0
        bmi.s   .more
        cmp.b   #$27,d0
        beq.s   .done
        cmp.b   #'A',d0
        blo.s   .none
        cmp.b   #'Z',d0
        bls.s   .done
        cmp.b   #'a',d0
        blo.s   .none
        cmp.b   #'z',d0
        bls.s   .done
.none:  moveq   #0,d0
.done:  tst.l   d0
        rts
.more:  cmp.b   #$C3,d0
        bne.s   .three
        moveq   #0,d0
        move.b  (a0)+,d0
        or.b    #$40,d0
        cmp.b   #$D7,d0                         ; (× and ÷)
        beq.s   .none
        cmp.b   #$F7,d0
        beq.s   .none
        bra.s   .done
.three: cmp.b   #$E2,d0                         ; ’ (and the other marks there: no letters)
        bne.s   .two
        cmp.b   #$80,(a0)+
        bne.s   .third
        cmp.b   #$99,(a0)+
        bne.s   .none
        moveq   #$27,d0
        bra.s   .done
.third: addq.l  #1,a0
        bra.s   .none
.two:   cmp.b   #$C2,d0                         ; (its signs)
        bne.s   .other
        addq.l  #1,a0
        bra.s   .none
.other: move.b  (a0),d0                         ; past the rest of it
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .past
        addq.l  #1,a0
        bra.s   .other
.past:  moveq   #-1,d0
        rts

; Byte D0 → D0 where what is written together there (no spaces in it) starts
sp_start:
        move.l  a0,-(sp)
        move.l  text,a0
.back:  tst.l   d0
        beq.s   .done
        cmp.b   #' ',-1(a0,d0.l)
        bls.s   .done
        subq.l  #1,d0
        bra.s   .back
.done:  move.l  (sp)+,a0
        rts

; The next word to look up from byte D0 on (between words), starting before byte D1 → Z clear: D0 where it starts, D1
; the byte after it, its letters in sp_word, sp_n how many; Z set: none
sp_next_word:
        movem.l d2-d7/a0-a4,-(sp)
        move.l  text,a3
        move.l  d1,d7
        cmp.l   len,d7
        bls.s   .from
        move.l  len,d7
.from:  move.l  d0,d6                           ; D6 where in the text
.seek:  cmp.l   d7,d6
        bhs     .none
        lea     (a3,d6.l),a0
        bsr     sp_letter
        beq.s   .past
        cmp.l   #$27,d0
        bne.s   .word
.past:  move.l  a0,d6
        sub.l   a3,d6
        bra.s   .seek
.word:  lea     sp_word,a1                      ; its letters
        moveq   #0,d3                           ; D3 how many
        moveq   #0,d4                           ; D4 bit 0: not to be looked up, bit 1: a small letter in it
        lea     (a3,d6.l),a0
.each:  move.l  a0,a2                           ; A2 its end, so far
        bsr     sp_letter
        beq.s   .end
        bpl.s   .known
        moveq   #1,d5
        or.w    d5,d4
        bra.s   .each
.known: cmp.w   #$27,d0                         ; an apostrophe: in it, if a letter is after it
        bne.s   .take
        move.l  a0,a4
        bsr     sp_letter
        move.l  a4,a0
        beq.s   .end
        cmp.l   #$27,d0
        beq.s   .end
        moveq   #$27,d0
        bra.s   .put
.take:  lea     sp_small,a4
        cmp.b   (a4,d0.w),d0
        bne.s   .put
        or.w    #2,d4
.put:   cmp.w   #SP_WORD-1,d3
        bhs.s   .long
        move.b  d0,(a1)+
        addq.w  #1,d3
        bra.s   .each
.long:  or.w    #1,d4
        bra.s   .each
.end:   clr.b   (a1)
        move.l  a2,d5
        sub.l   a3,d5                           ; D5 the byte after it
        cmp.w   #3,d4                           ; (all in capitals, or not to be looked up)
        beq.s   .on
        btst    #1,d4
        beq.s   .on
        cmp.w   #2,d3
        blo.s   .on
        bsr.s   .plain
        beq.s   .on
        move.w  d3,sp_n
        moveq   #0,d1                           ; a hyphen after it, one before it
        cmp.l   len,d5
        bhs.s   .after
        cmp.b   #'-',(a3,d5.l)
        bne.s   .after
        moveq   #1<<SM_FIRST,d1
.after: tst.l   d6
        beq.s   .dash
        cmp.b   #'-',-1(a3,d6.l)
        bne.s   .dash
        or.w    #1<<SM_LAST,d1
.dash:  move.w  d1,sp_dash
        move.l  d6,d0
        move.l  d5,d1
        moveq   #1,d2                           ; (Z clear)
        bra.s   .out
.on:    move.l  d5,d6
        bra     .seek
.none:  moveq   #0,d2
.out:   movem.l (sp)+,d2-d7/a0-a4
        rts
; Is what it is written together with words alone? → Z set if not (a digit, @, /, \, _ in it, or a full stop or a
; colon with a letter after it); D5 its end then
.plain: lea     (a3,d6.l),a0
.back:  cmp.l   a3,a0
        bls.s   .scan
        cmp.b   #' ',-1(a0)
        bls.s   .scan
        subq.l  #1,a0
        bra.s   .back
.scan:  moveq   #0,d1                           ; D1 found one
.look:  move.b  (a0)+,d0
        cmp.b   #' ',d0
        bls.s   .looked
        cmp.b   #'@',d0
        beq.s   .odd
        cmp.b   #'_',d0
        beq.s   .odd
        cmp.b   #$5C,d0                         ; (\)
        beq.s   .odd
        cmp.b   #'/',d0
        beq.s   .odd
        cmp.b   #':',d0
        beq.s   .dot
        cmp.b   #'.',d0
        beq.s   .dot
        cmp.b   #'0',d0
        blo.s   .look
        cmp.b   #'9',d0
        bhi.s   .look
.odd:   moveq   #1,d1
        bra.s   .look
.dot:   move.b  (a0),d0                         ; (a dot in it, not the last)
        or.b    #$20,d0
        cmp.b   #'a',d0
        blo.s   .look
        cmp.b   #'z',d0
        bhi.s   .look
        bra.s   .odd
.looked:
        tst.w   d1
        beq.s   .words
        subq.l  #1,a0
        move.l  a0,d5
        sub.l   a3,d5
        moveq   #0,d1
        rts
.words: moveq   #1,d1
        rts

; ── Looked up ───────────────────────────────────────────────────────────────

; Is the word in sp_word known? → Z set if it is
sp_known:
        movem.l d0-d3/a0-a2,-(sp)
        lea     sp_word,a0                      ; looked up before? (a number made of its letters)
        move.l  #$811C9DC5,d0
        moveq   #0,d1
        move.w  sp_dash,d1
        eor.l   d1,d0
        moveq   #0,d1
.hash:  move.b  (a0)+,d1
        beq.s   .hashed
        eor.l   d1,d0
        mulu.l  #$01000193,d0
        bra.s   .hash
.hashed:
        move.l  d0,d3
        moveq   #21,d1
        lsr.l   d1,d0
        lea     sp_cache,a2
        lea     (a2,d0.l*4),a2                  ; A2 its place, D3 its number (bit 0: known)
        and.w   #$FFFE,d3
        move.l  (a2),d0
        beq.s   .look
        moveq   #1,d1
        and.l   d0,d1
        eor.l   d1,d0
        cmp.l   d3,d0
        beq.s   .was
.look:  lea     sp_word,a0
        lea     sp_try,a1
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        bsr.s   .either
        beq.s   .yes
        move.w  sp_n,d0                         ; with 's after it: the word without it
        subq.w  #2,d0
        ble.s   .no
        lea     sp_word,a0
        lea     (a0,d0.w),a1
        cmp.b   #$27,(a1)
        bne.s   .no
        cmp.b   #'s',1(a1)
        bne.s   .no
        lea     sp_try,a1
        clr.b   (a1,d0.w)
        move.b  (a0),(a1)
        bsr.s   .either
        beq.s   .yes
.no:    moveq   #0,d1
        bra.s   .keep
.yes:   moveq   #1,d1
.keep:  or.l    d1,d3
        move.l  d3,(a2)
.was:   eor.b   #1,d1
        movem.l (sp)+,d0-d3/a0-a2
        rts
; (sp_try as it is, then with its first letter small) → Z set if one is known
.either:
        bsr.s   .lists
        beq.s   .found
        moveq   #0,d0
        move.b  sp_try,d0
        lea     sp_small,a1
        move.b  (a1,d0.w),d1
        cmp.b   d0,d1
        beq.s   .unknown
        move.b  d1,sp_try
        bsr.s   .lists
.found: rts
.unknown:
        moveq   #1,d0
        rts
.lists: bsr.s   sp_in_lang
        beq.s   .found
        lea     sp_ownbuf,a0
        move.l  sp_ownlen,d0
        bsr     sp_in_lines
        beq.s   .found
        lea     sp_skipbuf,a0
        move.l  sp_skiplen,d0
        bra     sp_in_lines

; Does the language know sp_try? → Z set if it does
sp_in_lang:
        movem.l d0-d1/d7/a0/a4,-(sp)
        lea     sp_try,a4                       ; A4 its letters, D7 how many
        move.l  a4,a0
.count: tst.b   (a0)+
        bne.s   .count
        move.l  a0,d7
        sub.l   a4,d7
        subq.l  #1,d7
        ble.s   .no
        move.l  a4,a0
        move.l  d7,d1
        bsr     sp_find
        bmi.s   .with
        btst    #SM_WRONG,d0
        bne.s   .no
        btst    #SM_PART,d0
        beq.s   .yes
        and.w   sp_dash,d0                      ; a part: with a hyphen where the rest was
        beq.s   .no
.yes:   movem.l (sp)+,d0-d1/d7/a0/a4
        cmp.w   d0,d0                           ; (Z set)
        rts
.with:  cmp.b   #'s',-1(a4,d7.l)                ; with its s
        bne.s   .joined
        subq.l  #1,d1
        beq.s   .no
        bsr     sp_find
        bmi.s   .joined
        btst    #SM_PART,d0
        bne.s   .joined
        btst    #SM_S,d0
        bne.s   .yes
.joined:
        tst.w   sp_joins
        beq.s   .no
        bsr.s   sp_compound
        beq.s   .yes
.no:    movem.l (sp)+,d0-d1/d7/a0/a4
        moveq   #1,d0                           ; (Z clear; D0 changed)
        rts

; Are the D7 letters at A4 parts put together? → Z set if they are
sp_compound:
        movem.l d0-d6/a0-a3,-(sp)
        moveq   #2,d3                           ; D3 where the first ends
.each:  move.l  d7,d0
        sub.l   d3,d0
        cmp.l   #SP_PART-1,d0                   ; (a letter of the first may be the last's, too)
        blt.s   .no
        move.l  a4,a0
        move.l  d3,d1
        bsr     sp_find
        bmi.s   .on
        btst    #SM_FIRST,d0
        beq.s   .on
        move.l  a4,a1                           ; A1, D5 the part before
        move.l  d3,d5
        moveq   #2,d4                           ; D4 the parts, with the next
        bsr.s   sp_ends
        beq.s   .yes
.on:    addq.l  #1,d3
        bra.s   .each
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  tst.w   d0
        movem.l (sp)+,d0-d6/a0-a3
        rts

; Are the letters from the D3rd on, of the D7 at A4, the rest of such a word? The part before is D5 letters at A1, this
; one the D4th → Z set if they are
sp_ends:
        movem.l d0-d6/a0-a3,-(sp)
        lea     (a4,d3.l),a2                    ; A2 where it starts
        move.b  -1(a2),d0                       ; does the one before end with a letter twice? It may be this one's first,
        cmp.b   -2(a2),d0                       ; … too, and must be if this one starts with it
        bne.s   .not2
        subq.l  #1,a2
        bsr.s   .rest
        beq.s   .yes
        addq.l  #1,a2
        cmp.b   (a2),d0
        beq.s   .no
.not2:  move.b  -1(a2),d0
        cmp.b   (a2),d0                         ; (its own first two the same as the last before: written twice)
        bne.s   .apart
        lea     1(a2),a0
        move.l  a0,d1
        sub.l   a4,d1
        cmp.l   d7,d1
        bhs.s   .apart
        cmp.b   (a0),d0
        beq.s   .no
.apart: bsr.s   .rest
        beq.s   .yes
.no:    moveq   #1,d0
        bra.s   .done
.yes:   moveq   #0,d0
.done:  tst.w   d0
        movem.l (sp)+,d0-d6/a0-a3
        rts
; From A2 on: a last part, or one more and the rest → Z set
.rest:  movem.l d0/d3/d5/a1,-(sp)
        lea     (a4,d7.l),a0
        move.l  a0,d6
        sub.l   a2,d6                           ; D6 the letters left
        cmp.l   #SP_PART,d6
        blt.s   .rno
        cmp.l   d5,d6                           ; the same word twice: no
        bne.s   .last
        move.l  a2,a0
        move.l  d6,d1
.twice: cmp.b   (a0)+,(a1)+
        bne.s   .last
        subq.l  #1,d1
        bne.s   .twice
        bra.s   .more
.last:  move.l  a2,a0
        move.l  d6,d1
        bsr     sp_find
        bmi.s   .with
        btst    #SM_LAST,d0
        bne.s   .ryes
.with:  cmp.b   #'s',-1(a2,d6.l)
        bne.s   .more
        subq.l  #1,d1
        bsr     sp_find
        bmi.s   .more
        btst    #SM_LAST,d0
        beq.s   .more
        btst    #SM_S,d0
        bne.s   .ryes
.more:  cmp.w   #SP_PARTS,d4
        bhs.s   .rno
        moveq   #SP_PART,d5                     ; D5 how long one more is
.each:  move.l  d6,d1
        sub.l   d5,d1
        cmp.l   #SP_PART-1,d1
        blt.s   .rno
        move.l  a2,a0
        move.l  d5,d1
        bsr     sp_find
        bmi.s   .on
        btst    #SM_FIRST,d0
        beq.s   .on
        move.l  a2,a1
        move.l  a2,d3
        sub.l   a4,d3
        add.l   d5,d3
        addq.w  #1,d4
        bsr     sp_ends
        beq.s   .deep
        subq.w  #1,d4
.on:    addq.l  #1,d5
        bra.s   .each
.deep:  subq.w  #1,d4
.ryes:  moveq   #0,d1
        bra.s   .rdone
.rno:   moveq   #1,d1
.rdone: tst.w   d1
        movem.l (sp)+,d0/d3/d5/a1
        rts

; The D1 letters at A0 in the language's list (by halves) → D0 their marks (SM_), −1 not in it, and the flags of it
sp_find:
        movem.l d1-d4/a0-a5,-(sp)
        move.l  sp_from,a1                      ; A1, A2 the lines it may be among
        move.l  sp_to,a2
.half:  cmp.l   a2,a1
        bhs.s   .no
        move.l  a2,d0
        sub.l   a1,d0
        lsr.l   #1,d0
        lea     (a1,d0.l),a3
.back:  cmp.l   a1,a3                           ; the line there
        bls.s   .line
        cmp.b   #10,-1(a3)
        beq.s   .line
        subq.l  #1,a3
        bra.s   .back
.line:  move.l  a3,a4
        move.l  a0,a5
        move.w  d1,d3                           ; D3 its letters left
.each:  move.b  (a4)+,d4
        cmp.b   #'@',d4                         ; (what is no letter, but for an apostrophe, ends the list's)
        bhs.s   .letter
        cmp.b   #$27,d4
        bne.s   .ends
.letter:
        tst.w   d3
        beq.s   .before
        subq.w  #1,d3
        cmp.b   (a5)+,d4
        beq.s   .each
        bhi.s   .before
.after: cmp.b   #10,(a4)+                       ; after it: from the next line on
        bne.s   .after
.next:  move.l  a4,a1
        bra.s   .half
.before:
        move.l  a3,a2
        bra.s   .half
.ends:  tst.w   d3
        beq.s   .here
        cmp.b   #10,d4
        beq.s   .next
        bra.s   .after
.here:  lea     sp_bits,a5
        moveq   #0,d0
        moveq   #$3F,d2
.mark:  cmp.b   #10,d4
        beq.s   .done
        and.w   d2,d4
        or.b    (a5,d4.w),d0
        move.b  (a4)+,d4
        bra.s   .mark
.no:    moveq   #-1,d0
.done:  movem.l (sp)+,d1-d4/a0-a5
        tst.l   d0
        rts

; Is sp_try one of the lines in the D0 bytes at A0? → Z set if it is
sp_in_lines:
        movem.l d0-d2/a0-a2,-(sp)
        lea     (a0,d0.l),a2
.line:  cmp.l   a2,a0
        bhs.s   .no
        lea     sp_try,a1
.each:  move.b  (a0)+,d1
        move.b  (a1)+,d2
        cmp.b   #13,d1                          ; (lines as Windows ends them)
        bne.s   .lf
        move.b  (a0)+,d1
.lf:    cmp.b   #10,d1
        beq.s   .end
        cmp.b   d1,d2
        beq.s   .each
.rest:  cmp.b   #10,(a0)+
        bne.s   .rest
        bra.s   .line
.end:   tst.b   d2
        bne.s   .line
        movem.l (sp)+,d0-d2/a0-a2
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d2/a0-a2
        moveq   #1,d0
        rts

; ── Underlined ──────────────────────────────────────────────────────────────

; Line D7, drawn: its words that are not known underlined in red
spell_line:
        tst.w   sp_lang
        bpl.s   .on
        rts
.on:    movem.l d0-d7/a0-a1,-(sp)
        move.l  lhigh,a0
        tst.b   (a0,d7.l)                       ; (a picture)
        beq     .done
        move.l  d7,d0
        jsr     line_span
        move.l  d0,d5                           ; D5, D6 the line's bytes
        move.l  d1,d6
        bsr     sp_start
.each:  move.l  d6,d1
        bsr     sp_next_word
        beq     .done
        cmp.l   d5,d1
        bls.s   .on2                            ; (all of it in the line before)
        cmp.l   cur,d1                          ; being typed: not yet
        bne.s   .check
        cmp.w   #U_TYPE,u_kind
        bne.s   .check
        cmp.l   u_cur,d1
        bne.s   .check
        cmp.l   anchor,d1
        beq.s   .on2
.check: bsr     sp_known
        beq.s   .on2
        movem.l d0-d1,-(sp)
        move.l  d1,d3                           ; from D2 to D3 across
        cmp.l   d6,d3
        bls.s   .right
        move.l  d6,d3
.right: move.l  d0,d1
        cmp.l   d5,d1
        bhs.s   .left
        move.l  d5,d1
.left:  move.l  d7,d0
        jsr     pos_x
        jsr     px_of
        move.w  d0,d2
        move.l  d3,d1
        move.l  d7,d0
        jsr     pos_x
        jsr     px_of
        move.w  d0,d3
        bsr.s   .wave
        movem.l (sp)+,d0-d1
.on2:   move.l  d1,d0
        bra.s   .each
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
; Two pixels up, two down, from D2 to D3
.wave:  movem.l d5-d7,-(sp)
        move.w  d2,d6
        move.w  d3,d7
        moveq   #0,d0                           ; D0 up or down
        move.w  base_px,d2
        addq.w  #1,d2
.step:  move.w  d7,d3
        sub.w   d6,d3
        ble.s   .waved
        cmp.w   #2,d3
        bls.s   .two
        moveq   #2,d3
.two:   and.l   #$FFFF,d3
        moveq   #0,d1
        move.w  d6,d1
        ext.l   d2
        moveq   #1,d4
        moveq   #C_RED,d5
        move.l  d0,-(sp)
        rom     ROM_GFXFILL
        move.l  (sp)+,d0
        addq.w  #2,d6
        not.w   d0
        beq.s   .up
        addq.w  #1,d2
        bra.s   .step
.up:    subq.w  #1,d2
        bra.s   .step
.waved: movem.l (sp)+,d5-d7
        rts

; ── What it may be ──────────────────────────────────────────────────────────

; The words like the one in sp_word → sp_sugs, sp_nsugs, the likest first, with a capital if it has one
sp_suggest:
        movem.l d0-d7/a0-a6,-(sp)
        clr.w   sp_nsugs
        lea     sp_word,a0                      ; it in small letters
        lea     sp_whole,a1
        lea     sp_small,a2
        moveq   #0,d0
.fold:  move.b  (a0)+,d0
        move.b  (a2,d0.w),(a1)+
        bne.s   .fold
        move.w  #SP_FAR,sp_most
        cmp.w   #3,sp_n                         ; (a short one: not so far)
        bhi.s   .lists
        move.w  #SP_FAR/2,sp_most
.lists: clr.w   sp_prelen                       ; all of it
        clr.w   sp_postlen
        clr.w   sp_after
        clr.b   sp_need
        moveq   #0,d0
        moveq   #0,d1
        move.w  sp_n,d1
        bsr     .part
        lea     sp_ownbuf,a5
        move.l  a5,a6
        add.l   sp_ownlen,a6
        bsr     .scan
        tst.w   sp_joins
        beq.s   .capital
        bsr     .joined
.capital:
        lea     sp_word,a0                      ; a capital first, as it has
        moveq   #0,d0
        move.b  (a0),d0
        lea     sp_small,a2
        cmp.b   (a2,d0.w),d0
        beq.s   .done
        move.w  sp_nsugs,d1
        lea     sp_sugs+SG_TEXT,a0
        bra.s   .cnext
.cap:   move.b  (a0),d0
        cmp.b   #'a',d0
        blo.s   .capped
        cmp.b   #$DF,d0                         ; (ß and ÿ have none)
        beq.s   .capped
        cmp.b   #$FF,d0
        beq.s   .capped
        cmp.b   (a2,d0.w),d0
        bne.s   .capped
        sub.b   #32,(a0)
.capped:
        lea     SG_SIZE(a0),a0
.cnext: dbf     d1,.cap
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The letters D0 to D1 of sp_whole: the words like them in the language's list, with what sp_need says and
; what is before and after them (sp_pre, sp_post) put to them
.part:  lea     sp_whole,a0
        add.l   d0,a0
        sub.l   d0,d1
        move.w  d1,sp_pn
        lea     sp_fold,a1
        moveq   #0,d0
        moveq   #0,d2
        subq.w  #1,d1
.letter:
        move.b  (a0)+,d0
        bset    d0,d2                           ; (D2 a bit for each letter in it)
        move.b  d0,(a1)+
        dbf     d1,.letter
        clr.b   (a1)
        and.l   #$07FFFFFE,d2                   ; (the marks have the others)
        move.l  d2,sp_mask
        moveq   #0,d2                           ; one of its first two where it should be, or the two changed: in a sorted
        moveq   #0,d3                           ; … list those are together, by their first letters. D2, D3 its two
        move.b  sp_fold,d2
        move.b  sp_fold+1,d3
        cmp.w   d2,d3
        bhs.s   .inorder
        exg     d2,d3
.inorder:
        moveq   #'A',d4                         ; D4 their first letter
        move.l  sp_from,a1
.range: move.w  d4,d0                           ; A4, A5 those with it
        lsl.w   #8,d0
        move.l  sp_to,a2
        bsr     .lower
        move.l  a1,a4
        move.w  d4,d0
        addq.w  #1,d0
        lsl.w   #8,d0
        beq.s   .end
        move.l  sp_to,a2
        bsr     .lower
        bra.s   .got
.end:   move.l  sp_to,a1
.got:   move.l  a1,a5
        cmp.l   a4,a5
        beq.s   .nofirst
        lea     sp_small,a2
        moveq   #0,d0
        move.b  (a2,d4.w),d0
        move.l  a4,a1
        cmp.w   d2,d0
        beq.s   .all
        cmp.w   d3,d0
        beq.s   .all
        move.w  d2,d1                           ; those with one of them second
        bsr.s   .second
        cmp.w   d2,d3
        beq.s   .nofirst
        move.w  d3,d1
        bsr.s   .second
        bra.s   .nofirst
.all:   move.l  a5,a6
        bsr.s   .these
.nofirst:
        move.l  a5,a1
        addq.w  #1,d4
        cmp.w   #$100,d4
        blo.s   .range
        rts
; Of those from A1 to A5, with D4 first, the ones with D1 second
.second:
        move.w  d4,d0
        lsl.w   #8,d0
        move.b  d1,d0
        move.l  a5,a2
        bsr.s   .lower
        move.l  a1,a4
        cmp.b   #$FF,d0
        beq.s   .toend
        addq.w  #1,d0
        move.l  a5,a2
        bsr.s   .lower
        bra.s   .to2
.toend: move.l  a5,a1
.to2:   move.l  a1,a6
        exg     a1,a4
        cmp.l   a1,a6
        beq.s   .none
        movem.l d2-d4/a4-a5,-(sp)
        move.l  a1,a5
        bsr     .scan
        movem.l (sp)+,d2-d4/a4-a5
.none:  move.l  a4,a1
        rts
.these: movem.l d2-d4/a4-a5,-(sp)
        move.l  a4,a5
        bsr     .scan
        movem.l (sp)+,d2-d4/a4-a5
        rts
; The first line from A1 on (before A2) whose two first bytes are not before D0 → A1
.lower: movem.l d1/d5/a3,-(sp)
.lhalf: cmp.l   a2,a1
        bhs.s   .lowest
        move.l  a2,d5
        sub.l   a1,d5
        lsr.l   #1,d5
        lea     (a1,d5.l),a3
.lback: cmp.l   a1,a3
        bls.s   .lline
        cmp.b   #10,-1(a3)
        beq.s   .lline
        subq.l  #1,a3
        bra.s   .lback
.lline: move.b  (a3),d1
        lsl.w   #8,d1
        move.b  1(a3),d1
        cmp.w   d0,d1
        blo.s   .lafter
        move.l  a3,a2
        bra.s   .lhalf
.lafter:
        cmp.b   #10,(a3)+
        bne.s   .lafter
        move.l  a3,a1
        bra.s   .lhalf
.lowest:
        movem.l (sp)+,d1/d5/a3
        rts

; Its parts: a wrong one put right between those that are known
.joined:
        moveq   #0,d7
        move.w  sp_n,d7                         ; D7 its letters
        cmp.w   #6,d7
        blo     .apart
        move.w  #2,sp_after                     ; (after those as like in the list)
        lea     sp_whole,a4                     ; how far it is first parts, put together
        lea     sp_chain,a3
        move.w  #SP_WORD/4-1,d0
        move.l  a3,a0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        moveq   #0,d6                           ; D6 the farthest of them
        moveq   #2,d3
.to:    move.l  d7,d0
        sub.l   d3,d0
        subq.l  #SP_PART,d0
        blt.s   .chained
        moveq   #0,d5                           ; from where: the start, one of them
.from:  tst.l   d5
        beq.s   .try
        tst.b   (a3,d5.l)
        beq.s   .nofrom
        move.l  d3,d0
        sub.l   d5,d0
        subq.l  #SP_PART,d0
        blt.s   .nofrom
.try:   lea     (a4,d5.l),a0
        move.l  d3,d1
        sub.l   d5,d1
        bsr     sp_find
        bmi.s   .nofrom
        btst    #SM_FIRST,d0
        beq.s   .nofrom
        st      (a3,d3.l)
        move.l  d3,d6
        bra.s   .tonext
.nofrom:
        addq.l  #1,d5
        cmp.l   d3,d5
        blo.s   .from
.tonext:
        addq.l  #1,d3
        bra.s   .to
.chained:
        tst.l   d6                              ; the rest a last part
        beq.s   .head
        clr.w   sp_postlen
        move.b  #1<<SM_LAST,sp_need
        bsr     .rest
        subq.l  #SP_PART-1,d6                   ; and after fewer of them (jul|tomtnen, not only jultomt|nen)
.fewer: subq.l  #1,d6
        cmp.l   #2,d6
        blt.s   .head
        tst.b   (a3,d6.l)
        beq.s   .fewer
        bsr     .rest
.head:  moveq   #SP_PART,d3                     ; from where on it is the rest of one, at the soonest: what is before that a
.sooner:                                        ; … first part
        move.l  d7,d0
        sub.l   d3,d0
        subq.l  #SP_PART,d0
        blt     .apart
        moveq   #0,d5                           ; (nothing before it)
        move.l  a4,a1
        moveq   #2,d4
        bsr     sp_ends
        beq.s   .tail
        addq.l  #1,d3
        bra.s   .sooner
.tail:  move.w  d3,sp_postlen
        clr.w   sp_prelen
        move.b  #1<<SM_FIRST,sp_need
        moveq   #0,d0
        move.l  d3,d1
        movem.l d3/d7/a3-a4,-(sp)
        bsr     .part
        movem.l (sp)+,d3/d7/a3-a4
        cmp.w   #(4*4)+3,sp_sugs+SG_RANK        ; one a letter from it: enough
        bhi.s   .middle
        tst.w   sp_nsugs
        bne.s   .apart
.middle:
        move.l  d3,d0                           ; one between the first parts and the rest
        subq.l  #SP_PART,d0
.which: cmp.l   #2,d0
        blt.s   .apart
        tst.b   (a3,d0.l)
        bne.s   .between
        subq.l  #1,d0
        bra.s   .which
.between:
        move.w  d0,sp_prelen
        move.l  d3,d1
        bsr     .part
.apart: rts
.rest:  move.w  d6,sp_prelen
        move.l  d6,d0
        move.l  d7,d1
        movem.l d6-d7/a3-a4,-(sp)
        bsr     .part
        movem.l (sp)+,d6-d7/a3-a4
        rts

; The lines from A5 to A6: those like it taken
.scan:  lea     sp_small,a2
        lea     sp_fold,a3
        move.b  (a3),d6                         ; D6, D7 its first two
        move.b  1(a3),d7
        moveq   #0,d0
.line:  cmp.l   a6,a5
        bhs     .scanned
        move.l  a5,a4                           ; A4 the line
        move.b  (a5)+,d0                        ; its first two: one of them where it should be, or the two changed
        cmp.b   #10,d0
        beq.s   .line
        move.b  (a2,d0.w),d1
        move.b  (a5)+,d0
        cmp.b   #10,d0
        beq.s   .line
        move.b  (a2,d0.w),d2
        cmp.b   d6,d1
        beq.s   .maybe
        cmp.b   d7,d1
        beq.s   .maybe
        cmp.b   d6,d2
        beq.s   .maybe
        cmp.b   d7,d2
        beq.s   .maybe
.skip:  cmp.b   #10,(a5)+
        bne.s   .skip
        bra.s   .line
.maybe: moveq   #10,d3
        moveq   #0,d4                           ; D4 a bit for each letter in it, too
        bset    d1,d4
        bset    d2,d4
        bra.s   .bits
.bit:   bset    d0,d4
.bits:  move.b  (a5)+,d0
        cmp.b   d3,d0
        bne.s   .bit
        and.l   #$07FFFFFE,d4                   ; (its marks, à and ü: as there are none in the other's)
        move.l  sp_mask,d1                      ; three letters or more only in the one, or in the other: too unlike
        move.l  d1,d2
        not.l   d1
        and.l   d4,d1
        not.l   d4
        and.l   d2,d4
        beq.s   .two
        move.l  d4,d2
        subq.l  #1,d2
        and.l   d2,d4
        beq.s   .two
        move.l  d4,d2
        subq.l  #1,d2
        and.l   d2,d4
        bne     .no
.two:   tst.l   d1
        beq.s   .near
        move.l  d1,d2
        subq.l  #1,d2
        and.l   d2,d1
        beq.s   .near
        move.l  d1,d2
        subq.l  #1,d2
        and.l   d2,d1
        bne     .no
.near:  move.l  a5,d2                           ; D2 how long it is, D5 its marks
        sub.l   a4,d2
        subq.l  #1,d2
        moveq   #0,d5
        moveq   #0,d1
        lea     -1(a5),a0
        lea     sp_bits,a1
.marks: move.b  -(a0),d1
        cmp.b   #'@',d1
        bhs.s   .marked
        cmp.b   #$27,d1
        beq.s   .marked
        and.w   #$3F,d1
        or.b    (a1,d1.w),d5
        subq.l  #1,d2
        bra.s   .marks
.marked:
        moveq   #(1<<SM_HIDE)|(1<<SM_WRONG),d1
        and.b   d5,d1
        bne     .no
        move.b  sp_need,d1
        beq.s   .alone
        and.b   d5,d1
        beq     .no
        bra.s   .long
.alone: btst    #SM_PART,d5
        bne     .no
.long:  cmp.l   #SP_WORD-1,d2
        bhi     .no
        bsr.s   .weigh
        btst    #SM_S,d5                        ; it with an s, if the other ends so
        beq     .no
        tst.w   sp_postlen
        bne     .no
        move.w  sp_pn,d0
        cmp.b   #'s',-1(a3,d0.w)
        bne     .no
        cmp.l   #SP_WORD-2,d2
        bhi     .no
        move.l  a4,a0
        lea     sp_cand,a1
        move.l  a1,a4
        move.w  d2,d0
        subq.w  #1,d0
.withs: move.b  (a0)+,(a1)+
        dbf     d0,.withs
        move.b  #'s',(a1)
        addq.l  #1,d2
        bsr.s   .weigh
.no:    moveq   #0,d0
        bra     .line
.scanned:
        rts
.weigh: movem.l d2/d5,-(sp)
        moveq   #0,d3                           ; D3 rarer
        btst    #SM_RARE,d5
        beq.s   .common
        moveq   #3,d3
.common:
        move.l  d2,d1
        sub.w   sp_pn,d1
        addq.w  #2,d1                           ; (two letters more or less)
        cmp.w   #4,d1
        bhi.s   .weighed
        movem.l d6-d7,-(sp)
        bsr.s   .like                           ; → D1 how unlike
        movem.l (sp)+,d6-d7
        lea     sp_small,a2
        lea     sp_fold,a3
        cmp.w   sp_most,d1
        bhi.s   .weighed
        lsl.w   #2,d1
        add.w   d3,d1                           ; a rarer word, one put together, another first letter: a little after
        add.w   sp_after,d1
        moveq   #0,d0
        move.b  (a4),d0
        cmp.b   (a2,d0.w),d6
        beq.s   .rank
        addq.w  #3,d1
.rank:  bsr     .take
.weighed:
        movem.l (sp)+,d2/d5
        rts

; How unlike sp_fold (sp_pn) is the D2 letters at A4? → D1: 4 a letter wrong, too many or too few, 3 two changed places, a
; vowel for a vowel, 2 a letter doubled or not. In rows, one for each letter of the first: D0–D2, D4–D7, A0–A3 used
.like:  movem.l d3/a4-a6,-(sp)
        lea     sp_vowel,a5
        lea     sp_row0,a0                      ; A0 the row before the last, A1 the last, A6 this one
        lea     sp_row1,a1
        lea     sp_row2,a6
        moveq   #0,d0                           ; none of its letters: as many too few as there are
        moveq   #0,d1
.first: move.b  d1,(a1,d0.w)
        addq.w  #4,d1
        addq.w  #1,d0
        cmp.w   d2,d0
        bls.s   .first
        move.b  #SP_BIG,(a1,d0.w)
        moveq   #1,d5                           ; D5 which letter of it
.row:   move.w  d5,d0
        lsl.w   #2,d0
        move.b  d0,(a6)                         ; (none of the other's)
        moveq   #SP_BIG,d7                      ; D7 the least in the row
        move.w  d5,d6                           ; D6 which of the other's: two before to two after
        subq.w  #2,d6
        bgt.s   .band
        moveq   #1,d6
        move.b  (a6),d7
        bra.s   .cells
.band:  move.b  #SP_BIG,-1(a6,d6.w)
.cells: lea     sp_small,a2
        lea     sp_fold,a3
        moveq   #0,d4
        move.b  -1(a3,d5.w),d4                  ; D4 its letter
.cell:  cmp.w   d2,d6
        bhi     .rowed
        move.w  d5,d0
        addq.w  #2,d0
        cmp.w   d0,d6
        bhi     .rowed
        moveq   #0,d3
        move.b  -1(a4,d6.w),d3
        move.b  (a2,d3.w),d3                    ; D3 the other's
        moveq   #0,d1
        move.b  -1(a1,d6.w),d1                  ; the same, or one for the other
        cmp.b   d3,d4
        beq.s   .down
        addq.w  #4,d1
        tst.b   (a5,d3.w)
        beq.s   .down
        tst.b   (a5,d4.w)
        beq.s   .down
        subq.w  #1,d1
.down:  moveq   #0,d0                           ; one too many in it
        move.b  (a1,d6.w),d0
        addq.w  #4,d0
        cmp.b   -2(a3,d5.w),d4                  ; (doubled)
        bne.s   .d1
        cmp.w   #1,d5
        beq.s   .d1
        subq.w  #2,d0
.d1:    cmp.w   d0,d1
        bls.s   .across
        move.w  d0,d1
.across:
        moveq   #0,d0                           ; one too few
        move.b  -1(a6,d6.w),d0
        addq.w  #4,d0
        cmp.w   #1,d6                           ; (doubled in the other)
        beq.s   .a1
        move.w  d0,-(sp)
        moveq   #0,d0
        move.b  -2(a4,d6.w),d0
        cmp.b   (a2,d0.w),d3
        movem.w (sp)+,d0
        bne.s   .a1
        subq.w  #2,d0
.a1:    cmp.w   d0,d1
        bls.s   .swap
        move.w  d0,d1
.swap:  cmp.w   #2,d5                           ; two changed places
        blo.s   .set
        cmp.w   #2,d6
        blo.s   .set
        cmp.b   -2(a3,d5.w),d3
        bne.s   .set
        moveq   #0,d0
        move.b  -2(a4,d6.w),d0
        cmp.b   (a2,d0.w),d4
        bne.s   .set
        move.b  -2(a0,d6.w),d0
        addq.w  #3,d0
        cmp.w   d0,d1
        bls.s   .set
        move.w  d0,d1
.set:   move.b  d1,(a6,d6.w)
        cmp.w   d1,d7
        bls.s   .least
        move.w  d1,d7
.least: addq.w  #1,d6
        bra     .cell
.rowed: move.b  #SP_BIG,(a6,d6.w)               ; (after the last)
        move.w  d7,d0                           ; all too far: no more (one more may be made good by two changed places)
        subq.w  #1,d0
        cmp.w   sp_most,d0
        bgt.s   .far
        exg     a0,a1                           ; the rows one on
        exg     a1,a6
        addq.w  #1,d5
        cmp.w   sp_pn,d5
        bls     .row
        moveq   #0,d1
        move.b  (a1,d2.w),d1
        bra.s   .liked
.far:   moveq   #SP_BIG,d1
.liked: movem.l (sp)+,d3/a4-a6
        rts

; The word at A4 (D2 letters), D1 how unlike: put among those suggested, with what is before and after it, if it is
; one of the likest and not there
.take:  movem.l d0-d6/a0-a4,-(sp)
        move.w  sp_prelen,d0
        add.w   sp_postlen,d0
        beq.s   .whole
        lea     sp_built,a1
        clr.w   (a1)+                           ; (two before it, to look at)
        lea     sp_whole,a0
        move.w  sp_prelen,d0
        bsr.s   .piece
        move.l  a4,a0
        move.w  d2,d0
        bsr.s   .piece
        move.w  sp_postlen,d3
        beq.s   .build
        lea     sp_whole,a0
        add.w   d3,a0
        move.w  sp_n,d0
        sub.w   d3,d0
        bsr.s   .piece
.build: lea     sp_built+2,a4
        sub.l   a4,a1
        move.w  a1,d2
        cmp.w   #SP_WORD-1,d2
        bhi     .taken
        bra.s   .whole
.piece: beq.s   .pieced                         ; (D0 letters at A0; one that would be there three times left out)
        move.b  (a0),d3
        cmp.b   -1(a1),d3
        bne.s   .put
        cmp.b   -2(a1),d3
        beq.s   .past
.put:   move.b  (a0)+,(a1)+
        subq.w  #1,d0
        bne.s   .put
.pieced:
        rts
.past:  addq.l  #1,a0
        subq.w  #1,d0
        bne.s   .put
        rts
.whole: lea     sp_sugs+SG_TEXT,a2              ; there already?
        move.w  sp_nsugs,d6
        bra.s   .tnext
.there: move.l  a2,a0
        move.l  a4,a1
        move.w  d2,d0
.same:  move.b  (a0)+,d3
        cmp.b   (a1)+,d3
        bne.s   .differ
        subq.w  #1,d0
        bne.s   .same
        tst.b   (a0)
        beq     .taken
.differ:
        lea     SG_SIZE(a2),a2
.tnext: dbf     d6,.there
        moveq   #0,d3                           ; D3 its place
        lea     sp_sugs,a0
.place: cmp.w   sp_nsugs,d3
        bhs.s   .here
        cmp.w   SG_RANK(a0),d1
        blo.s   .here
        lea     SG_SIZE(a0),a0
        addq.w  #1,d3
        bra.s   .place
.here:  cmp.w   #SP_SUGS,d3
        bhs.s   .taken
        lea     sp_sugs+((SP_SUGS-1)*SG_SIZE),a1 ; those after it one on
        moveq   #SP_SUGS-1,d4
.move:  cmp.w   d3,d4
        bls.s   .moved
        lea     -SG_SIZE(a1),a2
        move.l  a1,a3
        moveq   #(SG_SIZE/2)-1,d5
.words2:
        move.w  (a2)+,(a3)+
        dbf     d5,.words2
        lea     -SG_SIZE(a1),a1
        subq.w  #1,d4
        bra.s   .move
.moved: move.w  d1,(a0)+
        move.l  a4,a1
        subq.w  #1,d2
.lett:  move.b  (a1)+,(a0)+
        dbf     d2,.lett
        clr.b   (a0)
        cmp.w   #SP_SUGS,sp_nsugs
        bhs.s   .least5
        addq.w  #1,sp_nsugs
        cmp.w   #SP_SUGS,sp_nsugs
        blo.s   .taken
.least5:
        move.w  sp_sugs+((SP_SUGS-1)*SG_SIZE),d0 ; (all there: only those as like as the last from now on)
        lsr.w   #2,d0
        cmp.w   sp_most,d0
        bhs.s   .taken
        move.w  d0,sp_most
.taken: movem.l (sp)+,d0-d6/a0-a4
        rts

; The Latin-1 A0 as UTF-8 at A1, its 0 too → A1 after that
sp_utf8:
        movem.l d0/a0,-(sp)
.each:  move.b  (a0)+,d0
        bmi.s   .two
        move.b  d0,(a1)+
        bne.s   .each
        movem.l (sp)+,d0/a0
        rts
.two:   btst    #6,d0
        bne.s   .c3
        move.b  #$C2,(a1)+
        move.b  d0,(a1)+
        bra.s   .each
.c3:    move.b  #$C3,(a1)+
        and.b   #$BF,d0
        move.b  d0,(a1)+
        bra.s   .each

; The word in sp_word the one the bar or the menu is about; what it may be, as it is shown: sp_shown, SP_SUGS × 2 × SP_WORD
; bytes
sp_show:
        movem.l d0-d1/a0-a2,-(sp)
        lea     sp_word,a0
        lea     sp_about,a1
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        bsr     sp_suggest
        lea     sp_sugs+SG_TEXT,a0
        lea     sp_shown,a2
        move.w  sp_nsugs,d1
        clr.w   sp_nsugs
        bra.s   .next
.each:  move.l  a2,a1
        bsr.s   sp_utf8
        movem.l d1/a0,-(sp)                     ; (there already: Polish and polish)
        lea     sp_shown,a0
        move.l  a2,a1
.same:  cmp.l   a1,a0
        bhs.s   .new
        jsr     same_text
        beq.s   .there
        lea     2*SP_WORD(a0),a0
        bra.s   .same
.new:   addq.w  #1,sp_nsugs
        lea     2*SP_WORD(a2),a2
.there: movem.l (sp)+,d1/a0
        lea     SG_SIZE(a0),a0
.next:  dbf     d1,.each
        movem.l (sp)+,d0-d1/a0-a2
        rts

; ── Gone through: Cmd+K and the bar ─────────────────────────────────────────

; Cmd+K: the next word that is not known; with no language in use, the one used last (or the first) first
spell_next:
        clr.l   msg
        tst.w   sp_lang
        bpl.s   .go
        move.w  sp_last,d0
        bpl.s   .use
        moveq   #0,d0
.use:   tst.w   sp_nlangs
        beq     .nolists
        bsr     sp_choose
        tst.w   sp_lang
        bmi     .out
.go:    bsr.s   sp_seek
.out:   jmp     redraw
.nolists:
        move.l  #txt_sp_nolists,msg
        bra.s   .out

; … chosen, and the bar shown with what it may be; none: the bar closed, and said
sp_seek:
        movem.l d0-d7/a0-a1,-(sp)
        clr.w   finding
        move.w  #-1,ffocus
        jsr     sel_range
        sne     d4                              ; D4 something chosen: the words after it. Nothing: the one here too
        move.l  d1,d5                           ; D5 where from
        move.l  d5,d0
        bsr     sp_start
        move.l  len,d6
        bsr.s   .from
        bne.s   .found
        moveq   #0,d0                           ; round from the start, as far as that
        moveq   #0,d4
        move.l  d5,d6
        moveq   #0,d5
        bsr.s   .from
        bne.s   .found
        clr.w   sp_bar
        move.l  #txt_sp_none,msg
        bra.s   .done
.found: move.l  d0,anchor
        move.l  d0,sp_at
        move.l  d1,cur
        move.l  d1,sp_end
        move.w  #-1,goal
        jsr     take_style
        bsr     sp_show
        move.w  #1,sp_bar
        jsr     changed
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts
; From D0 on, starting before D6 → Z clear: the word at D0 to D1
.from:  move.l  d6,d1
        bsr     sp_next_word
        beq.s   .end
        tst.b   d4
        beq.s   .here
        cmp.l   d5,d0                           ; (starts in what is chosen)
        blo.s   .on
        bra.s   .look
.here:  cmp.l   d5,d1                           ; (ends before the cursor)
        blo.s   .on
.look:  bsr     sp_known
        bne.s   .end
.on:    move.l  d1,d0
        bra.s   .from
.end:   rts

; Language D0 chosen (−1: Off), kept, the menu's tick
sp_choose:
        bsr     sp_use
        bsr     sp_keep
        bra     sp_menus

; An item of the menus: D1 its number, M_SPELL or after it
spell_chosen:
        cmp.w   #M_SPELLNEXT,d1
        beq     spell_next
        cmp.w   #M_SPELLOFF,d1
        blo.s   .word
        move.w  d1,d0
        sub.w   #M_SPELLOFF+1,d0
        cmp.w   sp_nlangs,d0
        bge.s   .none
        clr.w   sp_bar
        bsr.s   sp_choose
.shown: jmp     redraw_only
.none:  jmp     none
.word:  cmp.w   #M_IGNORE,d1
        beq.s   .ignore
        cmp.w   #M_LEARN,d1
        beq.s   .learn
        move.w  d1,d0
        sub.w   #M_SUGGEST,d0
        cmp.w   sp_nsugs,d0
        bhs.s   .none
        bsr     sp_put
        jmp     redraw
.ignore:
        bsr     sp_ignore
        bra.s   .shown
.learn: bsr     sp_learn
        bra.s   .shown

; Is the word (sp_at to sp_end) still in the text? → Z set if it is
sp_same:
        movem.l d0-d3/a0-a1,-(sp)
        moveq   #0,d3
        move.l  sp_at,d0
        move.l  sp_end,d1
        cmp.l   len,d1
        bhs.s   .no
        move.l  d1,d2
        bsr     sp_next_word
        beq.s   .no
        cmp.l   sp_at,d0
        bne.s   .no
        cmp.l   d2,d1
        bne.s   .no
        lea     sp_about,a0
        lea     sp_word,a1
.each:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .no
        tst.b   d0
        bne.s   .each
        bra.s   .done
.no:    moveq   #1,d3
.done:  tst.w   d3
        movem.l (sp)+,d0-d3/a0-a1
        rts

; Suggestion D0 in the word's place, if that is still there (a step undone at once), the cursor after it
sp_put: movem.l d0-d2/a0,-(sp)
        bsr.s   sp_same
        bne.s   .gone
        move.w  d0,d2
        moveq   #U_OTHER,d0
        jsr     remember
        mulu.w  #2*SP_WORD,d2
        lea     sp_shown,a0
        add.l   d2,a0
        move.l  sp_at,d0
        move.l  sp_end,d1
        jsr     replace_by
        jsr     layout
.gone:  clr.w   sp_bar
        movem.l (sp)+,d0-d2/a0
        rts

; The word not marked any more in this window; or one of the user's own, in their file
sp_ignore:
        movem.l d0-d2/a0-a1,-(sp)
        lea     sp_skipbuf,a1
        move.l  sp_skiplen,d0
        cmp.l   #SP_SKIP_MAX-SP_WORD,d0
        bhs.s   .full
        add.l   d0,a1
        lea     sp_about,a0
        bsr     sp_append
        move.b  #10,(a1)+
        sub.l   #sp_skipbuf,a1
        move.l  a1,sp_skiplen
.full:  bsr     sp_forget
        clr.w   sp_bar
        movem.l (sp)+,d0-d2/a0-a1
        rts
sp_learn:
        movem.l d0-d3/a0-a1,-(sp)
        bsr     sp_own                          ; (as they are now: another window may have written there)
        lea     sp_ownbuf,a1
        move.l  sp_ownlen,d0
        cmp.l   #SP_OWN_MAX-(2*SP_WORD),d0
        bhs.s   .not
        add.l   d0,a1
        lea     sp_about,a0
        bsr     sp_append
        move.b  #10,(a1)+
        clr.b   (a1)
        sub.l   #sp_ownbuf,a1
        move.l  a1,sp_ownlen
        lea     sp_ownbuf,a0
        move.l  fbuf,a1
        bsr     sp_utf8
        subq.l  #1,a1
        move.l  a1,d2
        sub.l   fbuf,d2
        lea     txt_sp_own,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .not
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        cmp.l   (sp)+,d2
        beq.s   .done
.not:   jsr     beep
        move.l  #txt_sp_notkept,msg
.done:  bsr     sp_forget
        clr.w   sp_bar
        movem.l (sp)+,d0-d3/a0-a1
        rts

; A key (D1–D3 as EV_KEY gives it) while the bar is shown → Z set if it was the bar's
spell_key:
        tst.w   sp_bar
        beq     .not
        btst    #3,d3                           ; (Cmd: the page's, the bar closed; Cmd+K goes on)
        beq.s   .mine
        cmp.w   #KEY_K,d2
        bne     .page
        bra     .not
.mine:
        cmp.w   #KEY_TAB,d2
        beq.s   .next
        cmp.w   #KEY_ESC,d2
        beq.s   .close
        cmp.w   #KEY_RETURN,d2
        beq.s   .first
        cmp.w   #KEY_ENTER,d2
        beq.s   .first
        move.l  d1,d0
        sub.l   #'1',d0
        cmp.l   #SP_SUGS,d0
        bhs.s   .page
        cmp.w   sp_nsugs,d0
        blo.s   .put
        bra.s   .took
.first: moveq   #0,d0
        tst.w   sp_nsugs
        beq.s   .next
.put:   bsr     sp_put
.next:  bsr     sp_seek
        bra.s   .took
.close: clr.w   sp_bar
.took:  cmp.w   d0,d0
        rts
.page:  clr.w   sp_bar                          ; any other: typed over the word, the bar closed
.not:   moveq   #1,d0
        rts

; The bar pressed (D5, D6 the point)
spell_press:
        moveq   #0,d7                           ; what it may be
.sug:   cmp.w   sp_nsugs,d7
        bhs.s   .next
        lea     sp_bx,a0
        moveq   #0,d1
        move.w  (a0,d7.w*4),d1
        moveq   #0,d3
        move.w  2(a0,d7.w*4),d3
        beq.s   .on
        bsr.s   .hit
        bne.s   .take
.on:    addq.w  #1,d7
        bra.s   .sug
.take:  move.w  d7,d0
        bsr     sp_put
.seek:  bsr     sp_seek
        jmp     redraw
.next:  moveq   #0,d1
        move.w  win_w,d1
        sub.w   #SP_RIGHT,d1
        moveq   #SP_NEXTW,d3
        bsr.s   .hit
        bne.s   .seek
        add.w   #SP_NEXTW+4,d1
        moveq   #SP_IGNW,d3
        bsr.s   .hit
        beq.s   .learn
        bsr     sp_ignore
        bra.s   .seek
.learn: add.w   #SP_IGNW+4,d1
        moveq   #SP_LEARNW,d3
        bsr.s   .hit
        beq.s   .none
        bsr     sp_learn
        tst.l   msg
        beq.s   .seek
        jmp     redraw
.none:  jmp     none
.hit:   moveq   #0,d2
        move.w  page_y1,d2
        addq.w  #SP_BY,d2
        moveq   #SP_BH,d4
        rom     ROM_GUIHIT
        tst.l   d0
        rts

; The bar, in place of the status line: the word, what it may be, Next, Ignore and Learn
draw_spell:
        moveq   #0,d1
        moveq   #0,d2
        move.w  page_y1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d6
        move.w  page_y1,d6                      ; D6 its top
        lea     status_buf,a1                   ; "word:"
        lea     sp_about,a0
        bsr     sp_utf8
        subq.l  #1,a1
        move.b  #':',(a1)+
        clr.b   (a1)
        lea     status_buf,a0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.w  d0,d7                           ; D7 where the next one is
        add.w   #8+6,d7
        moveq   #8,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        tst.w   sp_nsugs
        bne.s   .sugs
        lea     txt_sp_nosugs,a0
        moveq   #0,d1
        move.w  d7,d1
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.sugs:  moveq   #0,d0
        lea     sp_shown,a0
.each:  cmp.w   sp_nsugs,d0
        bhs.s   .right
        movem.l d0/a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d3
        add.w   #12,d3
        movem.l (sp)+,d0/a0
        lea     sp_bx,a1
        lea     (a1,d0.w*4),a1
        clr.l   (a1)
        move.w  d7,d1                           ; (no room for it: not there)
        add.w   d3,d1
        add.w   #SP_RIGHT+4,d1
        cmp.w   win_w,d1
        bhi.s   .on
        moveq   #0,d1
        move.w  d7,d1
        move.w  d1,(a1)
        move.w  d3,2(a1)
        add.w   d3,d7
        addq.w  #4,d7
        bsr.s   .button
.on:    lea     2*SP_WORD(a0),a0
        addq.w  #1,d0
        bra.s   .each
.right: moveq   #0,d1
        move.w  win_w,d1
        sub.w   #SP_RIGHT,d1
        moveq   #SP_NEXTW,d3
        lea     txt_sp_next,a0
        bsr.s   .button
        add.w   #SP_NEXTW+4,d1
        moveq   #SP_IGNW,d3
        lea     txt_sp_ignore,a0
        bsr.s   .button
        add.w   #SP_IGNW+4,d1
        moveq   #SP_LEARNW,d3
        lea     txt_sp_learn,a0
.button:
        movem.l d0-d5/a0,-(sp)
        move.l  d6,d2
        addq.l  #SP_BY,d2
        moveq   #SP_BH,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        movem.l (sp)+,d0-d5/a0
        rts

; The right button pressed at D5, D6: the menu at the pointer → A0, D0 the answer; on a word not known it chosen, with
; what it may be first
spell_popup:
        movem.l d1-d4/a1-a2,-(sp)
        clr.w   sp_bar
        tst.w   sp_lang
        bmi     .plain
        cmp.w   page_y0,d6
        blt     .plain
        cmp.w   page_y1,d6
        bge     .plain
        cmp.w   area_w,d5
        bge     .plain
        jsr     point_pos
        move.l  d0,d3                           ; D3 the byte there
        bsr     sp_start
.find:  move.l  d3,d1
        addq.l  #1,d1
        bsr     sp_next_word
        beq     .plain
        cmp.l   d3,d1
        bhs.s   .this
        move.l  d1,d0
        bra.s   .find
.this:  bsr     sp_known
        beq     .plain
        movem.l d0-d1,-(sp)                     ; (in what is chosen: that, unless it is this word)
        jsr     sel_range
        beq.s   .ask
        cmp.l   d0,d3
        blo.s   .ask
        cmp.l   d1,d3
        bhi.s   .ask
        cmp.l   (sp),d0
        bne.s   .kept
        cmp.l   4(sp),d1
        beq.s   .ask
.kept:  addq.l  #8,sp
        bra     .plain
.ask:   movem.l (sp)+,d0-d1
        move.l  d0,sp_at
        move.l  d0,anchor
        move.l  d1,sp_end
        move.l  d1,cur
        move.w  #-1,goal
        jsr     take_style
        bsr     sp_show
        lea     sp_popup,a1
        lea     sp_shown,a0
        moveq   #0,d2
.sug:   cmp.w   sp_nsugs,d2
        bhs.s   .own
        move.w  d2,d0
        add.w   #M_SUGGEST,d0
        move.w  d0,(a1)+
        move.l  a0,(a1)+
        lea     2*SP_WORD(a0),a0
        addq.w  #1,d2
        bra.s   .sug
.own:   tst.w   d2
        beq.s   .two
        clr.w   (a1)+
        clr.l   (a1)+
.two:   move.w  #M_IGNORE,(a1)+
        move.l  #txt_sp_mignore,(a1)+
        move.w  #M_LEARN,(a1)+
        move.l  #txt_sp_mlearn,(a1)+
        clr.w   (a1)+
        clr.l   (a1)+
        lea     popup,a2                        ; then the usual
.rest:  move.w  (a2)+,d0
        move.w  d0,(a1)+
        bmi.s   .end
        move.l  (a2)+,(a1)+
        bra.s   .rest
.end:   lea     sp_popup,a0
        move.l  #APP_POPUP|APP_REDRAW,d0
        bra.s   .done
.plain: lea     popup,a0
        move.l  #APP_POPUP|APP_REDRAW,d0
.done:  movem.l (sp)+,d1-d4/a1-a2
        rts

        data

txt_sp_menu:    dc.b    "Spelling",0
txt_sp_off:     dc.b    "Off",0
txt_m_spell:    dc.b    "Next Misspelled Word",9,"Cmd+K",0
txt_sp_next:    dc.b    "Next",0
txt_sp_ignore:  dc.b    "Ignore",0
txt_sp_learn:   dc.b    "Learn",0
txt_sp_mignore: dc.b    "Ignore Spelling",0
txt_sp_mlearn:  dc.b    "Learn Spelling",0
txt_sp_nosugs:  dc.b    "No word like it",0
txt_sp_none:    dc.b    "No misspelled words",0
txt_sp_nolists: dc.b    "There are no word lists in /system/words",0
txt_sp_notread: dc.b    "The word list could not be read",0
txt_sp_notkept: dc.b    "The word could not be saved in /system/words",0
txt_sp_dir:     dc.b    "/system/words",0
txt_sp_ext:     dc.b    ".txt",0
txt_sp_mine:    dc.b    "My Words",0
txt_sp_own:     dc.b    "/system/words/My Words.txt",0
txt_sp_cfg:     dc.b    "/system/write.cfg",0
txt_sp_vowels:  dc.b    "aeiouy",$E0,$E1,$E2,$E3,$E4,$E5,$E6,$E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF,$F2,$F3,$F4,$F5,$F6,$F8,$F9,$FA,$FB,$FC,$FD,0
sp_bits:        dc.b    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 ; the marks' bits: ! / ; < = > ?
                dc.b    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
                dc.b    0,1<<SM_HIDE,0,0,0,0,0,0,0,0,0,0,0,0,0,1<<SM_WRONG
                dc.b    0,0,0,0,0,0,0,0,0,0,0,1<<SM_PART,1<<SM_FIRST,1<<SM_S,1<<SM_LAST,1<<SM_RARE
        even

        bss

sp_menu:    ds.b    4+((SP_LANGS+1)*6)+2        ; the menu Spelling
sp_lang:    ds.w    1                           ; the language in use, −1 none
sp_last:    ds.w    1                           ; … the one used last
sp_wait:    ds.w    1                           ; … the one to be read soon, −1 none
sp_nlangs:  ds.w    1
sp_langs:   ds.b    SP_LANGS*SP_NAME
sp_mem:     ds.l    1                           ; its list, 0 none …
sp_from:    ds.l    1                           ; … its words, from here
sp_to:      ds.l    1                           ; … to here
sp_ownlen:  ds.l    1                           ; the user's own words, those ignored: their bytes
sp_skiplen: ds.l    1
sp_at:      ds.l    1                           ; the word the bar or the menu is about
sp_end:     ds.l    1
sp_bar:     ds.w    1                           ; the bar shown
sp_n:       ds.w    1                           ; sp_word's letters
sp_dash:    ds.w    1                           ; a hyphen after it (1<<SM_FIRST), before it (1<<SM_LAST)
sp_joins:   ds.w    1                           ; words put together known
sp_pn:      ds.w    1                           ; looked for: sp_fold's letters …
sp_prelen:  ds.w    1                           ; … those of sp_whole before them
sp_postlen: ds.w    1                           ; … where in it those after them start, 0 none
sp_after:   ds.w    1                           ; … how much after others as like
sp_need:    ds.b    2                           ; … the mark it must have, 0 none (a word alone)
sp_most:    ds.w    1                           ; how unlike one may be
sp_mask:    ds.l    1                           ; a bit for each letter in it
sp_nsugs:   ds.w    1
sp_bx:      ds.w    2*SP_SUGS                   ; the bar's buttons for them: x, width (0: not there)
sp_sugs:    ds.b    SP_SUGS*SG_SIZE
sp_shown:   ds.b    SP_SUGS*2*SP_WORD
sp_popup:   ds.b    (SP_SUGS+20)*6
sp_word:    ds.b    SP_WORD
sp_about:   ds.b    SP_WORD                     ; the word the bar or the menu is about
sp_try:     ds.b    SP_WORD
sp_whole:   ds.b    SP_WORD                     ; sp_word in small letters
sp_fold:    ds.b    SP_WORD                     ; … the part of it looked for
sp_cand:    ds.b    SP_WORD
sp_chain:   ds.b    SP_WORD                     ; where first parts end
sp_built:   ds.b    2+(3*SP_WORD)
sp_row0:    ds.b    SP_WORD+4
sp_row1:    ds.b    SP_WORD+4
sp_row2:    ds.b    SP_WORD+4
sp_cfg:     ds.b    SP_NAME+4
sp_path:    ds.b    SP_NAME+24
sp_small:   ds.b    256                         ; each letter as a small one
sp_vowel:   ds.b    256                         ; whether it is a vowel
sp_cache:   ds.l    SP_CACHE
sp_ownbuf:  ds.b    SP_OWN_MAX+4
sp_skipbuf: ds.b    SP_SKIP_MAX
        even

        text
