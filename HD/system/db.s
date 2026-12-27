; db.s: a database in memory and in a file, for any app or program to include (as files.s is):
; tables, each with its fields (columns) and its rows, every cell a short text. Base
; (system/apps/base.s) is the app that edits one; any other reads and writes the same file with
; these routines.
;
; Include it in the text section (it has its own BSS):  include "../db.s"  (an app in system/apps),
; and give it DB_MEMORY bytes of memory once:  lea room,a0 / bsr db_init.
;
; A database has up to DB_TABLES tables, a table up to DB_FIELDS fields and DB_ROWS rows; a name is
; DB_NAME bytes with its 0, a cell DB_CELL bytes with its 0 (UTF-8). A field's type says how its
; cells are read: DBT_TEXT, DBT_NUMBER (sorted as numbers: digits, a minus before, a point or a comma
; and up to three decimals) or DBT_YES (empty is no, anything else yes).
;
; Tables, rows and fields are numbered from 0. Every routine keeps all the registers but those it
; answers in.
;
;   db_init      A0 = DB_MEMORY bytes                      an empty database there
;   db_new                                                 emptied
;   db_load      A0 = path          → D0 = 0, −1 not read  (Z set if read)
;   db_save      A0 = path          → D0 = 0, −1 not saved (Z set if saved)
;   db_nt        (a word)           the number of tables
;   db_find      A0 = name          → D0 = the table, −1 none
;   db_table     D0 = table         → A0 = its header (DT_NAME, DT_NF its fields, DT_NR its rows,
;                                     DT_FIELDS: DF_SIZE each, DF_NAME and DF_TYPE)
;   db_cell      D0 = table, D1 = row, D2 = field → A0 = the cell's text (DB_CELL bytes to write in)
;   db_number    A0 = a text        → D0 = its number × 1000
;   db_addtable  A0 = name          → D0 = the table, −1 no room
;   db_deltable  D0 = table
;   db_addfield  D0 = table, A0 = name, D1 = type → D0 = the field, −1 no room
;   db_delfield  D0 = table, D1 = field
;   db_addrow    D0 = table         → D0 = the row (empty, the last), −1 no room
;   db_delrow    D0 = table, D1 = row
;   db_sort      D0 = table, D1 = field, D2 = 0 upwards, else downwards
;   db_query     A0 = a question    → D0 = the table with its answer, −1 and A0 = what is wrong with it
;
; A question is asked as in SQL, its answer a table named Result (the one before it replaced):
;
;   select Name, Born from People where Born > 1960 and Member = yes order by Name
;   select * from People where Name like "sven" or Born <= 1950 order by Born desc
;
; "select" and the fields wanted (or * for all), "from" and the table; then, if wanted, "where" and
; up to six conditions with "and" or "or" between (taken from the left), each a field, one of
; = <> != < > <= >= like, and a value; and "order by" a field, "desc" for downwards. A Number field
; is compared as a number, a Text as text (capitals and small letters alike; like: the value
; anywhere in it), a Yes/No with yes or no. A name or a value of several words is in "quotes",
; 'quotes' or [brackets].
;
; The file (a .base) is a text, a line each (UTF-8), which a program in any language reads:
;
;   NovaOS Base 1
;   table People
;   field text Name
;   field number Born
;   field yes Member
;   row<tab>Anna<tab>1970<tab>1
;
; "table" starts a table, "field" gives it a field (its type, then its name), "row" a row: a tab
; before each cell, in its fields' order. In a cell \t is a tab, \n a line feed and \\ a backslash.

DB_TABLES       equ     8
DB_FIELDS       equ     12
DB_ROWS         equ     1000
DB_CELL         equ     64
DB_NAME         equ     24
DBT_TEXT        equ     0
DBT_NUMBER      equ     1
DBT_YES         equ     2
DF_NAME         equ     0                       ; a field: its name
DF_TYPE         equ     24                      ; W  DBT_…
DF_SIZE         equ     28
DT_NAME         equ     0                       ; a table: its name
DT_NF           equ     24                      ; W  its fields
DT_NR           equ     26                      ; W  its rows
DT_FIELDS       equ     28
DT_SIZE         equ     (28+(DB_FIELDS*DF_SIZE))
DB_ROW          equ     (DB_FIELDS*DB_CELL)
DB_AREA         equ     (DB_ROWS*DB_ROW)        ; a table's rows
DB_IOBUF        equ     4096
DB_MEMORY       equ     ((DB_TABLES*(DT_SIZE+DB_AREA))+DB_IOBUF)
DB_LINE         equ     2048

db_init:
        move.l  a0,db_mem
db_new: clr.w   db_nt
        rts

; Table D0 → A0 its header
db_table:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu    #DT_SIZE,d0
        move.l  db_mem,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Row D1 of table D0 → A0
db_row: movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        and.l   #$FFFF,d1
        mulu.l  #DB_AREA,d0
        mulu.l  #DB_ROW,d1
        add.l   d1,d0
        add.l   #DB_TABLES*DT_SIZE,d0
        move.l  db_mem,a0
        add.l   d0,a0
        movem.l (sp)+,d0-d1
        rts

; The cell of row D1, field D2 of table D0 → A0
db_cell:
        bsr     db_row
        move.l  d2,-(sp)
        and.l   #$FFFF,d2
        mulu    #DB_CELL,d2
        add.l   d2,a0
        move.l  (sp)+,d2
        rts

; D0 bytes (a multiple of 4) from A1 to A0, which is below it
db_move:
        movem.l d0/a0-a1,-(sp)
        lsr.l   #2,d0
        beq.s   .done
.move:  move.l  (a1)+,(a0)+
        subq.l  #1,d0
        bne.s   .move
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The text A0 put at A1, D0 bytes with its 0 at most (cut after a whole letter)
db_put: movem.l d0/a0-a2,-(sp)
        move.l  a1,a2
        subq.l  #1,d0
.char:  tst.l   d0
        beq.s   .cut
        move.b  (a0)+,(a1)+
        beq.s   .done
        subq.l  #1,d0
        bra.s   .char
.cut:   tst.b   (a0)
        beq.s   .end
.back:  cmp.l   a2,a1                           ; (cut: no part of a letter left at its end)
        bls.s   .end
        tst.b   -1(a1)
        bpl.s   .end
        subq.l  #1,a1
        bra.s   .back
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d0/a0-a2
        rts

; The table named A0 → D0, −1 none
db_find:
        movem.l d1-d2/a0-a2,-(sp)
        move.l  a0,a2
        moveq   #0,d1
.table: cmp.w   db_nt,d1
        bhs.s   .none
        move.l  d1,d0
        bsr     db_table
        move.l  a2,a1
.char:  move.b  (a0)+,d2
        cmp.b   (a1)+,d2
        bne.s   .next
        tst.b   d2
        bne.s   .char
        move.l  d1,d0
        bra.s   .done
.next:  addq.l  #1,d1
        bra.s   .table
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/a0-a2
        rts

; A table named A0 added, the last → D0, −1 no room
db_addtable:
        movem.l d1/a0-a2,-(sp)
        cmp.w   #DB_TABLES,db_nt
        bhs.s   .full
        move.l  a0,a2
        moveq   #0,d0
        move.w  db_nt,d0
        bsr     db_table
        move.l  a0,a1
        move.w  #(DT_SIZE/2)-1,d1
.clear: clr.w   (a1)+
        dbf     d1,.clear
        move.l  a0,a1
        move.l  a2,a0
        move.l  d0,-(sp)
        moveq   #DB_NAME,d0
        bsr     db_put
        move.l  (sp)+,d0
        addq.w  #1,db_nt
        bra.s   .done
.full:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a2
        rts

; Table D0 taken away: those after it move up
db_deltable:
        movem.l d0-d2/a0-a1,-(sp)
        and.l   #$FFFF,d0
        cmp.w   db_nt,d0
        bhs.s   .done
        move.l  d0,d2
.next:  move.l  d2,d1
        addq.l  #1,d1
        cmp.w   db_nt,d1
        bhs.s   .last
        move.l  d1,d0
        bsr     db_table
        move.l  a0,a1
        move.l  d2,d0
        bsr     db_table
        move.l  #DT_SIZE,d0
        bsr     db_move
        move.l  d1,-(sp)
        move.l  d1,d0
        moveq   #0,d1
        bsr     db_row
        move.l  a0,a1
        move.l  d2,d0
        bsr     db_row
        move.l  (sp)+,d1
        move.l  a0,-(sp)                        ; (the rows it has)
        move.l  d2,d0
        bsr     db_table
        moveq   #0,d0
        move.w  DT_NR(a0),d0
        mulu.l  #DB_ROW,d0
        move.l  (sp)+,a0
        bsr     db_move
        move.l  d1,d2
        bra     .next
.last:  subq.w  #1,db_nt
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; A field named A0 of the type D1 added to table D0, its last: empty in every row → D0, −1 no room
db_addfield:
        movem.l d1-d3/a0-a3,-(sp)
        move.l  a0,a2
        move.l  d0,d3
        bsr     db_table
        move.l  a0,a3
        moveq   #0,d2
        move.w  DT_NF(a3),d2
        cmp.w   #DB_FIELDS,d2
        bhs.s   .full
        move.l  d2,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a3,d0.l),a1
        move.w  d1,DF_TYPE(a1)
        move.l  a2,a0
        moveq   #DB_NAME,d0
        bsr     db_put
        addq.w  #1,DT_NF(a3)
        moveq   #0,d1
.row:   cmp.w   DT_NR(a3),d1
        bhs.s   .added
        move.l  d3,d0
        bsr     db_cell
        clr.b   (a0)
        addq.l  #1,d1
        bra.s   .row
.added: move.l  d2,d0
        bra.s   .done
.full:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a3
        rts

; Field D1 of table D0 taken away, from every row
db_delfield:
        movem.l d0-d5/a0-a3,-(sp)
        move.l  d0,d3
        and.l   #$FFFF,d1
        move.l  d1,d4
        bsr     db_table
        move.l  a0,a3
        moveq   #0,d5
        move.w  DT_NF(a3),d5
        cmp.l   d5,d4
        bhs.s   .done
        sub.l   d4,d5
        subq.l  #1,d5                           ; the fields after it
        move.l  d4,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a3,d0.l),a0
        lea     DF_SIZE(a0),a1
        move.l  d5,d0
        mulu    #DF_SIZE,d0
        bsr     db_move
        moveq   #0,d1
.row:   cmp.w   DT_NR(a3),d1
        bhs.s   .rows
        move.l  d3,d0
        move.l  d4,d2
        bsr     db_cell
        lea     DB_CELL(a0),a1
        move.l  d5,d0
        mulu    #DB_CELL,d0
        bsr     db_move
        addq.l  #1,d1
        bra.s   .row
.rows:  subq.w  #1,DT_NF(a3)
.done:  movem.l (sp)+,d0-d5/a0-a3
        rts

; An empty row added to table D0, its last → D0, −1 no room
db_addrow:
        movem.l d1/a0-a1,-(sp)
        bsr     db_table
        move.l  a0,a1
        moveq   #0,d1
        move.w  DT_NR(a1),d1
        cmp.w   #DB_ROWS,d1
        bhs.s   .full
        bsr     db_row
        move.l  d0,-(sp)
        move.w  #(DB_ROW/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.l  (sp)+,d0
        addq.w  #1,DT_NR(a1)
        move.l  d1,d0
        bra.s   .done
.full:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a1
        rts

; Row D1 of table D0 taken away: those after it move up
db_delrow:
        movem.l d0-d2/a0-a2,-(sp)
        and.l   #$FFFF,d1
        bsr     db_table
        move.l  a0,a2
        moveq   #0,d2
        move.w  DT_NR(a2),d2
        cmp.l   d2,d1
        bhs.s   .done
        bsr     db_row
        lea     DB_ROW(a0),a1
        sub.l   d1,d2
        subq.l  #1,d2
        mulu.l  #DB_ROW,d2
        move.l  d2,d0
        bsr     db_move
        subq.w  #1,DT_NR(a2)
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The number the text A0 is → D0, × 1000
db_number:
        movem.l d1-d3/a0,-(sp)
        moveq   #0,d0
        moveq   #0,d2
.space: cmp.b   #' ',(a0)
        bne.s   .sign
        addq.l  #1,a0
        bra.s   .space
.sign:  cmp.b   #'-',(a0)
        bne.s   .int
        moveq   #1,d2
        addq.l  #1,a0
.int:   moveq   #0,d1
        move.b  (a0),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .point
        mulu.l  #10,d0
        add.l   d1,d0
        addq.l  #1,a0
        bra.s   .int
.point: mulu.l  #1000,d0
        move.b  (a0)+,d1
        cmp.b   #'.',d1
        beq.s   .frac
        cmp.b   #',',d1
        bne.s   .done
.frac:  moveq   #100,d3
.digit: moveq   #0,d1
        move.b  (a0)+,d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .done
        mulu    d3,d1
        add.l   d1,d0
        divu    #10,d3
        and.l   #$FFFF,d3
        bne.s   .digit
.done:  tst.l   d2
        beq.s   .plus
        neg.l   d0
.plus:  movem.l (sp)+,d1-d3/a0
        rts

; The cells A0 and A1 of the type D1 compared → D0 = −1 A0 first, 0 the same, 1 A1 first
db_cmp: movem.l d1-d3/a0-a1,-(sp)
        cmp.w   #DBT_NUMBER,d1
        bne.s   .text
        bsr     db_number
        move.l  d0,d2
        move.l  a1,a0
        bsr     db_number
        cmp.l   d0,d2
        blt.s   .less
        bgt.s   .more
        bra.s   .same
.text:  moveq   #0,d2                           ; (capitals and small letters alike)
        move.b  (a0)+,d2
        cmp.b   #'a',d2
        blo.s   .a
        cmp.b   #'z',d2
        bhi.s   .a
        sub.b   #32,d2
.a:     moveq   #0,d3
        move.b  (a1)+,d3
        cmp.b   #'a',d3
        blo.s   .both
        cmp.b   #'z',d3
        bhi.s   .both
        sub.b   #32,d3
.both:  cmp.b   d3,d2
        blo.s   .less
        bhi.s   .more
        tst.b   d2
        bne.s   .text
.same:  moveq   #0,d0
        bra.s   .done
.less:  moveq   #-1,d0
        bra.s   .done
.more:  moveq   #1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        rts

; Table D0's rows put in order by field D1: upwards, or downwards with D2 ≠ 0
db_sort:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d7
        bsr     db_table
        move.l  a0,a4
        and.l   #$FFFF,d1
        move.l  d1,d6
        cmp.w   DT_NF(a4),d6
        bhs     .done
        move.l  d6,d0
        mulu    #DF_SIZE,d0
        move.w  DT_FIELDS+DF_TYPE(a4,d0.l),db_stype
        move.w  d2,db_sdown
        moveq   #0,d5
        move.w  DT_NR(a4),d5
        move.l  d5,d4
        lsr.l   #1,d4                           ; rows this far apart compared, then nearer
.gap:   tst.l   d4
        beq     .done
        move.l  d4,d3
.outer: cmp.l   d5,d3
        bhs.s   .nearer
        move.l  d3,d2
.j:     cmp.l   d4,d2
        blo.s   .next
        move.l  d7,d0
        move.l  d2,d1
        sub.l   d4,d1
        bsr     db_row
        move.l  a0,a2
        move.l  d2,d1
        bsr     db_row
        move.l  a0,a3
        move.l  d6,d0
        mulu    #DB_CELL,d0
        lea     (a2,d0.l),a0
        lea     (a3,d0.l),a1
        moveq   #0,d1
        move.w  db_stype,d1
        bsr     db_cmp
        tst.w   db_sdown
        beq.s   .up
        neg.l   d0
.up:    tst.l   d0
        ble.s   .next
        move.w  #(DB_ROW/4)-1,d0
.swap:  move.l  (a2),d1
        move.l  (a3),(a2)+
        move.l  d1,(a3)+
        dbf     d0,.swap
        sub.l   d4,d2
        bra.s   .j
.next:  addq.l  #1,d3
        bra.s   .outer
.nearer:
        lsr.l   #1,d4
        bra.s   .gap
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The text A0 put at A1 → A1 after it (no 0)
db_app: move.l  a0,-(sp)
.char:  tst.b   (a0)
        beq.s   .done
        move.b  (a0)+,(a1)+
        bra.s   .char
.done:  move.l  (sp)+,a0
        rts

; The line in db_line, ending at A1, written with its line feed
db_flush:
        movem.l d0-d2/a0,-(sp)
        move.b  #10,(a1)+
        lea     db_line,a0
        move.l  a1,d2
        sub.l   a0,d2
        move.l  db_h,d1
        rom     ROM_WRITE
        cmp.l   d2,d0
        beq.s   .done
        move.w  #1,db_err
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The database saved as A0 names it → D0 = 0, −1 if it could not be (Z set if saved)
db_save:
        movem.l d1-d7/a0-a4,-(sp)
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .fail
        move.l  d0,db_h
        clr.w   db_err
        lea     db_line,a1
        lea     db_t_head,a0
        bsr     db_app
        bsr     db_flush
        moveq   #0,d7
.table: cmp.w   db_nt,d7
        bhs     .end
        move.l  d7,d0
        bsr     db_table
        move.l  a0,a4
        lea     db_line,a1
        lea     db_t_table,a0
        bsr     db_app
        move.l  a4,a0
        bsr     db_app
        bsr     db_flush
        moveq   #0,d6
.field: cmp.w   DT_NF(a4),d6
        bhs.s   .rows
        lea     db_line,a1
        lea     db_t_field,a0
        bsr     db_app
        move.l  d6,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a4,d0.l),a3
        lea     db_t_types,a0
        move.w  DF_TYPE(a3),d0
        beq.s   .type
.skip:  tst.b   (a0)+
        bne.s   .skip
        subq.w  #1,d0
        bne.s   .skip
.type:  bsr     db_app
        move.b  #' ',(a1)+
        move.l  a3,a0
        bsr     db_app
        bsr     db_flush
        addq.l  #1,d6
        bra.s   .field
.rows:  moveq   #0,d5
.row:   cmp.w   DT_NR(a4),d5
        bhs.s   .tnext
        lea     db_line,a1
        move.b  #'r',(a1)+
        move.b  #'o',(a1)+
        move.b  #'w',(a1)+
        moveq   #0,d6
.cell:  cmp.w   DT_NF(a4),d6
        bhs.s   .rowend
        move.b  #9,(a1)+
        move.l  d7,d0
        move.l  d5,d1
        move.l  d6,d2
        bsr     db_cell
.char:  move.b  (a0)+,d0
        beq.s   .cnext
        cmp.b   #92,d0                          ; a backslash, a tab, a line feed: \\ \t \n
        bne.s   .tab
        move.b  #92,(a1)+
        bra.s   .put
.tab:   cmp.b   #9,d0
        bne.s   .lf
        move.b  #92,(a1)+
        moveq   #'t',d0
        bra.s   .put
.lf:    cmp.b   #10,d0
        bne.s   .put
        move.b  #92,(a1)+
        moveq   #'n',d0
.put:   move.b  d0,(a1)+
        bra.s   .char
.cnext: addq.l  #1,d6
        bra.s   .cell
.rowend:
        bsr     db_flush
        addq.l  #1,d5
        bra.s   .row
.tnext: addq.l  #1,d7
        bra     .table
.end:   move.l  db_h,d1
        rom     ROM_CLOSE
        tst.l   d0
        bmi.s   .fail
        tst.w   db_err
        bne.s   .fail
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; The next byte of the file → D0, −1 at its end
db_getc:
        movem.l d1-d2/a0,-(sp)
        move.l  db_ioat,d0
        cmp.l   db_ion,d0
        blo.s   .have
        move.l  db_h,d1
        move.l  db_mem,a0
        add.l   #DB_TABLES*(DT_SIZE+DB_AREA),a0
        move.l  #DB_IOBUF,d2
        rom     ROM_READ
        tst.l   d0
        ble.s   .eof
        move.l  d0,db_ion
        moveq   #0,d0
        move.l  d0,db_ioat
.have:  move.l  db_mem,a0
        add.l   #DB_TABLES*(DT_SIZE+DB_AREA),a0
        move.l  d0,d1
        moveq   #0,d0
        move.b  (a0,d1.l),d0
        addq.l  #1,db_ioat
        bra.s   .done
.eof:   moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2/a0
        rts

; The file's next line in db_line → D0 = 0, −1 at its end
db_getline:
        movem.l d1-d2/a1,-(sp)
        lea     db_line,a1
        move.l  #DB_LINE-2,d2
        moveq   #0,d1
.char:  bsr     db_getc
        tst.l   d0
        bmi.s   .eof
        moveq   #1,d1
        cmp.b   #10,d0
        beq.s   .got
        cmp.b   #13,d0
        beq.s   .char
        tst.l   d2
        beq.s   .char
        move.b  d0,(a1)+
        subq.l  #1,d2
        bra.s   .char
.eof:   tst.l   d1
        bne.s   .got
        clr.b   (a1)
        moveq   #-1,d0
        bra.s   .done
.got:   clr.b   (a1)
        moveq   #0,d0
.done:  movem.l (sp)+,d1-d2/a1
        rts

; Whether the text A0 starts with A1 → Z set if it does, A0 after it
db_starts:
        movem.l d0/a1-a2,-(sp)
        move.l  a0,a2
.same:  move.b  (a1)+,d0
        beq.s   .yes
        cmp.b   (a2)+,d0
        beq.s   .same
        movem.l (sp)+,d0/a1-a2
        and.b   #$FB,ccr
        rts
.yes:   move.l  a2,a0
        movem.l (sp)+,d0/a1-a2
        or.b    #4,ccr
        rts

; The file A0 names read: the database it holds → D0 = 0, −1 if it is none (Z set if read; if not,
; the database is as it was, or empty if the file ended early)
db_load:
        movem.l d1-d7/a0-a4,-(sp)
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .fail
        move.l  d0,db_h
        clr.l   db_ion
        clr.l   db_ioat
        bsr     db_getline
        lea     db_line,a0
        lea     db_t_magic,a1
        bsr     db_starts
        bne     .bad
        clr.w   db_nt
        moveq   #-1,d7                          ; no table yet
.line:  bsr     db_getline
        tst.l   d0
        bmi     .end
        lea     db_line,a0
        lea     db_t_table,a1
        bsr     db_starts
        bne.s   .nottable
        bsr     db_addtable
        move.l  d0,d7
        bra.s   .line
.nottable:
        tst.l   d7
        bmi.s   .line
        lea     db_line,a0
        lea     db_t_field,a1
        bsr     db_starts
        bne.s   .notfield
        moveq   #DBT_TEXT,d1
        cmp.b   #'n',(a0)
        bne.s   .t1
        moveq   #DBT_NUMBER,d1
.t1:    cmp.b   #'y',(a0)
        bne.s   .t2
        moveq   #DBT_YES,d1
.t2:    move.b  (a0)+,d0                        ; its name after the type
        beq.s   .line
        cmp.b   #' ',d0
        bne.s   .t2
        move.l  d7,d0
        bsr     db_addfield
        bra.s   .line
.notfield:
        lea     db_line,a2
        cmp.b   #'r',(a2)+
        bne.s   .line
        cmp.b   #'o',(a2)+
        bne.s   .line
        cmp.b   #'w',(a2)+
        bne.s   .line
        move.l  d7,d0
        bsr     db_table
        move.l  a0,a4
        bsr     db_addrow
        tst.l   d0
        bmi     .line
        move.l  d0,d5
        moveq   #0,d6
.cell:  cmp.b   #9,(a2)
        bne     .line
        addq.l  #1,a2
        cmp.w   DT_NF(a4),d6
        bhs     .line
        move.l  d7,d0
        move.l  d5,d1
        move.l  d6,d2
        bsr     db_cell
        move.l  a0,a1
        move.l  a0,a3
        moveq   #DB_CELL-1,d3
.char:  move.b  (a2),d0
        beq.s   .cend
        cmp.b   #9,d0
        beq.s   .cend
        addq.l  #1,a2
        cmp.b   #92,d0
        bne.s   .store
        move.b  (a2),d0
        beq.s   .cend
        addq.l  #1,a2
        cmp.b   #'t',d0
        bne.s   .n
        moveq   #9,d0
        bra.s   .store
.n:     cmp.b   #'n',d0
        bne.s   .store
        moveq   #10,d0
.store: tst.l   d3
        ble.s   .over
        move.b  d0,(a1)+
        subq.l  #1,d3
        bra.s   .char
.over:  moveq   #-1,d3                          ; (too long: cut)
        bra.s   .char
.cend:  tst.l   d3
        bpl.s   .whole
.back:  cmp.l   a3,a1                           ; (cut: no part of a letter left at its end)
        bls.s   .whole
        tst.b   -1(a1)
        bpl.s   .whole
        subq.l  #1,a1
        bra.s   .back
.whole: clr.b   (a1)
        addq.l  #1,d6
        bra     .cell
.end:   move.l  db_h,d1
        rom     ROM_CLOSE
        moveq   #0,d0
        bra.s   .done
.bad:   move.l  db_h,d1
        rom     ROM_CLOSE
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; ── Questions ────────────────────────────────────────────────────────────────

DQ_CONDS        equ     6
DQC_FIELD       equ     0                       ; a condition: its field
DQC_OP          equ     2                       ;   0 =, 1 <>, 2 <, 3 >, 4 <=, 5 >=, 6 like
DQC_OR          equ     4                       ;   1: or with those before it (else and)
DQC_VALUE       equ     6
DQC_SIZE        equ     (6+DB_CELL)

; The question A0 asked: its answer the table Result → D0 that table, −1 and A0 = what is wrong
db_query:
        movem.l d1-d7/a1-a4,-(sp)
        move.l  a0,dq_p
        bsr     dq_token
        lea     dq_k_select,a1
        bsr     dq_word
        bne     .esyntax
        clr.w   dq_nsel
        clr.w   dq_star
        bsr     dq_token
        cmp.w   #3,dq_kind
        bne.s   .names
        cmp.b   #'*',dq_tok
        bne     .esyntax
        move.w  #1,dq_star
        bsr     dq_token
        bra.s   .from
.names: bsr     dq_isname
        bne     .esyntax
        cmp.w   #DB_FIELDS,dq_nsel
        bhs     .esyntax
        moveq   #0,d0
        move.w  dq_nsel,d0
        mulu    #DB_NAME,d0
        lea     dq_selnames,a1
        add.l   d0,a1
        lea     dq_tok,a0
        moveq   #DB_NAME,d0
        bsr     db_put
        addq.w  #1,dq_nsel
        bsr     dq_token
        cmp.w   #3,dq_kind
        bne.s   .from
        cmp.b   #',',dq_tok
        bne     .esyntax
        bsr     dq_token
        bra.s   .names
.from:  lea     dq_k_from,a1
        bsr     dq_word
        bne     .esyntax
        bsr     dq_token
        bsr     dq_isname
        bne     .esyntax
        lea     dq_tok,a0
        bsr     dq_findtable
        tst.l   d0
        bmi     .etable
        move.w  d0,dq_src
        bsr     db_table
        move.l  a0,a4
        lea     dq_k_result,a1                  ; (not from its own answer)
        bsr     dq_same
        tst.l   d0
        beq     .eresult
        tst.w   dq_star
        beq.s   .resolve
        moveq   #0,d7                           ; *: all its fields
        lea     dq_sel,a1
.all:   cmp.w   DT_NF(a4),d7
        bhs.s   .alled
        move.w  d7,(a1)+
        addq.l  #1,d7
        bra.s   .all
.alled: move.w  d7,dq_nsel
        bra.s   .where
.resolve:
        moveq   #0,d7
.sel:   cmp.w   dq_nsel,d7
        bhs.s   .where
        move.l  d7,d0
        mulu    #DB_NAME,d0
        lea     dq_selnames,a0
        add.l   d0,a0
        bsr     dq_findfield
        bmi     .efield
        lea     dq_sel,a1
        move.w  d0,(a1,d7.l*2)
        addq.l  #1,d7
        bra.s   .sel
.where: clr.w   dq_nc
        move.w  #-1,dq_order
        clr.w   dq_desc
        bsr     dq_token
        lea     dq_k_where,a1
        bsr     dq_word
        bne     .order
        moveq   #0,d6
.cond:  cmp.w   #DQ_CONDS,dq_nc
        bhs     .esyntax
        bsr     dq_token
        bsr     dq_isname
        bne     .esyntax
        lea     dq_tok,a0
        bsr     dq_findfield
        bmi     .efield
        moveq   #0,d1
        move.w  dq_nc,d1
        mulu    #DQC_SIZE,d1
        lea     dq_conds,a3
        add.l   d1,a3
        move.w  d0,DQC_FIELD(a3)
        move.w  d6,DQC_OR(a3)
        bsr     dq_token
        bsr     dq_op
        bmi     .esyntax
        move.w  d0,DQC_OP(a3)
        bsr     dq_token
        bsr     dq_isname
        bne     .esyntax
        lea     dq_tok,a0
        lea     DQC_VALUE(a3),a1
        moveq   #DB_CELL,d0
        bsr     db_put
        addq.w  #1,dq_nc
        bsr     dq_token
        moveq   #0,d6
        lea     dq_k_and,a1
        bsr     dq_word
        beq     .cond
        moveq   #1,d6
        lea     dq_k_or,a1
        bsr     dq_word
        beq     .cond
.order: tst.w   dq_kind
        beq.s   .run
        lea     dq_k_order,a1
        bsr     dq_word
        bne     .esyntax
        bsr     dq_token
        lea     dq_k_by,a1
        bsr     dq_word
        bne     .esyntax
        bsr     dq_token
        bsr     dq_isname
        bne     .esyntax
        lea     dq_tok,a0
        bsr     dq_findfield
        bmi     .efield
        move.w  d0,dq_order
        bsr     dq_token
        lea     dq_k_desc,a1
        bsr     dq_word
        bne.s   .asc
        move.w  #1,dq_desc
        bsr     dq_token
        bra.s   .endq
.asc:   lea     dq_k_asc,a1
        bsr     dq_word
        bne.s   .endq
        bsr     dq_token
.endq:  tst.w   dq_kind
        bne     .esyntax

        ; asked rightly: the field it is ordered by a column of the answer (taken away after, if it
        ; was not asked for)
.run:   move.w  #-1,dq_ocol
        clr.w   dq_oextra
        move.w  dq_order,d0
        bmi.s   .old
        moveq   #0,d7
        lea     dq_sel,a1
.ofind: cmp.w   dq_nsel,d7
        bhs.s   .oadd
        cmp.w   (a1,d7.l*2),d0
        beq.s   .ohave
        addq.l  #1,d7
        bra.s   .ofind
.oadd:  cmp.w   #DB_FIELDS,d7
        bhs.s   .old
        move.w  d0,(a1,d7.l*2)
        addq.w  #1,dq_nsel
        move.w  #1,dq_oextra
.ohave: move.w  d7,dq_ocol
.old:   lea     dq_k_result,a0                  ; the answer before it away
        bsr     dq_findtable
        tst.l   d0
        bmi.s   .make
        cmp.w   dq_src,d0
        bhs.s   .del
        subq.w  #1,dq_src
.del:   bsr     db_deltable
.make:  lea     dq_k_result,a0
        bsr     db_addtable
        tst.l   d0
        bmi     .efull
        move.w  d0,dq_res
        moveq   #0,d0
        move.w  dq_src,d0
        bsr     db_table
        move.l  a0,a4
        moveq   #0,d7
.field: cmp.w   dq_nsel,d7
        bhs.s   .rows
        lea     dq_sel,a0
        moveq   #0,d0
        move.w  (a0,d7.l*2),d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a4,d0.l),a0
        moveq   #0,d1
        move.w  DF_TYPE(a0),d1
        moveq   #0,d0
        move.w  dq_res,d0
        bsr     db_addfield
        addq.l  #1,d7
        bra.s   .field
.rows:  moveq   #0,d6
.row:   cmp.w   DT_NR(a4),d6
        bhs.s   .sort
        bsr     dq_match
        bne.s   .rnext
        moveq   #0,d0
        move.w  dq_res,d0
        bsr     db_addrow
        tst.l   d0
        bmi.s   .sort
        move.l  d0,d5
        moveq   #0,d7
.cell:  cmp.w   dq_nsel,d7
        bhs.s   .rnext
        lea     dq_sel,a0
        moveq   #0,d2
        move.w  (a0,d7.l*2),d2
        moveq   #0,d0
        move.w  dq_src,d0
        move.l  d6,d1
        bsr     db_cell
        move.l  a0,a2
        moveq   #0,d0
        move.w  dq_res,d0
        move.l  d5,d1
        move.l  d7,d2
        bsr     db_cell
        move.l  a0,a1
        move.l  a2,a0
        moveq   #DB_CELL,d0
        bsr     db_put
        addq.l  #1,d7
        bra.s   .cell
.rnext: addq.l  #1,d6
        bra.s   .row
.sort:  tst.w   dq_ocol
        bmi.s   .ok
        moveq   #0,d0
        move.w  dq_res,d0
        moveq   #0,d1
        move.w  dq_ocol,d1
        moveq   #0,d2
        move.w  dq_desc,d2
        bsr     db_sort
        tst.w   dq_oextra
        beq.s   .ok
        bsr     db_delfield
.ok:    moveq   #0,d0
        move.w  dq_res,d0
        bra.s   .done
.esyntax:
        lea     dq_e_syntax,a0
        bra.s   .err
.etable:
        lea     dq_e_table,a0
        bra.s   .err
.efield:
        lea     dq_e_field,a0
        bra.s   .err
.eresult:
        lea     dq_e_result,a0
        bra.s   .err
.efull: lea     dq_e_full,a0
.err:   moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a1-a4
        tst.l   d0
        rts

; Whether row D6 of the table asked of (A4) is one wanted → Z set if it is
dq_match:
        movem.l d0-d5/a0-a3,-(sp)
        moveq   #1,d5
        moveq   #0,d4
        lea     dq_conds,a3
.cond:  cmp.w   dq_nc,d4
        bhs     .end
        moveq   #0,d2
        move.w  DQC_FIELD(a3),d2
        moveq   #0,d0
        move.w  dq_src,d0
        move.l  d6,d1
        bsr     db_cell
        lea     DQC_VALUE(a3),a1
        move.l  d2,d0
        mulu    #DF_SIZE,d0
        moveq   #0,d1
        move.w  DT_FIELDS+DF_TYPE(a4,d0.l),d1
        cmp.w   #DBT_YES,d1
        bne.s   .cmp
        moveq   #0,d2                           ; a box: ticked, and is yes asked for?
        tst.b   (a0)
        beq.s   .cell
        moveq   #1,d2
.cell:  moveq   #0,d1
        move.b  (a1),d0
        bsr     dq_up
        cmp.b   #'Y',d0
        beq.s   .yes
        cmp.b   #'T',d0
        beq.s   .yes
        cmp.b   #'J',d0
        beq.s   .yes
        cmp.b   #'1',d0
        bne.s   .value
.yes:   moveq   #1,d1
.value: moveq   #0,d0
        cmp.l   d1,d2
        beq.s   .op
        moveq   #1,d0
        bra.s   .op
.cmp:   cmp.w   #6,DQC_OP(a3)
        bne.s   .order
        bsr     dq_contains
        beq.s   .true
        bra.s   .false
.order: bsr     db_cmp
.op:    move.w  DQC_OP(a3),d1
        bne.s   .o1
        tst.l   d0
        beq.s   .true
        bra.s   .false
.o1:    cmp.w   #1,d1
        bne.s   .o2
        tst.l   d0
        bne.s   .true
        bra.s   .false
.o2:    cmp.w   #2,d1
        bne.s   .o3
        tst.l   d0
        bmi.s   .true
        bra.s   .false
.o3:    cmp.w   #3,d1
        bne.s   .o4
        tst.l   d0
        bgt.s   .true
        bra.s   .false
.o4:    cmp.w   #4,d1
        bne.s   .o5
        tst.l   d0
        ble.s   .true
        bra.s   .false
.o5:    tst.l   d0
        bge.s   .true
.false: moveq   #0,d3
        bra.s   .have
.true:  moveq   #1,d3
.have:  tst.w   DQC_OR(a3)
        bne.s   .or
        and.l   d3,d5
        bra.s   .next
.or:    or.l    d3,d5
.next:  lea     DQC_SIZE(a3),a3
        addq.l  #1,d4
        bra     .cond
.end:   subq.l  #1,d5
        movem.l (sp)+,d0-d5/a0-a3
        rts

; Whether the text A0 has the text A1 in it, capitals and small letters alike → Z set if it has
dq_contains:
        movem.l d0-d1/a0-a3,-(sp)
.at:    move.l  a0,a2
        move.l  a1,a3
.char:  move.b  (a3)+,d0
        beq.s   .yes
        bsr     dq_up
        move.b  d0,d1
        move.b  (a2)+,d0
        beq.s   .no
        bsr     dq_up
        cmp.b   d0,d1
        beq.s   .char
        addq.l  #1,a0
        bra.s   .at
.yes:   moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  tst.l   d0
        movem.l (sp)+,d0-d1/a0-a3
        rts

; The letter D0 a capital
dq_up:  cmp.b   #'a',d0
        blo.s   .done
        cmp.b   #'z',d0
        bhi.s   .done
        sub.b   #32,d0
.done:  rts

; The texts A0 and A1 → D0 = 0 if they are the same, capitals and small letters alike
dq_same:
        movem.l d1/a0-a1,-(sp)
.char:  move.b  (a0)+,d0
        bsr     dq_up
        move.b  d0,d1
        move.b  (a1)+,d0
        bsr     dq_up
        cmp.b   d0,d1
        bne.s   .no
        tst.b   d0
        bne.s   .char
        moveq   #0,d0
        bra.s   .done
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d1/a0-a1
        rts

; Whether the question's word is A1 → Z set if it is
dq_word:
        movem.l d0/a0,-(sp)
        moveq   #1,d0
        cmp.w   #1,dq_kind
        bne.s   .done
        lea     dq_tok,a0
        bsr     dq_same
.done:  tst.l   d0
        movem.l (sp)+,d0/a0
        rts

; Whether the question's word is a name or a value → Z set if it is
dq_isname:
        cmp.w   #1,dq_kind
        beq.s   .done
        cmp.w   #2,dq_kind
.done:  rts

; The table named A0, capitals and small letters alike → D0, −1 none
dq_findtable:
        movem.l d1/a0-a1,-(sp)
        move.l  a0,a1
        moveq   #0,d1
.table: cmp.w   db_nt,d1
        bhs.s   .none
        move.l  d1,d0
        bsr     db_table
        bsr     dq_same
        tst.l   d0
        beq.s   .found
        addq.l  #1,d1
        bra.s   .table
.found: move.l  d1,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a1
        rts

; The field named A0 of the table A4 → D0, −1 none (N set)
dq_findfield:
        movem.l d1/a0-a1,-(sp)
        move.l  a0,a1
        moveq   #0,d1
.field: cmp.w   DT_NF(a4),d1
        bhs.s   .none
        move.l  d1,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a4,d0.l),a0
        bsr     dq_same
        tst.l   d0
        beq.s   .found
        addq.l  #1,d1
        bra.s   .field
.found: move.l  d1,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The question's word as a comparison → D0 (DQC_OP), −1 if it is none (N set)
dq_op:  movem.l d1/a0-a1,-(sp)
        lea     dq_ops,a1
.op:    tst.b   (a1)
        beq.s   .none
        lea     dq_tok,a0
        bsr     dq_same
        move.l  d0,d1
.skip:  tst.b   (a1)+
        bne.s   .skip
        moveq   #0,d0
        move.b  (a1)+,d0
        tst.l   d1
        bne.s   .op
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The question's next word in dq_tok: dq_kind 0 its end, 1 a word, 2 in quotes, 3 a sign
dq_token:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  dq_p,a0
        lea     dq_tok,a1
        moveq   #DB_CELL-2,d2
.space: cmp.b   #' ',(a0)
        bne.s   .start
        addq.l  #1,a0
        bra.s   .space
.start: clr.w   dq_kind
        move.b  (a0),d0
        beq     .done
        move.b  d0,d1
        cmp.b   #'"',d0
        beq.s   .quote
        cmp.b   #39,d0
        beq.s   .quote
        cmp.b   #'[',d0
        bne.s   .sign
        moveq   #']',d1
.quote: move.w  #2,dq_kind
        addq.l  #1,a0
.qchar: move.b  (a0),d0
        beq     .done
        addq.l  #1,a0
        cmp.b   d1,d0
        beq     .done
        tst.l   d2
        beq.s   .qchar
        move.b  d0,(a1)+
        subq.l  #1,d2
        bra.s   .qchar
.sign:  move.w  #3,dq_kind
        cmp.b   #',',d0
        beq.s   .one
        cmp.b   #'*',d0
        bne.s   .signs
.one:   move.b  d0,(a1)+
        addq.l  #1,a0
        bra.s   .done
.signs: bsr     .issign
        bne.s   .word
        move.b  d0,(a1)+
        addq.l  #1,a0
        move.b  (a0),d0
        bra.s   .signs
.word:  cmp.l   #dq_tok,a1
        bne.s   .done                           ; (signs read)
        move.w  #1,dq_kind
.wchar: move.b  (a0),d0
        beq.s   .done
        cmp.b   #' ',d0
        beq.s   .done
        cmp.b   #',',d0
        beq.s   .done
        bsr     .issign
        beq.s   .done
        addq.l  #1,a0
        tst.l   d2
        beq.s   .wchar
        move.b  d0,(a1)+
        subq.l  #1,d2
        bra.s   .wchar
.done:  clr.b   (a1)
        move.l  a0,dq_p
        movem.l (sp)+,d0-d2/a0-a1
        rts
.issign:
        cmp.b   #'<',d0
        beq.s   .is
        cmp.b   #'>',d0
        beq.s   .is
        cmp.b   #'=',d0
        beq.s   .is
        cmp.b   #'!',d0
.is:    rts

dq_k_select:    dc.b    "select",0
dq_k_from:      dc.b    "from",0
dq_k_where:     dc.b    "where",0
dq_k_and:       dc.b    "and",0
dq_k_or:        dc.b    "or",0
dq_k_order:     dc.b    "order",0
dq_k_by:        dc.b    "by",0
dq_k_desc:      dc.b    "desc",0
dq_k_asc:       dc.b    "asc",0
dq_k_result:    dc.b    "Result",0
dq_ops:         dc.b    "=",0,0,"<>",0,1,"!=",0,1,"<",0,2,">",0,3,"<=",0,4,">=",0,5,"like",0,6,0
dq_e_syntax:    dc.b    "Asked as: select Name, Born from People where Born > 1960 order by Name",0
dq_e_table:     dc.b    "There is no table of that name",0
dq_e_field:     dc.b    "The table has no field of that name",0
dq_e_result:    dc.b    "Result is the answer's own table: rename it to ask of it",0
dq_e_full:      dc.b    "There is no room for the answer: delete a table",0

db_t_magic:     dc.b    "NovaOS Base",0
db_t_head:      dc.b    "NovaOS Base 1",0
db_t_table:     dc.b    "table ",0
db_t_field:     dc.b    "field ",0
db_t_types:     dc.b    "text",0,"number",0,"yes",0
                even

        bss

db_mem:         ds.l    1
db_h:           ds.l    1
db_ion:         ds.l    1
db_ioat:        ds.l    1
db_nt:          ds.w    1                       ; the tables
db_err:         ds.w    1
db_stype:       ds.w    1
db_sdown:       ds.w    1
db_line:        ds.b    DB_LINE
dq_p:           ds.l    1                       ; a question: where it is read, its word
dq_kind:        ds.w    1
dq_nsel:        ds.w    1                       ; the fields wanted
dq_star:        ds.w    1
dq_src:         ds.w    1                       ; the table asked of, the answer's
dq_res:         ds.w    1
dq_nc:          ds.w    1                       ; its conditions
dq_order:       ds.w    1
dq_desc:        ds.w    1
dq_ocol:        ds.w    1
dq_oextra:      ds.w    1
dq_sel:         ds.w    DB_FIELDS+1
dq_tok:         ds.b    DB_CELL
dq_selnames:    ds.b    DB_FIELDS*DB_NAME
dq_conds:       ds.b    DQ_CONDS*DQC_SIZE
                even

        text
