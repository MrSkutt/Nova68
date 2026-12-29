; Folio: page layout, an app (see the manual's Apps), the fifth of NovaOS's office, in the spirit of
; the desktop publishing of the Atari ST: a page (A4 at first: Page Setup gives it another paper, lying
; or upright, and how fine it is printed), and on it frames of text and of pictures, put
; where they are wanted and as large, the text in outline fonts (system/fonts/*.n68o) at any size
; with smooth edges, the pictures vector graphics (Calamus's .cvg) drawn at any size, or pixels (a
; PNG, an .n68i, the Atari ST's and the Amiga's). Made for 1280 × 720: at 640 × 360 it is close.
;
; Its tools, in the bar at the top: Pointer (a frame chosen with a click, moved by dragging it, made
; larger or smaller by a corner; Delete or Backspace takes it away, the arrows move it a millimetre,
; with Shift a centimetre), Text, Picture, Box and Line (a press on the page makes a frame, dragging
; makes it as large). A double-click in a text frame (or Return) types in it: the arrows, Home and End move the
; cursor (with Cmd: Left and Right to its line's ends, Home and End or Up and Down to its text's), Esc leaves it, Tab goes on to the next tab stop (the text's own: while typing, a press on the
; top ruler over its frame sets one, dragged along it moves it, dragged down off it takes it away, a
; double-click makes it the next kind: text begins at it, is centred on it, ends at it, has its decimal
; point at it; past them, every centimetre). A double-click in a picture frame places a picture in it. The font (the
; bar's button: a menu of Serif, Sans and those in system/fonts, and Add Calamus Font..., which has
; the host make a Calamus .cfn an outline font there: HOST_FONTREAD; a page keeps the names of up to
; six of its own), its size in points (the bar's field: pressed, the sizes to choose from open under it; typed
; in, Return takes it; Up and Down step it), Bold (Cmd+B) and the paragraphs' place (Left, Centre,
; Right, Justify) are each text frame's own. While typing, letters are chosen (Shift and the arrows, a
; drag, a word by a double-click, all with Cmd+A): Bold and Italic then turn those letters' alone, and
; with none chosen what is typed next; typing takes their place, Cmd+C and Cmd+X copy and cut them. A
; letter's style is a byte beside its text's (STY on: LS_BOLD, LS_ITALIC, each turning the frame's
; own, and LS_UNDER, LS_SUPER, LS_SUB). Underline (Cmd+U) draws a line under the letters chosen, or those typed next,
; or all of the text frame chosen's: the font's own underscore, as many as it takes under each run of
; letters (see Underlined), so it is turned and lies along an arc as they do, and is printed as they
; are. Superscript and Subscript (LS_SUPER, LS_SUB, chosen as Underline is) make letters five eighths
; as large on a baseline of their own, higher or lower (see Raised and lowered); a letter is one or the
; other. Text that does not fit in its frame is marked with a red + at its
; corner. The page is shown whole, or at 100 % (a point a pixel) or 200 %, the wheel scrolling it.
;
; A text frame or a picture's is turned about its middle, what is in it and its ground with it: by the
; round handle off the middle of its top (whole degrees, a quarter's when it is near one, with Shift every
; fifteenth; turner_at, turner_drag) or by the Frame menu (Turn Left and Turn Right, 15 degrees each,
; Quarter Turn to the left, Upright). Its edge is shown as it is turned; it is chosen where it is seen, moved
; by dragging it, out over the page's edge too as long as its middle is on the page (place_at: FR_TX,
; FR_TY), sized by its corners, the one across from it where it is (turned_drag), and typed in upright.
;
; A text frame's lines lie along arcs (the Text menu: Along an Arch, over the top of a circle, and
; Along a Bowl, under it; chosen again, as any other frame), one line if its text fits in it, else as many
; as it takes, one inside the other, up to eight and to the frame's height (arc_more, arc_use), each
; letter standing on its arc where its middle is (FR_CURVE; arc_set, arc_pen). The arc is as wide as
; the frame and rises as far as it is high: the part of a circle through those, and in a frame higher
; than half its width the circle that fits its width, as far round as the frame is high: all the way
; round in a square one. Left, Centre and Right place the line along it (a text set left is centred
; when it is put on one), Justify spreads its letters along all of it; a frame turned turns its arc
; too. Its letters are drawn by the FPU, each turned to the nearest 3 degrees and kept in a list of
; their own (arc_list). It is typed in where it lies: the cursor stands on the arc.
;
; Along a Curve lays its line along a curve of its own (FR_CURVE 3): from the first of its four points
; (FR_PATH) to the last, the two between pulling it. The points of the frame chosen are dragged (path_press,
; path_drag), and follow the frame as it is moved, sized and turned.
;
; Letters have a size and a font of their own (the bar's size and font button with letters chosen
; while typing, or for what is typed next; with a frame chosen and not typed in, the frame's own): a
; letter's style names one of its text's seven looks (LS_LOOK; FR_LOOKS in its first frame: a font's
; family and a size, either the frame's where it is 0), found or made by look_put and free again when
; no letter is in it (looks_tidy). A line is as tall as the largest of its letters (line_tall: LN_ASC,
; LN_AD, LN_H), all on one baseline.
;
; A paragraph is set as one of its text's eight formats (FR_PARS, the first the frame's own): Left,
; Centre, Right and Justify while typing, and the Text menu's Paragraph: its first line and its left
; edge in or out, its lines and its letters closer or further apart, hollow, shadowed. A line feed's
; style names the format of the paragraph after it, FR_PAR0 the first's (see para_do). Insert Soft
; Hyphen marks where a word may be broken (SOFT_HY: a hyphen only at a line's end). Find and Replace
; (Cmd+F) has its fields in the window's foot (find_open).
;
; A rectangle has rounded corners or is an ellipse (FR_SHAPE), lines are dashed or dotted (FR_DASH),
; several frames are chosen (Shift and a click, Cmd+A), put in line (Align), kept together (Group) and
; locked. Two Pages shows a page with the one it lies open with (pair_set).
;
; A text frame has 1–4 columns (Cols in the bar). Link Text To, then a click on another text frame:
; the text goes on in it, frame to frame and page to page; the letters are the text's (its first
; frame's), and Unlink ends it at the frame chosen. Up to 99 pages: New Page, Delete Page, PageUp and
; PageDown or the foot's < and >. On Every Page puts the frame chosen on each (a head, a foot), and
; Insert Page Number puts its page's number in it (Insert Roman Page Number: i, ii, iii …). Rulers in centimetres: dragged from, a guide;
; frames snap to guides. Print (Cmd+P) asks in NovaOS's sheet (ROM_PRINTASK: the printer, which of
; its pages, how many times), then draws each page chosen at 216 dots an inch and strikes it on the
; dot-matrix printer (ESC * 3, three passes a band), greys as more or fewer dots (Page Setup's 72: ESC
; * 5, a pass a band); on a laser printer (HOST_PRNPAPER answers PRN_LASER) at 300 dots an inch (or
; 150, or 75), its own ESC * 30 bands of 8 rows, dot for dot. A page that lies says so to the printer
; (ESC ~ 1) and is printed sideways; one larger than the printer's 8 × 10 inches is made to fit.
;
; Ink and Fill: 15 colours for the text, a picture, the lines and a frame's ground; lines 0.5–4
; points wide. Text Flows Around keeps text 2 mm clear of the picture or rectangle chosen.
; Undo and redo (Cmd+Z, Shift+Cmd+Z) as far back as 6 MB of the document's states go; Cut, Copy
; and Paste (Cmd+X, C, V) a frame, and paste text while typing.
;
; Place Text puts a text in the chosen text frame (or a new one): a .txt, a Write .n68w (its bold and italic with it),
; a 1st Word .doc of the Atari ST's (wp_text), or the texts of a Calamus document (.cdk: read from its Atari characters). Open takes a Calamus document whole (the host reads it
; as a page, HOST_DOCREAD: its pages, frames, texts, lines, rectangles and vector pictures), as a new page. Place
; Picture puts a picture in the chosen picture frame (or a new one): a .cvg, an .ol of Outline Art's (ol_cvg: made a .cvg), or pixels (a PNG, an
; .n68i, or by HOST_PICREAD one of the Atari ST's and the Amiga's), kept in NovaOS's colours and saved
; after the page's frames (see Pictures of pixels); Place Symbol the same, from the
; symbols in system/symbols (made by tools/assets/system/make_symbols.py), as do a picture or a text dropped on
; the window. Cmd+S saves, Shift+Cmd+S saves as, Cmd+O opens: a .folio keeps the frames with their
; texts (and after one, if FR_STYLED, its letters' styles) and pictures (version 8: a frame's record
; is 144 bytes, with its curve's points; version 7: 128, with its paragraphs' formats; version 6: 96, with a rectangle's shape, its lines' dashes, its lock and its group; version 5: 80, with
; its letters' own sizes and fonts; version 3: 64, with its angle and its text's tab stops; before it,
; its first 32).
;
; Its menus in the bar are four: Folio (the file, and what is placed), Text, Page and Frame; NovaOS's
; Edit gives Undo, Cut, Copy, Paste and Select All as their keys.
;
; Build:  rmac -p -m68040 -i../../../sdk -o folio.app folio.s

        include "nova68.i"

W               equ     1180                    ; its contents' size, at first
H               equ     620
PATH            equ     192

; a frame (FR_SIZE bytes)
FR_KIND         equ     0                       ; B 0 none, 1 text, 2 picture
FR_FONT         equ     1                       ; B 0 serif, 1 sans, 2 on one of the page's own (fam_names)
FR_BOLD         equ     2                       ; B 1 bold
FR_ALIGN        equ     3                       ; B 0 left, 1 centre, 2 right, 3 justified
FR_X            equ     4                       ; W its place and size, in tenths of a millimetre
FR_Y            equ     6
FR_W            equ     8
FR_H            equ     10
FR_PT           equ     12                      ; W its letters' size, in points
FR_LEN          equ     14                      ; W its text's bytes (UTF-8)
FR_PLEN         equ     16                      ; L its picture's bytes
FR_OVER         equ     20                      ; B its text does not all fit
FR_PAGE         equ     21                      ; B its page (0 the first; EVERY: on every page)
FR_NEXT         equ     22                      ; B the frame its text goes on in: its slot + 1 (0 none)
FR_COLS         equ     23                      ; B its columns (1–4)
FR_FILL         equ     24                      ; B its ground: 0 none, else its colour + 1
FR_INK          equ     25                      ; B its letters' (a text's: its first frame's) or lines' colour
FR_LW           equ     26                      ; B its lines' width, in quarter points (0: none)
FR_FLIP         equ     27                      ; B a line: 1 from its bottom left to its top right
FR_WRAP         equ     28                      ; B a picture or rectangle: 1 text flows around it
FR_ITALIC       equ     29                      ; B 1 italic (its letters slanted)
FR_STYLED       equ     30                      ; B in a file: 1, a byte for each of its text's follows it
FR_CURVE        equ     31                      ; B a text frame's line along an arc: 1 an arch (over the top), 2 a bowl (under),
                                                ;   or 3 a curve of its own (FR_PATH)
FR_ANGLE        equ     32                      ; W a text frame turned about its middle: tenths of a degree anticlockwise (0–3599)
FR_TABN         equ     34                      ; B its text's (its first frame's) tab stops: how many
FR_TABS         equ     36                      ; MAX_TABS W: each from its column's left (tenths of a mm), the lowest first
FR_TX           equ     60                      ; W turned, its middle is then moved this far (tenths of a mm, signed):
FR_TY           equ     62                      ;   a frame read from a document where it lay off the page
FR_LOOKS        equ     64                      ; NLOOKS × 2 B: sizes and fonts of its text's (its first frame's) letters' own
                                                ;   (a letter's style, LS_LOOK: which of them): the font's family + 1
                                                ;   (0: the frame's), its points (0: the frame's)
FR_SHAPE        equ     80                      ; B a rectangle's shape: 0 as it is, 1 rounded corners, 2 an ellipse
FR_DASH         equ     81                      ; B its lines (a rectangle's, a line's): 0 whole, 1 dashed, 2 dotted
FR_LOCK         equ     82                      ; B 1: kept where it is (not moved, sized, turned or taken away)
FR_GROUP        equ     83                      ; B the group it is of (0: none): moved as one
FR_PARS         equ     84                      ; NPARS × PF_SIZE B: its text's (its first frame's) paragraphs' formats: its own
                                                ;   (every paragraph's that names no other), then seven more
FR_PAR0         equ     124                     ; B its text's first paragraph's format (0–7)
FR_PATH         equ     128                     ; 4 × 2 W: the curve's four points, across and down, signed: PATH_ONE the
                                                ;   frame's width and height
FR_SIZE         equ     144
FR_SIZE7        equ     128                     ; (in a file before version 8: no curve of its own)
PATH_ONE        equ     16384
CV_N            equ     64                      ; the curve in so many pieces (cv_tab: CV_N + 1 of CV_SIZE bytes)
CV_X            equ     0                       ; D where it is (tenths of a mm)
CV_Y            equ     8
CV_S            equ     16                      ; D how long it is up to there
CV_SIZE         equ     24
NPARS           equ     8
PF_FLAGS        equ     0                       ; B bits 0–1 how its lines are set (the frame's own: FR_ALIGN), and
PF_HOLLOW       equ     4                       ;   its letters hollow,
PF_SHADOW       equ     8                       ;   shadowed,
PF_USED         equ     $80                     ;   and whether a paragraph names it
PF_B_HOLLOW     equ     2
PF_B_SHADOW     equ     3
PF_B_USED       equ     7
PF_FIRST        equ     1                       ; B its first line in from its left edge, in half millimetres (signed)
PF_LEFT         equ     2                       ; B its left edge in from its column's, in half millimetres
PF_LEAD         equ     3                       ; B its lines apart: percent more than its letters' own (signed)
PF_TRACK        equ     4                       ; B its letters apart: hundredths of an em more (signed)
PF_SIZE         equ     5
COL_SHADOW      equ     2                       ; a shadow's colour, and white
COL_WHITE       equ     4
M_PARA          equ     115                     ; the Paragraph menu's (para_how)
PARA_ITEMS      equ     11
FR_SIZE2        equ     32                      ; (in a file before version 3: no more of it)
FR_SIZE4        equ     64                      ; (… before version 5: no sizes and fonts of letters' own)
FR_SIZE5        equ     80                      ; (… before version 6: no shape, no dashes, no lock, no group)
FR_SIZE6        equ     96                      ; (… before version 7: no formats of paragraphs)
ROUND_R         equ     40                      ; rounded corners: their radius (4 mm; half its shorter side at most)
DASH_MIN        equ     5                       ; dashes: no finer than lines half a millimetre wide
NLOOKS          equ     7
MAX_TABS        equ     12
TAB_AT          equ     $3FFF                   ; a tab stop's word: where it is, and in its two highest bits its kind (0 text
                                                ;   starts at it, 1 is centred on it, 2 ends at it, 3 has its decimal point at it)
SOFT_HY         equ     $AD                     ; a soft hyphen: where a word may be broken
M_SOFTHY        equ     126
M_FIND          equ     127
M_SPREAD        equ     128
FB_ROOM         equ     64                      ; the find bar: a field's bytes, its 0 too
FB_Y            equ     2                       ; its fields and buttons: below the foot's top
FB_H            equ     14
FB_FL           equ     8                       ; "Find", its field
FB_X1           equ     34
FB_W            equ     110
FB_RL           equ     150                     ; "Replace", its field
FB_X2           equ     196
FB_NX           equ     312                     ; Next, Replace, All
FB_NW           equ     40
FB_RX           equ     356
FB_RW           equ     52
FB_AX           equ     412
FB_AW           equ     30
FB_MSG          equ     450                     ; a message after them
TAB_EVERY       equ     100                     ; past the last of them a tab goes to the next whole centimetre
TAB_NEAR        equ     15                      ; a press on the ruler takes the stop 1.5 mm from it or nearer
TAB_OFF         equ     24                      ; a stop dragged so far down off the ruler (pixels) is taken away
K_TEXT          equ     1
K_PICTURE       equ     2
K_BOX           equ     3                       ; a rectangle: its ground and its lines
K_LINE          equ     4                       ; a line from corner to corner
NCOLOURS        equ     15
CHROMA_0        equ     5                       ; the colours among them: from red … (the others black, the greys and white)
CHROMA_N        equ     11                      ; … up to here
SEL_COL         equ     190                     ; the ground of letters chosen: NovaOS's light blue (sel_rgb)
LW_MAX          equ     16                      ; lines 4 points wide at most
UNDO_MAX        equ     6291456                 ; the page as it was, kept to go back to
EVERY           equ     255                     ; (FR_PAGE) a frame on every page
EVERY_L         equ     254                     ; … on the left-hand pages (2, 4, 6 …)
EVERY_R         equ     253                     ; … on the right-hand pages (1, 3, 5 …): the lowest of them

GRP_MAX         equ     6                       ; a Calamus picture's groups within groups, at most
GRP_SIZE        equ     12
MAX_FLATS       equ     2000                    ; a path's level edges, kept for its line
MAX_FRAMES      equ     96
TEXT_MAX        equ     16000                   ; a text's bytes, at most (frames linked share one)
STY             equ     (MAX_FRAMES*TEXT_MAX)   ; from a byte of a text to its style: bit 0 turns its frame's
LS_BOLD         equ     1                       ; bold (bold in a frame that is not, and not in one
LS_ITALIC       equ     2                       ; that is), bit 1 its italic
LS_UNDER        equ     4                       ; bit 2: a line under it (the font's own underscore, drawn along it)
LS_SUPER        equ     8                       ; bit 3: raised, and smaller (a superscript)
LS_SUB          equ     16                      ; bit 4: lowered, and smaller (a subscript)
LS_LOOK         equ     $E0                     ; bits 5–7: a size and a font of its own (1–7: which of FR_LOOKS; 0 the frame's)
LIFT_UP         equ     330                     ; a raised letter's baseline: so far up (thousandths of its frame's em)
LIFT_DOWN       equ     150                     ; … and a lowered one's so far down
PIC_MAX         equ     32768                   ; a picture's
PX_MAXW         equ     2048                    ; a picture of pixels (a PNG, an .n68i, the Atari ST's and the
PX_MAXH         equ     2048                    ; Amiga's): its largest
MAX_PX          equ     64                      ; so many of them at once (those gone back from too)
PXT_PTR         equ     0                       ; L one of them: its pixels (a block of its own; 0 none) …
PXT_W           equ     4                       ; W … its size
PXT_H           equ     6
PXT_SIZE        equ     8
PD_ID           equ     4                       ; W in its frame's picture, "PIXS" first: which of them …
PD_W            equ     18                      ; W … its size (where a Calamus picture has its own)
PD_H            equ     20
PD_SIZE         equ     24
PNG_MAXW        equ     PX_MAXW                 ; (png.s: the largest PNG read, and its room: 8 bits a
PNG_MAXH        equ     PX_MAXH                 ; channel all of it, 16 half of it)
PNG_PIXELS      equ     PX_MAXW*PX_MAXH
PNG_RAW_MAX     equ     ((PX_MAXW*4)+1)*PX_MAXH
SL_W            equ     44                      ; the sizes to choose from, under the bar's field
SL_ROW          equ     14
NSIZES          equ     15
MAX_PAGES       equ     99
MAX_GUIDES      equ     32
NFAM            equ     8                       ; a page's fonts: Serif, Sans and six more of its own
FAM_NAME        equ     24                      ; … one's name (its file's in system/fonts, without .n68o)
FAMS_LEN        equ     ((NFAM-2)*FAM_NAME)     ; (in a file from version 4: after its paper's four bytes)
HEAD4           equ     (4+FAMS_LEN)
FILE_MAX        equ     (16+(2*MAX_GUIDES)+HEAD4+(MAX_FRAMES*(FR_SIZE+(2*TEXT_MAX)+PIC_MAX+4)))
CLIP_MAX        equ     (FR_SIZE+(2*TEXT_MAX)+PIC_MAX) ; a frame copied
FONT_MAX        equ     131072                  ; a font file's bytes, at most
NFONTS          equ     (2*NFAM)                ; a family's upright and its bold: Serif's, Sans's, the page's own
NBUILT          equ     4                       ; … those of Serif and Sans, always there
FL_MAX          equ     20                      ; the fonts the bar's menu lists beside Serif and Sans
POOL_MAX        equ     1048576                 ; the letters drawn, kept to be drawn again
PC_MAX          equ     4194304                 ; the pictures drawn, kept
SLOTS           equ     16                      ; letters kept for so many fonts and sizes at once
AC_MAX          equ     512                     ; letters along arcs kept, each turned its own way (arc_list)
ARC_STEP        equ     30                      ; a letter along an arc is turned to the nearest of these (tenths of a degree)
ARC_MIN         equ     20                      ; an arc's chord, at least (tenths of a mm)
ARC_LINES       equ     8                       ; a text along an arc: in so many lines at most
SLOT_GLYPHS     equ     224                     ; a font's letters, at most
GLYPH_EM_MAX    equ     16000                   ; letters drawn up to 1000 pixels an em (1/16 px)
MAX_EDGES       equ     6000
MAX_CROSS       equ     256
MAX_ACTIVE      equ     1024                    ; edges a sample row may cross at once
MAX_LINES       equ     1500
MAX_COLS        equ     4
GUTTER          equ     50                      ; between a frame's columns: 5 mm
GUIDE_NEAR      equ     20                      ; a frame's edge goes to a guide 2 mm from it
RULER           equ     16                      ; the rulers' width
PB_LINE         equ     3000                    ; a page printed: its pixels at most, 10 inches by 8 (or 8 by
PB_ROWS         equ     3000                    ;   10) of a laser printer's 300 dots an inch (print_size)
PB_MAX          equ     ((3000*2400)+64)        ;   … and all of them
LZ_EDGE         equ     6                       ; a letter's dot is printed where so many of its 16 parts are the letter's
LOW_EDGE        equ     5                       ; … at 75 dots an inch or 72, its thin strokes thinner than a dot
ACC_MAX         equ     2048                    ; a letter or picture: at most so many pixels across
BMP_MAX         equ     2048                    ; … and down
PAGE_W          equ     2100                    ; A4, in tenths of a millimetre (a page's paper: set_page)
PAGE_H          equ     2970
NPAPERS         equ     6                       ; A4, A3, A5, B5, Letter, Legal
SU_W            equ     470                     ; Page Setup's sheet
SU_H            equ     178
SU_LX           equ     16                      ; its labels
SU_SX           equ     118                     ; its choices
SU_PW           equ     56                      ; a paper
SU_OW           equ     84                      ; upright, lying
SU_DW           equ     56                      ; dots an inch
SU_Y1           equ     40                      ; its rows
SU_Y2           equ     70
SU_Y3           equ     100
SNAP            equ     10                      ; frames put on whole millimetres
MIN_SIZE        equ     50                      ; a frame 5 mm at least
PT_MIN          equ     4
PT_MAX          equ     200
PT_DU           equ     231211                  ; a point in tenths of a millimetre (16.16): 0.3528 mm
ZOOM100         equ     18577                   ; a point a pixel: pixels a tenth of a mm (16.16), 72 dpi
TOP_H           equ     34
STATUS_H        equ     18
PAGE_PAD        equ     16                      ; around the page, in pixels
STRIP_W         equ     92                      ; the pages in small at the right (the page whole, more than one)
TH_W            equ     56                      ; one of them, its size
TH_H            equ     79
TH_PER          equ     (TH_H+22)               ; one under the next
HANDLE          equ     6
TURN_AT         equ     18                      ; the handle a frame is turned by: so many pixels from its edge
SYM_CATS        equ     16                      ; Place Symbol's sheet: categories (folders) …
SYM_CN          equ     24                      ; … a name's bytes
SYM_MAXN        equ     30                      ; … symbols in one
SYM_NAMEL       equ     56
SYM_T           equ     56                      ; … each drawn this large
SYM_MEM         equ     SYM_MAXN*SYM_T*SYM_T
SYM_COLS        equ     5
SYM_ROWS        equ     6
SYM_CW          equ     100                     ; a cell
SYM_CH          equ     78
SYM_LX          equ     14                      ; the categories' list
SYM_LW          equ     140
SYM_RH          equ     22
SYM_TOP         equ     40
SYM_GX          equ     SYM_LX+SYM_LW+14        ; the symbols
SYM_W           equ     SYM_GX+(SYM_COLS*SYM_CW)+12
SYM_H           equ     SYM_TOP+(SYM_ROWS*SYM_CH)+44
SYM_BW          equ     100                     ; its buttons
ASK_W           equ     300
ASK_H           equ     92
BTN_W           equ     82
ABTN_H          equ     22

; a font (FN_SIZE bytes)
FN_DATA         equ     0                       ; L its .n68o (0: not there)
FN_COUNT        equ     4                       ; W its letters
FN_ASC          equ     6                       ; W its ascent, descent, line gap (of 1000 an em)
FN_DESC         equ     8
FN_GAP          equ     10
FN_LUT          equ     12                      ; 256 W: the letter of each code point below 256 (−1 none)
FN_SIZE         equ     (12+512)

; a line laid out (LN_SIZE bytes)
LN_START        equ     0                       ; W its first byte
LN_END          equ     2                       ; W after its last (a space or line feed after it not in it)
LN_NEXT         equ     4                       ; W the next line's first
LN_LAST         equ     6                       ; W 1: the last of its paragraph
LN_WIDTH        equ     8                       ; L its width (tenths of a mm, 16.16)
LN_SPACES       equ     12                      ; W its spaces (justified: they grow)
LN_FRAME        equ     14                      ; W the frame it is in
LN_X            equ     16                      ; L its column's left, its top, its column's width
LN_Y            equ     20                      ;   (tenths of a mm, 16.16)
LN_COLW         equ     24
LN_OFF          equ     28                      ; L its start from its column's left (tab stops are counted from there)
LN_ASC          equ     32                      ; L its letters' ascent, the largest of them (16.16): its baseline from its top
LN_AD           equ     36                      ; L … their ascent and descent
LN_H            equ     40                      ; L … and its height, to the next line's top
LN_PAR          equ     44                      ; W its paragraph's format (0–7), + $100 on the paragraph's first line
LN_SIZE         equ     46

; an edge to fill by (E_SIZE bytes), in 16ths of a pixel, its top first
E_Y0            equ     0
E_Y1            equ     4
E_X0            equ     8
E_X1            equ     12
E_DIR           equ     16                      ; W 1 down, −1 up
E_SIZE          equ     20

; letters kept for a font at a size (SL_SIZE bytes)
SL_FONT         equ     0                       ; W the font (−1 free)
SL_SCALE        equ     2                       ; L its em (1/16 px)
SL_ROT          equ     6                       ; W how they are turned (tenths of a degree)
SL_TABLE        equ     8                       ; SLOT_GLYPHS L: each letter's place in the pool + 1
SL_SIZE         equ     (8+(SLOT_GLYPHS*4))

; a letter along an arc that is kept (arc_list; AC_SIZE bytes)
AC_KEY          equ     0                       ; L its font, and how it is turned (tenths of a degree)
AC_EM           equ     4                       ; L its em (1/16 px)
AC_GLYPH        equ     8                       ; W the letter
AC_AT           equ     10                      ; L its place in the pool + 1 (0: not drawn yet)
AC_SIZE         equ     14

; a picture frame's picture drawn, kept (PC_SIZE bytes)
PC_PTR          equ     0                       ; L its pixels (0: not drawn)
PC_W            equ     4                       ; W its size
PC_H            equ     6
PC_SIZE         equ     8

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_GREYDARK      equ     22
C_BLACK         equ     76                      ; (these stay, whatever the look)
C_GUIDE         equ     (76+(3*30)+(4*5)+4)     ; a frame's edge, light blue
C_RED           equ     (76+(5*30)+(1*5)+1)
C_SNOW          equ     255
C_GUIDES        equ     (76+(0*30)+(3*5)+4)     ; the guides, blue

; keys beyond nova68.i's
KEY_HOME        equ     $4A
KEY_END         equ     $4D
KEY_TAB         equ     $2B
KEY_PGUP        equ     $4B
KEY_PGDN        equ     $4E
KEY_P           equ     $13
KEY_I           equ     $0C
KEY_U           equ     $18

; the bar at the top
TOOL_X          equ     8
TOOL_W          equ     50
FONT_X          equ     268
FONT_W          equ     42
SIZE_X          equ     362
SIZE_W          equ     32
BOLD_X          equ     418
BOLD_W          equ     15
ITAL_X          equ     434                     ; Italic, beside Bold
ITAL_W          equ     15
ALIGN_X         equ     450
ALIGN_W         equ     48
COLS_L          equ     654                     ; "Cols", then its segments
COLS_X          equ     682
COLS_W          equ     20
INK_L           equ     774                     ; "Ink", its colour
INK_X           equ     798
FILL_L          equ     828                     ; "Fill", its colour
FILL_X          equ     852
SW_W            equ     20
LW_X            equ     884                     ; the lines' widths
LW_W            equ     26
ZOOM_X          equ     1024
ZOOM_W          equ     50
BAR_Y           equ     7
BAR_H           equ     20

; its menu's items
M_OPEN          equ     1
M_SAVE          equ     2
M_SAVEAS        equ     3
M_PLACEPIC      equ     4
M_PLACETEXT     equ     5
M_DELETE        equ     6
M_FRONT         equ     7
M_BACK          equ     8
M_PRINT         equ     9
M_LINK          equ     10
M_UNLINK        equ     11
M_EVERY         equ     12
M_PAGENUM       equ     13
M_NEWPAGE       equ     14
M_DELPAGE       equ     15
M_SYMBOL        equ     16
M_WRAP          equ     17
M_PAGEROMAN     equ     18
M_BOLD          equ     19
M_ITALIC        equ     20
M_TURNL         equ     21
M_TURNR         equ     22
M_TURNQ         equ     23
M_UPRIGHT       equ     24
M_SETUP         equ     25
M_ADDFONT       equ     26
M_ARCH          equ     27
M_BOWL          equ     28
M_CURVE         equ     32
M_UNDER         equ     29
M_SUPER         equ     30
M_SUB           equ     31
KEY_L           equ     $0F
M_MORE          equ     100                     ; from here on: menu_more's
M_SHAPE         equ     100                     ; a rectangle's shape (+1 rounded corners, +2 an ellipse)
M_DASH          equ     103                     ; a frame's lines (+1 dashed, +2 dotted)
M_ALIGN         equ     106                     ; Align: left, centre, right, top, middle, bottom
M_GROUP         equ     112
M_UNGROUP       equ     113
M_LOCK          equ     114
M_FONT          equ     64                      ; a font of the bar's menu: + its place in it (0 Serif, 1 Sans, those found)
TURN_STEP       equ     150                     ; Turn Left, Turn Right: 15 degrees
WRAP_GAP        equ     20                      ; text flowing around a frame: this far from it (tenths of a mm)
SH_N            equ     64                      ; a picture's shape for text flowing round it: so many rows, so many across
WRAP_MIN        equ     100                     ; and a row no narrower (else the next row)
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2
S_PIC           equ     3
S_TEXT          equ     4
S_FONT          equ     5

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (MAX_FRAMES*((2*TEXT_MAX)+PIC_MAX))+FILE_MAX+(NFONTS*FONT_MAX)+POOL_MAX+PC_MAX+PB_MAX+UNDO_MAX+CLIP_MAX+SYM_MEM
        dc.l    exts
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPF_FILLS|APPK_OFFICE  ; (it fills all its contents itself)

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  move.w  page,show_page                  ; (the page shown: its frames, its number)
        move.w  page,pg_num
        addq.w  #1,pg_num
        jsr     pick_tidy                       ; (the frames chosen: those there are, on this page)
        jsr     ticks                           ; (too far for a branch)
        tst.w   fs_on                           ; the file sheet open: it first (files.s)
        beq.s   app_event
        pea     fs_event                        ; (too far for a branch)
        rts
app_event:
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
; ── Opened, given a file, closed ───────────────────────────────────────────

open:   move.l  d1,d7
        lea     room,a0                         ; its memory shared out
        move.l  a0,texts
        add.l   #(MAX_FRAMES*TEXT_MAX),a0
        add.l   #STY,a0                         ; (their letters' styles after them)
        move.l  a0,pics
        add.l   #(MAX_FRAMES*PIC_MAX),a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,pool
        add.l   #POOL_MAX,a0
        move.l  a0,pc_pool
        add.l   #PC_MAX,a0
        move.l  a0,prbuf
        add.l   #PB_MAX,a0
        move.l  a0,ubuf
        add.l   #UNDO_MAX,a0
        move.l  a0,clipbuf
        add.l   #CLIP_MAX,a0
        move.l  a0,sym_bm
        add.l   #SYM_MEM,a0
        clr.l   u_top
        move.l  #UNDO_MAX,r_bot
        clr.l   clip_len
        lea     fonts,a3                        ; the fonts read, after them
        lea     font_names,a2
        moveq   #NBUILT-1,d6
.font:  clr.l   FN_DATA(a3)
        move.l  a0,a1
        move.l  a0,a4
        move.l  a2,a0
        move.l  #FONT_MAX,d1
        rom     ROM_LOAD
        move.l  a4,a0
        tst.l   d0
        ble.s   .nofont
        cmp.l   #"N68O",(a0)
        bne.s   .nofont
        move.l  a0,FN_DATA(a3)
        bsr     font_ready
.nofont:
        add.l   #FONT_MAX,a0
        lea     FN_SIZE(a3),a3
.name:  tst.b   (a2)+
        bne.s   .name
        dbf     d6,.font
        move.l  a0,fam_mem                      ; (a page's own fonts' room: load_fams)
        moveq   #NFONTS-NBUILT-1,d6
.own:   clr.l   FN_DATA(a3)
        lea     FN_SIZE(a3),a3
        dbf     d6,.own
        lea     fam_have,a1                     ; (none of them read yet)
        moveq   #(FAMS_LEN/4)-1,d6
.forget:
        clr.l   (a1)+
        dbf     d6,.forget
        clr.b   cfn_path
        bsr     flush_glyphs
        bsr     flush_pics
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     empty
        tst.l   d7                              ; with what NovaOS kept: its file again
        beq.s   .new
        tst.b   keep
        beq.s   .new
        jsr     load_doc
        beq.s   .new
        clr.b   keep
        bsr     empty
.new:   tst.l   fonts+FN_DATA
        bne.s   .titled
        move.l  #txt_nofonts,msg
.titled:
        jsr     make_title                      ; (too far for a branch)
        bra     none

; The font A3 (its file read) made ready: its numbers, its letters below 256 found at once
font_ready:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  FN_DATA(a3),a0
        move.w  8(a0),FN_ASC(a3)
        move.w  10(a0),FN_DESC(a3)
        move.w  12(a0),FN_GAP(a3)
        move.w  14(a0),d2
        cmp.w   #SLOT_GLYPHS,d2
        bls.s   .count
        move.w  #SLOT_GLYPHS,d2
.count: move.w  d2,FN_COUNT(a3)
        lea     FN_LUT(a3),a1
        move.w  #255,d0
.clear: move.w  #-1,(a1)+
        dbf     d0,.clear
        lea     16(a0),a0
        moveq   #0,d1
.each:  cmp.w   d2,d1
        bhs.s   .done
        moveq   #0,d0
        move.w  (a0),d0
        cmp.w   #256,d0
        bhs.s   .next
        lea     FN_LUT(a3),a1
        move.w  d1,(a1,d0.w*2)
.next:  addq.l  #8,a0
        addq.w  #1,d1
        bra.s   .each
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; No frames: a new page
empty:  movem.l d0/a0,-(sp)
        lea     frame_tab,a0
        move.w  #((MAX_FRAMES*FR_SIZE)/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        clr.w   nz
        clr.w   page
        move.w  #1,npages
        clr.w   nguides
        clr.w   link_mode
        move.b  #1,def_cols
        clr.b   def_ink
        move.b  #4,def_fill                     ; (new rectangles: light grey, lines 1 point)
        move.b  #4,def_lw
        clr.w   pal_open
        bsr     dirty
        move.w  #-1,sel
        move.w  #-1,editing
        move.w  #-1,anchor
        move.w  #-1,ty_at
        clr.w   cur
        clr.w   tool
        clr.b   def_font
        clr.b   def_bold
        clr.b   def_italic
        clr.b   def_align
        move.w  #12,def_pt
        clr.w   zoom
        clr.l   scroll_x
        clr.l   scroll_y
        clr.w   modified
        clr.w   drag_mode
        clr.w   size_focus
        clr.w   asking
        clr.w   closing
        clr.w   setup_on
        clr.l   msg
        clr.b   paper                           ; A4, upright, printed as fine as the printer has it
        clr.b   landscape
        move.b  #2,dpi
        jsr     set_page                        ; (far)
        lea     fam_names,a0                    ; no fonts of its own
        moveq   #(FAMS_LEN/4)-1,d0
.fams:  clr.l   (a0)+
        dbf     d0,.fams
        bsr     flush_pics
        movem.l (sp)+,d0/a0
        rts

; A file given (D1 its path, D2 = 1 dropped): a picture or a text placed, a page opened
file:   bsr     remember
        move.l  d1,a2
        lea     keep,a0
        move.l  a2,a1
        bsr     same_text
        beq     redraw_only
        move.l  a2,a0
        bsr     kind_of
        tst.w   d0
        beq.s   .page
        move.l  d0,d1
        move.l  a2,a0
        cmp.w   #S_FONT,d1                      ; a Calamus font: one of the page's
        bne.s   .nofont
        jmp     add_font
.nofont:
        cmp.w   #S_TEXT,d1                      ; a Calamus document: opened whole if this page is
        bne.s   .placed                         ; empty, else its text placed
        bsr     cdk_name
        bne.s   .placed
        tst.w   modified
        bne.s   .placed
        tst.w   nz
        beq.s   .page
.placed:
        jmp     place_file                      ; (far)
.page:  tst.w   modified                        ; a page: here, if this one is empty
        bne     beep_none
        tst.w   nz
        bne     beep_none
        move.l  a2,a0
        lea     keep,a1
        bsr     copy
        jsr     load_doc
        beq     redraw
        clr.b   keep
        bsr     empty
        bsr     beep
        move.l  #txt_notread,msg
        bra     redraw

; What the path A0 is → D0 S_PIC (.cvg), S_TEXT (.txt, .cdk, .n68w) or 0
kind_of:
        movem.l d1/a0-a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        moveq   #0,d0
        move.l  a1,d1
        sub.l   a0,d1
        cmp.l   #5,d1
        blo     .done
        cmp.b   #'.',-5(a1)                     ; .n68w, Write's; .n68i and .ilbm, pictures
        bne.s   .three
        move.b  -4(a1),d1
        lsl.l   #8,d1
        move.b  -3(a1),d1
        lsl.l   #8,d1
        move.b  -2(a1),d1
        lsl.l   #8,d1
        move.b  -1(a1),d1
        or.l    #$20202020,d1
        cmp.l   #"n68i",d1
        beq.s   .four
        cmp.l   #"ilbm",d1
        bne.s   .write
.four:  moveq   #S_PIC,d0
        bra     .done
.write:
        moveq   #0,d1
        move.b  -4(a1),d1
        or.b    #$20,d1
        cmp.b   #'n',d1
        bne.s   .three
        cmp.b   #'6',-3(a1)
        bne.s   .three
        cmp.b   #'8',-2(a1)
        bne.s   .three
        move.b  -1(a1),d1
        or.b    #$20,d1
        cmp.b   #'w',d1
        beq.s   .text
.three: cmp.b   #'.',-4(a1)
        bne.s   .done
        moveq   #0,d1
        move.b  -3(a1),d1
        lsl.l   #8,d1
        move.b  -2(a1),d1
        lsl.l   #8,d1
        move.b  -1(a1),d1
        or.l    #$202020,d1                     ; (as small letters)
        lea     pic_exts,a0                     ; a picture's: cvg, png, the Atari ST's, the Amiga's
.pics:  tst.l   (a0)
        beq.s   .txt
        cmp.l   (a0)+,d1
        bne.s   .pics
        moveq   #S_PIC,d0
        bra.s   .done
.txt:   cmp.l   #$63666E,d1                     ; cfn: a Calamus font
        bne.s   .nocfn
        moveq   #S_FONT,d0
        bra.s   .done
.nocfn: cmp.l   #$747874,d1                     ; txt
        beq.s   .text
        cmp.l   #$63646B,d1                     ; cdk
        bne.s   .done
.text:  moveq   #S_TEXT,d0
.done:  movem.l (sp)+,d1/a0-a1
        rts

; Whether the path A0 ends in .cdk, a Calamus document's → Z set if it does
cdk_name:
        movem.l d0/a0,-(sp)
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #5,a0                           ; (the four before its end)
        moveq   #0,d0
        cmp.b   #'.',(a0)+
        bne.s   .no
        move.b  (a0)+,d0
        lsl.l   #8,d0
        move.b  (a0)+,d0
        lsl.l   #8,d0
        move.b  (a0)+,d0
        or.l    #$202020,d0                     ; (as small letters)
        cmp.l   #$63646B,d0                     ; cdk
.no:    movem.l (sp)+,d0/a0
        rts

; Its window closes: with changes, asked first (and kept open)
close:  tst.w   modified
        beq     none
        move.w  #1,asking
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved (a page without a name: a new file at the top)
leave:  tst.w   modified
        beq     none
        tst.b   keep
        bne.s   .save
        tst.w   nz
        beq     none
        bsr     free_name
        tst.b   keep
        beq     none
        jsr     save_doc
        beq     none
        clr.b   keep
        bra     none
.save:  jsr     save_doc
        bra     none

; keep: a name at the drive's top no file has, /untitled.folio, /untitled 2.folio …
free_name:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #1,d2
.try:   lea     keep,a1
        lea     txt_newname,a0
        bsr     append
        cmp.l   #1,d2
        beq.s   .ext
        move.b  #' ',(a1)+
        move.l  d2,d0
        bsr     number
.ext:   lea     txt_dotfolio,a0
        bsr     append
        lea     keep,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        rom     ROM_CLOSE
        addq.l  #1,d2
        cmp.l   #100,d2
        blo.s   .try
        clr.b   keep
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; Each frame: the cursor blinking
tick:   addq.l  #1,frames
        cmp.w   infront,d1
        beq.s   .same
        move.w  d1,infront
        bra     redraw_only
.same:  tst.w   d1
        beq     none
        tst.w   editing                         ; (only a cursor blinks: drawing the page again as the
        bpl.s   .blink                          ; pointer moves would make NovaOS miss presses)
        tst.w   size_focus
        beq     none
.blink: move.l  frames,d0
        sub.l   t0,d0
        divu.l  #30,d0
        and.w   #1,d0
        cmp.w   blink,d0
        beq     none
        move.w  d0,blink
        bra     redraw_only

; ── Its places ───────────────────────────────────────────────────────────────

; From its size: the view (under the bar, over the foot), the scale, where the page is
geom:   movem.l d0-d3,-(sp)
        move.w  #TOP_H+RULER,view_y
        move.w  #RULER,view_x
        move.w  win_w,d0
        sub.w   #RULER,d0
        bgt.s   .wide0
        moveq   #1,d0
.wide0: move.w  d0,view_w
        move.w  win_h,d0
        sub.w   #TOP_H+RULER+STATUS_H,d0
        bgt.s   .tall
        moveq   #1,d0
.tall:  move.w  d0,view_h
        tst.w   zoom                            ; the scale: pixels a tenth of a mm (16.16)
        bne.s   .fixed
        moveq   #0,d0                           ; the page whole
        move.w  view_w,d0
        sub.l   #2*PAGE_PAD,d0
        bgt.s   .wpos
        moveq   #1,d0
.wpos:  swap    d0
        clr.w   d0
        tst.w   spread                          ; (two pages: both across)
        beq.s   .single
        lsr.l   #1,d0
.single:
        divu.l  page_wl,d0
        moveq   #0,d1
        move.w  view_h,d1
        sub.l   #2*PAGE_PAD,d1
        bgt.s   .hpos
        moveq   #1,d1
.hpos:  swap    d1
        clr.w   d1
        divu.l  page_hl,d1
        cmp.l   d0,d1
        bhs.s   .set
        move.l  d1,d0
        bra.s   .set
.fixed: move.l  #ZOOM100,d0
        cmp.w   #1,zoom
        beq.s   .set
        add.l   d0,d0
.set:   move.l  d0,scale
        move.l  page_wl,d1                      ; the page's size in pixels
        mulu.l  d0,d1
        swap    d1
        and.l   #$FFFF,d1
        move.w  d1,page_pw
        move.l  page_hl,d1
        mulu.l  d0,d1
        swap    d1
        and.l   #$FFFF,d1
        move.w  d1,page_ph
        moveq   #0,d0                           ; across: in the middle, or scrolled
        move.w  view_w,d0
        jsr     pair_w                          ; (D1 its width: two pages, with Two Pages)
        add.l   #2*PAGE_PAD,d1
        cmp.l   d1,d0
        blo.s   .wide
        sub.l   d1,d0
        asr.l   #1,d0
        add.l   #PAGE_PAD,d0
        clr.l   scroll_x
        bra.s   .xset
.wide:  sub.l   d0,d1                           ; (as far as it may go)
        move.l  scroll_x,d2
        cmp.l   d1,d2
        ble.s   .xmax
        move.l  d1,d2
.xmax:  tst.l   d2
        bpl.s   .xmin
        moveq   #0,d2
.xmin:  move.l  d2,scroll_x
        moveq   #PAGE_PAD,d0
        sub.l   d2,d0
.xset:  add.w   view_x,d0
        jsr     pair_set                        ; (page_x0; with Two Pages: the other one's place too)
        moveq   #0,d0                           ; down: the same
        move.w  view_h,d0
        moveq   #0,d1
        move.w  page_ph,d1
        add.l   #2*PAGE_PAD,d1
        cmp.l   d1,d0
        blo.s   .high
        sub.l   d1,d0
        asr.l   #1,d0
        add.l   #PAGE_PAD,d0
        clr.l   scroll_y
        bra.s   .yset
.high:  sub.l   d0,d1
        move.l  scroll_y,d2
        cmp.l   d1,d2
        ble.s   .ymax
        move.l  d1,d2
.ymax:  tst.l   d2
        bpl.s   .ymin
        moveq   #0,d2
.ymin:  move.l  d2,scroll_y
        moveq   #PAGE_PAD,d0
        sub.l   d2,d0
.yset:  add.w   view_y,d0
        move.w  d0,page_y0
        clr.w   strip_w                         ; the page whole and more than one, room at its right:
        tst.w   zoom                            ; them in small there
        bne.s   .nostrip
        cmp.w   #2,npages
        blo.s   .nostrip
        move.w  view_x,d0
        add.w   view_w,d0
        sub.w   #STRIP_W,d0
        move.w  pair_r,d1                       ; (what is shown: its right edge)
        add.w   #PAGE_PAD,d1
        cmp.w   d0,d1
        bgt.s   .nostrip
        move.w  #STRIP_W,strip_w
.nostrip:
        movem.l (sp)+,d0-d3
        rts

; D0 (tenths of a mm, 16.16) → D0 pixels across, on the canvas (rounded)
px_x:   move.l  d2,-(sp)
        muls.l  scale,d2:d0
        tst.l   d0
        bpl.s   .down
        addq.l  #1,d2
.down:  move.l  d2,d0
        move.w  page_x0,d2
        ext.l   d2
        add.l   d2,d0
        move.l  (sp)+,d2
        rts

; D0 (tenths of a mm, 16.16) → D0 pixels down
px_y:   move.l  d2,-(sp)
        muls.l  scale,d2:d0
        tst.l   d0
        bpl.s   .down
        addq.l  #1,d2
.down:  move.l  d2,d0
        move.w  page_y0,d2
        ext.l   d2
        add.l   d2,d0
        move.l  (sp)+,d2
        rts

; A point D1, D2 on the canvas → D1, D2 on the page (tenths of a mm)
to_page:
        move.l  d0,-(sp)
        move.w  page_x0,d0
        ext.l   d0
        ext.l   d1
        sub.l   d0,d1
        swap    d1
        clr.w   d1
        divs.l  scale,d1
        move.w  page_y0,d0
        ext.l   d0
        ext.l   d2
        sub.l   d0,d2
        swap    d2
        clr.w   d2
        divs.l  scale,d2
        move.l  (sp)+,d0
        rts

; Frame A2 (cur_frame; fr_l … its rectangle, the clip set) drawn: its ground, then its text,
; picture, rectangle's lines or line
draw_contents:
        movem.l d0-d5,-(sp)
        bsr     turn_of                         ; (a frame turned: its ground too)
        beq.s   .level
        jsr     turned_ground
        bra.s   .kind
.level: moveq   #0,d0
        move.b  FR_FILL(a2),d0
        beq.s   .kind
        cmp.b   #K_LINE,FR_KIND(a2)
        beq.s   .kind
        cmp.b   #K_BOX,FR_KIND(a2)              ; (a rectangle of another shape, or of dashes: its
        bne.s   .rect                           ;   ground is drawn with its lines: draw_shape)
        tst.w   FR_SHAPE(a2)
        bne.s   .kind
.rect:  subq.l  #1,d0
        bsr     col_value
        bsr     fr_rect
        bsr     fill_px
.kind:  moveq   #0,d0
        move.w  cur_frame,d0
        move.b  FR_KIND(a2),d1
        cmp.b   #K_TEXT,d1
        bne.s   .pic
        bsr     draw_text_frame
        bra.s   .done
.pic:   cmp.b   #K_PICTURE,d1
        bne.s   .box
        bsr     draw_picture
        bra.s   .done
.box:   cmp.b   #K_BOX,d1
        bne.s   .line
        bsr     draw_box
        bra.s   .done
.line:  bsr     draw_line
.done:  movem.l (sp)+,d0-d5
        rts

; fr_l … → D1 left, D2 top, D3 right, D4 bottom
fr_rect:
        move.w  fr_l,d1
        ext.l   d1
        move.w  fr_t,d2
        ext.l   d2
        move.w  fr_r,d3
        ext.l   d3
        move.w  fr_b,d4
        ext.l   d4
        rts

; Colour D0 → D5 its pixel: NovaOS's colour on the screen, how dark (0–16) printed
col_value:
        move.l  a0,-(sp)
        lea     col_screen,a0
        tst.w   printing
        beq.s   .put
        lea     dark_now,a0
.put:   moveq   #0,d5
        move.b  (a0,d0.w),d5
        move.l  (sp)+,a0
        rts

; D1 left, D2 top, D3 right, D4 bottom (not included) filled with D5 on the canvas, in the clip
fill_px:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  clip_l,d0
        ext.l   d0
        cmp.l   d0,d1
        bge.s   .xl
        move.l  d0,d1
.xl:     move.w  clip_t,d0
        ext.l   d0
        cmp.l   d0,d2
        bge.s   .xt
        move.l  d0,d2
.xt:     move.w  clip_r,d0
        ext.l   d0
        cmp.l   d0,d3
        ble.s   .xr
        move.l  d0,d3
.xr:     move.w  clip_b,d0
        ext.l   d0
        cmp.l   d0,d4
        ble.s   .xb
        move.l  d0,d4
.xb:     sub.l   d1,d3                           ; D3 its width, D4 its rows
        ble.s   .done
        sub.l   d2,d4
        ble.s   .done
        move.l  cv_base,a0
        move.l  d2,d0
        muls.l  cv_bpl,d0
        add.l   d0,a0
        add.l   d1,a0
        subq.l  #1,d4
        and.l   #$FF,d5                         ; D5 four pixels of it
        mulu.l  #$01010101,d5
        moveq   #15,d6                          ; D3 16 pixels at a time, D6 and the last ones
        and.w   d3,d6
        lsr.l   #4,d3
.row:   move.l  a0,a1
        move.w  d3,d0
        bra.s   .manygo
.many:  move.l  d5,(a1)+
        move.l  d5,(a1)+
        move.l  d5,(a1)+
        move.l  d5,(a1)+
.manygo:
        dbf     d0,.many
        move.w  d6,d0
        bra.s   .colgo
.col:   move.b  d5,(a1)+
.colgo: dbf     d0,.col
        add.l   cv_bpl,a0
        dbf     d4,.row
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Frame A2's lines' width → D0 in pixels (1 at least, if it has lines)
lw_px:  movem.l d1-d2,-(sp)
        moveq   #0,d0
        move.b  FR_LW(a2),d0
        beq.s   .done
        mulu.l  #PT_DU,d0                       ; (quarter points → tenths of a mm, 16.16 × 4)
        mulu.l  scale,d2:d0                     ; × pixels a tenth (16.16): pixels × 4, 32.32
        addq.l  #2,d2
        lsr.l   #2,d2
        move.l  d2,d0
        bne.s   .done
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d2
        rts

; A rectangle's lines (its ground is drawn already): its width, in its colour, inside it
draw_box:
        tst.w   FR_SHAPE(a2)                    ; (another shape, or dashes: draw_shape)
        beq.s   .plain
        jmp     draw_shape
.plain: movem.l d0-d7,-(sp)
        bsr     lw_px
        tst.l   d0
        beq.s   .done
        move.l  d0,d7
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        bsr     col_value
        bsr     fr_rect
        move.l  d4,d6                           ; (its bottom)
        move.l  d2,d4                           ; the top
        add.l   d7,d4
        bsr     fill_px
        move.l  d6,d4                           ; the bottom
        move.l  d6,d2
        sub.l   d7,d2
        bsr     fill_px
        bsr     fr_rect                         ; the left
        move.l  d1,d3
        add.l   d7,d3
        bsr     fill_px
        bsr     fr_rect                         ; the right
        move.l  d3,d1
        sub.l   d7,d1
        bsr     fill_px
.done:  movem.l (sp)+,d0-d7
        rts

; A line from corner to corner (FR_FLIP: from the bottom left), its width, in its colour: a span
; across it at each pixel along it
draw_line:
        movem.l d0-d7/a0,-(sp)
        bsr     lw_px
        tst.l   d0
        bne.s   .wide
        moveq   #1,d0
.wide:  move.l  d0,lw_t
        jsr     dash_set                        ; (its dashes, if it has them)
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        bsr     col_value
        bsr     fr_rect                         ; D1, D2 its start; D3, D4 its end
        tst.b   FR_FLIP(a2)
        beq.s   .way
        exg     d2,d4
.way:   move.l  d3,d6
        sub.l   d1,d6                           ; D6 across (≥ 0)
        move.l  d4,d7
        sub.l   d2,d7                           ; D7 down (either way)
        move.l  d7,d0
        bpl.s   .ady
        neg.l   d0
.ady:   move.l  d0,a0                           ; A0 how far down
        cmp.l   d0,d6
        blo     .steep
        ; across more than down: down a span at each column, as high as its width (and more, slanted)
        tst.l   d6
        beq     .done
        move.l  a0,d0                           ; its length ≈ across + down × 3/8
        mulu.l  #3,d0
        lsr.l   #3,d0
        add.l   d6,d0
        mulu.l  lw_t,d0
        divu.l  d6,d0                           ; the span's height
        move.l  d0,lw_s
        moveq   #0,d0                           ; D0 the column from its start
.col:   cmp.l   d6,d0
        bgt     .done
        move.l  d0,-(sp)                        ; (dashes: nothing in a gap)
        jsr     line_gap
        tst.l   d0
        movem.l (sp)+,d0
        beq.s   .cnext
        movem.l d0-d4,-(sp)
        move.l  d0,d3
        muls.l  d7,d3
        divs.l  d6,d3
        add.l   d2,d3                           ; its row
        add.l   d0,d1                           ; its column
        move.l  d3,d2
        move.l  lw_s,d0
        lsr.l   #1,d0
        sub.l   d0,d2
        move.l  d2,d4
        add.l   lw_s,d4
        move.l  d1,d3
        addq.l  #1,d3
        bsr     fill_px
        movem.l (sp)+,d0-d4
.cnext: addq.l  #1,d0
        bra.s   .col
.steep: move.l  a0,d0                           ; down more than across: a span across at each row
        mulu.l  #3,d0
        move.l  d6,d0
        mulu.l  #3,d0
        lsr.l   #3,d0
        add.l   a0,d0
        mulu.l  lw_t,d0
        move.l  a0,d5
        divu.l  d5,d0
        move.l  d0,lw_s
        bsr     col_value_again
        moveq   #0,d0                           ; D0 the row from its start (as far as A0)
.row:   cmp.l   a0,d0
        bgt     .done
        move.l  d0,-(sp)
        jsr     line_gap
        tst.l   d0
        movem.l (sp)+,d0
        beq.s   .rnext
        movem.l d0-d4,-(sp)
        move.l  d0,d5
        tst.l   d7
        bpl.s   .down
        neg.l   d5
.down:  add.l   d2,d5                           ; its row
        move.l  d0,d3
        muls.l  d6,d3
        move.l  a0,d4
        divs.l  d4,d3
        add.l   d1,d3                           ; its column
        move.l  d3,d1
        move.l  lw_s,d0
        lsr.l   #1,d0
        sub.l   d0,d1
        move.l  d1,d3
        add.l   lw_s,d3
        move.l  d5,d2
        move.l  d5,d4
        addq.l  #1,d4
        bsr     col_value_again
        bsr     fill_px
        movem.l (sp)+,d0-d4
.rnext: addq.l  #1,d0
        bra.s   .row
.done:  movem.l (sp)+,d0-d7/a0
        rts

; D5 the line's colour again (A2's ink)
col_value_again:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        bsr     col_value
        move.l  (sp)+,d0
        rts

; The ramp of a text's letters (ink_ramp: a pixel for each coverage 0–16): from its ground (D1: a
; colour, −1 none: white) to its ink (D0); on the screen the nearest of NovaOS's colours
make_ramp:
        movem.l d0-d7/a0-a3,-(sp)
        lea     ink_ramp,a1
        cmp.l   #-2,d1                          ; (−2: sel_ramp, on the ground of letters chosen)
        bne.s   .own
        lea     sel_ramp,a1
.own:   tst.w   printing
        beq.s   .screen
        moveq   #0,d2                           ; printed: how dark, from the ground's to the ink's
        tst.l   d1
        bmi.s   .pg
        lea     dark_now,a0
        move.b  (a0,d1.w),d2
.pg:    lea     dark_now,a0
        moveq   #0,d3
        move.b  (a0,d0.w),d3
        sub.l   d2,d3
        moveq   #0,d4
.pr:    move.l  d3,d5
        muls.w  d4,d5
        divs.w  #16,d5
        tst.w   pr_edge                         ; (a laser printer's dots are sharp, and pins' at 72 an
        beq.s   .soft                           ; inch apart: a letter is there or not, where pr_edge of
        moveq   #0,d5                           ; a dot's 16 parts are its, and no greys at its edges to
        cmp.w   pr_edge,d4                      ; be made of dots)
        blo.s   .soft
        move.l  d3,d5
.soft:  add.w   d2,d5
        move.b  d5,(a1,d4.w)
        addq.w  #1,d4
        cmp.w   #17,d4
        blo.s   .pr
        bra     .done
.screen:
        tst.l   d0                              ; black on white: NovaOS's own greys
        bne.s   .mix
        cmp.l   #-1,d1
        bne.s   .mix
        lea     ramp,a0
        moveq   #16,d4
.cp:    move.b  (a0)+,(a1)+
        dbf     d4,.cp
        bra     .done
.mix:   lea     col_rgb,a0
        lea     (a0,d0.w*2),a2
        add.w   d0,a2                           ; A2 the ink's red, green, blue
        lea     white_rgb,a3
        tst.l   d1
        bpl.s   .gr
        cmp.l   #-2,d1
        bne.s   .wg
        lea     sel_rgb,a3
        bra.s   .wg
.gr:    lea     (a0,d1.w*2),a3
        add.w   d1,a3                           ; A3 the ground's
.wg:    moveq   #0,d4                           ; each coverage
.lv:    moveq   #0,d5                           ; its red, green, blue: mixed → D5, D6, D7
        move.b  (a3),d5
        moveq   #0,d0
        move.b  (a2),d0
        sub.l   d5,d0
        muls.w  d4,d0
        asr.l   #4,d0
        add.l   d0,d5
        moveq   #0,d6
        move.b  1(a3),d6
        moveq   #0,d0
        move.b  1(a2),d0
        sub.l   d6,d0
        muls.w  d4,d0
        asr.l   #4,d0
        add.l   d0,d6
        moveq   #0,d7
        move.b  2(a3),d7
        moveq   #0,d0
        move.b  2(a2),d0
        sub.l   d7,d0
        muls.w  d4,d0
        asr.l   #4,d0
        add.l   d0,d7
        bsr     nearest                         ; → D0
        move.b  d0,(a1,d4.w)
        addq.w  #1,d4
        cmp.w   #17,d4
        blo.s   .lv
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; D5, D6, D7 (red, green, blue) → D0 the nearest of NovaOS's colours that stay: its cube's, or its
; greys
nearest:
        movem.l d1-d4/a0-a1,-(sp)
        move.l  d5,d0                           ; the cube's: each its nearest step
        mulu.w  #5,d0
        add.l   #127,d0
        divu.w  #255,d0
        mulu.w  #30,d0
        move.l  d6,d1
        mulu.w  #5,d1
        add.l   #127,d1
        divu.w  #255,d1
        mulu.w  #5,d1
        add.w   d1,d0
        move.l  d7,d1
        lsl.l   #2,d1
        add.l   #127,d1
        divu.w  #255,d1
        add.w   d1,d0
        add.w   #76,d0
        and.l   #$FFFF,d0
        move.l  d0,d4                           ; D4 the best yet
        bsr     cube_rgb                        ; → D1, D2, D3
        bsr     rgb_far                         ; → D1 how far
        move.l  d1,a0                           ; A0 its distance
        lea     greys,a1
.grey:  move.b  (a1)+,d0
        beq.s   .done
        and.l   #$FF,d0
        moveq   #0,d1
        move.b  (a1)+,d1
        moveq   #0,d2
        move.b  (a1)+,d2
        moveq   #0,d3
        move.b  (a1)+,d3
        bsr     rgb_far
        cmp.l   a0,d1
        bhs.s   .grey
        move.l  d1,a0
        move.l  d0,d4
        bra.s   .grey
.done:  move.l  d4,d0
        movem.l (sp)+,d1-d4/a0-a1
        rts

; The cube's colour D0 → D1, D2, D3 its red, green, blue
cube_rgb:
        move.l  d0,d1
        sub.l   #76,d1
        divu.w  #30,d1
        move.l  d1,d2
        swap    d2                              ; (what is left: green × 5 + blue)
        and.l   #$FFFF,d1
        mulu.w  #51,d1
        and.l   #$FFFF,d2
        divu.w  #5,d2
        move.l  d2,d3
        swap    d3
        and.l   #$FFFF,d2
        mulu.w  #51,d2
        and.l   #$FFFF,d3
        mulu.w  #255,d3
        lsr.l   #2,d3
        rts

; D1, D2, D3 against D5, D6, D7 → D1 how far (the squares added)
rgb_far:
        sub.l   d5,d1
        muls.w  d1,d1
        sub.l   d6,d2
        muls.w  d2,d2
        sub.l   d7,d3
        muls.w  d3,d3
        add.l   d2,d1
        add.l   d3,d1
        rts

; Frame A2's rectangle on the canvas → D1 left, D2 top, D3 right, D4 bottom
frame_px:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  FR_X(a2),d0
        swap    d0
        bsr     px_x
        move.l  d0,d1
        moveq   #0,d0
        move.w  FR_X(a2),d0
        add.w   FR_W(a2),d0
        swap    d0
        bsr     px_x
        move.l  d0,d3
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        swap    d0
        bsr     px_y
        move.l  d0,d2
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        add.w   FR_H(a2),d0
        swap    d0
        bsr     px_y
        move.l  d0,d4
        move.l  (sp)+,d0
        rts

; Frame D0 (its slot) → A2 it
frame_at:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.l  #FR_SIZE,d0
        lea     frame_tab,a2
        add.l   d0,a2
        move.l  (sp)+,d0
        rts

; Frame D0's text → A0
text_of:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.l  #TEXT_MAX,d0
        move.l  texts,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Frame D0's letters' styles → A0 (a byte for each of its text's)
sty_of: bsr     text_of
        add.l   #STY,a0
        rts

; The styles of D1 bytes of text at A0 copied to those of the text at A1
sty_copy:
        movem.l d1/a0-a1,-(sp)
        add.l   #STY,a0
        add.l   #STY,a1
        bra.s   .next
.copy:  move.b  (a0)+,(a1)+
.next:  subq.l  #1,d1
        bpl.s   .copy
        movem.l (sp)+,d1/a0-a1
        rts

; The byte of text at A1: of no style of its own
sty_plain:
        move.l  a1,-(sp)
        add.l   #STY,a1
        clr.b   (a1)
        move.l  (sp)+,a1
        rts

; Frame D0's letters (A2 the frame): all of no style of their own
sty_clear:
        movem.l d1/a0,-(sp)
        bsr     sty_of
        move.w  #(TEXT_MAX/4)-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        movem.l (sp)+,d1/a0
        rts

; Has any of frame D0's letters (A2 the frame) a style of its own? → Z clear if one has
styled: movem.l d1/a0,-(sp)
        bsr     sty_of
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        bra.s   .next
.each:  tst.b   (a0)+
        bne.s   .done
.next:  subq.l  #1,d1
        bpl.s   .each
        moveq   #0,d1                           ; (none: Z set)
.done:  movem.l (sp)+,d1/a0
        rts

; Frame D0's picture → A0
pic_of: move.l  d0,-(sp)
        and.l   #$FFFF,d0
        swap    d0                              ; (× PIC_MAX: 32768)
        lsr.l   #1,d0
        move.l  pics,a0
        add.l   d0,a0
        move.l  (sp)+,d0
        rts

; Frame D0's picture drawn and kept → A1 its entry
pic_entry:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lsl.l   #3,d0                           ; (× PC_SIZE)
        lea     pc_tab,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; Frame D0's picture to be drawn again
drop_pic:
        move.l  a1,-(sp)
        bsr     pic_entry
        clr.l   PC_PTR(a1)
        move.l  (sp)+,a1
        rts

; D1 put on the nearest whole millimetre
snap:   add.l   #SNAP/2,d1
        divs.l  #SNAP,d1
        muls.l  #SNAP,d1
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        jsr     load_fams                       ; (the page's own fonts read, if they are not)
        bsr     geom
        moveq   #0,d1                           ; the canvas, to draw on directly
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_base
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,cv_bpl
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.w  d0,cv_w
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.w  d0,cv_h
        bsr     draw_view
        bsr     draw_strip
        bsr     draw_rulers
        bsr     draw_bar
        bsr     draw_status
        tst.w   size_focus
        beq.s   .nosizes
        bsr     draw_sizes
.nosizes:
        tst.w   pal_open
        beq.s   .shut
        bsr     draw_palette
.shut:  tst.w   sym_on
        beq.s   .nosym
        bsr     draw_sym
.nosym: tst.w   setup_on
        beq.s   .noset
        jsr     draw_setup                      ; (far)
.noset:
.asks:  tst.w   asking
        beq.s   .done
        bsr     draw_ask
.done:  moveq   #0,d0
        rts

; The page and its frames
draw_view:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     view_clip
        moveq   #0,d1                           ; the view's ground
        move.w  view_x,d1
        moveq   #0,d2
        move.w  view_y,d2
        moveq   #0,d3
        move.w  view_w,d3
        moveq   #0,d4
        move.w  view_h,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        jsr     mate_draw                       ; (two pages: the other one first, beside it)
        move.w  page_x0,d1                      ; the page: a shadow, white
        ext.l   d1
        addq.l  #3,d1
        move.w  page_y0,d2
        ext.l   d2
        addq.l  #3,d2
        moveq   #0,d3
        move.w  page_pw,d3
        moveq   #0,d4
        move.w  page_ph,d4
        moveq   #C_GREYDARK,d5
        rom     ROM_GFXFILL
        subq.l  #3,d1
        subq.l  #3,d2
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        bsr     draw_guides
        moveq   #0,d7                           ; each frame on the page, the lowest first
.frame: cmp.w   nz,d7
        bhs.s   .done
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d7.w),d0
        move.w  d0,cur_frame
        bsr     frame_at
        bsr     on_page
        bne.s   .other
        bsr     draw_frame
.other: addq.w  #1,d7
        bra.s   .frame
.done:  bsr     draw_links
        bsr     all_clip
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The pages in small, in a strip at the right of the view: each frame's place on them (a text's lines,
; a picture grey, a rectangle's edges, a line), the page shown edged in blue, as many as fit (the one
; shown among them)
draw_strip:
        tst.w   strip_w
        bne.s   .on
        rts
.on:    movem.l d0-d7/a0-a2,-(sp)
        bsr     all_clip
        moveq   #0,d1                           ; its ground, a line at its left
        move.w  view_x,d1
        add.w   view_w,d1
        sub.w   strip_w,d1
        moveq   #0,d2
        move.w  view_y,d2
        moveq   #0,d3
        move.w  strip_w,d3
        moveq   #0,d4
        move.w  view_h,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        moveq   #1,d3
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d6                           ; D6 how many fit
        move.w  view_h,d6
        sub.w   #8,d6
        bpl.s   .fit
        moveq   #0,d6
.fit:   divu.w  #TH_PER,d6
        and.l   #$FFFF,d6
        bne.s   .fits
        moveq   #1,d6
.fits:  move.w  th_first,d0                     ; the first: the one shown among them
        cmp.w   page,d0
        bls.s   .before
        move.w  page,d0
.before:
        move.w  page,d1
        sub.w   d6,d1
        addq.w  #1,d1
        cmp.w   d1,d0
        bge.s   .after
        move.w  d1,d0
.after: move.w  npages,d1
        sub.w   d6,d1
        cmp.w   d1,d0
        ble.s   .most
        move.w  d1,d0
.most:  tst.w   d0
        bpl.s   .least
        moveq   #0,d0
.least: move.w  d0,th_first
        moveq   #0,d7
        move.w  d0,d7                           ; D7 the page
.page:  cmp.w   npages,d7
        bhs     .done
        move.w  d7,d0
        sub.w   th_first,d0
        cmp.w   d6,d0
        bhs     .done
        bsr     th_box                          ; → D1, D2 its top left
        movem.l d1-d2,-(sp)
        moveq   #0,d3
        move.w  th_w,d3
        moveq   #0,d4
        move.w  th_h,d4
        addq.l  #2,d1                           ; a shadow, the page white, its edge
        addq.l  #2,d2
        moveq   #C_GREYDARK,d5
        rom     ROM_GFXFILL
        subq.l  #2,d1
        subq.l  #2,d2
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #0,d0                           ; each frame on it
.frame: bsr     frame_at
        move.b  FR_KIND(a2),d5
        beq     .fnext
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.b  FR_PAGE(a2),d0
        move.l  d7,d1
        bsr     page_has
        movem.l (sp)+,d0-d1                     ; (the flags kept)
        bne     .fnext
.ours:  movem.l d0/d6-d7,-(sp)
        move.l  4*3(sp),d6                      ; (its top left)
        move.l  4*3+4(sp),d7
        bsr     th_frame
        movem.l (sp)+,d0/d6-d7
.fnext: addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .frame
        movem.l (sp)+,d1-d2
        moveq   #0,d3
        move.w  th_w,d3
        moveq   #0,d4
        move.w  th_h,d4
        moveq   #C_BORDER,d5
        cmp.w   page,d7
        bne.s   .edge
        subq.l  #1,d1                           ; (the one shown: blue, two wide)
        subq.l  #1,d2
        addq.l  #2,d3
        addq.l  #2,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
.edge:  rom     ROM_GFXFRAME
        movem.l d1-d2,-(sp)                     ; its number under it, in the middle
        moveq   #0,d0
        move.w  d7,d0
        addq.l  #1,d0
        lea     num_buf,a1
        bsr     number
        clr.b   (a1)
        lea     num_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        movem.l (sp)+,d1-d2
        moveq   #0,d3
        move.w  th_w,d3
        sub.l   d0,d3
        asr.l   #1,d3
        add.l   d3,d1
        add.w   th_h,d2
        addq.l  #5,d2
        lea     num_buf,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        bra     .page
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The small page D0 (counted from th_first) → D1, D2 its top left
th_box: moveq   #0,d1
        move.w  view_x,d1
        add.w   view_w,d1
        sub.w   strip_w,d1
        add.w   #STRIP_W/2,d1                   ; (in the strip's middle)
        move.w  th_w,d2
        lsr.w   #1,d2
        sub.w   d2,d1
        moveq   #0,d2
        move.w  d0,d2
        mulu.w  #TH_PER,d2
        add.w   view_y,d2
        add.l   #8,d2
        rts

; Frame A2 (its kind D5) on the small page at D6, D7: its place in small
th_frame:
        movem.l d0-d7,-(sp)
        moveq   #0,d1                           ; D1–D4 its rectangle
        move.w  FR_X(a2),d1
        mulu.w  th_w,d1
        divu.w  page_wl+2,d1
        and.l   #$FFFF,d1
        add.l   d6,d1
        moveq   #0,d2
        move.w  FR_Y(a2),d2
        mulu.w  th_h,d2
        divu.w  page_hl+2,d2
        and.l   #$FFFF,d2
        add.l   d7,d2
        moveq   #0,d3
        move.w  FR_W(a2),d3
        mulu.w  th_w,d3
        divu.w  page_wl+2,d3
        and.l   #$FFFF,d3
        bne.s   .wide
        moveq   #1,d3
.wide:  moveq   #0,d4
        move.w  FR_H(a2),d4
        mulu.w  th_h,d4
        divu.w  page_hl+2,d4
        and.l   #$FFFF,d4
        bne.s   .high
        moveq   #1,d4
.high:  cmp.b   #K_TEXT,d5
        beq     .text
        cmp.b   #K_PICTURE,d5
        beq     .pic
        cmp.b   #K_BOX,d5
        beq     .box
        move.l  d3,d6                           ; a line: dots along it
        cmp.l   d4,d6
        bhs.s   .long
        move.l  d4,d6                           ; D6 how many
.long:  moveq   #0,d0
.dot:   movem.l d0-d4,-(sp)                     ; (D0 goes to the ROM call)
        move.l  d3,d5                           ; across: k × w / n
        mulu.w  d0,d5
        divu.w  d6,d5
        and.l   #$FFFF,d5
        add.l   d5,d1
        move.l  d4,d5
        mulu.w  d0,d5
        divu.w  d6,d5
        and.l   #$FFFF,d5
        tst.b   FR_FLIP(a2)
        beq.s   .down
        neg.l   d5
        add.l   d4,d5
.down:  add.l   d5,d2
        moveq   #1,d3
        moveq   #1,d4
        moveq   #C_TEXT,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d0-d4
        addq.l  #1,d0
        cmp.l   d6,d0
        bls.s   .dot
        bra.s   .done
.pic:   moveq   #C_GREYDARK,d5
        rom     ROM_GFXFILL
        bra.s   .done
.box:   moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFRAME
        bra.s   .done
.text:  tst.w   FR_LEN(a2)                      ; a text: a line every other pixel (or its edge, empty)
        bne.s   .lines
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFRAME
        bra.s   .done
.lines: move.l  d4,d6
        add.l   d2,d6                           ; D6 its bottom
        moveq   #1,d4
        moveq   #C_TEXTDIM,d5
.line:  rom     ROM_GFXFILL
        addq.l  #2,d2
        cmp.l   d6,d2
        blo.s   .line
.done:  movem.l (sp)+,d0-d7
        rts

; A press in the strip of pages in small (D2 down): that page shown
strip_press:
        moveq   #0,d0
        move.w  d2,d0
        sub.w   view_y,d0
        sub.w   #8,d0
        bmi     none
        divu.w  #TH_PER,d0
        and.l   #$FFFF,d0
        add.w   th_first,d0
        cmp.w   npages,d0
        bhs     none
        cmp.w   page,d0
        beq     none
        bra     go_page

; Z set if frame A2 is on the page shown (show_page), or on every page
on_page:
        movem.l d0-d1,-(sp)
        moveq   #0,d0
        move.b  FR_PAGE(a2),d0
        moveq   #0,d1
        move.w  show_page,d1
        bsr     page_has
        movem.l (sp)+,d0-d1                     ; (the flags as they were)
        rts

; Z set if a frame of page D0 (FR_PAGE: a page, EVERY, EVERY_L or EVERY_R) is on page D1 (0 the first)
page_has:
        cmp.b   d1,d0
        beq.s   .yes
        cmp.b   #EVERY,d0
        beq.s   .yes
        cmp.b   #EVERY_R,d0
        beq.s   .right
        cmp.b   #EVERY_L,d0
        bne.s   .no
        btst    #0,d1                           ; left: the 2nd, 4th … (1, 3 … from 0)
        beq.s   .no
.yes:   move.l  d2,-(sp)
        moveq   #0,d2
        movem.l (sp)+,d2                        ; (Z set)
        rts
.right: btst    #0,d1
        beq.s   .yes
.no:    move.l  d2,-(sp)
        moveq   #1,d2
        movem.l (sp)+,d2                        ; (Z clear)
        rts

; The guides: lines across the view, and down it
draw_guides:
        movem.l d0-d7/a0,-(sp)
        lea     guides,a0
        move.w  nguides,d7
        bra.s   .next
.each:  moveq   #0,d0
        move.w  (a0)+,d0
        move.l  d0,d6
        and.l   #$3FFF,d0
        swap    d0
        btst    #15,d6
        bne.s   .down
        bsr     px_y                            ; across
        move.l  d0,d2
        moveq   #0,d1
        move.w  view_x,d1
        moveq   #0,d3
        move.w  view_w,d3
        moveq   #1,d4
        bra.s   .fill
.down:  bsr     px_x
        move.l  d0,d1
        moveq   #0,d2
        move.w  view_y,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  view_h,d4
.fill:  move.l  #C_GUIDES,d5
        rom     ROM_GFXFILL
.next:  dbf     d7,.each
        movem.l (sp)+,d0-d7/a0
        rts

; The frames the chosen one's text runs through: a line from each (on the page) to the next
draw_links:
        movem.l d0-d7/a2,-(sp)
        tst.w   sel
        bmi     .done
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     .done
        bsr     head_of
        moveq   #MAX_FRAMES,d7
.each:  bsr     frame_at
        moveq   #0,d6
        move.b  FR_NEXT(a2),d6
        beq.s   .done
        subq.l  #1,d6                           ; D6 the next
        bsr     on_page
        bne.s   .step
        bsr     frame_px
        movem.l d3-d4,-(sp)                     ; from its bottom right corner …
        move.l  d6,d0
        bsr     frame_at
        bsr     on_page
        bne.s   .pop
        bsr     frame_px                        ; … to the next's top left
        move.l  d1,d3
        move.l  d2,d4
        movem.l (sp)+,d1-d2
        moveq   #C_ACCENT,d5
        bsr     line_px
        bra.s   .step
.pop:   addq.l  #8,sp
.step:  move.l  d6,d0
        dbf     d7,.each
.done:  movem.l (sp)+,d0-d7/a2
        rts

; A line from D1, D2 to D3, D4 on the canvas, colour D5 (in the clip)
line_px:
        movem.l d0-d7,-(sp)
        move.l  d5,d0
        move.l  d3,d5
        sub.l   d1,d5                           ; D5, D6 how far
        move.l  d4,d6
        sub.l   d2,d6
        move.l  d5,d7                           ; D7 its steps: the longer
        bpl.s   .ax
        neg.l   d7
.ax:    move.l  d6,d3
        bpl.s   .ay
        neg.l   d3
.ay:    cmp.l   d3,d7
        bge.s   .steps
        move.l  d3,d7
.steps: moveq   #0,d3
.step:  movem.l d1-d2,-(sp)
        tst.l   d7
        beq.s   .plot
        move.l  d5,d4
        muls.l  d3,d4
        divs.l  d7,d4
        add.l   d4,d1
        move.l  d6,d4
        muls.l  d3,d4
        divs.l  d7,d4
        add.l   d4,d2
.plot:  bsr     plot
        movem.l (sp)+,d1-d2
        addq.l  #1,d3
        cmp.l   d7,d3
        ble.s   .step
        movem.l (sp)+,d0-d7
        rts

; The rulers: millimetres along the top and down the left, the centimetres numbered
draw_rulers:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     all_clip
        moveq   #0,d1                           ; their ground
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #RULER,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #TOP_H+RULER,d2
        moveq   #RULER,d3
        moveq   #0,d4
        move.w  view_h,d4
        rom     ROM_GFXFILL
        moveq   #TOP_H+RULER-1,d2               ; their edges
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #RULER-1,d1
        moveq   #TOP_H,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  view_h,d4
        add.w   #RULER,d4
        rom     ROM_GFXFILL
        move.l  scale,d7                        ; D7 a millimetre (pixels, 16.16)
        mulu.l  #10,d7
        moveq   #RULER,d1                       ; along the top
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #TOP_H+RULER,d4
        rom     ROM_GFXCLIP
        moveq   #0,d6                           ; D6 the millimetre
.top:   cmp.w   page_w10,d6
        bhi.s   .stops
        bsr     tick_len                        ; → D4 its length, D5 = 1 numbered
        beq.s   .tnext
        move.l  d6,d0
        mulu.w  #10,d0
        swap    d0
        bsr     px_x
        move.l  d0,d1
        move.l  d4,d0
        moveq   #TOP_H+RULER-1,d2
        sub.l   d0,d2
        moveq   #1,d3
        move.l  d5,-(sp)
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        beq.s   .tnext
        addq.l  #2,d1
        moveq   #TOP_H+1,d2
        bsr     tick_label
.tnext: addq.w  #1,d6
        bra.s   .top
.stops: tst.w   editing                         ; typing: its text's tab stops, each an arrowhead at
        bmi.s   .left                           ; the ruler's foot, over its first frame
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        moveq   #0,d6
        move.b  FR_TABN(a2),d6
        lea     FR_TABS(a2),a1
        bra.s   .snx
.stop:  moveq   #0,d0
        move.w  (a1)+,d0
        jsr     tab_mark                        ; (its mark, as its kind is)
.snx:   dbf     d6,.stop
.left:  moveq   #0,d1                           ; down the left
        moveq   #0,d2
        move.w  view_y,d2
        moveq   #RULER,d3
        moveq   #0,d4
        move.w  view_y,d4
        add.w   view_h,d4
        rom     ROM_GFXCLIP
        moveq   #0,d6
.side:  cmp.w   page_h10,d6
        bhi.s   .done
        bsr     tick_len
        beq.s   .snext
        move.l  d6,d0
        mulu.w  #10,d0
        swap    d0
        bsr     px_y
        move.l  d0,d2
        moveq   #RULER-1,d1
        sub.l   d4,d1
        move.l  d4,d3
        moveq   #1,d4
        move.l  d5,-(sp)
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        beq.s   .snext
        moveq   #1,d1
        addq.l  #2,d2
        bsr     tick_label
.snext: addq.w  #1,d6
        bra.s   .side
.done:  bsr     all_clip
        movem.l (sp)+,d0-d7/a0-a2
        rts

; Millimetre D6 on a ruler, D7 a millimetre's pixels (16.16) → D4 its tick's length (Z set: none),
; D5 = 1 if it is numbered
tick_len:
        movem.l d0-d1,-(sp)
        moveq   #0,d5
        moveq   #0,d4
        move.l  d6,d0
        divu.w  #10,d0
        swap    d0                              ; (what is over whole centimetres)
        tst.w   d0
        bne.s   .half
        moveq   #7,d4                           ; a centimetre: numbered, each or each fifth
        cmp.l   #144179,d7                      ; (2.2 pixels a millimetre)
        bhs.s   .num
        swap    d0
        and.l   #$FFFF,d0
        divu.w  #5,d0
        swap    d0
        tst.w   d0
        bne.s   .done
.num:   moveq   #1,d5
        bra.s   .done
.half:  cmp.w   #5,d0
        bne.s   .mm
        moveq   #4,d4
        bra.s   .done
.mm:    cmp.l   #163840,d7                      ; each millimetre: if they are 2.5 pixels apart
        blo.s   .done
        moveq   #2,d4
.done:  movem.l (sp)+,d0-d1
        tst.l   d4
        rts

; Millimetre D6's centimetres written at D1, D2
tick_label:
        movem.l d0-d4/a0-a1,-(sp)
        lea     ruler_buf,a1
        moveq   #0,d0
        move.w  d6,d0
        divu.w  #10,d0
        and.l   #$FFFF,d0
        bsr     number
        lea     ruler_buf,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a1
        rts

; Frame cur_frame (A2): its text or picture, its edge, its handles if it is chosen
draw_frame:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     frame_px                        ; its own clip: it (and a little more), in the view
        move.w  d1,fr_l
        move.w  d2,fr_t
        move.w  d3,fr_r
        move.w  d4,fr_b
        subq.l  #2,d1
        addq.l  #2,d3
        cmp.b   #K_BOX,FR_KIND(a2)              ; (a line's width beyond it)
        blo.s   .clip
        bsr     lw_px
        lsr.l   #1,d0
        addq.l  #2,d0
        sub.l   d0,d1
        sub.l   d0,d2
        add.l   d0,d3
        add.l   d0,d4
.clip:  bsr     set_clip
        bsr     draw_contents
        bsr     view_clip
        bsr     frame_px                        ; its edge, light blue, dashed (a line none, a
        cmp.b   #K_LINE,FR_KIND(a2)             ; rectangle only if nothing of it is drawn)
        beq.s   .over
        cmp.b   #K_BOX,FR_KIND(a2)
        bne.s   .dash
        tst.b   FR_FILL(a2)
        bne.s   .over
        tst.b   FR_LW(a2)
        bne.s   .over
.dash:  move.l  #C_GUIDE,d5
        bsr     is_turned                       ; (turned: its edge as it is turned)
        beq.s   .plain
        moveq   #0,d6
        bsr     turned_rect
        move.w  tr_pts+8,d3                     ; (its corner where it is turned to, for the +)
        ext.l   d3
        move.w  tr_pts+10,d4
        ext.l   d4
        bra.s   .over
.plain: bsr     dashed_rect
        cmp.b   #K_PICTURE,FR_KIND(a2)          ; an empty picture frame: a cross
        bne.s   .over
        tst.l   FR_PLEN(a2)
        bne.s   .over
        bsr     draw_cross
.over:  tst.b   FR_OVER(a2)                     ; text that does not fit: a red + at its corner
        beq.s   .chosen
        move.l  d3,d1
        subq.l  #8,d1
        move.l  d4,d2
        subq.l  #8,d2
        moveq   #7,d3
        moveq   #7,d4
        move.l  #C_RED,d5
        rom     ROM_GFXFILL
        addq.l  #3,d1
        addq.l  #1,d2
        moveq   #1,d3
        moveq   #5,d4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        subq.l  #2,d1
        addq.l  #2,d2
        moveq   #5,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
.chosen:
        move.w  cur_frame,d0
        cmp.w   sel,d0
        beq.s   .first
        lea     picked,a0                       ; one of the others chosen: its edge whole, no handles
        tst.b   (a0,d0.w)
        beq     .done
        bsr     frame_px
        bra     .typed
.first: bsr     frame_px
        cmp.w   editing,d0                      ; (typed in: its edge whole, no handles)
        beq.s   .typed
        move.l  #C_ACCENT,hd_col                ; its corners' handles (locked: dim), and the one it is
        tst.b   FR_LOCK(a2)                     ; turned by
        beq.s   .hcol
        move.l  #C_TEXTDIM,hd_col
.hcol:  jsr     path_draw                       ; (and the points of the curve its text lies along)
        jsr     draw_turner
        bsr     is_turned                       ; (turned: its edge whole, as it is turned)
        beq.s   .corners
        moveq   #C_ACCENT,d5
        moveq   #1,d6
        bsr     turned_rect
        jsr     turned_handles
        bra     .done
.corners:
        move.l  d1,d6
        move.l  d2,d7
        moveq   #3,d0
.handle:
        move.l  d6,d1
        btst    #0,d0
        beq.s   .hx
        move.l  d3,d1
.hx:    move.l  d7,d2
        btst    #1,d0
        beq.s   .hy
        move.l  d4,d2
.hy:    movem.l d0/d3-d4,-(sp)
        subq.l  #HANDLE/2,d1
        subq.l  #HANDLE/2,d2
        moveq   #HANDLE,d3
        moveq   #HANDLE,d4
        move.l  hd_col,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d0/d3-d4
        dbf     d0,.handle
        bra.s   .done
.typed: sub.l   d1,d3
        sub.l   d2,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The clip: D1 left, D2 top, D3 right, D4 bottom within the view and the canvas (what is drawn
; directly keeps to clip_l …)
set_clip:
        movem.l d0-d4,-(sp)
        moveq   #0,d0
        move.w  view_x,d0
        cmp.l   d0,d1
        bge.s   .left
        move.l  d0,d1
.left:  moveq   #0,d0
        move.w  view_y,d0
        cmp.l   d0,d2
        bge.s   .top
        move.l  d0,d2
.top:   moveq   #0,d0
        move.w  view_x,d0
        add.w   view_w,d0
        cmp.w   cv_w,d0
        bls.s   .wide
        move.w  cv_w,d0
.wide:  cmp.l   d0,d3
        ble.s   .right
        move.l  d0,d3
.right: moveq   #0,d0
        move.w  view_y,d0
        add.w   view_h,d0
        cmp.w   cv_h,d0
        bls.s   .high
        move.w  cv_h,d0
.high:  cmp.l   d0,d4
        ble.s   .bottom
        move.l  d0,d4
.bottom:
        cmp.l   d1,d3                           ; (nothing: an empty clip)
        bgt.s   .across
        move.l  d1,d3
.across:
        cmp.l   d2,d4
        bgt.s   .set
        move.l  d2,d4
.set:   move.w  d1,clip_l
        move.w  d2,clip_t
        move.w  d3,clip_r
        move.w  d4,clip_b
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; The clip: the view
view_clip:
        movem.l d1-d4,-(sp)
        moveq   #0,d1
        move.w  view_x,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  view_x,d3
        add.w   view_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        bsr     set_clip
        movem.l (sp)+,d1-d4
        rts

; The clip: all the canvas again
all_clip:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; A dashed rectangle D1 left, D2 top, D3 right, D4 bottom, colour D5
dashed_rect:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  d1,a0                           ; (D0 goes to every ROM call: the counter in D6)
        move.l  d2,a1
        move.l  d3,d7
        move.l  a0,d6                           ; along its top and bottom
.across:
        cmp.l   d7,d6
        bge.s   .down
        move.l  d6,d1
        move.l  a1,d2
        moveq   #3,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
        move.l  (4*4)(sp),d2                    ; (its bottom, as it was given)
        subq.l  #1,d2
        rom     ROM_GFXFILL
        addq.l  #6,d6
        bra.s   .across
.down:  move.l  a1,d6                           ; along its sides
.side:  cmp.l   (4*4)(sp),d6
        bge.s   .done
        move.l  a0,d1
        move.l  d6,d2
        moveq   #1,d3
        moveq   #3,d4
        rom     ROM_GFXFILL
        move.l  d7,d1
        subq.l  #1,d1
        rom     ROM_GFXFILL
        addq.l  #6,d6
        bra.s   .side
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; A cross from corner to corner of D1 left, D2 top, D3 right, D4 bottom (an empty picture frame)
draw_cross:
        movem.l d0-d7,-(sp)
        move.l  d3,d5                           ; its width and height
        sub.l   d1,d5
        move.l  d4,d6
        sub.l   d2,d6
        ble.s   .done
        moveq   #0,d7
.step:  cmp.l   d6,d7
        bge.s   .done
        move.l  d7,d4                           ; across = width × down / height
        muls.l  d5,d4
        divs.l  d6,d4
        movem.l d1-d2,-(sp)
        add.l   d7,d2
        move.l  #C_GUIDE,d0
        move.l  (sp),d1
        add.l   d4,d1
        bsr     plot
        move.l  (sp),d1                         ; and the other way
        add.l   d5,d1
        sub.l   d4,d1
        subq.l  #1,d1
        bsr     plot
        movem.l (sp)+,d1-d2
        addq.l  #1,d7
        bra.s   .step
.done:  movem.l (sp)+,d0-d7
        rts

; The pixel D1, D2 on the canvas set to D0's colour, if it is in the clip
plot:   movem.l d1-d2/a0,-(sp)
        cmp.w   clip_l,d1
        blt.s   .out
        cmp.w   clip_r,d1
        bge.s   .out
        cmp.w   clip_t,d2
        blt.s   .out
        cmp.w   clip_b,d2
        bge.s   .out
        move.l  cv_base,a0
        muls.l  cv_bpl,d2
        add.l   d2,a0
        move.b  d0,(a0,d1.l)
.out:   movem.l (sp)+,d1-d2/a0
        rts

; The bar at the top: the tools, the font, its size, Bold, the place, the scale
draw_bar:
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #TOP_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #TOP_H-1,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     shown_attrs                     ; → its font, bold, place, size
        bsr     draw_swatches
        lea     txt_tools,a0
        moveq   #TOOL_X,d1
        moveq   #BAR_Y,d2
        moveq   #TOOL_W,d3
        moveq   #BAR_H,d4
        moveq   #0,d5
        move.w  tool,d5
        rom     ROM_GUISEGMENTS
        moveq   #0,d0                           ; the letters' font: a button, the fonts in a menu under it
        move.b  at_font,d0
        jsr     fam_label                       ; → A0
        move.l  #FONT_X,d1
        moveq   #2*FONT_W,d3
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        movem.l d1-d5,-(sp)                     ; (a small arrow)
        move.l  #FONT_X+(2*FONT_W)-11,d1
        moveq   #BAR_Y+9,d2
        moveq   #5,d3
        moveq   #1,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #3,d3
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #1,d3
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d5
        lea     size_buf,a0                     ; its size, to type
        moveq   #-1,d5
        tst.w   size_focus
        beq.s   .field
        tst.w   blink
        bne.s   .field
        move.l  size_cur,d5
.field: move.l  #SIZE_X,d1
        moveq   #SIZE_W,d3
        rom     ROM_GUIFIELD
        movem.l d1-d5,-(sp)                     ; (a small arrow: sizes to choose from under it)
        move.l  #SIZE_X+SIZE_W-9,d1
        moveq   #BAR_Y+9,d2
        moveq   #5,d3
        moveq   #1,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #3,d3
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #1,d3
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d5
        lea     txt_pt,a0
        move.l  #SIZE_X+SIZE_W+4,d1
        moveq   #BAR_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_b,a0
        move.l  #BOLD_X,d1
        moveq   #BAR_Y,d2
        moveq   #BOLD_W,d3
        moveq   #BAR_H,d4
        moveq   #0,d5
        move.b  at_bold,d5
        rom     ROM_GUIBUTTON
        lea     txt_i,a0
        move.l  #ITAL_X,d1
        moveq   #ITAL_W,d3
        moveq   #0,d5
        move.b  at_italic,d5
        rom     ROM_GUIBUTTON
        lea     txt_aligns,a0
        move.l  #ALIGN_X,d1
        moveq   #ALIGN_W,d3
        moveq   #0,d5
        move.b  at_align,d5
        rom     ROM_GUISEGMENTS
        lea     txt_cols_l,a0
        move.l  #COLS_L,d1
        moveq   #BAR_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_cols,a0
        move.l  #COLS_X,d1
        moveq   #BAR_Y,d2
        moveq   #COLS_W,d3
        moveq   #BAR_H,d4
        moveq   #0,d5
        move.b  at_cols,d5
        subq.l  #1,d5
        rom     ROM_GUISEGMENTS
        lea     txt_zooms,a0
        move.l  #ZOOM_X,d1
        moveq   #ZOOM_W,d3
        moveq   #0,d5
        move.w  zoom,d5
        rom     ROM_GUISEGMENTS
        rts

; What the bar shows: the chosen text frame's font, bold, place and size, else those of new ones
shown_attrs:
        movem.l d0/a1-a2,-(sp)
        move.b  def_ink,at_ink                  ; its colours and lines: the frame chosen's
        move.b  def_fill,at_fill
        move.b  def_lw,at_lw
        tst.w   sel
        bmi.s   .look
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        move.b  FR_FILL(a2),at_fill
        cmp.b   #K_PICTURE,FR_KIND(a2)
        beq.s   .own
        cmp.b   #K_BOX,FR_KIND(a2)
        blo.s   .text
.own:
        move.b  FR_INK(a2),at_ink
        move.b  FR_LW(a2),at_lw
        bra.s   .look
.text:  cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .look
        bsr     head_of
        bsr     frame_at
        move.b  FR_INK(a2),at_ink
.look:  move.b  def_font,at_font
        move.b  def_bold,at_bold
        move.b  def_italic,at_italic
        move.b  def_align,at_align
        move.b  def_cols,at_cols
        move.w  def_pt,d0
        tst.w   sel
        bmi.s   .size
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        move.w  def_pt,d0
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .size
        move.b  FR_COLS(a2),at_cols             ; (its own; the letters its text's first frame's)
        moveq   #0,d0
        move.w  sel,d0
        bsr     head_of
        bsr     frame_at
        move.b  FR_FONT(a2),at_font
        move.b  FR_BOLD(a2),at_bold
        move.b  FR_ITALIC(a2),at_italic
        move.b  FR_ALIGN(a2),at_align
        jsr     at_par                          ; (typing: as the cursor's paragraph)
        move.w  FR_PT(a2),d0
        bsr     at_typed
        tst.w   editing                         ; (typing: the size and the font of the letters chosen,
        bmi.s   .size                           ; or of those typed next)
        move.l  d1,-(sp)
        jsr     look_now                        ; → D0 its points, D1 its family
        move.b  d1,at_font
        move.l  (sp)+,d1
.size:  bsr     style_ticks
        tst.w   size_focus                      ; (being typed: as it is)
        bne.s   .done
        lea     size_buf,a1
        and.l   #$FFFF,d0
        bsr     number
.done:  movem.l (sp)+,d0/a1-a2
        rts

; The foot: a message, or the frame chosen
draw_status:
        movem.l d0-d5/a0-a2,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #STATUS_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     status_buf,a1
        clr.b   (a1)
        tst.w   finding                         ; finding: the bar in its place
        beq.s   .said
        jsr     find_draw
        bra     .draw
.said:  lea     txt_linkhow,a0
        tst.w   link_mode
        bne.s   .told
        move.l  msg,d0
        beq.s   .where
        move.l  d0,a0
.told:  bsr     append
        bra     .draw
.where: jsr     paper_name                      ; A4, the frame chosen: its kind, place and size
        bsr     append
        tst.b   landscape
        beq.s   .frame
        lea     txt_lying,a0
        bsr     append
.frame: move.w  sel,d0                          ; the frame chosen: its kind, place and size
        bmi     .draw
        bsr     frame_at
        moveq   #0,d0
        move.b  FR_KIND(a2),d0
        lea     kind_names,a0
        move.l  -4(a0,d0.w*4),a0
        jsr     shape_name                      ; (a rectangle of another shape: by its name)
        bsr     append
        moveq   #0,d0
        move.w  FR_X(a2),d0
        bsr     mm
        lea     txt_comma,a0
        bsr     append
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        bsr     mm
        lea     txt_size,a0
        bsr     append
        moveq   #0,d0
        move.w  FR_W(a2),d0
        bsr     mm
        lea     txt_times,a0
        bsr     append
        moveq   #0,d0
        move.w  FR_H(a2),d0
        bsr     mm
        lea     txt_mm,a0
        bsr     append
        jsr     status_more                     ; (locked, in a group, others chosen with it)
        cmp.b   #K_PICTURE,FR_KIND(a2)          ; along an arc; turned: how far, to the left or the right
        bhi.s   .draw
        lea     txt_onarch,a0
        cmp.b   #1,FR_CURVE(a2)
        beq.s   .onarc
        lea     txt_inbowl,a0
        cmp.b   #2,FR_CURVE(a2)
        bne.s   .noarc
.onarc: bsr     append
.noarc: moveq   #0,d0
        move.w  FR_ANGLE(a2),d0
        beq.s   .draw
        lea     txt_turnl,a0
        cmp.w   #1800,d0
        bls.s   .turn
        neg.w   d0
        add.w   #3600,d0
        lea     txt_turnr,a0
.turn:  bsr     append
        bsr     mm
        lea     txt_degrees,a0
        bsr     append
.draw:  lea     status_buf,a0
        moveq   #8,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H-5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     status_buf,a1                   ; the page: < Page 2 of 5 >
        lea     txt_page,a0
        bsr     append
        moveq   #0,d0
        move.w  page,d0
        addq.l  #1,d0
        bsr     number
        lea     txt_of,a0
        bsr     append
        moveq   #0,d0
        move.w  npages,d0
        bsr     number
        lea     status_buf,a0
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #128,d1
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     prev_rect
        lea     txt_prev,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     next_rect
        lea     txt_next,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        movem.l (sp)+,d0-d5/a0-a2
        rts

; The foot's buttons: the page before, the page after → D1 … D4
prev_rect:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #156,d1
        bra.s   foot_rect
next_rect:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #30,d1
foot_rect:
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #STATUS_H-2,d2
        moveq   #22,d3
        moveq   #STATUS_H-4,d4
        rts

; Tenths of a mm D0 after A1 as millimetres: 12.5
mm:     movem.l d0-d1,-(sp)
        divul.l #10,d1:d0
        bsr     number
        move.b  #'.',(a1)+
        add.b   #'0',d1
        move.b  d1,(a1)+
        clr.b   (a1)
        movem.l (sp)+,d0-d1
        rts

; The question when it closes with changes: Save, Don't Save, Cancel
draw_ask:
        bsr     ask_box
        movem.l d1-d2,-(sp)
        move.l  #ASK_W,d3
        moveq   #ASK_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp),d1-d2
        lea     txt_ask,a0
        add.l   #16,d1
        add.l   #18,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d6
.button:
        movem.l (sp),d1-d2
        bsr     ask_button
        lea     txt_save,a0
        moveq   #1,d5
        tst.w   d6
        beq.s   .label
        moveq   #0,d5
        lea     txt_dontsave,a0
        cmp.w   #1,d6
        beq.s   .label
        lea     txt_cancel,a0
.label: rom     ROM_GUIBUTTON
        addq.w  #1,d6
        cmp.w   #3,d6
        blo.s   .button
        addq.l  #8,sp
        rts

ask_box:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #ASK_W,d1
        asr.l   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #ASK_H,d2
        asr.l   #1,d2
        rts

; Button D6 of the question → D1 … D4 (D1, D2 its box's corner first)
ask_button:
        add.l   #ASK_W-(3*(BTN_W+8)),d1
        moveq   #0,d0
        move.w  d6,d0
        mulu.w  #BTN_W+8,d0
        add.l   d0,d1
        add.l   #ASK_H-ABTN_H-14,d2
        moveq   #BTN_W,d3
        moveq   #ABTN_H,d4
        rts

; ── Text: laid out, drawn ────────────────────────────────────────────────────

; Frame A2's font (A3 at lay_font, lay_fidx) and its sizes: lay_k a font unit, lay_lh a line,
; lay_asc its ascent, lay_ad its ascent and descent (tenths of a mm, 16.16)
frame_font:
        movem.l d0-d1/a3,-(sp)
        moveq   #0,d0                           ; (its own letters: none of a letter's style, size or
        move.b  FR_FONT(a2),d0                  ; font on them)
        cmp.w   #NFAM,d0
        blo.s   .fam
        moveq   #0,d0
.fam:   move.w  d0,lay_fam
        clr.w   lay_look
        moveq   #0,d0
        bsr     style_font
        move.l  lay_font,a3
        moveq   #0,d0
        move.w  FR_PT(a2),d0
        mulu.l  #PT_DU,d0
        divu.l  #1000,d0
        move.l  d0,lay_k
        moveq   #0,d0
        move.w  FN_ASC(a3),d0
        mulu.l  lay_k,d0
        move.l  d0,lay_asc
        moveq   #0,d0
        move.w  FN_ASC(a3),d0
        add.w   FN_DESC(a3),d0
        mulu.l  lay_k,d0
        move.l  d0,lay_ad
        moveq   #0,d0
        move.w  FN_ASC(a3),d0
        add.w   FN_DESC(a3),d0
        add.w   FN_GAP(a3),d0
        mulu.l  lay_k,d0
        move.l  d0,lay_lh
        move.l  lay_k,lay_k0                    ; (its letters' own size: a raised or lowered one's is
        jsr     lift_none                       ; smaller, lift_set)
        movem.l (sp)+,d0-d1/a3
        rts

; The font of frame A2's letters of style D0 (LS_BOLD, LS_ITALIC: each turns the frame's own), in
; the family lay_fam → lay_font, lay_fidx, lay_slant, gl_font; lay_cur the style
style_font:
        movem.l d0-d2/a3,-(sp)
        and.w   #3,d0
        move.w  d0,lay_cur
        move.b  FR_BOLD(a2),d1
        eor.b   d0,d1
        and.w   #1,d1                           ; D1 bold
        move.b  FR_ITALIC(a2),d2
        lsr.b   #1,d0
        eor.b   d0,d2
        and.w   #1,d2                           ; D2 italic
        move.w  lay_fam,d0                      ; (the frame's family, or the letter's own: look_set)
        add.w   d0,d0
        add.w   d1,d0
        move.w  d0,d1
        mulu.w  #FN_SIZE,d1
        lea     fonts,a3
        tst.l   (a3,d1.l)
        bne.s   .have
        and.w   #$FFFE,d0                       ; (no bold of its own: its upright)
        move.w  d0,d1
        mulu.w  #FN_SIZE,d1
        tst.l   (a3,d1.l)
        bne.s   .have
        moveq   #0,d0                           ; (not there: the serif)
        moveq   #0,d1
.have:  add.l   d1,a3
        move.w  d2,lay_slant
        beq.s   .up
        add.w   #NFONTS,d0                      ; (its letters kept apart from the upright ones)
.up:    move.w  d0,lay_fidx
        move.w  d0,gl_font
        move.l  a3,lay_font
        movem.l (sp)+,d0-d2/a3
        rts

; The letter at byte D1 of the text A4 (A2 its first frame): the font of its style
letter_font:
        movem.l d0/a0,-(sp)
        move.l  a4,a0
        add.l   #STY,a0
        moveq   #3,d0
        and.b   (a0,d1.l),d0
        cmp.w   lay_cur,d0
        beq.s   .look
        bsr     style_font
.look:  move.b  (a0,d1.l),d0                    ; a size or a font of its own
        and.w   #LS_LOOK,d0
        cmp.w   lay_look,d0
        beq.s   .lift
        jsr     look_set
.lift:  moveq   #LS_SUPER+LS_SUB,d0             ; raised or lowered: its size and its baseline
        and.b   (a0,d1.l),d0
        cmp.w   lay_lift,d0
        beq.s   .done
        jsr     lift_set
.done:  movem.l (sp)+,d0/a0
        rts

; Frame D0's text laid out, with the rest of the frames it runs through: its lines (lines, nlines),
; each put in the next column of its frame, or the next frame's first column, that has room for it
; (LN_FRAME, LN_X, LN_Y, LN_COLW); lay_head the first of those frames (which has the text and its
; letters, frame_font's sizes set from it); FR_OVER set on the last when not all of it fits. Laid out
; again only after something changed (lay_ok)
layout: movem.l d0-d7/a0-a4,-(sp)
        bsr     head_of
        tst.w   lay_ok
        beq.s   .anew
        cmp.w   lay_head,d0
        bne.s   .anew
        move.w  pg_num,d1
        cmp.w   lay_pg,d1
        bne.s   .anew
        move.w  editing,d1                      ; (a frame along an arc is laid out as any other while
        cmp.w   lay_ed,d1                       ; it is typed in, and along its arc when printed)
        bne.s   .anew
        move.w  printing,d1
        cmp.w   lay_pr,d1
        beq     .done
.anew:  move.w  d0,lay_head
        move.w  pg_num,lay_pg
        move.w  editing,lay_ed
        move.w  printing,lay_pr
        move.w  #1,lay_ok
        move.w  #1,arc_lines                    ; (along an arc: in one line, if it fits in it)
        moveq   #MAX_FRAMES,d2                  ; FR_OVER cleared along them
.clr:   bsr     frame_at
        clr.b   FR_OVER(a2)
        moveq   #0,d0
        move.b  FR_NEXT(a2),d0
        beq.s   .cleared
        subq.l  #1,d0
        dbf     d2,.clr
.cleared:
        moveq   #0,d0
        move.w  lay_head,d0
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4                           ; A4 its text
        bsr     frame_font
        clr.w   nlines
        move.l  lay_font,a3
        tst.l   FN_DATA(a3)
        beq     .done
        moveq   #0,d6
        move.w  FR_LEN(a2),d6                   ; D6 its length
        move.w  lay_head,lay_bf                 ; the first box: its first frame's first column
        clr.w   lay_bc
        move.w  #MAX_FRAMES*MAX_COLS,lay_guard
        bsr     box_set
        lea     lines,a1
        moveq   #0,d5                           ; D5 where the line starts
.line:  cmp.w   #MAX_LINES,nlines
        bhs     .over
        move.l  lay_top,d2                      ; its top in the box
        move.l  d2,d3
        add.l   lay_ad,d3
        cmp.l   lay_bh,d3
        bls.s   .room
        bsr     next_box                        ; no room: in the next box
        bne     .over
        bra     .line
.room:  bsr     row_span                        ; → lay_rx, lay_rw: what of the row text can have
        jsr     par_indent                      ; (less what its paragraph is in from the column's left)
        cmp.l   #WRAP_MIN<<16,lay_rw
        bge.s   .wide
        move.l  lay_rw,d7                       ; (narrowed by a frame: too narrow, the next row)
        cmp.l   lay_bw,d7
        beq.s   .wide
.down:  move.l  lay_lh,d7
        add.l   d7,lay_top
        bra     .line
.wide:  move.l  lay_rw,d7
        move.l  d5,lay_from
        bsr     lay_line                        ; → D5 the next one's start, D1 = 1 the text's end
        jsr     line_tall                       ; → LN_ASC, LN_AD, LN_H: as tall as its letters
        tst.w   lay_arc                         ; (along an arc: the one line, whatever its letters)
        bne     .fits
        move.l  LN_AD(a1),d3
        cmp.l   lay_ad,d3                       ; letters larger than the frame's own in it: has the
        bls.s   .fits                           ; box room for it still, and is its row as wide?
        add.l   d2,d3
        cmp.l   lay_bh,d3
        bls.s   .tall
        move.l  lay_from,d5
        bsr     next_box
        bne     .over
        bra     .line
.tall:  move.l  lay_rx,d0
        move.l  lay_rw,d4
        bsr     row_span
        jsr     par_again
        cmp.l   lay_rx,d0
        bne.s   .again
        cmp.l   lay_rw,d4
        beq.s   .fits
.again: move.l  lay_from,d5                     ; (not as wide: broken again in what it has)
        cmp.l   #WRAP_MIN<<16,lay_rw
        bge.s   .redo
        move.l  lay_rw,d7
        cmp.l   lay_bw,d7
        bne     .down
.redo:  move.l  lay_rw,d7
        bsr     lay_line
        jsr     line_tall
.fits:  move.w  lay_bf,LN_FRAME(a1)
        move.l  lay_rx,LN_X(a1)
        move.l  lay_off,LN_OFF(a1)
        move.l  LN_H(a1),d0
        add.l   d0,lay_top
        add.l   lay_by,d2
        move.l  d2,LN_Y(a1)
        move.l  lay_rw,LN_COLW(a1)
        lea     LN_SIZE(a1),a1
        addq.w  #1,nlines
        tst.l   d1
        beq     .line
        bra.s   .done
.over:  jsr     arc_more                        ; along an arc: in a line more, if there is room for it
        bne     .cleared
        moveq   #0,d0                           ; not all of it fits: its last frame marked
        move.w  lay_head,d0
        moveq   #MAX_FRAMES,d2
.last:  bsr     frame_at
        moveq   #0,d0
        move.b  FR_NEXT(a2),d0
        beq.s   .mark
        subq.l  #1,d0
        dbf     d2,.last
.mark:  move.b  #1,FR_OVER(a2)
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The row from D2 (its top in the box) to D3 (its bottom; tenths of a mm, 16.16) of the box being
; filled: what of it text can have (lay_rx, lay_rw), kept WRAP_GAP from each picture or rectangle on
; its page that text flows around; where one is in the way, the wider side of it
row_span:
        movem.l d0-d7/a2,-(sp)
        move.l  lay_bx,d4                       ; D4 its left, D5 its right
        move.l  d4,d5
        add.l   lay_bw,d5
        add.l   lay_by,d2                       ; D2, D3 its top and bottom on the page
        add.l   lay_by,d3
        moveq   #0,d0
        move.w  lay_bf,d0
        bsr     frame_at
        tst.w   FR_ANGLE(a2)                    ; (a frame turned: its lines are not where its box is,
        bne     .done                           ; and flow round nothing)
        tst.b   FR_CURVE(a2)                    ; (nor is the line along an arc)
        bne     .done
        move.b  FR_PAGE(a2),d6                  ; D6 its frame's page
        moveq   #0,d7                           ; D7 each frame
.each:  cmp.w   nz,d7
        bhs     .done
        move.l  d7,d0
        bsr     frame_at
        tst.b   FR_WRAP(a2)
        beq     .next
        moveq   #0,d0                           ; on its page (a master's: on the page shown)
        move.b  FR_PAGE(a2),d0
        moveq   #0,d1
        move.b  d6,d1
        cmp.b   #EVERY_R,d1
        blo.s   .tp
        move.w  show_page,d1
.tp:    bsr     page_has
        bne     .next
.page:  moveq   #0,d0                           ; its top and bottom, the gap round it
        move.w  FR_Y(a2),d0
        sub.l   #WRAP_GAP,d0
        swap    d0
        cmp.l   d0,d3
        ble     .next
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        add.w   FR_H(a2),d0
        add.l   #WRAP_GAP,d0
        swap    d0
        cmp.l   d0,d2
        bge     .next
        cmp.b   #K_PICTURE,FR_KIND(a2)          ; a picture: round its own shape
        bne.s   .box
        tst.l   FR_PLEN(a2)
        beq.s   .box
        bsr     shape_span
        bmi     .next
        bra.s   .lr
.box:   moveq   #0,d0                           ; its left and right
        move.w  FR_X(a2),d0
        sub.l   #WRAP_GAP,d0
        swap    d0
        moveq   #0,d1
        move.w  FR_X(a2),d1
        add.w   FR_W(a2),d1
        add.l   #WRAP_GAP,d1
        swap    d1
.lr:    cmp.l   d1,d4
        bge.s   .next
        cmp.l   d0,d5
        ble.s   .next
        movem.l d0-d1,-(sp)                     ; in the way: the wider side of it
        sub.l   d4,d0                           ; (left of it)
        move.l  d5,d1
        sub.l   4(sp),d1                        ; (right of it)
        cmp.l   d1,d0
        movem.l (sp)+,d0-d1
        blt.s   .right
        move.l  d0,d5
        bra.s   .next
.right: move.l  d1,d4
.next:  addq.l  #1,d7
        bra     .each
.done:  move.l  d4,lay_rx
        sub.l   d4,d5
        bpl.s   .wok
        moveq   #0,d5
.wok:   move.l  d5,lay_rw
        movem.l (sp)+,d0-d7/a2
        rts

; Laid out again at the next layout
dirty:  clr.w   lay_ok
        movem.l d0/a0,-(sp)                     ; (the pictures' shapes found again)
        lea     shape_ok,a0
        moveq   #(MAX_FRAMES/4)-1,d0
.sh:    clr.l   (a0)+
        dbf     d0,.sh
        movem.l (sp)+,d0/a0
        rts

; Picture frame A2 (number D7) in the way of the row from D2 to D3 (16.16, on the page)? → D0, D1 the
; left and right of what of its shape is there, WRAP_GAP round it (16.16); N set if none of it is
shape_span:
        movem.l d2-d7/a0-a1,-(sp)
        bsr     shape_of                        ; → A1 its rows' left and right (SH_N each)
        move.l  d7,d0
        bsr     pic_of
        moveq   #0,d6
        move.w  18(a0),d6                       ; its own width and height
        beq     .none
        moveq   #0,d7
        move.w  20(a0),d7
        beq     .none
        moveq   #0,d4                           ; D4, D5 its size drawn in the frame, as draw_picture
        move.w  FR_W(a2),d4
        beq     .none
        moveq   #0,d5
        move.w  FR_H(a2),d5
        beq     .none
        move.l  d4,d0
        mulu.l  d7,d0
        divu.l  d6,d0                           ; as wide as the frame …
        cmp.l   d5,d0
        bls.s   .wide
        move.l  d5,d4                           ; … or as high
        mulu.l  d6,d4
        divu.l  d7,d4
        bra.s   .sized
.wide:  move.l  d0,d5
.sized: tst.l   d4
        beq     .none
        tst.l   d5
        beq     .none
        moveq   #0,d6                           ; D6, D7 its top left
        move.w  FR_W(a2),d6
        sub.l   d4,d6
        asr.l   #1,d6
        moveq   #0,d0
        move.w  FR_X(a2),d0
        add.l   d0,d6
        moveq   #0,d7
        move.w  FR_H(a2),d7
        sub.l   d5,d7
        asr.l   #1,d7
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        add.l   d0,d7
        swap    d2                              ; the row, WRAP_GAP more each way: its rows of the shape
        ext.l   d2
        sub.l   #WRAP_GAP,d2
        add.l   #$FFFF,d3
        swap    d3
        ext.l   d3
        add.l   #WRAP_GAP,d3
        sub.l   d7,d2                           ; (from its top)
        sub.l   d7,d3
        bmi     .none
        cmp.l   d5,d2
        bge     .none
        muls.l  #SH_N,d2
        divs.l  d5,d2
        bpl.s   .r0
        moveq   #0,d2
.r0:    muls.l  #SH_N,d3
        divs.l  d5,d3
        cmp.l   #SH_N-1,d3
        ble.s   .r1
        moveq   #SH_N-1,d3
.r1:    moveq   #-1,d0                          ; D0 the leftmost, D1 the rightmost
        move.l  #SH_N,d0
        moveq   #-1,d1
.row:   cmp.l   d3,d2
        bgt.s   .rows
        moveq   #0,d7
        move.b  (a1,d2.l*2),d7
        cmp.b   #$FF,d7
        beq.s   .rnext                          ; (an empty row)
        cmp.l   d0,d7
        bhs.s   .lok
        move.l  d7,d0
.lok:   moveq   #0,d7
        move.b  1(a1,d2.l*2),d7
        cmp.l   d1,d7
        ble.s   .rnext
        move.l  d7,d1
.rnext: addq.l  #1,d2
        bra.s   .row
.rows:  tst.l   d1
        bmi.s   .none
        mulu.l  d4,d0                           ; its left and right on the page
        divu.l  #SH_N,d0
        add.l   d6,d0
        sub.l   #WRAP_GAP,d0
        addq.l  #1,d1
        mulu.l  d4,d1
        divu.l  #SH_N,d1
        add.l   d6,d1
        add.l   #WRAP_GAP,d1
        swap    d0
        clr.w   d0
        swap    d1
        clr.w   d1
        movem.l (sp)+,d2-d7/a0-a1
        tst.l   d1                              ; (N clear)
        rts
.none:  movem.l (sp)+,d2-d7/a0-a1
        moveq   #-1,d0                          ; (N set)
        rts

; Picture frame A2's (number D7) shape: its picture drawn SH_N × SH_N, each row's leftmost and rightmost
; pixel with ink (255, 0: none) → A1, found once after each change
shape_of:
        movem.l d0-d4/a0/a2,-(sp)
        move.l  d7,d0
        mulu.w  #SH_N*2,d0
        lea     shapes,a1
        add.l   d0,a1
        lea     shape_ok,a0
        tst.b   (a0,d7.l)
        bne     .done
        st      (a0,d7.l)
        move.l  a1,-(sp)
        lea     shape_bm,a0                     ; drawn, every grey as ink
        move.l  a0,pic_bm
        move.w  #SH_N,pic_dw
        move.w  #SH_N,pic_dh
        move.w  #(SH_N*SH_N/4)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        lea     pic_ramp,a0
        moveq   #16,d0
.ramp:  move.b  #1,(a0)+
        dbf     d0,.ramp
        move.l  d7,d0
        bsr     pic_of
        move.l  FR_PLEN(a2),d0
        bsr     render_pic
        move.l  (sp)+,a1
        lea     shape_bm,a0
        move.l  a1,a2
        moveq   #SH_N-1,d4                      ; each row: its first and last with ink
.row:   moveq   #-1,d1
        moveq   #-1,d2
        moveq   #0,d0
.col:   tst.b   (a0,d0.w)
        beq.s   .ncol
        tst.l   d1
        bpl.s   .last
        move.l  d0,d1
.last:  move.l  d0,d2
.ncol:  addq.w  #1,d0
        cmp.w   #SH_N,d0
        blo.s   .col
        tst.l   d1
        bpl.s   .ink
        move.b  #$FF,(a2)+
        clr.b   (a2)+
        bra.s   .nrow
.ink:   move.b  d1,(a2)+
        move.b  d2,(a2)+
.nrow:  lea     SH_N(a0),a0
        dbf     d4,.row
.done:  movem.l (sp)+,d0-d4/a0/a2
        rts

; A line of the text A4 (D6 bytes) from its byte D5, D7 wide (tenths of a mm, 16.16), into A1 → D5
; the next line's first byte, D1 = 1 if it is the text's last
lay_line:
        movem.l d0/d2-d4/a0,-(sp)
        move.w  d5,LN_START(a1)
        moveq   #0,d4                           ; D4 its width so far
        moveq   #-1,d3                          ; D3 its last space (−1 none), D2 the width before it
        moveq   #0,d2
        clr.w   lay_sp
        clr.w   lay_spl
        clr.w   lay_tab
        move.l  lay_rx,d0                       ; (tab stops: from its column's left)
        sub.l   lay_bx,d0
        move.l  d0,lay_off
        move.l  d5,d1                           ; D1 the byte
.char:  cmp.l   d6,d1
        bhs     .ends
        bsr     letter_font
        lea     (a4,d1.l),a0
        bsr     utf8_next                       ; → D0 the letter, A0 after it
        cmp.l   #10,d0
        beq     .para
        cmp.l   #9,d0
        bne.s   .space
        move.l  d1,d3                           ; a tab: the line may break after it, and it goes on
        move.l  d4,d2                           ; at the next tab stop. A line with one is not made
        clr.w   lay_sp                          ; to fill its width (its spaces counted none)
        clr.w   lay_spl
        move.w  #1,lay_tab
        move.l  d4,d0
        add.l   lay_off,d0
        jsr     tab_lay                         ; (to its stop; text centred on it or ending at it: before it)
        sub.l   lay_off,d0
        move.l  d0,d4
        bra     .next
.space: cmp.l   #32,d0
        bne.s   .letter
        move.l  d1,d3                           ; a space: the line may break after it
        move.l  d4,d2
        move.w  lay_sp,lay_spl
        tst.w   lay_tab
        bne.s   .still
        addq.w  #1,lay_sp
.still: bsr     char_adv
        add.l   d0,d4
        bra.s   .next
.letter:
        jsr     lay_letter                      ; (its advance; a soft hyphen: none, and a place to break at)
        move.l  d0,lay_adv
        add.l   d0,d4
        cmp.l   d7,d4
        bls.s   .next
        cmp.l   d5,d1                           ; its first letter: kept, however wide
        beq.s   .next
        sub.l   lay_adv,d4
        tst.l   d3
        bmi.s   .word
        jsr     lay_end                         ; broken after its last space, or soft hyphen
        move.l  d2,LN_WIDTH(a1)
        move.w  lay_spl,LN_SPACES(a1)
        move.l  d3,d5
        addq.l  #1,d5
        bra.s   .broke
.word:  move.w  d1,LN_END(a1)                   ; no space: the word broken
        move.l  d4,LN_WIDTH(a1)
        move.w  lay_sp,LN_SPACES(a1)
        move.l  d1,d5
.broke: move.w  d5,LN_NEXT(a1)
        clr.w   LN_LAST(a1)
        moveq   #0,d1
        bra.s   .done
.next:  move.l  a0,d1
        sub.l   a4,d1
        bra     .char
.para:  move.w  d1,LN_END(a1)                   ; a line feed: the paragraph's end
        move.l  d4,LN_WIDTH(a1)
        move.w  lay_sp,LN_SPACES(a1)
        move.l  a0,d5
        sub.l   a4,d5
        move.w  d5,LN_NEXT(a1)
        move.w  #1,LN_LAST(a1)
        moveq   #0,d1
        bra.s   .done
.ends:  move.w  d6,LN_END(a1)                   ; the text's end: its last line
        move.l  d4,LN_WIDTH(a1)
        move.w  lay_sp,LN_SPACES(a1)
        move.w  d6,LN_NEXT(a1)
        move.w  #1,LN_LAST(a1)
        move.l  d6,d5
        moveq   #1,d1
.done:  movem.l (sp)+,d0/d2-d4/a0
        rts

; The box lay_bf (a frame), lay_bc (its column): lay_bx, lay_by its corner, lay_bw, lay_bh its size
; (tenths of a mm, 16.16), lay_cols the frame's columns; no lines in it yet
box_set:
        movem.l d0-d4/a2,-(sp)
        moveq   #0,d0
        move.w  lay_bf,d0
        bsr     frame_at
        moveq   #0,d1
        move.b  FR_COLS(a2),d1                  ; its columns, 1–4
        bne.s   .some
        moveq   #1,d1
.some:  cmp.w   #MAX_COLS,d1
        bls.s   .cols
        moveq   #MAX_COLS,d1
.cols:  move.w  d1,lay_cols
        move.l  #GUTTER<<16,d4                  ; D4 the gap between them
        moveq   #0,d2
        move.w  FR_W(a2),d2
        move.l  d1,d3
        subq.l  #1,d3
        mulu.w  #GUTTER,d3
        sub.l   d3,d2                           ; its width but the gaps
        bgt.s   .wide
        moveq   #0,d2                           ; (too narrow for them: no gaps)
        move.w  FR_W(a2),d2
        moveq   #0,d4
.wide:  swap    d2
        divu.l  d1,d2
        move.l  d2,lay_bw                       ; a column's width
        add.l   d4,d2
        moveq   #0,d0
        move.w  lay_bc,d0
        mulu.l  d0,d2
        moveq   #0,d0
        move.w  FR_X(a2),d0
        swap    d0
        add.l   d0,d2
        move.l  d2,lay_bx
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        swap    d0
        move.l  d0,lay_by
        moveq   #0,d0
        move.w  FR_H(a2),d0
        swap    d0
        move.l  d0,lay_bh
        clr.w   lay_arc
        jsr     arc_box                         ; (along an arc: one line, as long as the arc)
        clr.l   lay_top
        movem.l (sp)+,d0-d4/a2
        rts

; The next box: the frame's next column, or the first of the frame its text goes on in → Z set;
; Z clear: there is none
next_box:
        movem.l d0/a2,-(sp)
        subq.w  #1,lay_guard
        bmi.s   .none
        move.w  lay_bc,d0
        addq.w  #1,d0
        cmp.w   lay_cols,d0
        bhs.s   .frame
        move.w  d0,lay_bc
        bra.s   .set
.frame: moveq   #0,d0
        move.w  lay_bf,d0
        bsr     frame_at
        moveq   #0,d0
        move.b  FR_NEXT(a2),d0
        beq.s   .none
        subq.w  #1,d0
        move.w  d0,lay_bf
        clr.w   lay_bc
.set:   bsr     box_set
        moveq   #0,d0
        movem.l (sp)+,d0/a2                     ; (Z set: from moveq)
        rts
.none:  moveq   #1,d0
        movem.l (sp)+,d0/a2                     ; (Z clear)
        rts

; Frame D0 → D0 the frame whose text goes on in it, −1 none (N set)
prev_of:
        movem.l d1/a2,-(sp)
        move.l  d0,d1
        addq.w  #1,d1                           ; (its slot + 1, as FR_NEXT has it)
        moveq   #0,d0
.each:  cmp.w   #MAX_FRAMES,d0
        bhs.s   .none
        bsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        cmp.b   FR_NEXT(a2),d1
        beq.s   .done
.next:  addq.w  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a2
        tst.l   d0
        rts

; Frame D0 → D0 the first of the frames its text runs through (it, if it is not linked to)
head_of:
        movem.l d1-d2,-(sp)
        and.l   #$FFFF,d0
        moveq   #MAX_FRAMES,d2
.up:    move.l  d0,d1
        bsr     prev_of
        bmi.s   .top
        dbf     d2,.up
.top:   move.l  d1,d0
        movem.l (sp)+,d1-d2
        rts

; The code point D0 → D0 its advance (tenths of a mm, 16.16): 1 is the page's number, its digits
char_adv:
        cmp.l   #1,d0
        beq.s   .num
        cmp.l   #2,d0
        beq.s   .num
        bsr     glyph_of
        bra     advance
.num:   movem.l d1/a0,-(sp)
        bsr     pg_digits
        moveq   #0,d1
.dig:   moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .sum
        bsr     glyph_of
        bsr     advance
        add.l   d0,d1
        bra.s   .dig
.sum:   move.l  d1,d0
        movem.l (sp)+,d1/a0
        rts

; The page's number (pg_num) as digits (D0 = 1) or Roman numerals (D0 = 2) → A0
pg_digits:
        movem.l d1-d2/a1-a3,-(sp)
        lea     pgnum_buf,a1
        cmp.l   #2,d0
        beq.s   .roman
        moveq   #0,d0
        move.w  pg_num,d0
        bsr     number
        bra.s   .done
.roman: moveq   #0,d1
        move.w  pg_num,d1
        lea     roman_vals,a2
        lea     roman_marks,a3
.val:   move.w  (a2)+,d2
        beq.s   .end
.take:  cmp.w   d2,d1
        blo.s   .nextv
        sub.w   d2,d1
        move.l  a3,a0
.cp:    move.b  (a0)+,d0
        beq.s   .take
        move.b  d0,(a1)+
        bra.s   .cp
.nextv: addq.l  #4,a3
        bra.s   .val
.end:   clr.b   (a1)
.done:  lea     pgnum_buf,a0
        movem.l (sp)+,d1-d2/a1-a3
        rts

; Line A1 (frame A2 its text's first: its place) → D0 where it starts across, D1 what each space
; grows (tenths of a mm, 16.16)
line_origin:
        movem.l d2-d3,-(sp)
        jsr     par_use                         ; (its paragraph's format: par_al, and how its letters are)
        move.l  LN_X(a1),d0                     ; its column
        moveq   #0,d1
        move.l  LN_COLW(a1),d2
        sub.l   LN_WIDTH(a1),d2                 ; what is left over
        ble.s   .done
        move.b  par_al,d3
        cmp.b   #1,d3
        bne.s   .right
        lsr.l   #1,d2
        add.l   d2,d0
        bra.s   .done
.right: cmp.b   #2,d3
        bne.s   .just
        add.l   d2,d0
        bra.s   .done
.just:  cmp.b   #3,d3
        bne.s   .done
        tst.w   LN_LAST(a1)
        bne.s   .done
        moveq   #0,d3
        move.w  LN_SPACES(a1),d3
        beq.s   .done
        divu.l  d3,d2
        move.l  d2,d1
.done:  move.l  d0,d2                           ; (where its tab stops are counted from: tab_adv)
        sub.l   LN_OFF(a1),d2
        move.l  d2,tab_org
        movem.l (sp)+,d2-d3
        rts

; A tab with the pen at D3 in the line line_origin last gave → D0 what it advances: to its next stop
tab_adv:
        moveq   #0,d0
        move.w  LN_END(a1),d0                   ; (what follows it: up to its line's end)
        move.l  d0,tab_lim
        move.l  d3,d0
        sub.l   tab_org,d0
        move.l  d0,-(sp)
        bsr     tab_stop
        jsr     tab_fit                         ; (a stop text is centred on or ends at: as much before it)
        sub.l   (sp)+,d0
        rts

; D0 a place from a column's left (tenths of a mm, 16.16), A2 the text's first frame → D0 the tab
; stop after it: the next of the frame's own, past them the next whole centimetre
tab_stop:
        movem.l d1-d3/a0,-(sp)
        move.l  d0,tab_pen                      ; (tab_fit's: where the pen was, and the stop's kind)
        clr.w   tab_kind
        moveq   #0,d2
        move.b  FR_TABN(a2),d2
        lea     FR_TABS(a2),a0
        bra.s   .next
.each:  move.w  (a0)+,d3
        moveq   #0,d1
        move.w  d3,d1
        and.w   #TAB_AT,d1
        swap    d1
        cmp.l   d0,d1
        bhi.s   .kind
.next:  dbf     d2,.each
        move.l  #TAB_EVERY<<16,d3
        move.l  d0,d1
        divu.l  d3,d1
        addq.l  #1,d1
        mulu.l  d3,d1
        bra.s   .found
.kind:  rol.w   #2,d3
        and.w   #3,d3
        move.w  d3,tab_kind
.found: move.l  d1,d0
        movem.l (sp)+,d1-d3/a0
        rts

; The tab stops of the frame at A1 given to the one at A2, and its letters' own sizes and fonts
tabs_give:
        jsr     pars_give                       ; (and its paragraphs' formats)
        movem.l d0/a1-a2,-(sp)
        moveq   #NLOOKS-1,d0
.look:  move.w  FR_LOOKS(a1,d0.w*2),FR_LOOKS(a2,d0.w*2)
        dbf     d0,.look
        move.b  FR_TABN(a1),FR_TABN(a2)
        lea     FR_TABS(a1),a1
        lea     FR_TABS(a2),a2
        moveq   #MAX_TABS-1,d0
.each:  move.w  (a1)+,(a2)+
        dbf     d0,.each
        movem.l (sp)+,d0/a1-a2
        rts

; Line A1 of frame A2, text A4: D2 a byte in it → D0 its place across (tenths of a mm, 16.16)
pos_x:  movem.l d1-d4/a0,-(sp)
        bsr     line_origin
        jsr     arc_even                        ; (justified along an arc: a gap after each letter)
        move.l  d0,d3
        move.l  d1,d4
        moveq   #0,d1
        move.w  LN_START(a1),d1
.each:  cmp.l   d2,d1
        bhs.s   .done
        moveq   #0,d0
        move.w  LN_END(a1),d0
        cmp.l   d0,d1
        bhs.s   .done
        bsr     letter_font
        lea     (a4,d1.l),a0
        bsr     utf8_next
        cmp.l   #9,d0
        bne.s   .space
        bsr     tab_adv
        bra.s   .add
.space: cmp.l   #32,d0
        bne.s   .adv
        add.l   d4,d3
.adv:   cmp.l   #2,d0
        bls.s   .num
        add.l   pos_gap,d3
.num:   bsr     char_adv
.add:   add.l   d0,d3
        move.l  a0,d1
        sub.l   a4,d1
        bra.s   .each
.done:  move.l  d3,d0
        movem.l (sp)+,d1-d4/a0
        rts

; Line A1 of frame A2, text A4: D2 a place across (tenths of a mm, 16.16) → D0 the byte nearest it
x_pos:  movem.l d1-d6/a0,-(sp)
        bsr     line_origin
        jsr     arc_even
        move.l  d0,d3
        move.l  d1,d4
        moveq   #0,d1
        move.w  LN_START(a1),d1
        moveq   #0,d6
        move.w  LN_END(a1),d6
.each:  cmp.l   d6,d1
        bhs     .done
        bsr     letter_font
        lea     (a4,d1.l),a0
        bsr     utf8_next
        move.l  d0,d5
        cmp.l   #9,d0
        bne.s   .let
        bsr     tab_adv
        bra.s   .half
.let:   bsr     char_adv
        cmp.l   #2,d5
        bls.s   .half
        add.l   pos_gap,d0
        cmp.l   #32,d5
        bne.s   .half
        add.l   d4,d0
.half:  move.l  d0,d5
        lsr.l   #1,d5
        add.l   d3,d5
        cmp.l   d2,d5                           ; its middle past the place: before it
        bgt.s   .done
        add.l   d0,d3
        move.l  a0,d1
        sub.l   a4,d1
        bra.s   .each
.done:  move.l  d1,d0
        movem.l (sp)+,d1-d6/a0
        rts

; (laid out) → D0 the line the cursor is in
cursor_line:
        movem.l d1-d2/a1,-(sp)
        lea     lines,a1
        moveq   #0,d0
        moveq   #0,d1
.each:  addq.w  #1,d1
        cmp.w   nlines,d1
        bhs.s   .done
        lea     LN_SIZE(a1),a1
        move.w  LN_START(a1),d2
        cmp.w   cur,d2
        bhi.s   .done
        move.w  d1,d0
        bra.s   .each
.done:  movem.l (sp)+,d1-d2/a1
        rts

; Line D0 → A1
line_at:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        mulu.l  #LN_SIZE,d0
        lea     lines,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; Frame D0, a text frame: the lines of its text that are in it, and the cursor if it is there
draw_text_frame:
        movem.l d0-d7/a0-a4,-(sp)
        move.w  d0,d7                           ; D7 the frame
        clr.w   rot_a                           ; turned: its letters turned about its middle, seen
        clr.w   gl_rot                          ; beyond its own rectangle too, and no ground
        jsr     arc_frame                       ; (along an arc, arc_on: seen beyond it too)
        bsr     turn_of
        bne.s   .turn
        tst.w   arc_on
        beq.s   .level
        bra.s   .open
.turn:  bsr     turn_set
        move.w  d1,rot_a
        move.w  d1,gl_rot
.open:  tst.w   printing
        beq.s   .seen
        clr.w   clip_l
        clr.w   clip_t
        move.w  cv_w,clip_r
        move.w  cv_h,clip_b
        bra.s   .level
.seen:  bsr     view_clip
.level: moveq   #0,d1                           ; (its ground)
        move.b  FR_FILL(a2),d1
        subq.l  #1,d1
        tst.w   rot_a
        beq.s   .ground
        moveq   #-1,d1
.ground:
        move.l  d1,-(sp)
        bsr     layout
        jsr     arc_ready                       ; (along an arc: the arc of this frame, D7)
        moveq   #0,d0
        move.w  lay_head,d0
        bsr     frame_at                        ; A2 its text's first frame: the letters
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        move.l  (sp)+,d1
        jsr     fx_ramps                        ; (a shadow's and the ground's, if it has letters shadowed)
        bsr     make_ramp
        move.l  #ink_ramp,ramp_at
        clr.l   sel_lo                          ; the letters chosen in it, if it is typed in: sel_lo
        clr.l   sel_hi                          ; up to sel_hi, on a ground of their own
        move.w  editing,d0
        cmp.w   lay_head,d0
        bne.s   .nosel
        tst.w   printing
        bne.s   .nosel
        bsr     sel_range
        beq.s   .nosel
        move.l  d0,sel_lo
        move.l  d1,sel_hi
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        moveq   #-2,d1
        bsr     make_ramp
.nosel: moveq   #0,d0
        move.w  lay_head,d0
        bsr     text_of
        move.l  a0,a4
        move.l  lay_font,a3
        tst.l   FN_DATA(a3)
        beq     .done
        bsr     em_of                           ; → gl_em, gl_font
        moveq   #0,d6                           ; each line in it
.line:  cmp.w   nlines,d6
        bhs     .cursor
        move.l  d6,d0
        bsr     line_at
        cmp.w   LN_FRAME(a1),d7
        bne     .lined
        move.l  LN_Y(a1),d0                     ; its baseline
        add.l   LN_ASC(a1),d0
        move.l  d0,base_du
        bsr     px_y
        move.w  d0,base_px
        bsr     sel_bar                         ; (the ground of the letters chosen in it)
        bsr     line_origin                     ; → D0 across, D1 a space's growth
        move.l  d0,d3
        move.l  d1,d4
        jsr     arc_line                        ; (along an arc: where the arc starts, and the gap between
                                                ; its letters if they are spread along it)
        moveq   #0,d1
        move.w  LN_START(a1),d1
        moveq   #0,d5
        move.w  LN_END(a1),d5
        clr.w   under_on
.char:  jsr     under_flush                     ; (the line under the letter before, if it is underlined)
        cmp.l   d5,d1
        bhs     .lined
        bsr     letter_font
        jsr     under_mark                      ; (underlined: its line from here)
        move.l  #ink_ramp,ramp_at
        cmp.l   sel_lo,d1
        blo.s   .unsel
        cmp.l   sel_hi,d1
        bhs.s   .unsel
        move.l  #sel_ramp,ramp_at
.unsel: lea     (a4,d1.l),a0
        bsr     utf8_next
        move.l  a0,d1
        sub.l   a4,d1                           ; (the next one's place)
        cmp.l   #1,d0
        beq.s   .num
        cmp.l   #2,d0
        beq.s   .num
        cmp.l   #9,d0                           ; a tab: on to its stop
        bne.s   .space
        bsr     tab_adv
        add.l   d0,d3
        bra     .char
.space: cmp.l   #32,d0
        bne.s   .glyph
        add.l   d4,d3
.glyph: bsr     glyph_of
        move.l  d0,d2                           ; the letter
        bmi.s   .char
        bsr     pen_px
        jsr     draw_fx                         ; D0 the pen, D2 the letter (hollow, shadowed: as its paragraph)
        move.l  d2,d0
        bsr     advance
        add.l   d0,d3
        add.l   arc_gap,d3
        bra     .char
.num:   movem.l d1/a0,-(sp)                     ; the page's number: its digits
        bsr     pg_digits
.digit: moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .numd
        bsr     glyph_of
        move.l  d0,d2
        bmi.s   .digit
        bsr     pen_px
        jsr     draw_fx
        move.l  d2,d0
        bsr     advance
        add.l   d0,d3
        bra.s   .digit
.numd:  movem.l (sp)+,d1/a0
        bra     .char
.lined: jsr     soft_hy                         ; (broken at a soft hyphen: a hyphen there)
        addq.w  #1,d6
        bra     .line
.cursor:
        move.w  editing,d0                      ; the cursor, blinking, if it is in this frame
        cmp.w   lay_head,d0
        bne     .done
        tst.w   blink
        bne     .done
        tst.w   infront
        beq     .done
        bsr     cursor_line
        cmp.w   nlines,d0
        bhs     .done
        bsr     line_at
        cmp.w   LN_FRAME(a1),d7
        bne     .done
        moveq   #0,d2
        move.w  cur,d2
        tst.w   arc_on
        beq.s   .upright
        jsr     arc_cursor                      ; (along an arc: across it)
        bra.s   .done
.upright:
        bsr     pos_x
        bsr     px_x
        move.l  d0,d5                           ; across
        move.l  LN_Y(a1),d0
        move.l  d0,d4
        bsr     px_y
        move.l  d0,d6                           ; its top …
        move.l  d4,d0
        add.l   LN_AD(a1),d0
        bsr     px_y                            ; … and bottom
        move.l  d0,d4
        sub.l   d6,d4
        bgt.s   .tall
        moveq   #1,d4
.tall:  move.l  d5,d1
        move.l  d6,d2
        moveq   #1,d3
        moveq   #C_BLACK,d5
        rom     ROM_GFXFILL
.done:  clr.w   gl_rot
        clr.w   rot_a
        clr.w   arc_on
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The pen at D3 across (tenths of a mm, 16.16) on the baseline base_du → D0 its pixel across (and
; base_px its pixel down): turned about the frame's middle if the frame is (rot_a); along an arc
; (arc_on) the letter D2 where the arc has it, turned as it stands there (arc_pen)
pen_px: tst.w   arc_on
        beq.s   .flat
        jmp     arc_pen
.flat:  move.l  d3,d0
        tst.w   rot_a
        bne.s   .turn
        tst.l   lay_rise
        beq     px_x
        jmp     rise_px                         ; (a raised or lowered letter: its own baseline)
.turn:  move.l  d1,-(sp)
        move.l  base_du,d1
        sub.l   lay_rise,d1
        bsr     turn_du
        move.l  d0,-(sp)
        move.l  d1,d0
        bsr     px_y
        move.w  d0,base_px
        move.l  (sp)+,d0
        bsr     px_x
        move.l  (sp)+,d1
        rts

; Frame A2 → D1 its angle as it is drawn (tenths of a degree anticlockwise; Z set: upright). A text
; frame's own; but while its text is typed in it is upright, to be typed in
turn_of:
        move.l  d0,-(sp)
        moveq   #0,d1
        cmp.b   #K_PICTURE,FR_KIND(a2)          ; (a picture frame: turned as it is, always)
        beq.s   .turned
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .done
        tst.w   FR_ANGLE(a2)
        beq.s   .done
        tst.w   printing
        bne.s   .turned
        tst.w   editing
        bmi.s   .turned
        move.l  a2,d0                           ; (its slot)
        sub.l   #frame_tab,d0
        divu.l  #FR_SIZE,d0
        bsr     head_of
        cmp.w   editing,d0
        beq.s   .done
.turned:
        move.w  FR_ANGLE(a2),d1
.done:  move.l  (sp)+,d0
        tst.l   d1
        rts

; … Z clear if frame A2 is drawn turned (nothing else changed)
is_turned:
        move.l  d1,-(sp)
        bsr     turn_of
        movem.l (sp)+,d1
        rts

; The turning of frame A2 by D1 (tenths of a degree) made ready: its middle (rot_cx, rot_cy; tenths
; of a mm, 16.16), where that is moved to (rot_ox, rot_oy), gl_cos and gl_sin (× 16384)
turn_set:
        movem.l d0-d2,-(sp)
        moveq   #0,d0
        move.w  FR_X(a2),d0
        swap    d0
        moveq   #0,d2
        move.w  FR_W(a2),d2
        swap    d2
        lsr.l   #1,d2
        add.l   d2,d0
        move.l  d0,rot_cx
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        swap    d0
        moveq   #0,d2
        move.w  FR_H(a2),d2
        swap    d2
        lsr.l   #1,d2
        add.l   d2,d0
        move.l  d0,rot_cy
        move.w  FR_TX(a2),d0                    ; (where its middle is moved to)
        swap    d0
        clr.w   d0
        add.l   rot_cx,d0
        move.l  d0,rot_ox
        move.w  FR_TY(a2),d0
        swap    d0
        clr.w   d0
        add.l   rot_cy,d0
        move.l  d0,rot_oy
        moveq   #0,d0
        move.w  d1,d0
        bsr     sincos10
        move.w  d1,gl_cos
        move.w  d2,gl_sin
        movem.l (sp)+,d0-d2
        rts

; The point D0, D1 (tenths of a mm, 16.16) turned about rot_cx, rot_cy (anticlockwise on the
; page, by gl_cos and gl_sin) and moved with them to rot_ox, rot_oy, to a sixteenth of a tenth of a mm
turn_du:
        movem.l d2-d5,-(sp)
        sub.l   rot_cx,d0
        asr.l   #8,d0
        asr.l   #4,d0
        sub.l   rot_cy,d1
        asr.l   #8,d1
        asr.l   #4,d1
        move.w  gl_cos,d4
        ext.l   d4
        move.w  gl_sin,d5
        ext.l   d5
        move.l  d0,d2                           ; across: dx cos + dy sin
        muls.l  d4,d2
        move.l  d1,d3
        muls.l  d5,d3
        add.l   d3,d2
        asr.l   #2,d2
        add.l   rot_ox,d2
        muls.l  d4,d1                           ; down: dy cos − dx sin
        muls.l  d5,d0
        sub.l   d0,d1
        asr.l   #2,d1
        add.l   rot_oy,d1
        move.l  d2,d0
        movem.l (sp)+,d2-d5
        rts

; D0 = an angle in tenths of a degree (0–3599) → D1 its cosine, D2 its sine, each × 16384 (words)
sincos10:
        movem.l d0/d3-d5,-(sp)
        and.l   #$FFFF,d0
        divu.w  #10,d0
        move.l  d0,d3
        swap    d3                              ; D3 the tenths over its whole degrees
        and.l   #$FFFF,d0
        bsr     sincos
        move.w  d1,d4
        move.w  d2,d5
        addq.w  #1,d0                           ; (between it and the degree after)
        bsr     sincos
        sub.w   d4,d1
        muls.w  d3,d1
        divs.w  #10,d1
        add.w   d4,d1
        sub.w   d5,d2
        muls.w  d3,d2
        divs.w  #10,d2
        add.w   d5,d2
        movem.l (sp)+,d0/d3-d5
        rts

; Frame A2 turned: its edge as it is turned, in the colour D5: dashed (D6 = 0) or whole
turned_rect:
        movem.l d0-d7/a0,-(sp)
        bsr     turn_points
        lea     tr_pts,a0
        move.l  d5,d0
        moveq   #3,d7
.edge:  move.w  (a0)+,d1
        ext.l   d1
        move.w  (a0)+,d2
        ext.l   d2
        move.w  (a0),d3
        ext.l   d3
        move.w  2(a0),d4
        ext.l   d4
        bsr     dash_line
        dbf     d7,.edge
        movem.l (sp)+,d0-d7/a0
        rts

; Frame A2's corners as it is turned, on the canvas → tr_pts: top left, top right, bottom right, bottom
; left, and the first again (x, y: words)
turn_points:
        movem.l d0-d2/d7/a0,-(sp)
        bsr     turn_of
        bsr     turn_set
        lea     tr_pts,a0
        moveq   #0,d7                           ; its corners round: top left, top right, bottom
.corner:                                        ; right, bottom left
        moveq   #0,d0
        move.w  FR_X(a2),d0
        moveq   #0,d1
        move.w  FR_Y(a2),d1
        move.w  d7,d2
        addq.w  #1,d2
        btst    #1,d2
        beq.s   .cx
        add.w   FR_W(a2),d0
.cx:    btst    #1,d7
        beq.s   .cy
        add.w   FR_H(a2),d1
.cy:    swap    d0
        swap    d1
        bsr     turn_du
        bsr     px_x
        move.w  d0,(a0)+
        move.l  d1,d0
        bsr     px_y
        move.w  d0,(a0)+
        addq.w  #1,d7
        cmp.w   #4,d7
        blo.s   .corner
        move.l  tr_pts,(a0)                     ; (and round to the first again)
        movem.l (sp)+,d0-d2/d7/a0
        rts

; A line on the canvas from D1, D2 to D3, D4 in the colour D0: dashed (D6 = 0: three pixels in six)
; or whole, within the clip
dash_line:
        movem.l d1-d7/a0-a1,-(sp)
        sub.l   d1,d3                           ; across, down
        sub.l   d2,d4
        move.l  d3,d5
        bpl.s   .ax
        neg.l   d5
.ax:    move.l  d4,d7
        bpl.s   .ay
        neg.l   d7
.ay:    cmp.l   d7,d5
        bhs.s   .steps
        move.l  d7,d5                           ; D5 its steps
.steps: tst.l   d5
        beq.s   .done
        move.l  d1,a0                           ; (where it begins)
        move.l  d2,a1
        moveq   #0,d7
.step:  tst.l   d6
        bne.s   .ink
        move.l  d7,d1
        divu.w  #6,d1
        swap    d1
        cmp.w   #3,d1
        bhs.s   .skip
.ink:   move.l  d7,d1
        muls.l  d3,d1
        divs.l  d5,d1
        add.l   a0,d1
        move.l  d7,d2
        muls.l  d4,d2
        divs.l  d5,d2
        add.l   a1,d2
        bsr     plot
.skip:  addq.l  #1,d7
        cmp.l   d5,d7
        blo.s   .step
.done:  movem.l (sp)+,d1-d7/a0-a1
        rts

; The ground of the letters chosen (sel_lo up to sel_hi) in line A1 of frame A2, text A4
sel_bar:
        movem.l d0-d6,-(sp)
        move.l  sel_hi,d6
        beq     .done
        moveq   #0,d0
        move.w  LN_END(a1),d0
        cmp.l   d0,d6
        bls.s   .last
        move.l  d0,d6                           ; D6 after the last of them here
.last:  move.l  sel_lo,d5
        moveq   #0,d0
        move.w  LN_START(a1),d0
        cmp.l   d0,d5
        bhs.s   .first
        move.l  d0,d5                           ; D5 the first
.first: cmp.l   d6,d5
        bhs     .done
        tst.w   arc_on
        beq.s   .level
        jsr     arc_ground                      ; (along an arc: along it)
        bra     .done
.level: move.l  d5,d2
        bsr     pos_x
        bsr     px_x
        move.l  d0,d5                           ; D5 its left
        move.l  d6,d2
        bsr     pos_x
        bsr     px_x
        move.l  d0,d3
        sub.l   d5,d3                           ; D3 its width
        move.l  LN_Y(a1),d0
        move.l  d0,d4
        bsr     px_y
        move.l  d0,d2                           ; D2 its top
        move.l  d4,d0
        add.l   LN_H(a1),d0
        bsr     px_y
        move.l  d0,d4
        sub.l   d2,d4                           ; D4 its height
        move.l  d5,d1
        move.w  clip_l,d0                       ; what of it is seen
        ext.l   d0
        cmp.l   d0,d1
        bge.s   .left
        add.l   d1,d3
        sub.l   d0,d3
        move.l  d0,d1
.left:  move.w  clip_r,d0
        ext.l   d0
        sub.l   d1,d0
        cmp.l   d0,d3
        ble.s   .right
        move.l  d0,d3
.right: move.w  clip_t,d0
        ext.l   d0
        cmp.l   d0,d2
        bge.s   .top
        add.l   d2,d4
        sub.l   d0,d4
        move.l  d0,d2
.top:   move.w  clip_b,d0
        ext.l   d0
        sub.l   d2,d0
        cmp.l   d0,d4
        ble.s   .bottom
        move.l  d0,d4
.bottom:
        tst.l   d3
        ble.s   .done
        tst.l   d4
        ble.s   .done
        move.l  #SEL_COL,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d6
        rts

; Frame A2's em in 1/16 pixels → gl_em, its font → gl_font
em_of:  move.l  d0,-(sp)
        clr.w   lay_lift
        moveq   #0,d0                           ; (its own letters' size and font: look_set, which makes
        jsr     look_set                        ; gl_em0 of its points, and lift_set gl_em of that)
        move.w  lay_fidx,gl_font
        move.l  (sp)+,d0
        rts

; D0 points → D0 an em of them in 1/16 pixels, as the page is seen
pt_em:  move.l  d2,-(sp)
        mulu.l  #PT_DU,d0                       ; tenths of a mm an em (16.16)
        mulu.l  scale,d2:d0                     ; × pixels a tenth of a mm (16.16): 32 bits after the point
        lsl.l   #4,d2                           ; (× 16) >> 32
        rol.l   #4,d0
        and.l   #15,d0
        or.l    d2,d0
        move.l  (sp)+,d2
        rts

; The letter D2 drawn with its pen at D0 across, base_px down, in the clip
draw_glyph:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d6                           ; the pen
        move.l  d2,d0
        bsr     get_glyph                       ; → A0 its picture, or 0
        cmp.l   #0,a0
        beq     .done
        move.l  ramp_at,a2                      ; (its text's ink on its ground)
        moveq   #0,d4
        move.w  (a0)+,d4                        ; its width, height
        moveq   #0,d5
        move.w  (a0)+,d5
        move.w  (a0)+,d0                        ; where it starts across from the pen
        move.w  (a0)+,d1                        ; its rows above the baseline
        tst.w   d4
        beq     .done
        tst.w   d5
        beq     .done
        ext.l   d0
        add.l   d0,d6                           ; its left
        move.w  base_px,d7
        ext.l   d7
        ext.l   d1
        sub.l   d1,d7                           ; its top
        moveq   #0,d2                           ; the columns seen: from …
        move.w  clip_l,d0
        ext.l   d0
        sub.l   d6,d0
        ble.s   .from
        move.l  d0,d2
.from:  move.w  clip_r,d3                       ; … up to
        ext.l   d3
        sub.l   d6,d3
        cmp.l   d4,d3
        ble.s   .upto
        move.l  d4,d3
.upto:  sub.l   d2,d3                           ; D3 how many
        ble.s   .done
        subq.l  #1,d3
        moveq   #0,d0                           ; the rows seen: from …
        move.w  clip_t,d0
        ext.l   d0
        sub.l   d7,d0
        ble.s   .top
        cmp.l   d5,d0
        bge.s   .done
        move.l  d0,d1
        mulu.l  d4,d1
        add.l   d1,a0                           ; (the rows above passed over)
        add.l   d0,d7
        sub.l   d0,d5
.top:   move.w  clip_b,d0                       ; … up to
        ext.l   d0
        sub.l   d7,d0
        ble.s   .done
        cmp.l   d5,d0
        bge.s   .rows
        move.l  d0,d5
.rows:  move.l  cv_base,a1                      ; the first pixel on the canvas
        move.l  d7,d0
        muls.l  cv_bpl,d0
        add.l   d0,a1
        add.l   d6,a1
        add.l   d2,a1
        add.l   d2,a0
        move.l  cv_bpl,a4
        subq.l  #1,d5
        moveq   #0,d0
        tst.w   under_max
        bne.s   .over
.row:   move.l  a0,a3
        move.l  a1,d7
        move.l  d3,d1
.col:   move.b  (a3)+,d0
        beq.s   .none
        move.b  (a2,d0.w),(a1)
.none:  addq.l  #1,a1
        dbf     d1,.col
        move.l  d7,a1
        add.l   a4,a1
        add.l   d4,a0
        dbf     d5,.row
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts
.over:  move.l  a4,d2                           ; an underline's piece, laid over the one before it: a pixel
        lea     under_rev,a4                    ; is drawn only where what is there is less of the ink (under_rev:
.orow:  move.l  a0,a3                           ; how much of it each colour of its ramp is), so that a piece's
        move.l  a1,d7                           ; soft edge takes nothing from the line under it
        move.l  d3,d1
.ocol:  move.b  (a3)+,d0
        beq.s   .onone
        moveq   #0,d6
        move.b  (a1),d6
        cmp.b   (a4,d6.w),d0
        bls.s   .onone
        move.b  (a2,d0.w),(a1)
.onone: addq.l  #1,a1
        dbf     d1,.ocol
        move.l  d7,a1
        add.l   d2,a1
        add.l   d4,a0
        dbf     d5,.orow
        bra.s   .done

; The code point D0 → D0 its letter in lay_font (its ? if it has none), −1 none
glyph_of:
        cmp.l   #SOFT_HY,d0                     ; (a soft hyphen: none)
        beq.s   .soft
        movem.l d1-d2/a0-a1,-(sp)
        move.l  lay_font,a1
        cmp.l   #256,d0
        bhs.s   .search
        move.w  FN_LUT(a1,d0.w*2),d0
        ext.l   d0
        bpl.s   .done
        bra.s   .what
.search:
        cmp.l   #$FFFF,d0
        bhi.s   .what
        move.l  FN_DATA(a1),a0
        lea     16(a0),a0
        move.w  FN_COUNT(a1),d2
        subq.w  #1,d2
        bmi.s   .what
        moveq   #0,d1
.each:  cmp.w   (a0),d0
        beq.s   .found
        addq.l  #8,a0
        addq.w  #1,d1
        dbf     d2,.each
.what:  moveq   #'?',d0
        move.w  FN_LUT(a1,d0.w*2),d0
        ext.l   d0
        bra.s   .done
.found: move.l  d1,d0
.done:  movem.l (sp)+,d1-d2/a0-a1
        rts
.soft:  moveq   #-1,d0
        rts

; The letter D0 (−1 none) → D0 its advance (tenths of a mm, 16.16)
advance:
        tst.l   d0
        bmi.s   .none
        move.l  a0,-(sp)
        move.l  lay_font,a0
        move.l  FN_DATA(a0),a0
        lea     16(a0),a0
        move.w  2(a0,d0.w*8),d0
        jsr     adv_k                           ; (× lay_k, and as far apart as its paragraph has its letters)
        move.l  (sp)+,a0
        rts
.none:  moveq   #0,d0
        rts

; UTF-8 at A0 → D0 its code point, A0 after it
utf8_next:
        movem.l d1-d2,-(sp)
        moveq   #0,d0
        move.b  (a0)+,d0
        cmp.b   #$C0,d0
        blo.s   .done
        cmp.b   #$E0,d0
        bhs.s   .three
        and.w   #$1F,d0
        moveq   #0,d1
        bra.s   .more
.three: cmp.b   #$F0,d0
        bhs.s   .four
        and.w   #$0F,d0
        moveq   #1,d1
        bra.s   .more
.four:  and.w   #$07,d0
        moveq   #2,d1
.more:  move.b  (a0),d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        bne.s   .done
        moveq   #0,d2
        move.b  (a0)+,d2
        and.b   #$3F,d2
        lsl.l   #6,d0
        or.l    d2,d0
        dbf     d1,.more
.done:  movem.l (sp)+,d1-d2
        rts

; The code point D0 as UTF-8 at A1: A1 after it
put_utf8:
        move.l  d1,-(sp)
        cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a1)+
        bra.s   .done
.two:   cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a1)+
        bra.s   .last
.three: move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        and.b   #$0F,d1
        or.b    #$E0,d1
        move.b  d1,(a1)+
        move.l  d0,d1
        lsr.l   #6,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a1)+
.last:  move.l  d0,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a1)+
.done:  move.l  (sp)+,d1
        rts

; ── The letters drawn, kept ──────────────────────────────────────────────────

; All the letters kept forgotten
flush_glyphs:
        movem.l d0/a0,-(sp)
        lea     slots,a0
        moveq   #SLOTS-1,d0
.slot:  move.w  #-1,SL_FONT(a0)
        lea     SL_SIZE(a0),a0
        dbf     d0,.slot
        clr.w   ac_n                            ; (and those along arcs)
        move.l  pool,pool_at
        movem.l (sp)+,d0/a0
        rts

; All the pictures drawn forgotten
flush_pics:
        movem.l d0/a0,-(sp)
        lea     pc_tab,a0
        move.w  #((MAX_FRAMES*PC_SIZE)/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.l  pc_pool,pc_at
        movem.l (sp)+,d0/a0
        rts

; The letters kept for gl_font at gl_em → A1 (a place for them made if there is none)
find_slot:
        movem.l d0-d3/a0,-(sp)
        move.w  gl_font,d0
        or.w    gl_hol,d0                       ; (hollow letters: others than the whole ones)
        move.l  gl_em,d1
        move.w  gl_rot,d3
        lea     slots,a1
        moveq   #SLOTS-1,d2
.find:  cmp.w   SL_FONT(a1),d0
        bne.s   .next
        cmp.w   SL_ROT(a1),d3
        bne.s   .next
        cmp.l   SL_SCALE(a1),d1
        beq.s   .done
.next:  lea     SL_SIZE(a1),a1
        dbf     d2,.find
        lea     slots,a1                        ; a free one
        moveq   #SLOTS-1,d2
.free:  tst.w   SL_FONT(a1)
        bmi.s   .claim
        lea     SL_SIZE(a1),a1
        dbf     d2,.free
        bsr     flush_glyphs                    ; none: all of them forgotten
        lea     slots,a1
.claim: move.w  d0,SL_FONT(a1)
        move.l  d1,SL_SCALE(a1)
        move.w  d3,SL_ROT(a1)
        lea     SL_TABLE(a1),a0
        move.w  #SLOT_GLYPHS-1,d2
.clear: clr.l   (a0)+
        dbf     d2,.clear
.done:  movem.l (sp)+,d0-d3/a0
        rts

; Letter D0 of lay_font at gl_em → A0 its picture (W width, height, left, top; then a byte a
; pixel, 0–16 how much of it is covered), drawn now if it was not kept; 0 if it cannot be
get_glyph:
        movem.l d0-d3/a1,-(sp)
        sub.l   a0,a0
        cmp.l   #SLOT_GLYPHS,d0
        bhs     .done
        move.l  gl_em,d1
        cmp.l   #GLYPH_EM_MAX,d1
        bhi     .done
        jsr     glyph_cell                      ; → A1 where its place in the pool is kept
        move.l  (a1),d2
        beq.s   .make
        move.l  pool,a0
        add.l   d2,a0
        subq.l  #1,a0
        bra.s   .done
.make:  bsr     glyph_box                       ; → D1 the bytes its picture needs
        cmp.l   #POOL_MAX,d1
        bhi     .done
        jsr     pool_need                       ; → D2 where the pool ends then
        move.l  pool,d3
        add.l   #POOL_MAX,d3
        cmp.l   d3,d2
        bls.s   .room
        bsr     flush_glyphs                    ; full: all of them forgotten
        jsr     glyph_cell
.room:  move.l  pool_at,a0
        bsr     render_glyph
        move.l  a0,d2
        sub.l   pool,d2
        addq.l  #1,d2
        move.l  d2,(a1)
        add.l   d1,pool_at
.done:  movem.l (sp)+,d0-d3/a1
        rts

; Letter D0's outline → A0
outline_of:
        move.l  d1,-(sp)
        move.l  lay_font,a0
        move.l  FN_DATA(a0),a0
        move.l  20(a0,d0.w*8),d1                ; (its offset in the table, from the file's start)
        add.l   d1,a0
        move.l  (sp)+,d1
        rts

; A font unit D0 → D0 in 1/16 pixels at gl_em
fu_fine:
        muls.l  gl_em,d0
        divs.l  #1000,d0
        rts

; Letter D0 at gl_em: its box in pixels (gb_left, gb_top, gb_w, gb_h) → D1 the bytes its picture needs
glyph_box:
        movem.l d0/d2-d3/a0,-(sp)
        bsr     outline_of
        tst.w   gl_rot
        bne     .turned
        move.w  (a0),d0                         ; left: rounded down
        ext.l   d0
        tst.w   lay_slant                       ; (italic: as far as its bottom leans)
        beq.s   .l0
        move.w  2(a0),d2
        ext.l   d2
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.l0:    bsr     fu_fine
        asr.l   #4,d0
        move.l  d0,d2
        move.w  4(a0),d0                        ; right: up
        ext.l   d0
        tst.w   lay_slant                       ; (italic: as far as its top leans)
        beq.s   .r0
        move.w  6(a0),d3
        ext.l   d3
        muls.w  #13,d3
        asr.l   #6,d3
        add.l   d3,d0
.r0:    bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        sub.l   d2,d0
        move.w  d2,gb_left
        move.l  d0,d3                           ; its width
        move.w  6(a0),d0                        ; top: up
        ext.l   d0
        bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        move.l  d0,d2
        move.w  2(a0),d0                        ; bottom: down
        ext.l   d0
        bsr     fu_fine
        asr.l   #4,d0
        move.w  d2,gb_top
        sub.l   d0,d2                           ; its height
.sized: move.w  (a0),d0                         ; (no outline: nothing)
        cmp.w   4(a0),d0
        beq.s   .empty
        tst.l   d3
        ble.s   .empty
        tst.l   d2
        ble.s   .empty
        cmp.l   #ACC_MAX,d3
        bhi.s   .empty
        cmp.l   #BMP_MAX,d2
        bhi.s   .empty
        move.w  d3,gb_w
        move.w  d2,gb_h
        move.l  d3,d1
        mulu.l  d2,d1
        add.l   #8+1,d1
        and.b   #$FE,d1
        bra.s   .done
.empty: clr.w   gb_w
        clr.w   gb_h
        moveq   #8,d1
.done:  movem.l (sp)+,d0/d2-d3/a0
        rts
.turned:
        movem.l d4-d7,-(sp)                     ; turned: the box of its box's corners, each turned,
        move.l  #$7FFFFFFF,d4                   ; and a pixel more all round. D4 the least across,
        move.l  #$80000000,d5                   ; D5 the most; D6 the least up, D7 the most
        move.l  d4,d6
        move.l  d5,d7
        moveq   #3,d3
.corner:
        move.w  (a0),d0                         ; (bit 0: its right, bit 1: its top)
        btst    #0,d3
        beq.s   .cx
        move.w  4(a0),d0
.cx:    ext.l   d0
        move.w  2(a0),d1
        btst    #1,d3
        beq.s   .cy
        move.w  6(a0),d1
.cy:    ext.l   d1
        bsr     turn_fu
        cmp.l   d4,d0
        bge.s   .c1
        move.l  d0,d4
.c1:    cmp.l   d5,d0
        ble.s   .c2
        move.l  d0,d5
.c2:    cmp.l   d6,d1
        bge.s   .c3
        move.l  d1,d6
.c3:    cmp.l   d7,d1
        ble.s   .c4
        move.l  d1,d7
.c4:    dbf     d3,.corner
        move.l  d4,d0                           ; left: rounded down
        bsr     fu_fine
        asr.l   #4,d0
        subq.l  #1,d0
        move.l  d0,d2
        move.w  d2,gb_left
        move.l  d5,d0                           ; right: up
        bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        addq.l  #1,d0
        sub.l   d2,d0
        move.l  d0,d3                           ; its width
        move.l  d7,d0                           ; top: up
        bsr     fu_fine
        add.l   #15,d0
        asr.l   #4,d0
        addq.l  #1,d0
        move.l  d0,d2
        move.w  d2,gb_top
        move.l  d6,d0                           ; bottom: down
        bsr     fu_fine
        asr.l   #4,d0
        subq.l  #1,d0
        sub.l   d0,d2                           ; its height
        movem.l (sp)+,d4-d7
        bra     .sized

; A point D0, D1 of an outline (font units, y up) → as it is slanted (italic) and turned (gl_cos,
; gl_sin: anticlockwise)
turn_fu:
        movem.l d2-d4,-(sp)
        tst.w   lay_slant
        beq.s   .up
        move.l  d1,d2
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.up:    move.w  gl_cos,d3
        ext.l   d3
        move.w  gl_sin,d4
        ext.l   d4
        move.l  d0,d2                           ; across: x cos − y sin
        muls.l  d3,d2
        move.l  d1,-(sp)
        muls.l  d4,d1
        sub.l   d1,d2
        move.l  (sp)+,d1
        muls.l  d3,d1                           ; up: x sin + y cos
        muls.l  d4,d0
        add.l   d0,d1
        move.l  d2,d0
        add.l   #8192,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.l   #8192,d1
        asr.l   #8,d1
        asr.l   #6,d1
        movem.l (sp)+,d2-d4
        rts

; Letter D0 drawn at A0 (glyph_box's box)
render_glyph:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,a4
        move.w  gb_w,(a4)+
        move.w  gb_h,(a4)+
        move.w  gb_left,(a4)+
        move.w  gb_top,(a4)+
        tst.w   gb_w
        beq     .done
        bsr     clear_edges
        bsr     outline_of
        addq.l  #8,a0                           ; (past its box)
.cmd:   move.w  (a0)+,d0
        cmp.w   #1,d0
        beq.s   .move
        cmp.w   #2,d0
        beq.s   .line
        cmp.w   #3,d0
        beq.s   .quad
        bra.s   .closed                         ; 0 (or what it cannot be): its end
.move:  bsr     close_contour
        bsr     glyph_point
        move.l  d0,sx
        move.l  d1,sy
        move.l  d0,cx
        move.l  d1,cy
        move.w  #1,open_c
        bra.s   .cmd
.line:  bsr     glyph_point
        move.l  d0,d2
        move.l  d1,d3
        move.l  cx,d0
        move.l  cy,d1
        bsr     add_edge
        move.l  d2,cx
        move.l  d3,cy
        bra.s   .cmd
.quad:  bsr     glyph_point
        move.l  d0,qx
        move.l  d1,qy
        bsr     glyph_point
        move.l  d0,ex
        move.l  d1,ey
        bsr     quad_edges
        bra     .cmd
.closed:
        bsr     close_contour
        clr.w   ras_x0
        clr.w   ras_y0
        move.w  gb_w,ras_w
        move.w  gb_h,ras_h
        clr.w   ras_mode
        move.l  a4,ras_dest
        bsr     raster
        jsr     hollow_out                      ; (its edge alone, if letters are hollow)
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; A point of an outline at A0 (font units, y up) → D0, D1 in its picture (1/16 px, y down); A0 after it
glyph_point:
        tst.w   gl_rot
        beq.s   .level
        move.l  d2,-(sp)                        ; turned
        move.w  (a0)+,d0
        ext.l   d0
        move.w  (a0)+,d1
        ext.l   d1
        bsr     turn_fu
        bsr     fu_fine
        move.w  gb_left,d2
        ext.l   d2
        lsl.l   #4,d2
        sub.l   d2,d0
        move.l  d0,-(sp)
        move.l  d1,d0
        bsr     fu_fine
        move.w  gb_top,d1
        ext.l   d1
        lsl.l   #4,d1
        sub.l   d0,d1
        move.l  (sp)+,d0
        move.l  (sp)+,d2
        rts
.level: move.l  d2,-(sp)
        move.w  (a0)+,d0
        ext.l   d0
        tst.w   lay_slant                       ; italic: slanted, x + y × 13/64
        beq.s   .upright
        move.w  (a0),d2
        ext.l   d2
        muls.w  #13,d2
        asr.l   #6,d2
        add.l   d2,d0
.upright:
        bsr     fu_fine
        move.w  gb_left,d2
        ext.l   d2
        lsl.l   #4,d2
        sub.l   d2,d0
        move.l  d0,-(sp)
        move.w  (a0)+,d0
        ext.l   d0
        bsr     fu_fine
        move.w  gb_top,d1
        ext.l   d1
        lsl.l   #4,d1
        sub.l   d0,d1
        move.l  (sp)+,d0
        move.l  (sp)+,d2
        rts

; ── Outlines filled ──────────────────────────────────────────────────────────

clear_edges:
        clr.w   nedges
        clr.w   nflats
        move.l  #edges,edge_at
        clr.w   open_c
        move.l  #$7FFFFFFF,e_top
        move.l  #$7FFFFFFF,e_left
        move.l  #$80000000,e_bot
        move.l  #$80000000,e_right
        rts

; A contour being drawn: closed, from where it is back to where it began
close_contour:
        tst.w   open_c
        beq.s   .done
        movem.l d0-d3,-(sp)
        move.l  cx,d0
        move.l  cy,d1
        move.l  sx,d2
        move.l  sy,d3
        bsr     add_edge
        movem.l (sp)+,d0-d3
        clr.w   open_c
.done:  rts

; An edge from D0, D1 to D2, D3 (1/16 px) for the outline (none if it is level)
add_edge:
        cmp.l   d1,d3
        beq.s   .flat
        movem.l d0-d4/a0,-(sp)
        moveq   #1,d4
        cmp.l   d1,d3
        bgt.s   .down
        exg     d0,d2
        exg     d1,d3
        moveq   #-1,d4
.down:  cmp.w   #MAX_EDGES,nedges
        bhs.s   .full
        move.l  edge_at,a0
        move.l  d1,(a0)+                        ; E_Y0
        move.l  d3,(a0)+                        ; E_Y1
        move.l  d0,(a0)+                        ; E_X0
        move.l  d2,(a0)+                        ; E_X1
        move.w  d4,(a0)+                        ; E_DIR
        addq.l  #2,a0
        move.l  a0,edge_at
        addq.w  #1,nedges
        cmp.l   e_top,d1                        ; its bounds
        bge.s   .top
        move.l  d1,e_top
.top:   cmp.l   e_bot,d3
        ble.s   .bot
        move.l  d3,e_bot
.bot:   cmp.l   d2,d0
        ble.s   .lr
        exg     d0,d2
.lr:    cmp.l   e_left,d0
        bge.s   .left
        move.l  d0,e_left
.left:  cmp.l   e_right,d2
        ble.s   .full
        move.l  d2,e_right
.full:  movem.l (sp)+,d0-d4/a0
        rts
.flat:  tst.w   flat_keep                       ; level: nothing to fill by, but a picture's line is
        beq.s   .none                           ; kept to be drawn (stroke_edges)
        cmp.w   #MAX_FLATS,nflats
        bhs.s   .none
        movem.l d4/a0,-(sp)
        move.w  nflats,d4
        mulu.w  #12,d4
        lea     flats,a0
        add.l   d4,a0
        move.l  d0,(a0)+
        move.l  d2,(a0)+
        move.l  d1,(a0)
        addq.w  #1,nflats
        movem.l (sp)+,d4/a0
.none:  rts

; A quadratic curve from cx, cy by qx, qy to ex, ey as edges (cx, cy left at its end)
quad_edges:
        movem.l d0-d7,-(sp)
        move.l  cx,d0                           ; how far its control is from the chord's middle:
        add.l   ex,d0                           ; a step for each half pixel of it
        asr.l   #1,d0
        sub.l   qx,d0
        bpl.s   .ax
        neg.l   d0
.ax:    move.l  cy,d1
        add.l   ey,d1
        asr.l   #1,d1
        sub.l   qy,d1
        bpl.s   .ay
        neg.l   d1
.ay:    cmp.l   d1,d0
        bhs.s   .big
        move.l  d1,d0
.big:   lsr.l   #3,d0
        addq.l  #1,d0
        cmp.l   #16,d0
        bls.s   .steps
        moveq   #16,d0
.steps: move.l  d0,q_n
        move.l  cx,lx
        move.l  cy,ly
        moveq   #1,d7
.step:  move.l  q_n,d6                          ; ((n−i)² P0 + 2i(n−i) P1 + i² P2) / n²
        sub.l   d7,d6
        move.l  d6,d4
        mulu.l  d6,d4
        move.l  d6,d5
        mulu.l  d7,d5
        add.l   d5,d5
        move.l  d7,d6
        mulu.l  d7,d6
        move.l  q_n,d3
        mulu.l  d3,d3
        move.l  cx,d0
        muls.l  d4,d0
        move.l  qx,d1
        muls.l  d5,d1
        add.l   d1,d0
        move.l  ex,d1
        muls.l  d6,d1
        add.l   d1,d0
        divs.l  d3,d0
        move.l  d0,d2
        move.l  cy,d0
        muls.l  d4,d0
        move.l  qy,d1
        muls.l  d5,d1
        add.l   d1,d0
        move.l  ey,d1
        muls.l  d6,d1
        add.l   d1,d0
        divs.l  d3,d0
        move.l  d0,d3
        move.l  lx,d0
        move.l  ly,d1
        bsr     add_edge
        move.l  d2,lx
        move.l  d3,ly
        addq.l  #1,d7
        cmp.l   q_n,d7
        bls     .step
        move.l  ex,cx
        move.l  ey,cy
        movem.l (sp)+,d0-d7
        rts

; A cubic curve from cx, cy by qx, qy and rx, ry to ex, ey as edges (cx, cy left at its end)
cubic_edges:
        movem.l d0-d7,-(sp)
        moveq   #0,d0                           ; a step for each 4 pixels its controls go round
        move.l  qx,d1
        sub.l   cx,d1
        bsr     .abs
        move.l  qy,d1
        sub.l   cy,d1
        bsr     .abs
        move.l  rx,d1
        sub.l   qx,d1
        bsr     .abs
        move.l  ry,d1
        sub.l   qy,d1
        bsr     .abs
        move.l  ex,d1
        sub.l   rx,d1
        bsr     .abs
        move.l  ey,d1
        sub.l   ry,d1
        bsr     .abs
        lsr.l   #6,d0
        addq.l  #1,d0
        cmp.l   #16,d0
        bls.s   .steps
        moveq   #16,d0
.steps: move.l  d0,q_n
        move.l  cx,lx
        move.l  cy,ly
        moveq   #1,d7
.step:  move.l  q_n,d6                          ; m = n − i: (m³ P0 + 3m²i P1 + 3mi² P2 + i³ P3) / n³
        sub.l   d7,d6
        move.l  d6,d4
        mulu.l  d6,d4
        mulu.l  d6,d4
        move.l  d6,d5
        mulu.l  d6,d5
        mulu.l  d7,d5
        mulu.l  #3,d5
        mulu.l  d7,d6
        mulu.l  d7,d6
        mulu.l  #3,d6
        move.l  q_n,d3
        move.l  d3,d0
        mulu.l  d3,d3
        mulu.l  d0,d3
        move.l  cx,d0
        muls.l  d4,d0
        move.l  qx,d1
        muls.l  d5,d1
        add.l   d1,d0
        move.l  rx,d1
        muls.l  d6,d1
        add.l   d1,d0
        move.l  d7,d1
        mulu.l  d7,d1
        mulu.l  d7,d1
        muls.l  ex,d1
        add.l   d1,d0
        divs.l  d3,d0
        move.l  d0,d2
        move.l  cy,d0
        muls.l  d4,d0
        move.l  qy,d1
        muls.l  d5,d1
        add.l   d1,d0
        move.l  ry,d1
        muls.l  d6,d1
        add.l   d1,d0
        move.l  d7,d1
        mulu.l  d7,d1
        mulu.l  d7,d1
        muls.l  ey,d1
        add.l   d1,d0
        divs.l  d3,d0
        move.l  d0,d3
        move.l  lx,d0
        move.l  ly,d1
        bsr     add_edge
        move.l  d2,lx
        move.l  d3,ly
        addq.l  #1,d7
        cmp.l   q_n,d7
        bls     .step
        move.l  ex,cx
        move.l  ey,cy
        movem.l (sp)+,d0-d7
        rts
.abs:   tst.l   d1
        bpl.s   .pos
        neg.l   d1
.pos:   add.l   d1,d0
        rts

; The edges filled, non-zero: rows ras_y0 … ras_y0 + ras_h − 1, ras_w pixels from ras_x0, each
; pixel sampled 4 × 4; each row out by emit. The edges sorted by their tops first: each sample row
; then looks only at those it crosses (the active ones)
raster: movem.l d0-d7/a0-a5,-(sp)
        tst.w   nedges
        beq     .done
        lea     edges,a0                        ; the edges in order of their tops (insertion sort)
        lea     eorder,a1
        moveq   #0,d3                           ; D3 how many sorted
.sort:  cmp.w   nedges,d3
        bhs.s   .sorted
        move.l  E_Y0(a0),d0
        lea     (a1,d3.l*4),a2
        move.l  d3,d1
.ins:   tst.l   d1
        beq.s   .put
        move.l  -4(a2),a3
        cmp.l   E_Y0(a3),d0
        bge.s   .put
        move.l  a3,(a2)
        subq.l  #4,a2
        subq.l  #1,d1
        bra.s   .ins
.put:   move.l  a0,(a2)
        lea     E_SIZE(a0),a0
        addq.l  #1,d3
        bra.s   .sort
.sorted:
        lea     acc,a1                          ; the row's coverage: cleared once, then only where used
        move.w  ras_w,d0
        subq.w  #1,d0
.clear: clr.b   (a1)+
        dbf     d0,.clear
        move.w  ras_w,acc_min
        move.w  #-1,acc_max
        lea     eorder,a4                       ; A4 the next edge to become active
        move.w  nedges,d0
        lea     (a4,d0.w*4),a5                  ; A5 after the last
        lea     active,a3                       ; A3 the active edges, D6 how many (×4 below)
        moveq   #0,d6
        moveq   #0,d7
        move.w  ras_y0,d7                       ; D7 the row
        moveq   #0,d0
        move.w  ras_h,d0
        add.l   d7,d0
        move.l  d0,ras_end
.row:   cmp.l   ras_end,d7
        bge     .done
        moveq   #0,d5                           ; D5 the sample down (0–3)
.sample:
        move.l  d7,d4
        lsl.l   #4,d4
        tst.w   ras_mode
        beq.s   .four
        addq.l  #8,d4                           ; a picture: once a row, through its pixels' middles,
        move.l  d7,ras_row                      ; painted at once (no smooth edges: none needed)
        bra.s   .add
.four:  move.l  d5,d0
        lsl.l   #2,d0
        add.l   d0,d4
        addq.l  #2,d4                           ; D4 = row × 16 + 2 + sample × 4
.add:   cmp.l   a5,a4                           ; those that start by here: active
        bhs.s   .added
        move.l  (a4),a0
        cmp.l   E_Y0(a0),d4
        blt.s   .added
        cmp.w   #MAX_ACTIVE,d6
        bhs.s   .added
        move.l  a0,(a3,d6.w*4)
        addq.w  #1,d6
        addq.l  #4,a4
        bra.s   .add
.added: lea     cross,a2                        ; those it crosses, in order across; those ended dropped
        moveq   #0,d3
        moveq   #0,d2
.edge:  cmp.w   d6,d2
        bhs.s   .crossed
        move.l  (a3,d2.w*4),a0
        cmp.l   E_Y1(a0),d4
        blt.s   .live
        subq.w  #1,d6                           ; ended: the last put in its place
        move.l  (a3,d6.w*4),(a3,d2.w*4)
        bra.s   .edge
.live:  move.l  d4,d0
        sub.l   E_Y0(a0),d0
        move.l  E_X1(a0),d1
        sub.l   E_X0(a0),d1
        muls.l  d1,d0
        move.l  E_Y1(a0),d1
        sub.l   E_Y0(a0),d1
        divs.l  d1,d0
        add.l   E_X0(a0),d0                     ; where across
        cmp.w   #MAX_CROSS,d3
        bhs.s   .next
        move.l  d3,d1
        movem.l a0,-(sp)
        lea     (a2,d1.l*8),a0
.cins:  tst.l   d1
        beq.s   .cput
        cmp.l   -8(a0),d0
        bge.s   .cput
        move.l  -8(a0),(a0)
        move.l  -4(a0),4(a0)
        subq.l  #8,a0
        subq.l  #1,d1
        bra.s   .cins
.cput:  move.l  d0,(a0)
        move.l  (sp),a1
        move.w  E_DIR(a1),4(a0)
        movem.l (sp)+,a0
        addq.l  #1,d3
.next:  addq.w  #1,d2
        bra.s   .edge
.crossed:
        moveq   #0,d2                           ; the spans where it winds round
        lea     cross,a2
        subq.l  #1,d3
        ble.s   .sampled
.span:  add.w   4(a2),d2
        beq.s   .nextc
        move.l  (a2),d0
        move.l  8(a2),d1
        bsr     span
.nextc: addq.l  #8,a2
        subq.l  #1,d3
        bne.s   .span
.sampled:
        tst.w   ras_mode
        bne.s   .rowed
        addq.l  #1,d5
        cmp.l   #4,d5
        blo     .sample
        move.l  d7,d0
        bsr     emit
.rowed: addq.l  #1,d7
        bra     .row
.done:  movem.l (sp)+,d0-d7/a0-a5
        rts

; A span from D0 to D1 across (1/16 px) of a sample row added to acc, in quarter pixels (acc_min,
; acc_max: the pixels it touched)
span:   tst.w   ras_mode
        bne     span_paint
        movem.l d0-d4/a1,-(sp)
        addq.l  #2,d0
        asr.l   #2,d0
        addq.l  #2,d1
        asr.l   #2,d1
        move.w  ras_x0,d2
        ext.l   d2
        lsl.l   #2,d2
        sub.l   d2,d0
        sub.l   d2,d1
        moveq   #0,d2
        move.w  ras_w,d2
        lsl.l   #2,d2
        tst.l   d0
        bpl.s   .from
        moveq   #0,d0
.from:  cmp.l   d2,d1
        ble.s   .upto
        move.l  d2,d1
.upto:  cmp.l   d1,d0
        bge.s   .done
        lea     acc,a1
        move.l  d0,d3
        asr.l   #2,d3                           ; its first pixel
        move.l  d1,d4
        subq.l  #1,d4
        asr.l   #2,d4                           ; its last
        cmp.w   acc_min,d3
        bge.s   .min
        move.w  d3,acc_min
.min:   cmp.w   acc_max,d4
        ble.s   .max
        move.w  d4,acc_max
.max:   move.l  d1,d4
        asr.l   #2,d4                           ; (the pixel its end is in)
        cmp.l   d3,d4
        bne.s   .wide
        sub.l   d0,d1
        add.b   d1,(a1,d3.l)
        bra.s   .done
.wide:  and.l   #3,d0
        moveq   #4,d2
        sub.l   d0,d2
        add.b   d2,(a1,d3.l)
        addq.l  #1,d3
.mid:   cmp.l   d4,d3
        bge.s   .end
        addq.b  #4,(a1,d3.l)
        addq.l  #1,d3
        bra.s   .mid
.end:   and.l   #3,d1
        beq.s   .done
        add.b   d1,(a1,d4.l)
.done:  movem.l (sp)+,d0-d4/a1
        rts

; A span from D0 to D1 across (1/16 px) of row ras_row of a picture: the pixels whose middles are in
; it painted pic_colour
span_paint:
        movem.l d0-d3/a1,-(sp)
        addq.l  #7,d0
        asr.l   #4,d0                           ; its first pixel
        addq.l  #7,d1
        asr.l   #4,d1                           ; after its last
        moveq   #0,d2
        move.w  ras_x0,d2
        cmp.l   d2,d0
        bge.s   .from
        move.l  d2,d0
.from:  add.w   ras_w,d2
        cmp.l   d2,d1
        ble.s   .upto
        move.l  d2,d1
.upto:  sub.l   d0,d1
        ble.s   .done
        move.l  pic_bm,a1
        move.l  ras_row,d2
        mulu.w  pic_dw,d2
        add.l   d2,a1
        add.l   d0,a1
        move.b  pic_colour,d3
        subq.l  #1,d1
.fill:  move.b  d3,(a1)+
        dbf     d1,.fill
.done:  movem.l (sp)+,d0-d3/a1
        rts

; Row D0 filled (acc): a letter's bytes put at ras_dest, or a picture's pixels painted pic_colour;
; acc cleared again where it was used
emit:   movem.l d0-d3/a0-a1,-(sp)
        tst.w   ras_mode
        bne.s   .paint
        lea     acc,a0                          ; a letter: the whole row
        move.w  ras_w,d1
        subq.w  #1,d1
        move.l  ras_dest,a1
.copy:  move.b  (a0)+,d2
        cmp.b   #16,d2
        bls.s   .cp
        moveq   #16,d2
.cp:    move.b  d2,(a1)+
        dbf     d1,.copy
        move.l  a1,ras_dest
        bra.s   .clean
.paint: move.w  acc_max,d1                      ; a picture: the pixels touched
        sub.w   acc_min,d1
        bmi.s   .clean
        lea     acc,a0
        move.w  acc_min,d2
        ext.l   d2
        add.l   d2,a0
        move.l  pic_bm,a1
        move.l  d0,d3
        mulu.w  pic_dw,d3
        add.l   d3,a1
        move.w  ras_x0,d3
        ext.l   d3
        add.l   d3,a1
        add.l   d2,a1
        move.b  pic_colour,d3
.pix:   cmp.b   #8,(a0)+
        blo.s   .skip
        move.b  d3,(a1)
.skip:  addq.l  #1,a1
        dbf     d1,.pix
.clean: move.w  acc_max,d1                      ; acc cleared where it was used
        sub.w   acc_min,d1
        bmi.s   .reset
        lea     acc,a0
        move.w  acc_min,d2
        ext.l   d2
        add.l   d2,a0
.zero:  clr.b   (a0)+
        dbf     d1,.zero
.reset: move.w  ras_w,acc_min
        move.w  #-1,acc_max
        movem.l (sp)+,d0-d3/a0-a1
        rts

; ── Pictures ─────────────────────────────────────────────────────────────────

; Frame cur_frame's picture (A2), as large as fits in it, in its middle
draw_picture:
        movem.l d0-d7/a0-a1,-(sp)
        tst.l   FR_PLEN(a2)
        beq     .done
        move.w  cur_frame,d0
        bsr     pic_of
        clr.w   pic_own                         ; (pixels: colours of their own; a Calamus picture: its ink's)
        cmp.l   #"PIXS",(a0)
        bne.s   .inked
        move.w  #1,pic_own
.inked: moveq   #0,d6
        move.w  18(a0),d6                       ; its own width and height
        beq     .done
        moveq   #0,d7
        move.w  20(a0),d7
        beq     .done
        moveq   #0,d4
        move.w  fr_r,d4
        sub.w   fr_l,d4
        ble     .done
        moveq   #0,d5
        move.w  fr_b,d5
        sub.w   fr_t,d5
        ble     .done
        move.l  d4,d2                           ; as wide as the frame …
        move.l  d4,d3
        mulu.l  d7,d3
        divu.l  d6,d3
        cmp.l   d5,d3
        bls.s   .fit
        move.l  d5,d3                           ; … or as high
        move.l  d5,d2
        mulu.l  d6,d2
        divu.l  d7,d2
.fit:   cmp.l   #BMP_MAX,d2
        bls.s   .wok
        move.l  #BMP_MAX,d2
.wok:   cmp.l   #BMP_MAX,d3
        bls.s   .hok
        move.l  #BMP_MAX,d3
.hok:   tst.l   d2
        beq     .done
        tst.l   d3
        beq     .done
        bsr     pic_entry                       ; drawn already at this size?
        tst.l   PC_PTR(a1)
        beq.s   .make
        cmp.w   PC_W(a1),d2
        bne.s   .make
        cmp.w   PC_H(a1),d3
        beq.s   .show
.make:  bsr     make_pic
        tst.l   PC_PTR(a1)
        beq.s   .done
.show:  move.l  PC_PTR(a1),a0
        jsr     pic_turned                      ; (the frame turned: its picture turned about its middle)
        bne     .done
        move.l  d4,d1                           ; in its middle
        sub.l   d2,d1
        asr.l   #1,d1
        move.w  fr_l,d0
        ext.l   d0
        add.l   d0,d1
        move.l  d5,d0
        sub.l   d3,d0
        asr.l   #1,d0
        move.l  d3,d4
        move.l  d2,d3
        move.w  fr_t,d2
        ext.l   d2
        add.l   d0,d2
        tst.w   printing
        bne.s   .print
        rom     ROM_GFXPICTURE
        bra.s   .done
.print: bsr     blit_dark
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Picture A0 of frame A2 drawn D2 × D3 pixels, kept at entry A1 (PC_PTR 0 if there is no room)
make_pic:
        movem.l d0-d4/a0,-(sp)
        clr.l   PC_PTR(a1)
        move.l  d2,d4
        mulu.l  d3,d4
        addq.l  #3,d4
        and.b   #$FC,d4                         ; its bytes
        cmp.l   #PC_MAX,d4
        bhi.s   .done
        move.l  pc_at,d1
        add.l   d4,d1
        move.l  pc_pool,d0
        add.l   #PC_MAX,d0
        cmp.l   d0,d1
        bls.s   .room
        bsr     flush_pics                      ; full: all of them forgotten
.room:  move.l  pc_at,a0
        move.l  a0,pic_bm
        move.w  d2,pic_dw
        move.w  d3,pic_dh
        move.l  d4,d1                           ; cleared: see-through
        lsr.l   #2,d1
.clear: clr.l   (a0)+
        subq.l  #1,d1
        bne.s   .clear
        add.l   d4,pc_at
        move.l  pic_bm,PC_PTR(a1)
        move.w  d2,PC_W(a1)
        move.w  d3,PC_H(a1)
        bsr     pic_tint
        move.l  (5*4)(sp),a0                    ; (its picture, as it was given)
        move.l  FR_PLEN(a2),d0
        bsr     render_pic
.done:  movem.l (sp)+,d0-d4/a0
        rts

; The colours the picture of frame A2 is drawn in (pic_ramp, one for each darkness 0–16): NovaOS's
; greys, or from white to its ink; printed, the greys only as dark as its ink is
pic_tint:
        movem.l d0-d3/a0-a1,-(sp)
        lea     pic_ramp,a1
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        bne.s   .ink
        lea     ramp,a0                         ; black: its greys
.grey:  moveq   #16,d1
.cp:    move.b  (a0)+,(a1)+
        dbf     d1,.cp
        bra.s   .done
.ink:   tst.w   printing
        bne.s   .print
        moveq   #-1,d1                          ; on the screen: from white to its ink
        bsr     make_ramp
        lea     ink_ramp,a0
        bra.s   .grey
.print: lea     dark_now,a0
        moveq   #0,d2
        move.b  (a0,d0.w),d2                    ; how dark its ink is (0–16)
        lea     ramp,a0
        moveq   #0,d1
.pk:    move.l  d1,d3
        mulu.w  d2,d3
        lsr.l   #4,d3
        move.b  (a0,d3.w),(a1)+
        addq.w  #1,d1
        cmp.w   #17,d1
        blo.s   .pk
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; ── Pictures of pixels ───────────────────────────────────────────────────────
;
; A PNG, an .n68i or one of the Atari ST's and the Amiga's pictures placed is kept as pixels of
; NovaOS's colours (a byte each, 0 see-through), in a block of memory of its own: px_tab says where
; and how large. Its frame's picture is only what says which ("PIXS", its number, its size), so a
; page kept to go back to, or a frame copied, is small; the pixels are let go when a page is opened,
; and when there is no room, those no frame shows. Saved, they come after the page's frames.

; A frame's picture A0 (D0 bytes) drawn at pic_bm, pic_dw × pic_dh: a Calamus picture, or pixels.
; Pixels drawn larger: each the one of its own that is there. Drawn smaller: each the mean of those
; of its own that are there (4 × 4 of them at most), in NovaOS's colours as a PNG's are; see-through
; where fewer than a quarter of them have a colour
render_pic:
        cmp.l   #"PIXS",(a0)
        bne     render_cvg
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #0,d0
        move.w  PD_ID(a0),d0
        cmp.w   #MAX_PX,d0
        bhs     .done
        lsl.l   #3,d0
        lea     px_tab,a1
        add.l   d0,a1
        move.l  PXT_PTR(a1),d0
        beq     .done
        move.l  d0,a3                           ; A3 its pixels
        moveq   #0,d6
        move.w  PXT_W(a1),d6
        move.l  d6,px_w
        moveq   #0,d7                           ; D7 its rows
        move.w  PXT_H(a1),d7
        moveq   #0,d4
        move.w  pic_dw,d4
        beq     .done
        moveq   #0,d5                           ; D5 the rows to draw
        move.w  pic_dh,d5
        beq     .done
        move.l  d6,d2                           ; D2 a pixel drawn's step across in it (16.16) …
        swap    d2
        clr.w   d2
        divu.l  d4,d2
        move.l  d7,d3                           ; … D3 down
        swap    d3
        clr.w   d3
        divu.l  d5,d3
        move.l  pic_bm,a1
        cmp.l   #$10000,d2                      ; smaller, either way: the mean
        bhi     .mean
        cmp.l   #$10000,d3
        bhi     .mean
        move.l  d3,d1                           ; D1 where in it this row is (from a step's middle)
        lsr.l   #1,d1
.row:   move.l  d1,d0
        clr.w   d0
        swap    d0
        cmp.l   d7,d0
        blo.s   .rok
        move.l  d7,d0
        subq.l  #1,d0
.rok:   mulu.l  px_w,d0
        lea     (a3,d0.l),a0                    ; its row
        move.l  d2,d0
        lsr.l   #1,d0
        moveq   #0,d6
        move.w  pic_dw,d6
.px:    move.l  d0,d4
        clr.w   d4
        swap    d4
        move.b  (a0,d4.l),(a1)+
        add.l   d2,d0
        subq.l  #1,d6
        bne.s   .px
        add.l   d3,d1
        subq.l  #1,d5
        bne.s   .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.mean:  move.l  a3,av_src
        move.l  d7,px_h
        move.l  d2,av_sx
        move.l  d3,av_sy
        move.l  d2,d0                           ; so many of its own across for each drawn, 1–4 …
        add.l   #$FFFF,d0
        clr.w   d0
        swap    d0
        bne.s   .kx1
        moveq   #1,d0
.kx1:   cmp.l   #4,d0
        bls.s   .kx
        moveq   #4,d0
.kx:    move.w  d0,av_kx
        move.l  d2,d1
        divu.l  d0,d1
        move.l  d1,av_px                        ; … that far apart
        move.l  d3,d0                           ; and down
        add.l   #$FFFF,d0
        clr.w   d0
        swap    d0
        bne.s   .ky1
        moveq   #1,d0
.ky1:   cmp.l   #4,d0
        bls.s   .ky
        moveq   #4,d0
.ky:    move.w  d0,av_ky
        move.l  d3,d1
        divu.l  d0,d1
        move.l  d1,av_py
        jsr     png_nears                       ; (NovaOS's colours by their RGB: png_exact)
        lea     VID+VID_PALETTE,a0
        lea     px_rgb,a4
        move.w  #255,d0
.pal:   move.l  (a0)+,(a4)+
        dbf     d0,.pal
        lea     px_rgb,a4
        lea     dither,a2                       ; the cube's parts: red (+ the cube's start), green, blue
        lea     4096(a2),a5
        lea     8192(a2),a6
        clr.l   av_y
        clr.w   av_dy
.arow:  lea     av_rows,a0                      ; the rows of its own this row is from
        move.l  av_y,d1
        move.w  av_ky,d4
.arp:   move.l  d1,d0
        clr.w   d0
        swap    d0
        cmp.l   px_h,d0
        blo.s   .arok
        move.l  px_h,d0
        subq.l  #1,d0
.arok:  mulu.l  px_w,d0
        add.l   av_src,d0
        move.l  d0,(a0)+
        add.l   av_py,d1
        subq.w  #1,d4
        bne.s   .arp
        clr.l   av_x
        clr.w   av_dx
.apx:   moveq   #0,d0                           ; D0–D2 the red, green and blue of them added, D3 how many
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        lea     av_rows,a0
        move.w  av_ky,av_j
.ay:    move.l  (a0)+,a3
        move.l  av_x,d4
        move.w  av_kx,d6
.ax:    move.l  d4,d7
        clr.w   d7
        swap    d7
        cmp.l   px_w,d7
        blo.s   .axok
        move.l  px_w,d7
        subq.l  #1,d7
.axok:  moveq   #0,d5
        move.b  (a3,d7.l),d5
        beq.s   .anext
        lsl.w   #2,d5
        move.l  (a4,d5.w),d5                    ; $00RRGGBB
        moveq   #0,d7
        move.b  d5,d7
        add.l   d7,d2
        lsr.l   #8,d5
        move.b  d5,d7
        add.l   d7,d1
        lsr.l   #8,d5
        move.b  d5,d7
        add.l   d7,d0
        addq.w  #1,d3
.anext: add.l   av_px,d4
        subq.w  #1,d6
        bne.s   .ax
        subq.w  #1,av_j
        bne.s   .ay
        moveq   #0,d5                           ; (see-through, if fewer than a quarter of them have
        tst.w   d3                              ; a colour: a thin line stays)
        beq.s   .aput
        move.w  av_kx,d4
        mulu.w  av_ky,d4
        lsr.w   #2,d4
        cmp.w   d4,d3
        blo.s   .aput
        divu.w  d3,d0
        and.l   #$FF,d0
        divu.w  d3,d1
        and.l   #$FF,d1
        divu.w  d3,d2
        and.l   #$FF,d2
        jsr     png_exact                       ; NovaOS's own colour: itself
        bne.s   .acol
        move.w  av_dy,d4                        ; else dithered in its cube: the place in the Bayer matrix
        and.w   #3,d4
        lsl.w   #2,d4
        move.w  av_dx,d5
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
.acol:  move.b  d3,d5
.aput:  move.b  d5,(a1)+
        move.l  av_sx,d4
        add.l   d4,av_x
        addq.w  #1,av_dx
        move.w  av_dx,d4
        cmp.w   pic_dw,d4
        blo     .apx
        move.l  av_sy,d4
        add.l   d4,av_y
        addq.w  #1,av_dy
        move.w  av_dy,d4
        cmp.w   pic_dh,d4
        blo     .arow
        bra     .done

; Room for a picture of D1 × D2 pixels → D0 its number, A1 its pixels (cleared); D0 −1 (N set) if
; there is none
px_make:
        movem.l d1-d4/a2,-(sp)
        move.l  d1,d3
        move.l  d2,d4
        lea     px_tab,a2
        moveq   #0,d0
.find:  tst.l   PXT_PTR(a2)
        beq.s   .free
        addq.l  #PXT_SIZE,a2
        addq.w  #1,d0
        cmp.w   #MAX_PX,d0
        blo.s   .find
        bra.s   .fail
.free:  move.l  d0,-(sp)
        move.l  d3,d1
        mulu.l  d4,d1
        moveq   #MEM_CLEAR,d2
        rom     ROM_MEMALLOC
        move.l  d0,a1
        move.l  (sp)+,d0
        move.l  a1,d1
        beq.s   .fail
        move.l  a1,PXT_PTR(a2)
        move.w  d3,PXT_W(a2)
        move.w  d4,PXT_H(a2)
        bra.s   .done
.fail:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d4/a2
        tst.l   d0
        rts

; The same, those no frame shows let go first if there is no room
px_new: bsr     px_make
        bpl.s   .done
        moveq   #1,d0
        bsr     px_sweep
        bsr     px_make
.done:  rts

; Picture D0's pixels let go
px_free:
        movem.l d0/a0-a1,-(sp)
        cmp.l   #MAX_PX,d0
        bhs.s   .done
        lsl.l   #3,d0
        lea     px_tab,a1
        add.l   d0,a1
        move.l  PXT_PTR(a1),d0
        beq.s   .done
        move.l  d0,a0
        rom     ROM_MEMFREE
        clr.l   PXT_PTR(a1)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The picture A0 (a frame's): if it is one of pixels, that one marked as shown (px_used)
px_mark:
        movem.l d0/a1,-(sp)
        cmp.l   #"PIXS",(a0)
        bne.s   .done
        moveq   #0,d0
        move.w  PD_ID(a0),d0
        cmp.w   #MAX_PX,d0
        bhs.s   .done
        lea     px_used,a1
        st      (a1,d0.w)
.done:  movem.l (sp)+,d0/a1
        rts

; The pictures of pixels the page's frames show marked (px_used; none marked before)
px_marks:
        movem.l d0-d1/a0/a2,-(sp)
        lea     px_used,a0
        moveq   #(MAX_PX/4)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        moveq   #0,d1
.frame: cmp.w   nz,d1
        bhs.s   .done
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d1.w),d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        bne.s   .next
        tst.l   FR_PLEN(a2)
        beq.s   .next
        bsr     pic_of
        bsr     px_mark
.next:  addq.w  #1,d1
        bra.s   .frame
.done:  movem.l (sp)+,d0-d1/a0/a2
        rts

; The pictures of pixels neither a frame shows (D0 = 0: whatever the frames say) nor the frame
; copied let go; with any let go, nothing to go back to (the pages kept may show them)
px_sweep:
        movem.l d0-d2/a0-a2,-(sp)
        tst.l   d0
        beq.s   .none
        bsr     px_marks
        bra.s   .clip
.none:  lea     px_used,a0
        moveq   #(MAX_PX/4)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
.clip:  tst.l   clip_len
        beq.s   .free
        move.l  clipbuf,a0
        cmp.b   #K_PICTURE,FR_KIND(a0)
        bne.s   .free
        tst.l   FR_PLEN(a0)
        beq.s   .free
        lea     FR_SIZE(a0),a0
        bsr     px_mark
.free:  lea     px_tab,a2
        lea     px_used,a1
        moveq   #0,d2
        moveq   #0,d1
.each:  tst.b   (a1,d1.w)
        bne.s   .next
        tst.l   PXT_PTR(a2)
        beq.s   .next
        move.l  d1,d0
        bsr     px_free
        moveq   #1,d2
.next:  addq.l  #PXT_SIZE,a2
        addq.w  #1,d1
        cmp.w   #MAX_PX,d1
        blo.s   .each
        tst.l   d2
        beq.s   .done
        clr.l   u_top
        move.l  #UNDO_MAX,r_bot
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The picture in fbuf (D7 bytes: a PNG or an .n68i) read as pixels of NovaOS's colours, one of
; px_tab's → D0 which, or −1 (N set; msg says why)
read_pixels:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  fbuf,a2
        cmp.l   #"N68I",(a2)
        beq     .n68i
        move.l  #txt_toobig,msg                 ; a PNG: its size (IHDR's) first
        move.l  16(a2),d1
        beq     .bad
        cmp.l   #PX_MAXW,d1
        bhi     .no
        move.l  20(a2),d2
        beq     .bad
        cmp.l   #PX_MAXH,d2
        bhi     .no
        move.l  #txt_nomem,msg
        bsr     px_new                          ; → D0, A1 its pixels
        bmi     .no
        move.l  d0,d6
        move.l  a1,a3
        move.l  #PNG_RAW_MAX,d1                 ; (where it is unpacked: until it is read)
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq.s   .drop
        move.l  d0,png_raw
        move.l  a2,a0
        move.l  d7,d0
        move.l  a3,a1
        bsr     png_decode
        move.l  d0,d5
        move.l  png_raw,a0
        rom     ROM_MEMFREE
        move.l  #txt_badpic,msg
        tst.l   d5
        bmi.s   .drop
        bra     .read
.drop:  move.l  d6,d0
        bsr     px_free
        bra     .no
.n68i:  move.l  #txt_badpic,msg                 ; an .n68i: a byte a pixel, its first frame
        cmp.w   #IMGF_INDEXED,IMG_FORMAT(a2)
        bne     .no
        moveq   #0,d1
        move.w  IMG_W(a2),d1
        beq     .no
        moveq   #0,d2
        move.w  IMG_H(a2),d2
        beq     .no
        move.l  #txt_toobig,msg
        cmp.l   #PX_MAXW,d1
        bhi     .no
        cmp.l   #PX_MAXH,d2
        bhi     .no
        move.l  #txt_badpic,msg
        moveq   #0,d0                           ; its palette and its pixels: all in the file?
        move.w  IMG_COLOURS(a2),d0
        lsl.l   #2,d0
        add.l   #IMG_PALETTE,d0
        cmp.l   d7,d0
        bhi     .no
        move.l  d1,d0
        mulu.l  d2,d0
        add.l   IMG_DATA(a2),d0
        bcs     .no
        cmp.l   d7,d0
        bhi     .no
        move.l  #txt_nomem,msg
        bsr     px_new
        bmi     .no
        move.l  d0,d6
        bsr     n68i_pixels
.read:  clr.l   msg
        move.l  d6,d0
        bra.s   .done
.bad:   move.l  #txt_badpic,msg
.no:    moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a6
        tst.l   d0
        rts

; The .n68i A2's pixels (its first frame, D1 × D2) → A1 in NovaOS's colours, as a PNG's are: a
; colour NovaOS has is itself, another is dithered in its cube; 0 and see-through ones are 0
n68i_pixels:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  d1,px_w
        move.l  d2,px_h
        jsr     png_nears                       ; (NovaOS's colours by their RGB: png_exact)
        lea     VID+VID_PALETTE,a0              ; each colour's RGB: NovaOS's own …
        lea     px_rgb,a3
        move.w  #255,d0
.own:   move.l  (a0)+,d1
        and.l   #$FFFFFF,d1
        move.l  d1,(a3)+
        dbf     d0,.own
        moveq   #0,d0                           ; … but the picture's where it has its own
        move.w  IMG_FIRST(a2),d0
        moveq   #0,d1
        move.w  IMG_COLOURS(a2),d1
        lea     IMG_PALETTE(a2),a0
        lea     px_rgb,a3
        move.l  d0,d2
        lsl.l   #2,d2
        add.l   d2,a3
.pal:   tst.l   d1
        beq.s   .pald
        cmp.w   #256,d0
        bhs.s   .pald
        move.l  (a0)+,d2                        ; $AARRGGBB
        move.l  d2,d3
        and.l   #$FFFFFF,d3
        rol.l   #8,d2
        tst.b   d2
        bne.s   .opq
        bset    #31,d3                          ; (see-through)
.opq:   move.l  d3,(a3)+
        addq.w  #1,d0
        subq.l  #1,d1
        bra.s   .pal
.pald:  bset    #7,px_rgb                       ; (0: see-through)
        lea     px_rgb,a3                       ; each colour: NovaOS's that is exactly it, or 0
        lea     px_same,a4
        moveq   #0,d4
.map:   move.l  (a3)+,d3
        bmi.s   .mnone
        moveq   #0,d2
        move.b  d3,d2
        lsr.l   #8,d3
        moveq   #0,d1
        move.b  d3,d1
        lsr.l   #8,d3
        moveq   #0,d0
        move.b  d3,d0
        jsr     png_exact
        bne.s   .mput
.mnone: moveq   #0,d3
.mput:  move.b  d3,(a4)+
        addq.w  #1,d4
        cmp.w   #256,d4
        blo.s   .map
        move.l  a2,a0                           ; its pixels
        add.l   IMG_DATA(a2),a0
        lea     dither,a2                       ; the cube's parts: red (+ the cube's start), green, blue
        lea     4096(a2),a5
        lea     8192(a2),a6
        lea     px_rgb,a3
        lea     px_same,a4
        moveq   #0,d7                           ; y
.row:   moveq   #0,d6                           ; x
.px:    moveq   #0,d0
        move.b  (a0)+,d0
        move.b  (a4,d0.w),d3
        bne.s   .put
        lsl.w   #2,d0
        move.l  (a3,d0.w),d1
        bmi.s   .put                            ; (see-through: 0)
        moveq   #0,d2
        move.b  d1,d2                           ; blue
        lsr.l   #8,d1
        moveq   #0,d0
        move.w  d1,d0
        lsr.w   #8,d0                           ; red
        and.w   #$FF,d1                         ; green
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
.put:   move.b  d3,(a1)+
        addq.l  #1,d6
        cmp.l   px_w,d6
        blo.s   .px
        addq.l  #1,d7
        cmp.l   px_h,d7
        blo.s   .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; A new frame A2 for the picture of pixels A0 (its frame's picture): as large as it is at 96 pixels
; an inch, at most 160 × 220 mm, 20 mm in from the page's top left
own_size:
        movem.l d0-d2,-(sp)
        moveq   #0,d0
        move.w  PD_W(a0),d0
        mulu.l  #254,d0
        divu.l  #96,d0                          ; tenths of a millimetre
        moveq   #0,d1
        move.w  PD_H(a0),d1
        mulu.l  #254,d1
        divu.l  #96,d1
        cmp.l   #1600,d0
        bls.s   .wide
        mulu.l  #1600,d1
        divu.l  d0,d1
        move.l  #1600,d0
.wide:  cmp.l   #2200,d1
        bls.s   .high
        mulu.l  #2200,d0
        divu.l  d1,d0
        move.l  #2200,d1
.high:  cmp.l   #50,d0
        bhs.s   .wmin
        moveq   #50,d0
.wmin:  cmp.l   #50,d1
        bhs.s   .hmin
        moveq   #50,d1
.hmin:  move.w  #200,FR_X(a2)
        move.w  #200,FR_Y(a2)
        move.w  d0,FR_W(a2)
        move.w  d1,FR_H(a2)
        movem.l (sp)+,d0-d2
        rts

; The pictures of pixels the page's frames show written after the page (file D3): "RAST", how
; many, then each: its number, its width and height, 0 (its bytes as they are), how many, its bytes
; → px_bad 0 if all were written
save_pixels:
        movem.l d0-d6/a0-a2,-(sp)
        clr.w   px_bad
        bsr     px_marks
        lea     px_tab,a2                       ; how many
        lea     px_used,a1
        moveq   #0,d4
        moveq   #0,d5
.count: tst.b   (a1,d5.w)
        beq.s   .cn
        tst.l   PXT_PTR(a2)
        beq.s   .cn
        addq.w  #1,d4
.cn:    addq.l  #PXT_SIZE,a2
        addq.w  #1,d5
        cmp.w   #MAX_PX,d5
        blo.s   .count
        tst.w   d4
        beq     .done
        lea     px_head,a0
        move.l  #"RAST",(a0)
        move.w  d4,4(a0)
        clr.w   6(a0)
        move.l  d3,d1
        moveq   #8,d2
        rom     ROM_WRITE
        cmp.l   #8,d0
        bne     .fail
        lea     px_tab,a2
        moveq   #0,d5
.each:  lea     px_used,a1
        tst.b   (a1,d5.w)
        beq.s   .next
        tst.l   PXT_PTR(a2)
        beq.s   .next
        lea     px_head,a0
        move.w  d5,(a0)
        move.w  PXT_W(a2),2(a0)
        move.w  PXT_H(a2),4(a0)
        clr.w   6(a0)
        moveq   #0,d6
        move.w  PXT_W(a2),d6
        mulu.w  PXT_H(a2),d6
        move.l  d6,8(a0)
        move.l  d3,d1
        moveq   #12,d2
        rom     ROM_WRITE
        cmp.l   #12,d0
        bne.s   .fail
        move.l  PXT_PTR(a2),a0
        move.l  d6,d2
        rom     ROM_WRITE
        cmp.l   d6,d0
        bne.s   .fail
.next:  addq.l  #PXT_SIZE,a2
        addq.w  #1,d5
        cmp.w   #MAX_PX,d5
        blo.s   .each
        bra.s   .done
.fail:  move.w  #1,px_bad
.done:  movem.l (sp)+,d0-d6/a0-a2
        rts

; After a page read from keep (its frames end doc_end bytes into the file): its pictures of pixels
; read too, each given a number here, and the frames told theirs (a frame whose pixels are not
; there: without a picture)
load_pixels:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d0                           ; the page before's let go (the frames' numbers are
        bsr     px_sweep                        ; the file's yet)
        lea     px_map,a0                       ; the file's numbers → here: none yet
        moveq   #MAX_PX-1,d0
.none:  move.w  #-1,(a0)+
        dbf     d0,.none
        lea     keep,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi     .fix
        move.l  d0,d7                           ; D7 the file
        move.l  d7,d1
        move.l  doc_end,d2
        moveq   #SEEK_SET,d3
        rom     ROM_SEEK
        cmp.l   doc_end,d0
        bne     .close
        lea     px_head,a0
        moveq   #8,d2
        rom     ROM_READ
        cmp.l   #8,d0
        bne     .close
        cmp.l   #"RAST",px_head
        bne     .close
        moveq   #0,d6
        move.w  px_head+4,d6                    ; D6 how many
.each:  tst.w   d6
        beq     .close
        move.l  d7,d1
        lea     px_head,a0
        moveq   #12,d2
        rom     ROM_READ
        cmp.l   #12,d0
        bne     .close
        lea     px_head,a0
        moveq   #0,d4
        move.w  (a0),d4                         ; D4 its number in the file
        cmp.w   #MAX_PX,d4
        bhs     .close
        moveq   #0,d1
        move.w  2(a0),d1
        beq     .close
        cmp.l   #PX_MAXW,d1
        bhi     .close
        moveq   #0,d2
        move.w  4(a0),d2
        beq     .close
        cmp.l   #PX_MAXH,d2
        bhi     .close
        tst.w   6(a0)                           ; (packed some way not known)
        bne     .close
        move.l  d1,d5
        mulu.l  d2,d5
        cmp.l   8(a0),d5
        bne     .close
        bsr     px_make                         ; → D0 its number here, A1 its pixels
        bmi     .close
        move.l  d0,d3
        move.l  a1,a0
        move.l  d7,d1
        move.l  d5,d2
        rom     ROM_READ
        cmp.l   d5,d0
        beq.s   .got
        move.l  d3,d0
        bsr     px_free
        bra.s   .close
.got:   lea     px_map,a0
        add.w   d4,d4
        move.w  d3,(a0,d4.w)
        subq.w  #1,d6
        bra     .each
.close: move.l  d7,d1
        rom     ROM_CLOSE
.fix:   moveq   #0,d6                           ; the frames: the file's numbers → here
.frame: cmp.w   nz,d6
        bhs.s   .done
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        bne.s   .next
        tst.l   FR_PLEN(a2)
        beq.s   .next
        bsr     pic_of
        cmp.l   #"PIXS",(a0)
        bne.s   .next
        moveq   #0,d1
        move.w  PD_ID(a0),d1
        cmp.w   #MAX_PX,d1
        bhs.s   .gone
        lea     px_map,a1
        add.w   d1,d1
        move.w  (a1,d1.w),d1
        bmi.s   .gone
        move.w  d1,PD_ID(a0)
        bra.s   .next
.gone:  clr.l   FR_PLEN(a2)
.next:  addq.w  #1,d6
        bra.s   .frame
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; A Calamus picture A0 (D0 bytes) drawn at pic_bm, pic_dw × pic_dh: its paths (kind 4), lines (1),
; circles (5) and arcs (7); a group (32) holds more of them, their boxes within its own
render_cvg:
        movem.l d0-d7/a0-a4,-(sp)
        lea     (a0,d0.l),a4                    ; its end
        lea     22(a0),a0
        clr.w   grp_n                           ; in no group: the picture whole
        clr.w   grp_x
        clr.w   grp_y
        move.w  #16384,grp_w
        move.w  #16384,grp_h
.rec:   move.w  grp_n,d2                        ; a group's end: what it lay in again
        beq.s   .in
        lea     grp_stack,a3
        mulu.w  #GRP_SIZE,d2
        lea     -GRP_SIZE(a3,d2.l),a3
        cmp.l   (a3),a0
        blo.s   .in
        move.w  4(a3),grp_x
        move.w  6(a3),grp_y
        move.w  8(a3),grp_w
        move.w  10(a3),grp_h
        subq.w  #1,grp_n
        bra.s   .rec
.in:    lea     6(a0),a1
        cmp.l   a4,a1
        bhi     .done
        move.w  (a0),d0                         ; its kind (in a group: its top bit set)
        and.w   #$7FFF,d0
        move.l  2(a0),d1                        ; its length
        cmp.l   #6,d1
        blo     .done
        lea     (a0,d1.l),a2                    ; the next
        cmp.l   a4,a2
        bhi     .done
        cmp.w   #32,d0
        beq.s   .group
        cmp.w   #4,d0                           ; a path,
        beq.s   .draw
        cmp.w   #1,d0                           ; a line,
        beq.s   .draw
        cmp.w   #5,d0                           ; a circle,
        beq.s   .draw
        cmp.w   #7,d0                           ; an arc: drawn
        bne.s   .next
.draw:  cmp.l   #26,d1
        blo.s   .next
        move.w  d0,rec_kind
        bsr     cvg_path
.next:  move.l  a2,a0
        bra     .rec
.group: cmp.l   #14,d1
        blo.s   .next
        cmp.w   #GRP_MAX,grp_n                  ; (too deep: left)
        bhs.s   .next
        move.w  grp_n,d2
        lea     grp_stack,a3
        mulu.w  #GRP_SIZE,d2
        lea     (a3,d2.l),a3
        move.l  a2,(a3)                         ; its end, and what it lies in
        move.w  grp_x,4(a3)
        move.w  grp_y,6(a3)
        move.w  grp_w,8(a3)
        move.w  grp_h,10(a3)
        addq.w  #1,grp_n
        lea     6(a0),a1                        ; its box, within that
        bsr     grp_box
        move.w  d0,grp_x
        move.w  d1,grp_y
        move.w  d2,grp_w
        move.w  d3,grp_h
        lea     14(a0),a0                       ; what it holds
        bra     .rec
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; A box at A1 (x, y, width, height: 0–16384 in the group it lies in) → D0–D3 the same in the picture
grp_box:
        move.w  (a1),d0
        muls.w  grp_w,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.w   grp_x,d0
        move.w  2(a1),d1
        muls.w  grp_h,d1
        asr.l   #8,d1
        asr.l   #6,d1
        add.w   grp_y,d1
        move.w  4(a1),d2
        muls.w  grp_w,d2
        asr.l   #8,d2
        asr.l   #6,d2
        move.w  6(a1),d3
        muls.w  grp_h,d3
        asr.l   #8,d3
        asr.l   #6,d3
        rts

; A path of a Calamus picture (its record at A0, its end A2): filled, its line drawn. Its commands:
; 0 a move, 1 a line, 2 a curve of three points, 3 an arc (its middle, its radii, from an angle to
; an angle: a circle's whole turn, or a part of one); any other its end
cvg_path:
        movem.l d0-d7/a0-a2,-(sp)
        lea     6(a0),a1                        ; its box in the picture (0–16384), from its group's
        bsr     grp_box
        move.w  d0,rec_x
        move.w  d1,rec_y
        move.w  d2,rec_w
        move.w  d3,rec_h
        move.w  14(a0),rec_ff                   ; filled, how dark (%)
        cmp.b   #1,22(a0)                       ; (its line alone, a ring round what is under it: not)
        bne.s   .dark
        clr.w   rec_ff
.dark:  move.w  16(a0),rec_fa
        move.w  18(a0),rec_lf                   ; its line, how dark
        move.w  20(a0),rec_la
        bne.s   .inked                          ; (a line of no colour is no line: a white circle
        clr.w   rec_lf                          ; laid on a black one leaves its ring)
.inked: move.w  rec_lf,flat_keep                ; (drawn: its level parts kept too)
        lea     26(a0),a1                       ; its commands
        bsr     clear_edges
.cmd:   lea     2(a1),a0
        cmp.l   a2,a0
        bhi     .end
        move.w  (a1)+,d0
        tst.w   d0
        beq.s   .move
        cmp.w   #1,d0
        beq.s   .line
        cmp.w   #2,d0
        beq     .curve
        cmp.w   #3,d0
        beq     .arc
        bra     .end                            ; 15 or 5: its end (or what it cannot be)
.move:  lea     4(a1),a0
        cmp.l   a2,a0
        bhi     .end
        bsr     cvg_close
        bsr     cvg_point
        move.l  d0,sx
        move.l  d1,sy
        move.l  d0,cx
        move.l  d1,cy
        move.w  #1,open_c
        bra.s   .cmd
.line:  lea     4(a1),a0
        cmp.l   a2,a0
        bhi     .end
        bsr     cvg_point
        move.l  d0,d2
        move.l  d1,d3
        move.l  cx,d0
        move.l  cy,d1
        bsr     add_edge
        move.l  d2,cx
        move.l  d3,cy
        bra     .cmd
.curve: lea     12(a1),a0
        cmp.l   a2,a0
        bhi     .end
        bsr     cvg_point
        move.l  d0,qx
        move.l  d1,qy
        bsr     cvg_point
        move.l  d0,rx
        move.l  d1,ry
        bsr     cvg_point
        move.l  d0,ex
        move.l  d1,ey
        bsr     cubic_edges
        bra     .cmd
.arc:   lea     12(a1),a0
        cmp.l   a2,a0
        bhi     .end
        move.w  (a1)+,arc_cx                    ; its middle, its radii
        move.w  (a1)+,arc_cy
        move.w  (a1)+,arc_rx
        move.w  (a1)+,arc_ry
        move.w  (a1)+,d0                        ; from this angle to that (degrees, anticlockwise from
        move.w  (a1)+,d1                        ; the right)
        cmp.w   #720,d0
        bhi     .cmd
        cmp.w   #720,d1
        bhi     .cmd
        cmp.w   d0,d1
        bhs.s   .round
        add.w   #360,d1                         ; (past a whole turn's end)
.round: move.w  d0,arc_a
        move.w  d1,arc_end
.turn:  move.w  arc_a,d0
        bsr     sincos                          ; → D1 its cosine, D2 its sine (× 16384)
        muls.w  arc_rx,d1
        asr.l   #8,d1
        asr.l   #6,d1
        add.w   arc_cx,d1
        muls.w  arc_ry,d2
        asr.l   #8,d2
        asr.l   #6,d2
        neg.w   d2
        add.w   arc_cy,d2
        move.w  d1,d0
        move.w  d2,d1
        bsr     box_point
        move.l  d0,d2
        move.l  d1,d3
        tst.w   open_c                          ; (no move before it: it begins here)
        bne.s   .join
        move.l  d2,sx
        move.l  d3,sy
        move.w  #1,open_c
        bra.s   .here
.join:  move.l  cx,d0
        move.l  cy,d1
        bsr     add_edge
.here:  move.l  d2,cx
        move.l  d3,cy
        move.w  arc_a,d0                        ; five degrees on, its end last
        cmp.w   arc_end,d0
        bhs     .cmd
        addq.w  #5,d0
        cmp.w   arc_end,d0
        bls.s   .step
        move.w  arc_end,d0
.step:  move.w  d0,arc_a
        bra     .turn
.end:   bsr     cvg_close
        tst.w   rec_ff                          ; filled
        beq.s   .lines
        tst.w   nedges
        beq.s   .lines
        move.w  rec_fa,d0
        bsr     grey_of
        move.b  d0,pic_colour
        bsr     fill_edges
.lines: tst.w   rec_lf                          ; its line, a pixel wide
        beq.s   .done
        move.w  rec_la,d0
        bsr     grey_of
        bsr     stroke_edges
.done:  clr.w   flat_keep
        movem.l (sp)+,d0-d7/a0-a2
        rts

; A Calamus contour's end: closed, back to where it began; a line's and an arc's left open
cvg_close:
        cmp.w   #1,rec_kind
        beq.s   .open
        cmp.w   #7,rec_kind
        bne     close_contour
.open:  clr.w   open_c
        rts

; A point of a Calamus path at A1 (0–16384 in its box, signed: it may lie before the box's corner,
; as the box may before the picture's) → D0, D1 in the picture drawn (1/16 px), kept within it
cvg_point:
        move.w  (a1)+,d0
        move.w  (a1)+,d1
; … and the point D0, D1 in the box
box_point:
        move.l  d2,-(sp)
        muls.w  rec_w,d0
        moveq   #14,d2
        asr.l   d2,d0
        move.w  rec_x,d2
        ext.l   d2
        add.l   d2,d0
        bpl.s   .xin
        moveq   #0,d0
.xin:   cmp.l   #$FFFF,d0
        bls.s   .xok
        move.l  #$FFFF,d0
.xok:   mulu.w  pic_dw,d0
        moveq   #10,d2
        lsr.l   d2,d0
        muls.w  rec_h,d1
        moveq   #14,d2
        asr.l   d2,d1
        move.w  rec_y,d2
        ext.l   d2
        add.l   d2,d1
        bpl.s   .yin
        moveq   #0,d1
.yin:   cmp.l   #$FFFF,d1
        bls.s   .yok
        move.l  #$FFFF,d1
.yok:   mulu.w  pic_dh,d1
        moveq   #10,d2
        lsr.l   d2,d1
        move.l  (sp)+,d2
        rts

; D0 = an angle in degrees (0–720) → D1 its cosine, D2 its sine, each × 16384
sincos: movem.l d0/d3/a0,-(sp)
        and.l   #$FFFF,d0
        divu.w  #360,d0
        swap    d0                              ; (what is over whole turns)
        lea     sines,a0
        move.w  d0,d3
        bsr.s   .sine
        move.w  d3,d2
        move.w  d0,d3
        add.w   #90,d3
        cmp.w   #360,d3
        blo.s   .cos
        sub.w   #360,d3
.cos:   bsr.s   .sine
        move.w  d3,d1
        movem.l (sp)+,d0/d3/a0
        rts
.sine:  cmp.w   #180,d3                         ; D3 = 0–359 → its sine
        blo.s   .upper
        sub.w   #180,d3
        bsr.s   .upper
        neg.w   d3
        rts
.upper: cmp.w   #90,d3
        bls.s   .first
        neg.w   d3
        add.w   #180,d3
.first: add.w   d3,d3
        move.w  (a0,d3.w),d3
        rts

; A Calamus grey (its low byte how dark, %) → D0 the colour nearest it
grey_of:
        and.l   #$FF,d0
        beq.s   .white
        cmp.l   #100,d0
        bls.s   .pc
        moveq   #100,d0
.pc:    mulu.w  #16,d0
        add.l   #50,d0
        divu.w  #100,d0
        and.l   #$FFFF,d0
        bne.s   .some
        moveq   #1,d0
.some:  move.l  a0,-(sp)
        lea     pic_ramp,a0
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        move.l  (sp)+,a0
        rts
.white: move.l  #C_SNOW,d0
        rts

; The edges filled in the picture drawn (within their bounds and its own)
fill_edges:
        movem.l d0-d1,-(sp)
        move.l  e_top,d0
        asr.l   #4,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.l  e_bot,d1
        add.l   #15,d1
        asr.l   #4,d1
        cmp.w   pic_dh,d1
        ble.s   .bot
        move.w  pic_dh,d1
        ext.l   d1
.bot:   sub.l   d0,d1
        ble.s   .done
        move.w  d0,ras_y0
        move.w  d1,ras_h
        move.l  e_left,d0
        asr.l   #4,d0
        bpl.s   .left
        moveq   #0,d0
.left:  move.l  e_right,d1
        add.l   #16+15,d1
        asr.l   #4,d1
        cmp.w   pic_dw,d1
        ble.s   .right
        move.w  pic_dw,d1
        ext.l   d1
.right: sub.l   d0,d1
        ble.s   .done
        cmp.l   #ACC_MAX,d1
        bls.s   .wide
        move.l  #ACC_MAX,d1
.wide:  move.w  d0,ras_x0
        move.w  d1,ras_w
        move.w  #1,ras_mode
        bsr     raster
.done:  movem.l (sp)+,d0-d1
        rts

; The edges drawn as lines a pixel wide, colour D0, in the picture drawn
stroke_edges:
        movem.l d0-d7/a0,-(sp)
        move.b  d0,pic_colour
        lea     edges,a0
        move.w  nedges,d7
        subq.w  #1,d7
        bmi.s   .level
.edge:  move.l  E_X0(a0),d0
        asr.l   #4,d0
        move.l  E_Y0(a0),d1
        asr.l   #4,d1
        move.l  E_X1(a0),d2
        asr.l   #4,d2
        move.l  E_Y1(a0),d3
        asr.l   #4,d3
        bsr     bm_line
        lea     E_SIZE(a0),a0
        dbf     d7,.edge
.level: lea     flats,a0                        ; and those that lie level
        move.w  nflats,d7
        subq.w  #1,d7
        bmi.s   .done
.flat:  move.l  (a0)+,d0
        asr.l   #4,d0
        move.l  (a0)+,d2
        asr.l   #4,d2
        move.l  (a0)+,d1
        asr.l   #4,d1
        move.l  d1,d3
        bsr     bm_line
        dbf     d7,.flat
.done:  movem.l (sp)+,d0-d7/a0
        rts

; A line from D0, D1 to D2, D3 in the picture drawn, pic_colour
bm_line:
        movem.l d0-d7,-(sp)
        move.l  d2,d4
        sub.l   d0,d4                           ; across
        move.l  d3,d5
        sub.l   d1,d5                           ; down
        move.l  d4,d6
        bpl.s   .ax
        neg.l   d6
.ax:    move.l  d5,d7
        bpl.s   .ay
        neg.l   d7
.ay:    cmp.l   d7,d6
        bhs.s   .steps
        move.l  d7,d6                           ; D6 its steps
.steps: moveq   #0,d7
.step:  move.l  d0,d2
        move.l  d1,d3
        tst.l   d6
        beq.s   .plot
        move.l  d4,d2
        muls.l  d7,d2
        divs.l  d6,d2
        add.l   d0,d2
        move.l  d5,d3
        muls.l  d7,d3
        divs.l  d6,d3
        add.l   d1,d3
.plot:  bsr     bm_plot
        addq.l  #1,d7
        cmp.l   d6,d7
        bls.s   .step
        movem.l (sp)+,d0-d7
        rts

; The pixel D2, D3 of the picture drawn set to pic_colour, if it is in it
bm_plot:
        tst.l   d2
        bmi.s   .out
        tst.l   d3
        bmi.s   .out
        cmp.w   pic_dw,d2
        bge.s   .out
        cmp.w   pic_dh,d3
        bge.s   .out
        movem.l d3/a1,-(sp)
        move.l  pic_bm,a1
        mulu.w  pic_dw,d3
        add.l   d3,a1
        move.b  pic_colour,(a1,d2.l)
        movem.l (sp)+,d3/a1
.out:   rts

; ── Pressed, dragged ─────────────────────────────────────────────────────────

press:  clr.l   msg
        move.w  d3,press_mods
        clr.w   drag_mode                       ; (nothing dragged yet: a frame drawn before is not sized on
                                                ;   by the button held on the bar)
        tst.w   asking
        bne     ask_press
        tst.w   setup_on
        bne     setup_press
        tst.w   sym_on
        bne     sym_press
        tst.w   pal_open
        bne     pal_press
        tst.w   size_focus
        bne     size_press
        jsr     find_focus                      ; (not in the foot: the find bar's fields let go)
        cmp.w   #TOP_H,d2
        blt     bar_press
        move.w  win_h,d0
        sub.w   #STATUS_H,d0
        cmp.w   d0,d2
        bge     foot_press
        tst.w   strip_w                         ; the pages in small: one gone to
        beq.s   .nostrip
        move.w  view_x,d0
        add.w   view_w,d0
        sub.w   strip_w,d0
        cmp.w   d0,d1
        bge     strip_press
.nostrip:
        jsr     mate_press                      ; (two pages, the other one pressed: it is the one shown)
        bsr     size_done                       ; a size being typed: taken
        bsr     remember
        move.w  d1,press_x
        move.w  d2,press_y
        bsr     to_page
        move.l  d1,pg_x
        move.l  d2,pg_y
        clr.w   drag_mode
        clr.w   dragged
        move.w  press_y,d0                      ; a ruler: a guide drawn from it
        cmp.w   #TOP_H+RULER,d0
        blt     ruler_top
        move.w  press_x,d0
        cmp.w   #RULER,d0
        blt     ruler_left
        tst.w   link_mode                       ; linking: the frame its text goes on in
        bne     link_press
        move.w  editing,d0                      ; typing: the cursor put where it is pressed, in a
        bmi     .tools                          ; frame its text runs through
        bsr     hit_frame
        bmi     .leave
        move.l  d0,d4
        bsr     head_of
        cmp.w   editing,d0
        bne     .leave
        move.w  d4,drag_fr
        move.w  cur,d3                          ; (where it was)
        move.l  d4,d0
        move.l  pg_x,d1
        move.l  pg_y,d2
        bsr     place_cursor
        move.w  #4,drag_mode
        btst    #0,press_mods+1                 ; with Shift: the letters from where it was chosen
        beq.s   .here
        move.w  anc_fr,d0
        cmp.w   editing,d0
        bne.s   .from
        tst.w   anchor
        bpl     redraw
.from:  move.w  d3,anchor
        move.w  editing,anc_fr
        bra     redraw
.here:  move.w  cur,anchor                      ; dragged from here, letters are chosen
        move.w  editing,anc_fr
        btst    #4,press_mods+1                 ; a double-click: the word there
        beq     redraw
        bsr     word_sel
        clr.w   drag_mode
        bra     redraw
.leave: move.w  #-1,editing
.tools: tst.w   tool
        bne     new_frame_press
        move.w  sel,d0                          ; the handle the frame chosen is turned by, or a corner
        bmi.s   .frames                         ; of it
        jsr     path_press                      ; (or a point of the curve its text lies along)
        bne     redraw
        jsr     turner_press
        bne     redraw
        bsr     corner_hit
        tst.l   d0
        bmi.s   .frames
        move.w  d0,drag_corner
        move.w  #2,drag_mode
        bsr     keep_orig
        jsr     keep_corner
        bra     redraw
.frames:
        bsr     guide_hit                       ; a guide, moved
        bpl     guide_press
        bsr     hit_frame                       ; a frame (the highest there), or nothing: chosen,
        jsr     pick_press                      ; alone or with its group; with Shift one more, or
        moveq   #0,d0                           ; one fewer (and not dragged)
        move.w  sel,d0
        bmi     redraw
        bsr     keep_orig
        jsr     keep_all
        btst    #0,press_mods+1
        bne     redraw
        bsr     frame_at
        tst.b   FR_LOCK(a2)                     ; (locked: it stays where it is)
        bne.s   .held
        move.w  #1,drag_mode
.held:  btst    #4,press_mods+1                 ; a double-click: into it
        beq     redraw
        clr.w   drag_mode
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        beq     place_pic_sheet
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     redraw
        move.l  d0,d4
        bsr     head_of
        move.w  d0,editing
        move.w  #-1,anchor
        move.l  d4,d0
        move.l  pg_x,d1
        move.l  pg_y,d2
        bsr     place_cursor
        bra     redraw

; The foot pressed (D1, D2): the page before, the page after
foot_press:
        move.l  d1,d5
        move.l  d2,d6
        tst.w   finding                         ; finding: the bar's fields and buttons
        beq.s   .pages
        jsr     find_press
        beq     redraw
.pages: bsr     prev_rect
        rom     ROM_GUIHIT
        tst.l   d0
        bne     prev_page
        bsr     next_rect
        rom     ROM_GUIHIT
        tst.l   d0
        bne     next_page
        bra     none

; A ruler pressed: a guide drawn from it (made once it is on the view): across from the top one,
; down from the left one
ruler_top:
        tst.w   editing                         ; (typing: over the text's frame, a tab stop)
        bpl     tab_press
ruler_guide:
        clr.w   guide_kind
        bra.s   ruler_new
ruler_left:
        move.w  #$8000,guide_kind
ruler_new:
        move.w  #-1,guide_i
        move.w  #5,drag_mode
        bra     redraw_only

; The top ruler pressed while a text is typed in, over its first frame: a tab stop of the text's.
; The one there is taken to be dragged, or one is made there, on a whole millimetre
tab_press:
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        move.l  pg_x,d1
        moveq   #0,d0
        move.w  FR_X(a2),d0
        sub.l   d0,d1                           ; D1 from its left
        ble     ruler_guide                     ; (beside the frame: a guide, as ever)
        moveq   #0,d0
        move.w  FR_W(a2),d0
        cmp.l   d0,d1
        bge     ruler_guide
        moveq   #0,d2
        move.b  FR_TABN(a2),d2                  ; D2 how many it has
        lea     FR_TABS(a2),a0
        moveq   #0,d3
.find:  cmp.w   d2,d3                           ; one near enough?
        bhs.s   .new
        move.l  #TAB_AT,d0
        and.w   (a0,d3.w*2),d0
        sub.l   d1,d0
        bpl.s   .abs
        neg.l   d0
.abs:   cmp.l   #TAB_NEAR,d0
        bls.s   .take
        addq.w  #1,d3
        bra.s   .find
.new:   cmp.w   #MAX_TABS,d2
        bhs     beep_none
        bsr     snap
        tst.l   d1
        bgt.s   .where
        moveq   #SNAP,d1
.where: moveq   #0,d3                           ; its place among them, the lowest first
.seek:  cmp.w   d2,d3
        bhs.s   .put
        move.w  #TAB_AT,d0
        and.w   (a0,d3.w*2),d0
        cmp.w   d0,d1
        blo.s   .put
        addq.w  #1,d3
        bra.s   .seek
.put:   move.w  d2,d0                           ; (those after it up one)
.up:    cmp.w   d3,d0
        bls.s   .in
        move.w  -2(a0,d0.w*2),(a0,d0.w*2)
        subq.w  #1,d0
        bra.s   .up
.in:    move.w  d1,(a0,d3.w*2)
        addq.b  #1,FR_TABN(a2)
        move.w  d3,tab_i
        move.w  #7,drag_mode
        bra     changed
.take:  jmp     tab_take                        ; (to be dragged; double-clicked: of the next kind)

; A tab stop dragged (D1, D2 on the canvas): along the ruler it goes with it, on the nearest
; millimetre, between the stops beside it; pulled down off the ruler it is taken away
tab_drag:
        moveq   #0,d0
        move.w  editing,d0
        bmi     none
        bsr     frame_at
        lea     FR_TABS(a2),a0
        moveq   #0,d3
        move.w  tab_i,d3
        move.w  view_y,d0
        add.w   #TAB_OFF,d0
        cmp.w   d0,d2
        bge.s   .away
        bsr     to_page
        bsr     snap
        moveq   #0,d0
        move.w  FR_X(a2),d0
        sub.l   d0,d1
        moveq   #SNAP,d4                        ; its least: a millimetre past the one before it
        tst.w   d3
        beq.s   .low
        move.w  -2(a0,d3.w*2),d4
        and.w   #TAB_AT,d4
        add.w   #SNAP,d4
.low:   cmp.l   d4,d1
        bge.s   .lowok
        move.l  d4,d1
.lowok: moveq   #0,d4                           ; its most: a millimetre before the one after it
        move.w  FR_W(a2),d4
        moveq   #0,d0
        move.b  FR_TABN(a2),d0
        subq.w  #1,d0
        cmp.w   d0,d3
        bhs.s   .high
        move.w  2(a0,d3.w*2),d4
        and.w   #TAB_AT,d4
.high:  sub.l   #SNAP,d4
        cmp.l   d4,d1
        ble.s   .hiok
        move.l  d4,d1
.hiok:  move.w  (a0,d3.w*2),d0                  ; (of the kind it was)
        and.w   #$C000,d0
        or.w    d0,d1
        cmp.w   (a0,d3.w*2),d1
        beq     none
        move.w  d1,(a0,d3.w*2)
        bra     changed
.away:  moveq   #0,d0                           ; taken away: those after it down one
        move.b  FR_TABN(a2),d0
.down:  addq.w  #1,d3
        cmp.w   d0,d3
        bhs.s   .gone
        move.w  (a0,d3.w*2),-2(a0,d3.w*2)
        bra.s   .down
.gone:  subq.b  #1,FR_TABN(a2)
        clr.w   drag_mode
        bra     changed

; The press (press_x, press_y) on a guide → D0 it, or −1 (N set)
guide_hit:
        movem.l d1-d4/a0,-(sp)
        moveq   #0,d3
.each:  cmp.w   nguides,d3
        bhs.s   .none
        lea     guides,a0
        moveq   #0,d0
        move.w  (a0,d3.w*2),d0
        move.l  d0,d4
        and.l   #$3FFF,d0
        swap    d0
        btst    #15,d4
        bne.s   .down
        bsr     px_y
        move.w  press_y,d1
        bra.s   .near
.down:  bsr     px_x
        move.w  press_x,d1
.near:  ext.l   d1
        sub.l   d1,d0
        bpl.s   .abs
        neg.l   d0
.abs:   cmp.l   #3,d0
        bls.s   .hit
        addq.w  #1,d3
        bra.s   .each
.hit:   move.l  d3,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d4/a0
        tst.l   d0
        rts

; Guide D0 pressed: dragged
guide_press:
        move.w  d0,guide_i
        lea     guides,a0
        move.w  (a0,d0.w*2),d1
        and.w   #$8000,d1
        move.w  d1,guide_kind
        move.w  #6,drag_mode
        bra     redraw_only

; A guide dragged (D1, D2 on the canvas): on the view it is there, on the nearest millimetre; back
; on its ruler it is taken away
guide_drag:
        tst.w   guide_kind
        bne.s   .vert
        cmp.w   view_y,d2
        blt     .out
        bra.s   .in
.vert:  cmp.w   view_x,d1
        blt.s   .out
.in:    bsr     to_page
        move.l  page_wl,d3
        tst.w   guide_kind
        bne.s   .across
        move.l  d2,d1
        move.l  page_hl,d3
.across:
        bsr     snap
        tst.l   d1
        bpl.s   .low
        moveq   #0,d1
.low:   cmp.l   d3,d1
        ble.s   .high
        move.l  d3,d1
.high:  or.w    guide_kind,d1
        cmp.w   #5,drag_mode
        bne.s   .move
        cmp.w   #MAX_GUIDES,nguides             ; new: made now
        bhs     none
        move.w  nguides,guide_i
        addq.w  #1,nguides
        move.w  #6,drag_mode
.move:  lea     guides,a0
        move.w  guide_i,d0
        cmp.w   (a0,d0.w*2),d1
        beq     none
        move.w  d1,(a0,d0.w*2)
        bra     changed
.out:   cmp.w   #6,drag_mode
        bne     none
        lea     guides,a0                       ; taken away: those after it down one
        move.w  guide_i,d0
.down:  addq.w  #1,d0
        cmp.w   nguides,d0
        bhs.s   .gone
        move.w  (a0,d0.w*2),-2(a0,d0.w*2)
        bra.s   .down
.gone:  subq.w  #1,nguides
        clr.w   drag_mode
        bra     changed

; D1 (tenths of a mm) put on a guide 2 mm from it or nearer, of the kind D0 ($8000 down, 0 across)
; → D0 = 1 (Z clear) if it was
guide_snap:
        movem.l d2-d4/a0,-(sp)
        move.w  d0,d4
        and.w   #$8000,d4
        lea     guides,a0
        moveq   #0,d3
.each:  cmp.w   nguides,d3
        bhs.s   .none
        moveq   #0,d0
        move.w  (a0)+,d0
        addq.w  #1,d3
        move.w  d0,d2
        and.w   #$8000,d2
        cmp.w   d4,d2
        bne.s   .each
        and.l   #$3FFF,d0
        move.l  d1,d2
        sub.l   d0,d2
        bpl.s   .abs
        neg.l   d2
.abs:   cmp.l   #GUIDE_NEAR,d2
        bhi.s   .each
        move.l  d0,d1
        moveq   #1,d0
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d2-d4/a0
        tst.l   d0
        rts

; Whether the point D1, D2 on the page is in frame A2 → D0 = 1 (Z clear) if it is: in a frame turned,
; where it is seen (the point turned back about its middle)
in_frame:
        movem.l d1-d2,-(sp)
        bsr.s   unturned
        bsr     in_level
        movem.l (sp)+,d1-d2
        tst.l   d0
        rts

; The point D1, D2 on the page → where it would be if frame A2 were not turned
unturned:
        movem.l d0/d5,-(sp)
        move.l  d1,d5
        bsr     turn_of
        beq.s   .asis
        bsr     turn_set
        move.l  rot_cx,d0                       ; (back: from where its middle is moved to)
        move.l  rot_ox,rot_cx
        move.l  d0,rot_ox
        move.l  rot_cy,d0
        move.l  rot_oy,rot_cy
        move.l  d0,rot_oy
        move.l  d5,d0
        swap    d0
        clr.w   d0
        move.l  d2,d1
        swap    d1
        clr.w   d1
        neg.w   gl_sin
        bsr     turn_du
        neg.w   gl_sin
        swap    d0
        ext.l   d0
        swap    d1
        ext.l   d1
        move.l  d0,d5
        move.l  d1,d2
.asis:  move.l  d5,d1
        movem.l (sp)+,d0/d5
        rts
in_level:
        movem.l d3-d4,-(sp)
        moveq   #0,d4                           ; (a line: 2 mm from it)
        cmp.b   #K_LINE,FR_KIND(a2)
        bne.s   .near
        moveq   #20,d4
.near:  moveq   #0,d0
        moveq   #0,d3
        move.w  FR_X(a2),d3
        sub.l   d4,d3
        cmp.l   d3,d1
        blt.s   .out
        add.l   d4,d3
        add.l   d4,d3
        moveq   #0,d0
        move.w  FR_W(a2),d0
        add.l   d0,d3
        moveq   #0,d0
        cmp.l   d3,d1
        bgt.s   .out
        moveq   #0,d3
        move.w  FR_Y(a2),d3
        sub.l   d4,d3
        cmp.l   d3,d2
        blt.s   .out
        add.l   d4,d3
        add.l   d4,d3
        move.w  FR_H(a2),d0
        add.l   d0,d3
        moveq   #0,d0
        cmp.l   d3,d2
        bgt.s   .out
        moveq   #1,d0
.out:   movem.l (sp)+,d3-d4
        tst.l   d0
        rts

; The point pg_x, pg_y → D0 the highest frame there, or −1 (N set)
hit_frame:
        movem.l d1-d4/a0/a2,-(sp)
        move.l  pg_x,d1
        move.l  pg_y,d2
        move.w  nz,d3
.each:  subq.w  #1,d3
        bmi.s   .none
        lea     zorder,a0
        moveq   #0,d4
        move.b  (a0,d3.w),d4
        move.l  d4,d0
        bsr     frame_at
        bsr     on_page
        bne.s   .each
        bsr     in_frame
        beq.s   .each
        move.l  d4,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d4/a0/a2
        tst.l   d0
        rts

; The press (press_x, press_y) on a corner of the frame chosen → D0 the corner (bit 0 right, bit 1
; bottom), or −1
corner_hit:
        movem.l d1-d7/a2,-(sp)
        move.w  sel,d0
        bsr     frame_at
        tst.b   FR_LOCK(a2)                     ; (locked: not sized)
        bne.s   .not
        bsr     turn_of
        beq.s   .level
        jsr     turned_corner                   ; (turned: where its corners are then)
        bra     .done
.not:   moveq   #-1,d0
        bra     .done
.level: bsr     frame_px
        move.w  press_x,d5
        ext.l   d5
        move.w  press_y,d6
        ext.l   d6
        moveq   #3,d0
.each:  move.l  d1,d7                           ; its corner across
        btst    #0,d0
        beq.s   .cx
        move.l  d3,d7
.cx:    sub.l   d5,d7
        bpl.s   .ax
        neg.l   d7
.ax:    cmp.l   #HANDLE,d7
        bgt.s   .next
        move.l  d2,d7                           ; down
        btst    #1,d0
        beq.s   .cy
        move.l  d4,d7
.cy:    sub.l   d6,d7
        bpl.s   .ay
        neg.l   d7
.ay:    cmp.l   #HANDLE,d7
        ble.s   .done
.next:  dbf     d0,.each
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a2
        ext.l   d0
        rts

; The frame chosen's place and size kept as they were at the press
keep_orig:
        movem.l d0/a2,-(sp)
        move.w  sel,d0
        bsr     frame_at
        move.w  FR_X(a2),orig_x
        move.w  FR_Y(a2),orig_y
        move.w  FR_W(a2),orig_w
        move.w  FR_H(a2),orig_h
        move.l  FR_TX(a2),orig_tx
        movem.l (sp)+,d0/a2
        rts

; The cursor of the text typed in put nearest the point D1, D2 on the page, in frame D0 (one of the
; frames it runs through): at its nearest line there, or at the text's end if none of it is in it
place_cursor:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d7
        bsr     layout
        moveq   #0,d0
        move.w  lay_head,d0
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        swap    d1                              ; (16.16)
        clr.w   d1
        swap    d2
        clr.w   d2
        jsr     arc_place                       ; (along an arc: → D6 its line, D1 how far across it)
        bne.s   .line
        moveq   #-1,d6                          ; D6 the nearest line, D5 how near
        move.l  #$7FFFFFFF,d5
        lea     lines,a1
        moveq   #0,d3
.each:  cmp.w   nlines,d3
        bhs.s   .chosen
        cmp.w   LN_FRAME(a1),d7
        bne.s   .next
        move.l  d2,d0                           ; down: 0 within it
        sub.l   LN_Y(a1),d0
        bpl.s   .below
        neg.l   d0
        bra.s   .dy
.below: sub.l   LN_H(a1),d0
        bpl.s   .dy
        moveq   #0,d0
.dy:    move.l  d1,d4                           ; across: 0 within its column
        sub.l   LN_X(a1),d4
        bpl.s   .right
        neg.l   d4
        bra.s   .dx
.right: sub.l   LN_COLW(a1),d4
        bpl.s   .dx
        moveq   #0,d4
.dx:    add.l   d4,d0
        cmp.l   d5,d0
        bhs.s   .next
        move.l  d0,d5
        move.l  d3,d6
.next:  lea     LN_SIZE(a1),a1
        addq.w  #1,d3
        bra.s   .each
.chosen:
        tst.l   d6
        bmi.s   .end
.line:  move.l  d6,d0
        bsr     line_at
        move.l  d1,d2
        bsr     x_pos
        move.w  d0,cur
        bra.s   .done
.end:   move.w  FR_LEN(a2),cur
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; ── What many parts end with, and small helpers: here in the middle, in a branch's reach of all ──

redraw: move.l  frames,t0                       ; (the cursor seen at once)
        clr.w   blink
        bsr     dirty
        bsr     make_title
redraw_only:
        moveq   #APP_REDRAW,d0
        rts
changed:
        bsr     edited
        bra.s   redraw

; A change made: the page has changes, and what was undone is not to be redone
edited: move.w  #1,modified
        move.l  #UNDO_MAX,r_bot
        rts

; Z set if the texts A0 and A1 are the same
same_text:
        movem.l d0/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .done
        tst.b   d0
        bne.s   .cmp
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The text A0 into A1, PATH bytes at most: A1 left at its end (its 0)
copy:   move.l  d0,-(sp)
        move.l  #PATH-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
        tst.b   -1(a1)
        bne.s   .done
        subq.l  #1,a1
.done:  move.l  (sp)+,d0
        rts

; The text A0 after A1: A1 left at its end
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; The number D0 after A1
number: movem.l d0-d1/a0,-(sp)
        lea     num_buf+11,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        bsr.s   append
        movem.l (sp)+,d0-d1/a0
        rts

; A beep, and nothing more to do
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

; Open, Save As, Place: the file sheet
; Dragged in the text typed in (D1, D2): the letters from where it was pressed to here are chosen
text_drag:
        tst.w   editing
        bmi     none
        bsr     to_page
        move.l  d1,pg_x
        move.l  d2,pg_y
        move.w  cur,d3
        bsr     hit_frame                       ; in the frame under it, if its text runs through it,
        bmi.s   .first                          ; else in the one pressed
        move.l  d0,d4
        bsr     head_of
        cmp.w   editing,d0
        beq.s   .in
.first: moveq   #0,d4
        move.w  drag_fr,d4
.in:    move.l  d4,d0
        move.l  pg_x,d1
        move.l  pg_y,d2
        bsr     place_cursor
        cmp.w   cur,d3
        beq     none
        bra     redraw

; The word at the cursor of the text typed in chosen: the letters about it, up to a space or a
; paragraph's end
word_sel:
        movem.l d0-d2/a0/a2,-(sp)
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        bsr     text_of
        moveq   #0,d0
        move.w  cur,d0
        move.l  d0,d1
.back:  tst.l   d0                              ; back to its start
        beq.s   .fwd
        move.b  -1(a0,d0.l),d2
        cmp.b   #32,d2
        beq.s   .fwd
        cmp.b   #9,d2
        beq.s   .fwd
        cmp.b   #10,d2
        beq.s   .fwd
        subq.l  #1,d0
        bra.s   .back
.fwd:   cmp.w   FR_LEN(a2),d1                   ; on to its end
        bhs.s   .set
        move.b  (a0,d1.l),d2
        cmp.b   #32,d2
        beq.s   .set
        cmp.b   #9,d2
        beq.s   .set
        cmp.b   #10,d2
        beq.s   .set
        addq.l  #1,d1
        bra.s   .fwd
.set:   move.w  d0,anchor
        move.w  editing,anc_fr
        move.w  d1,cur
        movem.l (sp)+,d0-d2/a0/a2
        rts

; A press on the page with Text or Picture: a frame made there (dragging makes it as large)
new_frame_press:
        moveq   #0,d6                           ; (the tools: as the kinds)
        move.w  tool,d6
.kind:  move.l  pg_x,d1
        bsr     snap
        move.w  #$8000,d0
        bsr     guide_snap
        move.l  d1,d4
        move.l  pg_y,d1
        bsr     snap
        moveq   #0,d0
        bsr     guide_snap
        move.l  d1,d5
        move.l  #800,d2                         ; at first 80 × 50 mm (a picture 60 × 60, a
        move.l  #500,d3                         ; rectangle 60 × 40, a line 60 mm across)
        cmp.w   #K_TEXT,d6
        beq.s   .size
        move.l  #600,d2
        move.l  #600,d3
        cmp.w   #K_PICTURE,d6
        beq.s   .size
        move.l  #400,d3
        cmp.w   #K_BOX,d6
        beq.s   .size
        moveq   #0,d3
.size:  bsr     add_frame                       ; → D0 its slot, −1 none
        bmi     beep_none
        move.w  d0,sel
        bsr     frame_at
        move.w  FR_X(a2),orig_x                 ; (dragged: from where it was pressed, even where
        move.w  FR_Y(a2),orig_y                 ; it had to be moved to be on the page whole)
        tst.l   d4
        bmi.s   .xkept
        move.w  d4,orig_x
.xkept: tst.l   d5
        bmi.s   .ykept
        move.w  d5,orig_y
.ykept: move.w  #3,drag_mode
        clr.w   tool
        cmp.w   #K_TEXT,d6
        bne     changed
        move.w  d0,editing
        move.w  #-1,anchor
        clr.w   cur
        bra     changed

; A frame of kind D6 made at D4, D5 (tenths of a mm), D2 × D3 (kept on the page), the highest, in
; the font and place of new ones → D0 its slot (−1 none: N set)
add_frame:
        movem.l d1-d5/a0/a2,-(sp)
        moveq   #-1,d0
        cmp.w   #MAX_FRAMES,nz
        bhs     .done
        moveq   #0,d0                           ; a free slot
.free:  bsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .found
        addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .free
        moveq   #-1,d0
        bra     .done
.found: move.l  a2,a0
        moveq   #(FR_SIZE/4)-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        move.b  d6,FR_KIND(a2)
        move.b  def_font,FR_FONT(a2)
        move.b  def_bold,FR_BOLD(a2)
        move.b  def_italic,FR_ITALIC(a2)
        move.b  def_align,FR_ALIGN(a2)
        move.w  def_pt,FR_PT(a2)
        move.b  page+1,FR_PAGE(a2)
        move.b  def_cols,FR_COLS(a2)
        move.b  def_ink,FR_INK(a2)
        cmp.b   #K_PICTURE,d6                   ; (a picture: as it was drawn, at first)
        bne.s   .inked
        clr.b   FR_INK(a2)
.inked: move.b  def_lw,FR_LW(a2)
        cmp.b   #K_BOX,d6
        bne.s   .ground
        move.b  def_fill,FR_FILL(a2)
.ground:
        tst.l   d4                              ; on the page
        bpl.s   .x0
        moveq   #0,d4
.x0:    tst.l   d5
        bpl.s   .y0
        moveq   #0,d5
.y0:    move.l  d4,d1
        add.l   d2,d1
        cmp.l   page_wl,d1
        ble.s   .xin
        move.l  page_wl,d4
        sub.l   d2,d4
.xin:   move.l  d5,d1
        add.l   d3,d1
        cmp.l   page_hl,d1
        ble.s   .yin
        move.l  page_hl,d5
        sub.l   d3,d5
.yin:   move.w  d4,FR_X(a2)
        move.w  d5,FR_Y(a2)
        move.w  d2,FR_W(a2)
        move.w  d3,FR_H(a2)
        bsr     drop_pic
        lea     zorder,a0
        move.w  nz,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,nz
        ext.l   d0
.done:  movem.l (sp)+,d1-d5/a0/a2
        tst.l   d0
        rts

; Dragged after a press (D1, D2 on the canvas): the frame chosen moved, made larger or smaller, or
; drawn
drag:   move.w  drag_mode,d0
        beq     none
        cmp.w   #8,d0
        bne.s   .notturn
        jmp     turner_drag
.notturn:
        cmp.w   #9,d0
        bne.s   .notpath
        jmp     path_drag
.notpath:
        cmp.w   #7,d0
        beq     tab_drag
        cmp.w   #5,d0
        bhs     guide_drag
        cmp.w   #4,d0
        beq     text_drag
        move.w  sel,d0
        bmi     none
        cmp.w   #3,drag_mode                    ; a new frame: only once it has moved
        bne.s   .page
        tst.w   dragged
        bne.s   .page
        move.w  d1,d0
        sub.w   press_x,d0
        bpl.s   .ax
        neg.w   d0
.ax:    move.w  d2,d4
        sub.w   press_y,d4
        bpl.s   .ay
        neg.w   d4
.ay:    add.w   d4,d0
        cmp.w   #4,d0
        blo     none
        move.w  #1,dragged
.page:  bsr     to_page
        move.l  d1,ptr_x
        move.l  d2,ptr_y
        move.w  sel,d0
        bsr     frame_at
        bsr     is_turned
        beq.s   .level
        jmp     turned_drag
.level: move.l  #MIN_SIZE,min_span              ; (a line: as thin as nothing)
        cmp.b   #K_LINE,FR_KIND(a2)
        bne.s   .minned
        clr.l   min_span
.minned:
        move.l  FR_X(a2),d6                     ; (as it was: X, Y)
        move.l  FR_W(a2),d7                     ; (W, H)
        cmp.w   #1,drag_mode
        bne     .corner
        move.l  d1,d3                           ; moved by as much as the pointer
        sub.l   pg_x,d3
        moveq   #0,d1
        move.w  orig_x,d1
        add.l   d3,d1
        bsr     snap
        moveq   #0,d3
        move.w  FR_W(a2),d3
        move.w  #$8000,d0                       ; its left or right edge on a guide
        bsr     guide_snap
        bne.s   .xg
        add.l   d3,d1
        move.w  #$8000,d0
        bsr     guide_snap
        sub.l   d3,d1
.xg:    move.l  page_wl,d4
        bsr     keep_in
        move.w  d1,FR_X(a2)
        move.l  d2,d3
        sub.l   pg_y,d3
        moveq   #0,d1
        move.w  orig_y,d1
        add.l   d3,d1
        bsr     snap
        moveq   #0,d3
        move.w  FR_H(a2),d3
        moveq   #0,d0                           ; its top or bottom on a guide
        bsr     guide_snap
        bne.s   .yg
        add.l   d3,d1
        moveq   #0,d0
        bsr     guide_snap
        sub.l   d3,d1
.yg:    move.l  page_hl,d4
        bsr     keep_in
        move.w  d1,FR_Y(a2)
        jsr     move_others                     ; (the others chosen with it)
        bra     .moved
.corner:
        move.l  d2,-(sp)
        bsr     snap                            ; across: the edge that does not move, and this
        move.w  #$8000,d0
        bsr     guide_snap
        move.l  d1,d3
        moveq   #0,d0
        move.w  orig_x,d0                       ; (a new frame: its left stays)
        cmp.w   #3,drag_mode
        beq.s   .xfix
        btst    #0,drag_corner+1
        bne.s   .xfix
        add.w   orig_w,d0
.xfix:  move.l  d3,d1
        move.l  page_wl,d2
        bsr     span_of
        move.w  d0,FR_X(a2)
        move.w  d1,FR_W(a2)
        move.l  (sp)+,d1
        bsr     snap                            ; down: the same
        moveq   #0,d0
        bsr     guide_snap
        move.l  d1,d3
        moveq   #0,d0
        move.w  orig_y,d0
        cmp.w   #3,drag_mode
        beq.s   .yfix
        btst    #1,drag_corner+1
        bne.s   .yfix
        add.w   orig_h,d0
.yfix:  move.l  d3,d1
        move.l  page_hl,d2
        bsr     span_of
        move.w  d0,FR_Y(a2)
        move.w  d1,FR_H(a2)
        btst    #0,press_mods+1                 ; with Shift: a rectangle as high as it is wide (an
        beq.s   .free                           ; ellipse: a circle)
        cmp.b   #K_BOX,FR_KIND(a2)
        bne.s   .free
        jsr     square_it
.free:  cmp.b   #K_LINE,FR_KIND(a2)             ; a line drawn: its way as dragged, straight if
        bne.s   .moved                          ; it is nearly
        cmp.w   #3,drag_mode
        bne.s   .moved
        moveq   #0,d0
        move.l  ptr_x,d1
        moveq   #0,d2
        move.w  orig_x,d2
        cmp.l   d2,d1
        bge.s   .fx
        eor.b   #1,d0
.fx:    move.l  ptr_y,d1
        move.w  orig_y,d2
        cmp.l   d2,d1
        bge.s   .fy
        eor.b   #1,d0
.fy:    move.b  d0,FR_FLIP(a2)
        moveq   #0,d0
        move.w  FR_W(a2),d0
        moveq   #0,d1
        move.w  FR_H(a2),d1
        move.l  d1,d2
        lsl.l   #3,d2
        cmp.l   d0,d2
        bhs.s   .tall
        clr.w   FR_H(a2)                        ; across
        move.w  orig_y,FR_Y(a2)
        bra.s   .moved
.tall:  move.l  d0,d2
        lsl.l   #3,d2
        cmp.l   d1,d2
        bhs.s   .moved
        clr.w   FR_W(a2)                        ; down
        move.w  orig_x,FR_X(a2)
.moved: cmp.l   FR_X(a2),d6
        bne.s   .new
        cmp.l   FR_W(a2),d7
        beq     none
.new:   cmp.l   FR_W(a2),d7
        beq     changed
        move.w  sel,d0
        bsr     drop_pic
        bra     changed

; D1 a frame's edge, D3 its length, D4 the page's: D1 kept so that it all is on the page
keep_in:
        tst.l   d1
        bpl.s   .low
        moveq   #0,d1
.low:   move.l  d4,-(sp)
        sub.l   d3,d4
        cmp.l   d4,d1
        ble.s   .high
        move.l  d4,d1
.high:  move.l  (sp)+,d4
        rts

; D0 the edge that stays, D1 the one dragged, D2 how far the page goes → D0 its start, D1 its
; length (MIN_SIZE at least, on the page)
span_of:
        move.l  d3,-(sp)
        move.l  min_span,d3
        tst.l   d1
        bpl.s   .pos
        moveq   #0,d1
.pos:   cmp.l   d2,d1
        ble.s   .in
        move.l  d2,d1
.in:    cmp.l   d0,d1
        bge.s   .after
        exg     d0,d1                           ; dragged before it: from there
        sub.l   d0,d1
        cmp.l   d3,d1
        bge.s   .done
        add.l   d1,d0
        sub.l   d3,d0
        move.l  d3,d1
        tst.l   d0
        bpl.s   .done
        moveq   #0,d0
        bra.s   .done
.after: sub.l   d0,d1
        cmp.l   d3,d1
        bge.s   .done
        move.l  d3,d1
        move.l  d0,-(sp)
        add.l   d1,d0
        cmp.l   d2,d0
        movem.l (sp)+,d0
        ble.s   .done
        move.l  d2,d0
        sub.l   d1,d0
.done:  move.l  (sp)+,d3
        rts

; The wheel (D1 steps, > 0 down): the page scrolled
wheel:  tst.w   sym_on
        bne     none
        tst.w   setup_on
        bne     none
        muls.w  #48,d1
        add.l   d1,scroll_y
        bra     redraw_only

; The bar pressed (D1, D2)
bar_press:
        bsr     remember
        move.l  d1,d5
        move.l  d2,d6
        moveq   #BAR_Y,d2
        moveq   #BAR_H,d4
        move.l  #SIZE_X,d1                      ; the size: typed
        moveq   #SIZE_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     .size
        bsr     size_done
        move.l  #TOOL_X,d1                      ; a tool
        move.l  #5*TOOL_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .font
        move.l  d5,d0
        sub.l   #TOOL_X,d0
        divu.w  #TOOL_W,d0
        and.l   #$FFFF,d0
        move.w  d0,tool
        move.w  #-1,editing
        bra     redraw
.font:  move.l  #FONT_X,d1
        move.l  #2*FONT_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .bold
        jmp     font_menu                       ; (its menu, at the pointer)
.bold:  move.l  #BOLD_X,d1
        moveq   #BOLD_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     toggle_bold
        move.l  #ITAL_X,d1
        moveq   #ITAL_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     toggle_italic
        move.l  #ALIGN_X,d1
        move.l  #4*ALIGN_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .zoom
        move.l  d5,d0
        sub.l   #ALIGN_X,d0
        divu.w  #ALIGN_W,d0
        and.l   #$FFFF,d0
        move.b  d0,def_align
        jmp     align_cmd                       ; (the paragraphs typed in, or the frame's)
.zoom:  move.l  #COLS_X,d1
        move.l  #MAX_COLS*COLS_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .zoom2
        move.l  d5,d0
        sub.l   #COLS_X,d0
        divu.w  #COLS_W,d0
        and.l   #$FFFF,d0
        addq.l  #1,d0
        bra     set_cols
.zoom2: move.l  #INK_X,d1                       ; the colours: chosen from those shown
        moveq   #SW_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .fillc
        move.w  #1,pal_open
        bra     redraw_only
.fillc: move.l  #FILL_X,d1
        moveq   #SW_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .lw
        move.w  #2,pal_open
        bra     redraw_only
.lw:    move.l  #LW_X,d1
        move.l  #5*LW_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .zoom3
        move.l  d5,d0
        sub.l   #LW_X,d0
        divu.w  #LW_W,d0
        and.l   #$FFFF,d0
        lea     lw_vals,a0
        move.b  (a0,d0.w),d0
        bra     set_lw
.zoom3: move.l  #ZOOM_X,d1
        move.l  #3*ZOOM_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        move.l  d5,d0
        sub.l   #ZOOM_X,d0
        divu.w  #ZOOM_W,d0
        and.l   #$FFFF,d0
        bra     set_zoom
.size:  tst.w   size_focus
        bne     none
        move.w  #1,size_focus
        bsr     size_show
        bra     redraw

; Bold for the text frame chosen (and new ones) on or off
toggle_bold:
        tst.w   editing                         ; typing: the letters chosen, or those typed next
        bmi.s   .frame
        moveq   #LS_BOLD,d5
        bra     style_typed
.frame: moveq   #1,d0
        tst.w   sel
        bmi.s   .def
        moveq   #0,d0
        move.w  sel,d0
        bsr     head_of
        bsr     frame_at
        moveq   #1,d0
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .def
        tst.b   FR_BOLD(a2)
        beq.s   .set
        moveq   #0,d0
        bra.s   .set
.def:   tst.b   def_bold
        beq.s   .set
        moveq   #0,d0
.set:   move.b  d0,def_bold
        moveq   #FR_BOLD,d1                     ; (on to set_attr)

; Italic on or off: the text frame chosen's (its text's first frame's), else new ones'
toggle_italic:
        tst.w   editing
        bmi.s   .frame
        moveq   #LS_ITALIC,d5
        bra     style_typed
.frame: moveq   #1,d0
        tst.w   sel
        bmi.s   .def
        moveq   #0,d0
        move.w  sel,d0
        bsr     head_of
        bsr     frame_at
        moveq   #1,d0
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .def
        tst.b   FR_ITALIC(a2)
        beq.s   .set
        moveq   #0,d0
        bra.s   .set
.def:   tst.b   def_italic
        beq.s   .set
        moveq   #0,d0
.set:   move.b  d0,def_italic
        moveq   #FR_ITALIC,d1
        bra     set_attr

; Typing: Bold or Italic (D5: LS_BOLD, LS_ITALIC) turned for the letters chosen, all of them as
; the first is not; with none chosen, for the letters typed next at the cursor
style_typed:
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        bsr     sel_range
        beq.s   .next
        add.l   #STY,a0
        move.b  (a0,d0.l),d2
        eor.b   d5,d2
        and.b   d5,d2                           ; D2 the bit as theirs is to be
        move.b  d5,d3
        not.b   d3
.each:  cmp.l   d1,d0
        bhs     changed
        jsr     sty_turn                        ; (but a line feed's)
        addq.l  #1,d0
        bra.s   .each
.next:  bsr     type_style                      ; → D4 as the next letter would be typed
        eor.b   d5,d4
        move.b  d4,ty_style
        move.w  cur,ty_at
        move.w  editing,ty_fr
        bra     redraw

; The style a letter typed at the cursor of frame A2 (text A4) is given → D4: the one chosen
; there with Bold or Italic, else that of the letter before it (at the text's start, of its first)
type_style:
        move.l  a0,-(sp)
        move.w  cur,d4
        cmp.w   ty_at,d4
        bne.s   .near
        move.w  ty_fr,d4
        cmp.w   editing,d4
        bne.s   .near
        moveq   #0,d4
        move.b  ty_style,d4
        bra.s   .done
.near:  moveq   #0,d4
        tst.w   FR_LEN(a2)
        beq.s   .done
        move.l  a4,a0
        add.l   #STY,a0
        move.w  cur,d4
        beq.s   .at
        subq.l  #1,d4
.at:    jsr     ts_near                         ; (a line feed has none: the letter before it)
.done:  move.l  (sp)+,a0
        rts

; The letters chosen in the text typed in → D0 the first's byte, D1 the byte after the last's; Z
; set if there are none
sel_range:
        moveq   #0,d0
        moveq   #0,d1
        tst.w   editing
        bmi.s   .none
        move.w  anc_fr,d0
        cmp.w   editing,d0
        bne.s   .none
        moveq   #0,d0
        move.w  anchor,d0
        bmi.s   .none
        move.w  cur,d1
        cmp.l   d1,d0
        beq.s   .none
        blo.s   .some
        exg     d0,d1
.some:  cmp.l   d0,d1                           ; (Z clear)
        rts
.none:  moveq   #0,d0
        moveq   #0,d1                           ; (Z set)
        rts

; The letters chosen taken away (frame A2, text A4), the cursor where they were → Z set if there
; were none
del_sel:
        movem.l d0-d1,-(sp)
        bsr     sel_range
        beq.s   .done
        move.w  d0,cur
        bsr     delete_range
        moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d1
        rts

; Typing, with letters chosen: they are copied to the clipboard → Z clear if they were
copy_sel:
        movem.l d0-d1/a0,-(sp)
        bsr     sel_range
        beq.s   .done
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  editing,d0
        bsr     text_of
        move.l  (sp)+,d0
        add.l   d0,a0
        sub.l   d0,d1
        move.l  a0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d1/a0
        rts

; A key that moves the cursor (D2, D3 its modifiers): with Shift the letters from where it was are
; chosen; without, none are, and Left or Right from letters chosen puts it at their start or end
; → Z set if that was all there is to do (D0, D1 used)
arrow_sel:
        cmp.w   #KEY_LEFT,d2
        beq.s   .move
        cmp.w   #KEY_RIGHT,d2
        beq.s   .move
        cmp.w   #KEY_UP,d2
        beq.s   .move
        cmp.w   #KEY_DOWN,d2
        beq.s   .move
        cmp.w   #KEY_HOME,d2
        beq.s   .move
        cmp.w   #KEY_END,d2
        bne.s   .no
.move:  btst    #0,d3
        beq.s   .plain
        move.w  anc_fr,d0                       ; none chosen yet: from here
        cmp.w   editing,d0
        bne.s   .from
        tst.w   anchor
        bpl.s   .no
.from:  move.w  cur,anchor
        move.w  editing,anc_fr
        bra.s   .no
.plain: bsr     sel_range
        move.w  #-1,anchor
        tst.l   d1
        beq.s   .no
        btst    #3,d3                           ; (with Cmd: to its line's start, end)
        bne.s   .no
        cmp.w   #KEY_LEFT,d2
        bne.s   .right
        move.w  d0,cur
        moveq   #0,d0
        rts
.right: cmp.w   #KEY_RIGHT,d2
        bne.s   .no
        move.w  d1,cur
        moveq   #0,d0
        rts
.no:    moveq   #1,d0
        rts

; D0 put at D1 (FR_FONT, FR_BOLD, FR_ITALIC, FR_ALIGN) of the text frame chosen
set_attr:
        tst.w   sel
        bmi     redraw
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        bsr     head_of                         ; (the letters: its text's first frame's)
        bsr     frame_at
        move.l  (sp)+,d0
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     redraw
        cmp.b   (a2,d1.w),d0
        beq     redraw
        move.b  d0,(a2,d1.w)
        bra     changed

; Typing: the bar's Bold and Italic as the letters chosen are (the first of them), or as the next
; typed would be
at_typed:
        movem.l d0-d1/d4/a0/a2/a4,-(sp)
        moveq   #0,d0
        move.w  editing,d0
        bmi.s   .done
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        bsr     sel_range
        beq.s   .next
        add.l   #STY,a0
        moveq   #3,d4
        and.b   (a0,d0.l),d4
        bra.s   .show
.next:  bsr     type_style                      ; → D4
.show:  move.b  FR_BOLD(a2),d0
        eor.b   d4,d0
        and.b   #1,d0
        move.b  d0,at_bold
        lsr.b   #1,d4
        move.b  FR_ITALIC(a2),d0
        eor.b   d4,d0
        and.b   #1,d0
        move.b  d0,at_italic
.done:  movem.l (sp)+,d0-d1/d4/a0/a2/a4
        rts

; The bar's colours (Ink, Fill) and the lines' widths, and the colours to choose from if open
draw_swatches:
        movem.l d0-d6/a0,-(sp)
        lea     txt_ink_l,a0
        move.l  #INK_L,d1
        moveq   #BAR_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_fill_l,a0
        move.l  #FILL_L,d1
        rom     ROM_GFXTEXT
        moveq   #0,d0
        move.b  at_ink,d0
        addq.l  #1,d0
        move.l  #INK_X,d1
        moveq   #BAR_Y,d2
        bsr     swatch
        moveq   #0,d0
        move.b  at_fill,d0
        move.l  #FILL_X,d1
        bsr     swatch
        lea     txt_lws,a0
        move.l  #LW_X,d1
        moveq   #BAR_Y,d2
        moveq   #LW_W,d3
        moveq   #BAR_H,d4
        moveq   #-1,d5
        lea     lw_vals,a1
        moveq   #4,d6
.which: move.b  (a1,d6.w),d0
        cmp.b   at_lw,d0
        beq.s   .found
        dbf     d6,.which
        bra.s   .segs
.found: move.l  d6,d5
.segs:  rom     ROM_GUISEGMENTS
        movem.l (sp)+,d0-d6/a0
        rts

; A colour's square at D1, D2 (SW_W × BAR_H): D0 the colour + 1, 0 none (white, a red stroke)
swatch: movem.l d0-d6,-(sp)
        move.l  d0,d6
        moveq   #SW_W,d3
        moveq   #BAR_H,d4
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #C_SNOW,d5
        tst.l   d6
        beq.s   .none
        lea     col_screen,a0
        move.b  -1(a0,d6.w),d5
        and.l   #$FF,d5
        rom     ROM_GFXFILL
        bra.s   .done
.none:  rom     ROM_GFXFILL
        moveq   #0,d6                           ; (a red stroke across it)
.stroke:
        movem.l d1-d4,-(sp)
        add.l   d6,d1
        add.l   d3,d2
        sub.l   d6,d2
        subq.l  #1,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_RED,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d4
        addq.l  #1,d6
        cmp.l   d3,d6
        blo.s   .stroke
.done:  movem.l (sp)+,d0-d6
        rts

; The colours to choose from (pal_open 1: the ink's, 2: the ground's, none first) → D1 left, D2
; top, D3 width, D4 height, D7 how many
pal_rect:
        move.l  #INK_X-4,d1
        moveq   #NCOLOURS,d7
        cmp.w   #1,pal_open
        beq.s   .at
        move.l  #FILL_X-4,d1
        moveq   #NCOLOURS+1,d7
.at:    moveq   #TOP_H,d2
        move.l  d7,d3
        mulu.w  #SW_W+2,d3
        addq.l  #6,d3
        move.w  win_w,d4                        ; (all of them within the window: further left if
        ext.l   d4                              ; they would go past its right side)
        sub.l   d3,d4
        subq.l  #2,d4
        bpl.s   .in
        moveq   #0,d4
.in:    cmp.l   d4,d1
        ble.s   .fits
        move.l  d4,d1
.fits:  moveq   #BAR_H+8,d4
        rts

draw_palette:
        movem.l d0-d7,-(sp)
        bsr     pal_rect
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        addq.l  #4,d1
        addq.l  #4,d2
        moveq   #0,d6                           ; D6 the place in the order they are offered in
        cmp.w   #2,pal_open                     ; (the ground's: none first)
        bne.s   .each
        moveq   #0,d0
        bsr     swatch
        add.l   #SW_W+2,d1
        subq.l  #1,d7
.each:  lea     pal_order,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        addq.l  #1,d0                           ; (a swatch's: the colour + 1)
        bsr     swatch
        add.l   #SW_W+2,d1
        addq.l  #1,d6
        subq.l  #1,d7
        bne.s   .each
        movem.l (sp)+,d0-d7
        rts

; A press (D1, D2) with the colours open: one chosen, or (elsewhere) they are closed and it is
; pressed as ever
pal_press:
        movem.l d1-d7,-(sp)
        move.l  d1,d5
        move.l  d2,d6
        bsr     pal_rect
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .out
        move.l  d5,d0
        sub.l   d1,d0
        subq.l  #4,d0
        bmi.s   .out
        divu.w  #SW_W+2,d0
        and.l   #$FFFF,d0
        cmp.l   d7,d0
        bhs.s   .out
        move.w  pal_open,pal_was
        clr.w   pal_open
        movem.l (sp)+,d1-d7
        bsr     remember
        lea     pal_order,a0                    ; the place pressed → its colour
        cmp.w   #1,pal_was
        bne.s   .ground
        move.b  (a0,d0.w),d0
        bra     set_ink
.ground:
        tst.l   d0                              ; (the ground's first: none)
        beq     set_fill
        move.b  -1(a0,d0.w),d0
        addq.l  #1,d0
        bra     set_fill
.out:   clr.w   pal_open
        movem.l (sp)+,d1-d7
        bra     press

; The ink D0: new frames', and the frame chosen's (a text's: all of it)
set_ink:
        move.b  d0,def_ink
        tst.w   sel
        bmi     redraw
        move.l  d0,d1
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        bne.s   .text
        move.b  d1,FR_INK(a2)                   ; a picture: drawn in it
        bsr     drop_pic
        bra     changed
.text:  cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .own
        bsr     head_of
        bsr     frame_at
.own:   move.b  d1,FR_INK(a2)
        bra     changed

; The ground D0 (0 none, else a colour + 1): the frame chosen's (a rectangle's: new ones' too)
set_fill:
        tst.w   sel
        bmi.s   .def
        move.l  d0,d1
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_LINE,FR_KIND(a2)
        beq     redraw
        move.b  d1,FR_FILL(a2)
        cmp.b   #K_BOX,FR_KIND(a2)
        bne     changed
        move.b  d1,def_fill
        bra     changed
.def:   move.b  d0,def_fill
        bra     redraw

; The lines' width D0 (quarter points): new frames', and the rectangle or line chosen's
set_lw: move.b  d0,def_lw
        tst.w   sel
        bmi     redraw
        move.l  d0,d1
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_BOX,FR_KIND(a2)
        blo     redraw
        move.b  d1,FR_LW(a2)
        bra     changed

; ── Going back ───────────────────────────────────────────────────────────────

; Before what may be a change: the page as it is kept to go back to (unless it is as it was last kept)
remember:
        movem.l d0-d3/a0-a2,-(sp)
        bsr     make_doc                        ; → fbuf, flen
        bsr     same_as_last
        beq.s   .done
        bsr     push_undo
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; fbuf (flen bytes) the same as the page last kept → Z set
same_as_last:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  u_top,d2
        beq.s   .no
        move.l  ubuf,a0
        move.l  -4(a0,d2.l),d0
        cmp.l   flen,d0
        bne.s   .no
        bsr     top_bytes
        move.l  fbuf,a2
        bsr     same_bytes
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The page last kept → A1 its bytes (D0 how many)
top_bytes:
        move.l  d1,-(sp)
        move.l  ubuf,a1
        add.l   u_top,a1
        move.l  -4(a1),d0
        move.l  d0,d1
        addq.l  #1,d1
        and.b   #$FE,d1
        addq.l  #4,d1
        sub.l   d1,a1
        move.l  (sp)+,d1
        rts

; D0 bytes at A1 and A2 the same → Z set
same_bytes:
        movem.l d0/a1-a2,-(sp)
        bra.s   .xn
.xl:     cmpm.b  (a1)+,(a2)+
        bne.s   .done
.xn:     subq.l  #1,d0
        bpl.s   .xl
        moveq   #0,d0
.done:  movem.l (sp)+,d0/a1-a2
        rts

; D0 bytes from A0 to A1 (A0, A1 after them)
move_bytes:
        movem.l d0-d1,-(sp)
        move.l  d0,d1
        lsr.l   #2,d1
        bra.s   .ln
.ll:    move.l  (a0)+,(a1)+
.ln:    subq.l  #1,d1
        bpl.s   .ll
        and.l   #3,d0
        bra.s   .bn
.bl:    move.b  (a0)+,(a1)+
.bn:    subq.l  #1,d0
        bpl.s   .bl
        movem.l (sp)+,d0-d1
        rts

; fbuf (flen bytes) kept, the oldest kept let go while there is no room for it (below what was
; undone, kept to be redone); [its length] its bytes (even) [its length]
push_undo:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  flen,d1
        move.l  d1,d2
        addq.l  #1,d2
        and.b   #$FE,d2
        move.l  d2,d3
        addq.l  #8,d3                           ; D3 its room
.room:  move.l  u_top,d0
        add.l   d3,d0
        cmp.l   r_bot,d0
        bls.s   .fits
        tst.l   u_top
        beq.s   .done                           ; (none: too large to keep)
        bsr     drop_oldest
        bra.s   .room
.fits:  move.l  ubuf,a1
        add.l   u_top,a1
        move.l  d1,(a1)+
        move.l  fbuf,a0
        move.l  d2,d0
        bsr     move_bytes
        move.l  d1,(a1)+
        add.l   d3,u_top
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

drop_oldest:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  ubuf,a1
        move.l  (a1),d1
        addq.l  #1,d1
        and.b   #$FE,d1
        addq.l  #8,d1
        lea     (a1,d1.l),a0
        move.l  u_top,d0
        sub.l   d1,d0
        move.l  d0,u_top
        bsr     move_bytes
        movem.l (sp)+,d0-d1/a0-a1
        rts

; fbuf (flen bytes) kept to be redone (if there is room)
push_redo:
        movem.l d0-d3/a0-a1,-(sp)
        move.l  flen,d1
        move.l  d1,d2
        addq.l  #1,d2
        and.b   #$FE,d2
        move.l  d2,d3
        addq.l  #4,d3
.room:  move.l  r_bot,d0
        sub.l   d3,d0
        cmp.l   u_top,d0
        bhs.s   .fits
        tst.l   u_top
        beq.s   .done
        bsr     drop_oldest
        bra.s   .room
.fits:  move.l  d0,r_bot
        move.l  ubuf,a1
        add.l   d0,a1
        move.l  d1,(a1)+
        move.l  fbuf,a0
        move.l  d2,d0
        bsr     move_bytes
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; Cmd+Z: the page as it was before the last change
undo:   clr.w   pal_open
        tst.l   u_top
        beq     beep_none
        bsr     make_doc                        ; now: as it was last kept? then before that
        bsr     same_as_last
        bne.s   .back
        bsr     drop_last
        tst.l   u_top
        beq     beep_none
.back:  bsr     push_redo
        bsr     top_bytes                       ; the last kept, read
        move.l  d0,flen
        move.l  fbuf,a0
        exg     a0,a1
        bsr     move_bytes
        bsr     drop_last
        bra.s   restore

; Shift+Cmd+Z: what was undone done again
redo:   clr.w   pal_open
        cmp.l   #UNDO_MAX,r_bot
        beq     beep_none
        bsr     make_doc
        bsr     same_as_last
        beq.s   .kept
        bsr     push_undo
.kept:  move.l  ubuf,a0
        add.l   r_bot,a0
        move.l  (a0)+,d0
        move.l  d0,flen
        move.l  fbuf,a1
        bsr     move_bytes
        addq.l  #1,d0
        and.b   #$FE,d0
        addq.l  #4,d0
        add.l   d0,r_bot
        bra.s   restore

; The page last kept let go
drop_last:
        movem.l d0-d1/a0,-(sp)
        move.l  ubuf,a0
        add.l   u_top,a0
        move.l  -4(a0),d0
        addq.l  #1,d0
        and.b   #$FE,d0
        addq.l  #8,d0
        sub.l   d0,u_top
        movem.l (sp)+,d0-d1/a0
        rts

; The page in fbuf (flen bytes) put back, shown where it was and as large
restore:
        move.w  page,-(sp)
        move.w  zoom,-(sp)
        move.l  scroll_x,-(sp)
        move.l  scroll_y,-(sp)
        move.l  flen,d0
        bsr     parse_doc
        move.l  (sp)+,scroll_y
        move.l  (sp)+,scroll_x
        move.w  (sp)+,zoom
        move.w  (sp)+,d0
        cmp.w   npages,d0
        blo.s   .page
        move.w  npages,d0
        subq.w  #1,d0
.page:  move.w  d0,page
        move.w  #1,modified
        bra     redraw

; ── Copied ───────────────────────────────────────────────────────────────────

; The frame chosen copied (a text's: all of it, from its first frame), its text to the clipboard too
clip_frame:
        movem.l d0-d1/d7/a0-a3,-(sp)
        moveq   #0,d7
        move.w  sel,d7
        move.l  d7,d0
        bsr     frame_at
        move.l  clipbuf,a1
        move.l  a1,a3
        move.l  a2,a0
        moveq   #FR_SIZE/2,d0
        add.l   d0,d0
        bsr     move_bytes
        clr.b   FR_NEXT(a3)
        clr.b   FR_OVER(a3)
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .pic
        move.l  d7,d0                           ; a text: its first frame's
        bsr     head_of
        bsr     frame_at
        move.b  FR_FONT(a2),FR_FONT(a3)
        move.b  FR_BOLD(a2),FR_BOLD(a3)
        move.b  FR_ITALIC(a2),FR_ITALIC(a3)
        move.b  FR_ALIGN(a2),FR_ALIGN(a3)
        move.w  FR_PT(a2),FR_PT(a3)
        move.b  FR_INK(a2),FR_INK(a3)
        movem.l a1-a2,-(sp)                     ; (and its tab stops)
        move.l  a2,a1
        move.l  a3,a2
        bsr     tabs_give
        movem.l (sp)+,a1-a2
        move.w  FR_LEN(a2),FR_LEN(a3)
        bsr     text_of
        moveq   #0,d0
        move.w  FR_LEN(a2),d0
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bsr     move_bytes
        sub.l   d0,a0                           ; its letters' styles after it
        add.l   #STY,a0
        bsr     move_bytes
        bra.s   .done
.pic:   move.l  d7,d0
        bsr     pic_of
        move.l  FR_PLEN(a2),d0
        bsr     move_bytes
        cmp.b   #K_PICTURE,FR_KIND(a3)          ; a picture of pixels: on the scrap too, for Paint
        bne.s   .done
        cmp.l   #"PIXS",FR_SIZE(a3)
        bne.s   .done
        bsr     scrap_put
        beq.s   .kept
.done:  bsr     scrap_empty                     ; (this frame is what Paste gives now)
.kept:  move.l  #1,clip_len
        movem.l (sp)+,d0-d1/d7/a0-a3
        rts

; Cmd+C
copy_frame:
        tst.w   sel
        bmi     beep_none
        tst.w   editing
        bpl     none
        bsr     clip_frame
        bra     redraw

; Cmd+X
cut_frame:
        tst.w   sel
        bmi     beep_none
        tst.w   editing
        bpl     none
        bsr     clip_frame
        jsr     pick_only                       ; (it alone is copied: it alone is taken away)
        bra     delete_frame

; Cmd+V: typing, the clipboard's text at the cursor; else the frame copied, a new one 5 mm on, on
; this page
paste:  tst.w   editing
        bpl     paste_text
        bsr     scrap_read                      ; a picture on the scrap (a chart copied in Calc): in
        bne.s   .own                            ; a new frame
        move.w  #-1,sel
        bra     place_pixels
.own:   tst.l   clip_len
        beq     beep_none
        move.l  clipbuf,a3
        moveq   #0,d6
        move.b  FR_KIND(a3),d6
        moveq   #0,d4
        move.w  FR_X(a3),d4
        add.l   #50,d4
        moveq   #0,d5
        move.w  FR_Y(a3),d5
        add.l   #50,d5
        moveq   #0,d2
        move.w  FR_W(a3),d2
        moveq   #0,d3
        move.w  FR_H(a3),d3
        bsr     add_frame
        bmi     beep_none
        move.l  d0,d7
        bsr     frame_at
        move.w  FR_X(a2),FR_X(a3)               ; (the next pasted 5 mm on again)
        move.w  FR_Y(a2),FR_Y(a3)
        move.b  FR_FONT(a3),FR_FONT(a2)         ; its look as it was
        move.b  FR_BOLD(a3),FR_BOLD(a2)
        move.b  FR_ITALIC(a3),FR_ITALIC(a2)
        move.b  FR_ALIGN(a3),FR_ALIGN(a2)
        move.w  FR_PT(a3),FR_PT(a2)
        move.b  FR_COLS(a3),FR_COLS(a2)
        move.b  FR_FILL(a3),FR_FILL(a2)
        move.b  FR_INK(a3),FR_INK(a2)
        move.b  FR_LW(a3),FR_LW(a2)
        move.b  FR_FLIP(a3),FR_FLIP(a2)
        move.b  FR_WRAP(a3),FR_WRAP(a2)
        move.w  FR_SHAPE(a3),FR_SHAPE(a2)       ; (its shape and its dashes)
        move.w  FR_ANGLE(a3),FR_ANGLE(a2)
        move.l  FR_TX(a3),FR_TX(a2)
        move.l  a1,-(sp)
        move.l  a3,a1
        bsr     tabs_give
        move.l  (sp)+,a1
        move.w  FR_LEN(a3),FR_LEN(a2)           ; its text, its picture
        move.l  FR_PLEN(a3),FR_PLEN(a2)
        move.l  d7,d0
        bsr     text_of
        move.l  a0,a1
        lea     FR_SIZE(a3),a0
        moveq   #0,d0
        move.w  FR_LEN(a3),d0
        bsr     move_bytes
        sub.l   d0,a1                           ; (its letters' styles, after it)
        add.l   #STY,a1
        bsr     move_bytes
        move.l  a0,-(sp)
        move.l  d7,d0
        bsr     pic_of
        move.l  a0,a1
        move.l  (sp)+,a0
        move.l  FR_PLEN(a3),d0
        bsr     move_bytes
        move.l  d7,d0
        bsr     drop_pic
        move.w  d7,sel
        clr.w   tool
        bra     changed

; The clipboard's text typed in at the cursor (UTF-8; CR left out)
paste_text:
        move.l  fbuf,a0
        move.l  a0,HOST+HOST_ARG0
        move.l  #TEXT_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d6
        ble     none
        cmp.l   #TEXT_MAX,d6
        bls.s   .len
        move.l  #TEXT_MAX,d6
.len:   move.l  fbuf,a3
        lea     (a3,d6.l),a5                    ; A5 its end
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        bsr     del_sel                         ; (in place of the letters chosen)
.each:  cmp.l   a5,a3
        bhs.s   .done
        move.l  a3,a0
        bsr     utf8_next
        move.l  a0,a3
        cmp.l   #13,d0
        beq.s   .each
        cmp.l   #9,d0                           ; (a tab: kept)
        beq.s   .put
        cmp.l   #10,d0
        beq.s   .put
        cmp.l   #32,d0
        blo.s   .each
.put:   bsr     insert_char
        bra.s   .each
.done:  bra     changed

; The columns D0 (1–4): the text frame chosen's, and new ones'
set_cols:
        move.b  d0,def_cols
        tst.w   sel
        bmi     redraw
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        move.l  (sp)+,d0
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     redraw
        cmp.b   FR_COLS(a2),d0
        beq     redraw
        move.b  d0,FR_COLS(a2)
        bra     changed

; The scale D0 (0 the page whole, 1 100 %, 2 200 %): the frame chosen in sight
set_zoom:
        cmp.w   zoom,d0
        beq     none
        move.w  d0,zoom
        clr.l   scroll_x
        clr.l   scroll_y
        bsr     geom
        tst.w   sel
        bmi     redraw
        move.w  sel,d0
        bsr     frame_at
        moveq   #0,d0
        move.w  FR_X(a2),d0
        mulu.l  scale,d0
        swap    d0
        and.l   #$FFFF,d0
        sub.l   #40,d0
        move.l  d0,scroll_x
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        mulu.l  scale,d0
        swap    d0
        and.l   #$FFFF,d0
        sub.l   #40,d0
        move.l  d0,scroll_y
        bra     redraw

; The size typed taken: the frame chosen's (and new ones'); nothing typed, it is as it was
size_done:
        tst.w   size_focus
        beq     .done
        movem.l d0-d1/a0,-(sp)
        clr.w   size_focus
        lea     size_buf,a0
        tst.b   (a0)
        beq.s   .out
        moveq   #0,d0
.digit: moveq   #0,d1
        move.b  (a0)+,d1
        sub.b   #'0',d1
        blo.s   .read
        cmp.b   #9,d1
        bhi.s   .read
        mulu.w  #10,d0
        add.l   d1,d0
        cmp.l   #10000,d0
        blo.s   .digit
.read:  bsr     set_pt
.out:   movem.l (sp)+,d0-d1/a0
.done:  rts

; The size D0 (points) taken: new text frames', and the text frame chosen's (its text's first frame's)
set_pt: movem.l d0-d1/a2,-(sp)
        cmp.l   #PT_MIN,d0
        bhs.s   .low
        moveq   #PT_MIN,d0
.low:   cmp.l   #PT_MAX,d0
        bls.s   .high
        move.l  #PT_MAX,d0
.high:  tst.w   editing                         ; typing: the letters chosen, or those typed next
        bmi.s   .frame
        moveq   #-1,d1
        jsr     look_put
        bra.s   .out
.frame: move.w  d0,def_pt
        tst.w   sel
        bmi.s   .out
        move.w  d0,d1
        moveq   #0,d0
        move.w  sel,d0
        bsr     head_of
        bsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .out
        cmp.w   FR_PT(a2),d1
        beq.s   .out
        move.w  d1,FR_PT(a2)
        bsr     edited
        bsr     dirty
.out:   movem.l (sp)+,d0-d1/a2
        rts

; The size in force → D0: the text frame chosen's (its text's first frame's), or new ones'
cur_pt: move.l  a2,-(sp)
        tst.w   editing                         ; (typing: the letters chosen's, or those typed next)
        bmi.s   .sel
        jsr     look_now                        ; → D0 its points
        bra.s   .done
.sel:   moveq   #0,d0
        move.w  sel,d0
        bmi.s   .def
        bsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .def
        bsr     head_of
        bsr     frame_at
        moveq   #0,d0
        move.w  FR_PT(a2),d0
        bra.s   .done
.def:   moveq   #0,d0
        move.w  def_pt,d0
.done:  move.l  (sp)+,a2
        rts

; The field shows the size in force, the cursor after it; the first digit typed is in its place
size_show:
        movem.l d0/a0-a1,-(sp)
        bsr     cur_pt
        lea     size_buf,a1
        bsr     number
        lea     size_buf,a0
        moveq   #-1,d0
.len:   addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .len
        move.l  d0,size_cur
        move.w  #1,size_fresh
        movem.l (sp)+,d0/a0-a1
        rts

; The sizes to choose from, under the field → D1 left, D2 top, D3 width, D4 height
sl_rect:
        move.l  #SIZE_X-2,d1
        moveq   #TOP_H,d2
        moveq   #SL_W,d3
        move.l  #(NSIZES*SL_ROW)+6,d4
        rts

draw_sizes:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     sl_rect
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        bsr     cur_pt
        move.l  d0,d7                           ; D7 the size in force: marked
        lea     sizes,a2
        moveq   #0,d6
.each:  move.l  d6,d2
        mulu.w  #SL_ROW,d2
        add.l   #TOP_H+3,d2
        moveq   #0,d0
        move.b  (a2)+,d0
        lea     ruler_buf,a1
        bsr     number
        moveq   #C_BLACK,d3
        cmp.l   d7,d0
        bne.s   .plain
        move.l  #SIZE_X-1,d1
        moveq   #SL_W-2,d3
        moveq   #SL_ROW,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        move.l  #C_SNOW,d3
.plain: lea     ruler_buf,a0
        move.l  #SIZE_X+6,d1
        addq.l  #3,d2
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d6
        cmp.w   #NSIZES,d6
        blo.s   .each
        movem.l (sp)+,d0-d7/a0-a2
        rts

; A press (D1, D2) with the sizes open: one chosen, or (elsewhere) what is typed is taken and it is
; pressed as ever
size_press:
        movem.l d1-d7/a0,-(sp)
        move.l  d1,d5
        move.l  d2,d6
        bsr     sl_rect
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .out
        move.l  d6,d0
        sub.l   #TOP_H+3,d0
        bmi.s   .edge
        divu.w  #SL_ROW,d0
        and.l   #$FFFF,d0
        cmp.l   #NSIZES,d0
        bhs.s   .edge
        lea     sizes,a0
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        movem.l (sp)+,d1-d7/a0
        clr.w   size_focus
        bsr     remember
        bsr     set_pt
        bra     redraw
.edge:  movem.l (sp)+,d1-d7/a0
        bra     none
.out:   movem.l (sp)+,d1-d7/a0
        bsr     size_done
        bra     press

; The question's buttons pressed
ask_press:
        move.l  d1,d5
        move.l  d2,d6
        moveq   #0,d7
.each:  bsr     ask_box
        move.l  d6,-(sp)
        move.w  d7,d6
        bsr     ask_button
        move.l  (sp)+,d6
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .each
        bra     none
.hit:   move.l  d7,d0
        ; (on to ask_answer)

; The answer D0: 0 saved (closed after), 1 not saved (closed), 2 not closed
ask_answer:
        clr.w   asking
        tst.w   d0
        bne.s   .other
        tst.b   keep                            ; no file yet: its name asked first
        beq.s   .sheet
        bsr     save_doc
        bne     redraw_only
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts
.sheet: move.w  #1,closing
        bra     save_sheet
.other: cmp.w   #1,d0
        bne     redraw_only
        clr.w   modified
        moveq   #APP_CLOSE,d0
        rts

; ── Keys ─────────────────────────────────────────────────────────────────────

key:    tst.w   sym_on
        bne     sym_key
        tst.w   setup_on
        bne     setup_key
        tst.w   asking
        beq.s   .keys
        cmp.w   #KEY_RETURN,d2                  ; Return saves, Esc cancels
        bne.s   .esc
        moveq   #0,d0
        bra     ask_answer
.esc:   cmp.w   #KEY_ESC,d2
        bne     none
        moveq   #2,d0
        bra     ask_answer
.keys:  clr.l   msg
        tst.w   pal_open                        ; the colours open: any key closes them
        beq.s   .shut
        clr.w   pal_open
        bra     redraw_only
.shut:  tst.w   link_mode                       ; linking: any key lets it go
        beq.s   .unlinked
        clr.w   link_mode
        bra     redraw
.unlinked:
        tst.w   size_focus
        bne     size_key
        tst.w   ffocus                          ; a field of the find bar typed in
        beq.s   .paged
        jsr     find_key
        beq     redraw
.paged:
        cmp.w   #KEY_PGUP,d2                    ; the page before, after
        beq     prev_page
        cmp.w   #KEY_PGDN,d2
        beq     next_page
        btst    #3,d3
        bne     cmd_key
        tst.w   editing
        bpl     edit_key
        tst.w   sel
        bpl     frame_key
        bra     none

cmd_key:
        cmp.w   #KEY_F,d2                       ; Find and Replace
        bne.s   .kback
        jmp     find_open
.kback: cmp.w   #KEY_Z,d2                       ; back, and forward again
        bne.s   .kc
        tst.w   editing
        bmi.s   .kz
        move.w  #-1,editing
.kz:     btst    #0,d3
        bne     redo
        bra     undo
.kc:     cmp.w   #KEY_C,d2
        bne.s   .kx
        bsr     copy_sel                        ; (typing: the letters chosen, if any are)
        beq     copy_frame
        bra     none
.kx:     cmp.w   #KEY_X,d2
        bne.s   .kv
        bsr     remember
        bsr     copy_sel
        beq     cut_frame
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        bsr     del_sel
        bra     changed
.kv:     cmp.w   #KEY_V,d2
        bne.s   .ks
        bsr     remember
        bra     paste
.ks:     cmp.w   #KEY_S,d2
        bne.s   .open
        btst    #0,d3
        bne     save_sheet
        bra     do_save
.open:  cmp.w   #KEY_O,d2
        beq     open_sheet
        cmp.w   #KEY_B,d2
        bne.s   .ki
        bsr     remember
        bra     toggle_bold
.ki:    cmp.w   #KEY_I,d2
        bne.s   .kund
        bsr     remember
        bra     toggle_italic
.kund:  cmp.w   #KEY_U,d2
        bne.s   .kp
        bsr     remember
        jmp     toggle_under
.kp:     cmp.w   #KEY_P,d2
        beq     print_open
        tst.w   editing
        bpl.s   .typing
        jmp     frames_key                      ; (no text typed in: Cmd+A, G and L are the frames')
.typing:
        cmp.w   #KEY_A,d2                       ; typing: Cmd+A chooses all its letters
        bne.s   .ends
        moveq   #0,d0
        move.w  editing,d0
        bsr     frame_at
        clr.w   anchor
        move.w  editing,anc_fr
        move.w  FR_LEN(a2),cur
        bra     redraw
.ends:  cmp.w   #KEY_LEFT,d2                    ; Cmd+Left, Right its line's start, end
        beq     edit_key
        cmp.w   #KEY_RIGHT,d2
        beq     edit_key
        cmp.w   #KEY_HOME,d2                    ; Cmd+Home, End (Up, Down too) its text's
        beq     edit_key
        cmp.w   #KEY_END,d2
        beq     edit_key
        cmp.w   #KEY_UP,d2
        beq     edit_key
        cmp.w   #KEY_DOWN,d2
        beq     edit_key
        bra     none

; The size being typed
size_key:
        cmp.w   #KEY_RETURN,d2
        beq     .done
        cmp.w   #KEY_ENTER,d2
        beq     .done
        cmp.w   #KEY_TAB,d2
        beq     .done
        cmp.w   #KEY_ESC,d2                     ; Esc: as it was
        bne.s   .up
        clr.w   size_focus
        bra     redraw
.up:    cmp.w   #KEY_UP,d2                      ; Up and Down: a point larger, smaller, at once
        bne.s   .down
        bsr     cur_pt
        addq.l  #1,d0
        bra.s   .step
.down:  cmp.w   #KEY_DOWN,d2
        bne.s   .type
        bsr     cur_pt
        subq.l  #1,d0
.step:  bsr     remember
        bsr     set_pt
        bsr     size_show
        bra     redraw
.type:  tst.l   d1                              ; digits only
        beq.s   .key
        cmp.l   #'0',d1
        blo     none
        cmp.l   #'9',d1
        bhi     none
        bra.s   .first
.key:   cmp.w   #KEY_BACKSPACE,d2
        beq.s   .first
        cmp.w   #KEY_DELETE,d2
        bne.s   .field
.first: tst.w   size_fresh                      ; the first typed: in place of what was there
        beq.s   .field
        clr.b   size_buf
        clr.l   size_cur
        clr.w   size_fresh
        tst.l   d1
        beq     redraw
.field: clr.w   size_fresh
        lea     size_buf,a0
        moveq   #4,d4
        move.l  size_cur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,size_cur
        bra     redraw
.done:  bsr     size_done
        bra     redraw

; A key while a text frame is typed in (D1 a character, D2 a key, D3 MOD_…)
edit_key:
        move.w  editing,d0
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        tst.l   d1                              ; a letter: in at the cursor
        beq.s   .key
        cmp.l   #32,d1
        blo.s   .key
        cmp.l   #127,d1
        beq.s   .key
        btst    #3,d3
        bne.s   .key
        bsr     del_sel                         ; (in place of the letters chosen)
        move.l  d1,d0
        bsr     insert_char
        bra     changed
.key:   cmp.w   #KEY_ESC,d2
        bne.s   .tabk
        move.w  #-1,editing
        bra     redraw
.tabk:  cmp.w   #KEY_TAB,d2                     ; Tab: on to the next tab stop
        bne.s   .ret
        btst    #3,d3
        bne.s   .ret
        bsr     del_sel
        moveq   #9,d0
        bsr     insert_char
        bra     changed
.ret:   cmp.w   #KEY_RETURN,d2                  ; Return: a new paragraph
        beq.s   .para
        cmp.w   #KEY_ENTER,d2
        bne.s   .back
.para:  bsr     del_sel
        moveq   #10,d0
        bsr     insert_char
        bra     changed
.back:  cmp.w   #KEY_BACKSPACE,d2
        bne.s   .del
        bsr     del_sel                         ; (the letters chosen, if any are)
        bne     changed
        moveq   #0,d1
        move.w  cur,d1
        beq     none
        move.l  d1,d0
        bsr     prev_pos
        move.w  d0,cur
        bsr     delete_range
        bra     changed
.del:   cmp.w   #KEY_DELETE,d2
        bne.s   .left
        bsr     del_sel
        bne     changed
        moveq   #0,d0
        move.w  cur,d0
        cmp.w   FR_LEN(a2),d0
        bhs     none
        bsr     next_pos
        move.l  d0,d1
        moveq   #0,d0
        move.w  cur,d0
        bsr     delete_range
        bra     changed
.left:  bsr     arrow_sel                       ; (Shift chooses letters)
        beq     redraw
        btst    #3,d3                           ; Cmd: its line's start, end
        beq.s   .plain
        cmp.w   #KEY_LEFT,d2
        beq     .home
        cmp.w   #KEY_RIGHT,d2
        beq     .end
        cmp.w   #KEY_HOME,d2                    ; Cmd+Home, Cmd+Up: the text's start
        beq.s   .top
        cmp.w   #KEY_UP,d2
        beq.s   .top
        cmp.w   #KEY_END,d2                     ; Cmd+End, Cmd+Down: its end
        beq.s   .bot
        cmp.w   #KEY_DOWN,d2
        bne.s   .plain
.bot:   move.w  FR_LEN(a2),cur
        bra     redraw
.top:   clr.w   cur
        bra     redraw
.plain: cmp.w   #KEY_LEFT,d2
        bne.s   .right
        moveq   #0,d0
        move.w  cur,d0
        bsr     prev_pos
        move.w  d0,cur
        bra     redraw
.right: cmp.w   #KEY_RIGHT,d2
        bne.s   .up
        moveq   #0,d0
        move.w  cur,d0
        bsr     next_pos
        move.w  d0,cur
        bra     redraw
.up:    moveq   #-1,d4
        cmp.w   #KEY_UP,d2
        beq.s   .vert
        moveq   #1,d4
        cmp.w   #KEY_DOWN,d2
        bne.s   .home0
.vert:  move.w  editing,d0                      ; up or down a line, as far across as it was
        bsr     layout
        bsr     cursor_line
        move.l  d0,d5
        add.l   d4,d5
        bmi     none
        cmp.w   nlines,d5
        bhs     none
        bsr     line_at
        moveq   #0,d2
        move.w  cur,d2
        bsr     pos_x
        move.l  d0,d2
        jsr     arc_across                      ; (along an arc: as far round it)
        move.l  d5,d0
        bsr     line_at
        bsr     x_pos
        move.w  d0,cur
        bra     redraw
.home0: cmp.w   #KEY_HOME,d2
        beq.s   .home
        cmp.w   #KEY_END,d2
        bne     none
.end:   moveq   #LN_END,d4
        bra.s   .ends
.home:  moveq   #LN_START,d4
.ends:  move.w  editing,d0
        bsr     layout
        bsr     cursor_line
        bsr     line_at
        move.w  (a1,d4.w),cur
        bra     redraw

; The code point D0 in at the cursor of frame A2 (text A4)
insert_char:
        movem.l d0-d4/a0-a1,-(sp)
        move.w  #-1,anchor
        jsr     type_ins                        ; → D4 its style (a line feed's: its paragraph's format)
        lea     ch_buf,a1
        bsr     put_utf8
        move.l  a1,d1
        sub.l   #ch_buf,d1                      ; its bytes
        moveq   #0,d2
        move.w  FR_LEN(a2),d2
        move.l  d2,d3
        add.l   d1,d3
        cmp.l   #TEXT_MAX,d3
        bhs.s   .full
        lea     (a4,d2.l),a0                    ; what is after the cursor moved on
        lea     (a0,d1.l),a1
        moveq   #0,d3
        move.w  cur,d3
        sub.l   d3,d2
        movem.l d2/a0-a1,-(sp)                  ; (their styles with them)
        add.l   #STY,a0
        add.l   #STY,a1
        bra.s   .smv
.smvl:  move.b  -(a0),-(a1)
.smv:   dbf     d2,.smvl
        movem.l (sp)+,d2/a0-a1
        bra.s   .mv
.mvl:   move.b  -(a0),-(a1)
.mv:    dbf     d2,.mvl
        lea     (a4,d3.l),a1
        move.l  a1,a0
        add.l   #STY,a0                         ; its style, a byte for each of its own
        move.l  d1,d2
        bra.s   .st
.stl:   move.b  d4,(a0)+
.st:    dbf     d2,.stl
        lea     ch_buf,a0
        move.l  d1,d2
        bra.s   .cp
.cpl:   move.b  (a0)+,(a1)+
.cp:    dbf     d2,.cpl
        add.w   d1,FR_LEN(a2)
        add.w   d1,cur
        move.l  #UNDO_MAX,r_bot
        bsr     dirty
        bra.s   .done
.full:  bsr     beep
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; The bytes D0 … D1 of frame A2's text (A4) taken away
delete_range:
        movem.l d0-d2/a0-a1,-(sp)
        lea     (a4,d0.l),a1
        lea     (a4,d1.l),a0
        moveq   #0,d2
        move.w  FR_LEN(a2),d2
        sub.l   d1,d2
        move.w  #-1,anchor
        movem.l d2/a0-a1,-(sp)                  ; (their styles with them)
        add.l   #STY,a0
        add.l   #STY,a1
        bra.s   .smv
.smvl:  move.b  (a0)+,(a1)+
.smv:   dbf     d2,.smvl
        movem.l (sp)+,d2/a0-a1
        bra.s   .mv
.mvl:   move.b  (a0)+,(a1)+
.mv:    dbf     d2,.mvl
        sub.l   d0,d1
        sub.w   d1,FR_LEN(a2)
        move.l  #UNDO_MAX,r_bot
        bsr     dirty
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The letter before byte D0 of the text A4 → D0 its first byte
prev_pos:
        move.l  d1,-(sp)
        tst.l   d0
        beq.s   .done
.back:  subq.l  #1,d0
        beq.s   .done
        move.b  (a4,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .back
.done:  move.l  (sp)+,d1
        rts

; The letter after the one at byte D0 of frame A2's text (A4) → D0 its first byte
next_pos:
        move.l  d1,-(sp)
        cmp.w   FR_LEN(a2),d0
        bhs.s   .done
.on:    addq.l  #1,d0
        cmp.w   FR_LEN(a2),d0
        bhs.s   .done
        move.b  (a4,d0.l),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .on
.done:  move.l  (sp)+,d1
        rts

; A key with a frame chosen, not typed in
frame_key:
        bsr     remember
        move.w  sel,d0
        bsr     frame_at
        cmp.w   #KEY_BACKSPACE,d2
        beq     delete_frame
        cmp.w   #KEY_DELETE,d2
        beq     delete_frame
        cmp.w   #KEY_ESC,d2
        bne.s   .ret
        move.w  #-1,sel
        bra     redraw
.ret:   cmp.w   #KEY_RETURN,d2                  ; Return: typed in, or a picture placed
        bne.s   .arrows
        cmp.b   #K_PICTURE,FR_KIND(a2)
        beq     place_pic_sheet
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     none
        bsr     head_of
        move.w  d0,editing
        move.w  #-1,anchor
        bsr     frame_at
        move.w  FR_LEN(a2),cur
        bra     redraw
.arrows:
        tst.b   FR_LOCK(a2)                     ; (locked: it stays)
        bne     none
        jsr     keep_all
        moveq   #SNAP,d4                        ; the arrows: moved a millimetre (Shift: a centimetre)
        btst    #0,d3
        beq.s   .step
        moveq   #10*SNAP,d4
.step:  move.w  FR_X(a2),d1                     ; (turned: where it is seen)
        add.w   FR_TX(a2),d1
        ext.l   d1
        move.w  FR_Y(a2),d5
        add.w   FR_TY(a2),d5
        ext.l   d5
        cmp.w   #KEY_LEFT,d2
        bne.s   .kr
        sub.l   d4,d1
        bra.s   .go
.kr:    cmp.w   #KEY_RIGHT,d2
        bne.s   .ku
        add.l   d4,d1
        bra.s   .go
.ku:    cmp.w   #KEY_UP,d2
        bne.s   .kd
        sub.l   d4,d5
        bra.s   .go
.kd:    cmp.w   #KEY_DOWN,d2
        bne     none
        add.l   d4,d5
.go:    move.l  d5,d2
        jsr     place_at
        jsr     move_others                     ; (the others chosen with it)
        bra     changed

; ── Frames ───────────────────────────────────────────────────────────────────

; The frames chosen taken away
delete_frame:
        move.w  sel,d0
        bmi     none
        jsr     delete_chosen                   ; (all those chosen; the locked stay)
        tst.l   d0
        beq     beep_none
        move.w  #-1,editing
        bra     changed

; Frame D0 taken away. A frame a text runs through keeps it running: the frame before goes on in
; the one after, or (the first) the next has the text and its letters from then on
remove_frame:
        movem.l d0-d4/a0-a3,-(sp)
        move.l  d0,d3
        and.l   #$FFFF,d3                       ; D3 the frame
        move.l  d3,d0
        bsr     frame_at
        move.l  a2,a1                           ; A1 it
        moveq   #0,d4
        move.b  FR_NEXT(a1),d4                  ; D4 the next + 1
        cmp.b   #K_TEXT,FR_KIND(a1)
        bne     .gone
        move.l  d3,d0
        bsr     prev_of
        bmi.s   .first
        bsr     frame_at                        ; the one before: on in the next
        move.b  d4,FR_NEXT(a2)
        bra     .gone
.first: tst.b   d4
        beq.s   .gone
        move.l  d4,d0
        subq.l  #1,d0
        move.l  d0,d2                           ; D2 the next: the first now
        bsr     frame_at
        move.b  FR_FONT(a1),FR_FONT(a2)
        move.b  FR_BOLD(a1),FR_BOLD(a2)
        move.b  FR_ITALIC(a1),FR_ITALIC(a2)
        move.b  FR_ALIGN(a1),FR_ALIGN(a2)
        move.w  FR_PT(a1),FR_PT(a2)
        bsr     tabs_give
        move.w  FR_LEN(a1),FR_LEN(a2)
        bsr     text_of
        move.l  a0,a3
        move.l  d3,d0
        bsr     text_of
        moveq   #0,d1
        move.w  FR_LEN(a1),d1
        exg     a1,a3
        bsr     sty_copy                        ; (its letters' styles with it)
        exg     a1,a3
        bra.s   .cpn
.cpl:   move.b  (a0)+,(a3)+
.cpn:   subq.l  #1,d1
        bpl.s   .cpl
        cmp.w   editing,d3
        bne.s   .gone
        move.w  d2,editing
        move.w  #-1,anchor
.gone:  clr.b   FR_KIND(a1)
        clr.w   FR_LEN(a1)
        clr.l   FR_PLEN(a1)
        clr.b   FR_NEXT(a1)
        move.l  d3,d0
        bsr     drop_pic
        bsr     z_out
        cmp.w   sel,d3
        bne.s   .sel
        move.w  #-1,sel
.sel:   cmp.w   editing,d3
        bne.s   .done
        move.w  #-1,editing
.done:  bsr     dirty
        movem.l (sp)+,d0-d4/a0-a3
        rts

; Link Text: the chosen text frame's text to go on in the next frame pressed
link_start:
        tst.w   sel
        bmi     beep_none
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        move.l  #txt_nottext,msg
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     beep_none
        move.l  #txt_linked,msg
        tst.b   FR_NEXT(a2)
        bne     beep_none
        clr.l   msg
        move.w  #1,link_mode
        move.w  #-1,editing
        clr.w   tool
        bra     redraw

; The frame pressed while linking: the chosen one's text goes on in it, and its own text after
; that text's end
link_press:
        clr.w   link_mode
        bsr     hit_frame
        bmi     redraw
        move.l  d0,d6                           ; D6 it
        bsr     frame_at
        move.l  #txt_nottext,msg
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     beep_none
        move.l  #txt_haslink,msg                ; not one another's text goes on in already …
        move.l  d6,d0
        bsr     prev_of
        bpl     beep_none
        moveq   #0,d0                           ; … nor one this text runs through
        move.w  sel,d0
        bsr     head_of
        move.l  d0,d5                           ; D5 its first frame
        move.l  #txt_same,msg
        moveq   #MAX_FRAMES,d2
.walk:  cmp.l   d6,d0
        beq     beep_none
        bsr     frame_at
        moveq   #0,d0
        move.b  FR_NEXT(a2),d0
        beq.s   .free
        subq.l  #1,d0
        dbf     d2,.walk
.free:  move.l  d6,d0
        bsr     frame_at
        moveq   #0,d3
        move.w  FR_LEN(a2),d3                   ; D3 its own text's length
        beq.s   .join
        move.l  d5,d0
        bsr     frame_at
        moveq   #0,d4
        move.w  FR_LEN(a2),d4                   ; D4 the text's
        move.l  d4,d1
        add.l   d3,d1
        addq.l  #1,d1
        move.l  #txt_toolong,msg
        cmp.l   #TEXT_MAX,d1
        bhs     beep_none
        bsr     text_of
        lea     (a0,d4.l),a1                    ; (its end)
        tst.l   d4
        beq.s   .copy
        bsr     sty_plain
        move.b  #10,(a1)+                       ; (a paragraph between them)
        addq.w  #1,FR_LEN(a2)
.copy:  add.w   d3,FR_LEN(a2)
        move.l  d6,d0
        bsr     text_of
        move.l  d3,d1
        bsr     sty_copy                        ; (its letters' styles with it)
        jsr     par_strip                       ; (its paragraphs: as the text's own they are joined to)
        subq.l  #1,d1
.cp:    move.b  (a0)+,(a1)+
        dbf     d1,.cp
        move.l  d6,d0
        bsr     frame_at
        clr.w   FR_LEN(a2)
.join:  moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        move.l  d6,d1
        addq.l  #1,d1
        move.b  d1,FR_NEXT(a2)
        clr.l   msg
        bra     changed

; Unlink: the chosen text frame's text no longer goes on in the next; what of it was in the frames
; after it goes with them, the first of them its first
unlink:
        tst.w   sel
        bmi     beep_none
        moveq   #0,d0
        move.w  sel,d0
        move.l  d0,d7                           ; D7 the frame
        bsr     frame_at
        move.l  #txt_notlinked,msg
        tst.b   FR_NEXT(a2)
        beq     beep_none
        clr.l   msg
        moveq   #0,d6
        move.b  FR_NEXT(a2),d6
        subq.l  #1,d6                           ; D6 the next: the first after
        move.l  d7,d0
        bsr     layout
        lea     part,a0                         ; the frames up to it
        moveq   #MAX_FRAMES-1,d0
.clr:   clr.b   (a0)+
        dbf     d0,.clr
        lea     part,a0
        moveq   #0,d0
        move.w  lay_head,d0
        moveq   #MAX_FRAMES,d2
.mark:  move.b  #1,(a0,d0.w)
        cmp.w   d7,d0
        beq.s   .marked
        bsr     frame_at
        moveq   #0,d0
        move.b  FR_NEXT(a2),d0
        beq.s   .marked
        subq.l  #1,d0
        dbf     d2,.mark
.marked:
        moveq   #0,d0
        move.w  lay_head,d0
        bsr     frame_at
        moveq   #0,d5
        move.w  FR_LEN(a2),d5                   ; D5 where the rest starts: the first line in a
        lea     lines,a1                        ; frame after it (none: the end)
        moveq   #0,d3
.find:  cmp.w   nlines,d3
        bhs.s   .found
        move.w  LN_FRAME(a1),d0
        tst.b   (a0,d0.w)
        beq.s   .after
        lea     LN_SIZE(a1),a1
        addq.w  #1,d3
        bra.s   .find
.after: moveq   #0,d5
        move.w  LN_START(a1),d5
.found: move.l  a2,a1                           ; A1 the text's first frame
        move.l  d6,d0
        bsr     frame_at                        ; A2 the first of the rest
        move.b  FR_FONT(a1),FR_FONT(a2)
        move.b  FR_BOLD(a1),FR_BOLD(a2)
        move.b  FR_ITALIC(a1),FR_ITALIC(a2)
        move.b  FR_ALIGN(a1),FR_ALIGN(a2)
        move.w  FR_PT(a1),FR_PT(a2)
        bsr     tabs_give
        moveq   #0,d1
        move.w  FR_LEN(a1),d1
        sub.l   d5,d1
        move.w  d1,FR_LEN(a2)
        move.w  d5,FR_LEN(a1)
        bsr     text_of
        move.l  a0,a3
        moveq   #0,d0
        move.w  lay_head,d0
        bsr     text_of
        add.l   d5,a0
        exg     a1,a3
        bsr     sty_copy                        ; (its letters' styles with it)
        exg     a1,a3
        bra.s   .cpn
.cpl:   move.b  (a0)+,(a3)+
.cpn:   subq.l  #1,d1
        bpl.s   .cpl
        move.l  d7,d0
        bsr     frame_at
        clr.b   FR_NEXT(a2)
        move.w  #-1,editing
        bra     changed

; On Every Page: the frame chosen on every page, or (again) on this one only
every_page:
        tst.w   sel
        bmi     beep_none
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        move.b  FR_PAGE(a2),d0                  ; this page → every page → the right-hand → the left-hand → this
        cmp.b   #EVERY,d0
        beq.s   .right
        cmp.b   #EVERY_R,d0
        beq.s   .left
        cmp.b   #EVERY_L,d0
        beq.s   .one
        move.b  #EVERY,FR_PAGE(a2)
        move.l  #txt_every,msg
        bra     changed
.right: move.b  #EVERY_R,FR_PAGE(a2)
        move.l  #txt_every_r,msg
        bra     changed
.left:  move.b  #EVERY_L,FR_PAGE(a2)
        move.l  #txt_every_l,msg
        bra     changed
.one:   move.b  page+1,FR_PAGE(a2)
        move.l  #txt_every_1,msg
        bra     changed

; Text Flows Around: the picture or rectangle chosen kept clear of text (again: not)
wrap_around:
        tst.w   sel
        bmi     beep_none
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        beq.s   .ok
        cmp.b   #K_BOX,FR_KIND(a2)
        bne     beep_none
.ok:    eor.b   #1,FR_WRAP(a2)
        bra     changed

; Insert Page Number: at the cursor, the number of the page it is on (1 in the text; 2: in Roman
; numerals, small)
page_number:
        moveq   #1,d0
        bra.s   page_mark
page_roman:
        moveq   #2,d0
page_mark:
        move.l  d0,d1
        move.w  editing,d0
        bmi     beep_none
        bsr     frame_at
        bsr     text_of
        move.l  a0,a4
        move.l  d1,d0
        bsr     insert_char
        bra     changed

; The page D0 shown
go_page:
        move.w  d0,page
        move.w  #-1,sel
        move.w  #-1,editing
        clr.w   link_mode
        clr.l   scroll_y
        bra     redraw
prev_page:
        move.w  page,d0
        beq     none
        subq.w  #1,d0
        bra.s   go_page
next_page:
        move.w  page,d0
        addq.w  #1,d0
        cmp.w   npages,d0
        bhs     none
        bra.s   go_page

; New Page: a page after this one, shown
new_page:
        cmp.w   #MAX_PAGES,npages
        bhs     beep_none
        moveq   #0,d0                           ; the frames on those after it, on one
.each:  bsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        move.b  FR_PAGE(a2),d1
        cmp.b   #EVERY_R,d1
        bhs.s   .next
        cmp.b   page+1,d1
        bls.s   .next
        addq.b  #1,FR_PAGE(a2)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        addq.w  #1,npages
        bsr     edited
        move.w  page,d0
        addq.w  #1,d0
        bra     go_page

; Delete Page: this page and its frames taken away (not the last page)
del_page:
        cmp.w   #1,npages
        bls     beep_none
        moveq   #0,d0
.each:  bsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        move.b  FR_PAGE(a2),d1
        cmp.b   #EVERY_R,d1
        bhs.s   .next
        cmp.b   page+1,d1
        blo.s   .next
        bne.s   .after
        bsr     remove_frame                    ; on it: taken away
        bra.s   .next
.after: subq.b  #1,FR_PAGE(a2)                  ; after it: back one
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        subq.w  #1,npages
        move.w  page,d0
        cmp.w   npages,d0
        blo.s   .shown
        move.w  npages,d0
        subq.w  #1,d0
.shown: bsr     edited
        bra     go_page

; Frame D0 out of zorder (the others above it down one)
z_out:  movem.l d0-d2/a0,-(sp)
        lea     zorder,a0
        moveq   #0,d1
.find:  cmp.w   nz,d1
        bhs.s   .done
        cmp.b   (a0,d1.w),d0
        beq.s   .found
        addq.w  #1,d1
        bra.s   .find
.found: move.w  nz,d2
        subq.w  #1,d2
.down:  cmp.w   d2,d1
        bhs.s   .last
        move.b  1(a0,d1.w),(a0,d1.w)
        addq.w  #1,d1
        bra.s   .down
.last:  subq.w  #1,nz
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The frame chosen over all the others
to_front:
        move.w  sel,d0
        bmi     none
        bsr     z_out
        lea     zorder,a0
        move.w  nz,d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,nz
        bra     changed

; The frame chosen under all the others
to_back:
        move.w  sel,d0
        bmi     none
        bsr     z_out
        lea     zorder,a0
        move.w  nz,d1
.up:    tst.w   d1
        beq.s   .put
        move.b  -1(a0,d1.w),(a0,d1.w)
        subq.w  #1,d1
        bra.s   .up
.put:   move.b  d0,(a0)
        addq.w  #1,nz
        bra     changed

; The frame chosen if it is of kind D6, else a new one (a picture 60 × 60 mm, a text the page's
; width but its margins) → D0 its slot (−1 none: N set)
target_frame:
        movem.l d1-d5/a2,-(sp)
        tst.w   sel
        bmi.s   .new
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   FR_KIND(a2),d6
        beq.s   .done
.new:   move.l  #200,d4
        move.l  #200,d5
        move.l  #1700,d2
        move.l  #1200,d3
        cmp.w   #K_TEXT,d6
        beq.s   .make
        move.l  #750,d4
        move.l  #600,d5
        move.l  #600,d2
        move.l  #600,d3
.make:  bsr     add_frame
        bmi.s   .done
        move.w  d0,sel
.done:  movem.l (sp)+,d1-d5/a2
        tst.l   d0
        rts

; ── Its menu, its files ──────────────────────────────────────────────────────

menu_chosen:
        clr.l   msg
        clr.w   sym_on
        clr.w   setup_on
        clr.w   link_mode
        clr.w   pal_open
        bsr     remember
        bsr     size_done
        and.w   #$3FFF,d1
        cmp.w   #M_MORE,d1
        blo.s   .old
        jmp     menu_more
.old:   cmp.w   #M_PRINT,d1
        beq     print_open
        cmp.w   #M_SETUP,d1
        beq     setup_open
        cmp.w   #M_ADDFONT,d1
        beq     font_sheet
        cmp.w   #M_FONT,d1
        bhs     font_chosen
        cmp.w   #M_LINK,d1
        beq     link_start
        cmp.w   #M_UNLINK,d1
        beq     unlink
        cmp.w   #M_EVERY,d1
        beq     every_page
        cmp.w   #M_PAGENUM,d1
        beq     page_number
        cmp.w   #M_PAGEROMAN,d1
        beq     page_roman
        cmp.w   #M_NEWPAGE,d1
        beq     new_page
        cmp.w   #M_DELPAGE,d1
        beq     del_page
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     do_save
        cmp.w   #M_SAVEAS,d1
        beq     save_sheet
        cmp.w   #M_PLACEPIC,d1
        beq     place_pic_sheet
        cmp.w   #M_SYMBOL,d1
        beq     place_sym_sheet
        cmp.w   #M_WRAP,d1
        beq     wrap_around
        cmp.w   #M_PLACETEXT,d1
        beq     place_text_sheet
        cmp.w   #M_DELETE,d1
        beq     delete_frame
        cmp.w   #M_FRONT,d1
        beq     to_front
        cmp.w   #M_BACK,d1
        beq     to_back
        cmp.w   #M_BOLD,d1
        beq     toggle_bold
        cmp.w   #M_ITALIC,d1
        beq     toggle_italic
        cmp.w   #M_UNDER,d1
        bne.s   .nunder
        jmp     toggle_under
.nunder:
        cmp.w   #M_SUPER,d1
        bne.s   .nsuper
        jmp     toggle_super
.nsuper:
        cmp.w   #M_SUB,d1
        bne.s   .nsub
        jmp     toggle_sub
.nsub:
        cmp.w   #M_TURNL,d1
        beq     turn_left
        cmp.w   #M_TURNR,d1
        beq     turn_right
        cmp.w   #M_TURNQ,d1
        beq     turn_quarter
        cmp.w   #M_UPRIGHT,d1
        beq     upright
        cmp.w   #M_ARCH,d1
        bne.s   .narch
        moveq   #1,d1
        jmp     curve_set
.narch: cmp.w   #M_CURVE,d1
        bne.s   .ncurve
        moveq   #3,d1
        jmp     curve_set
.ncurve:
        cmp.w   #M_BOWL,d1
        beq.s   .bowl
        jmp     none                            ; (far)
.bowl:  moveq   #2,d1
        jmp     curve_set

; Turn Left, Turn Right (15 degrees), Quarter Turn (90 to the left) and Upright: the text frame or picture frame
; chosen turned about its middle (a text's letters with it; it is typed in upright)
turn_left:
        move.w  #TURN_STEP,d1
        bra.s   turn_by
turn_right:
        move.w  #3600-TURN_STEP,d1
        bra.s   turn_by
turn_quarter:
        move.w  #900,d1
turn_by:
        tst.w   sel
        bmi     beep_none
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)          ; (a text frame or a picture frame)
        bhi     beep_none
        tst.b   FR_LOCK(a2)
        bne     beep_none
        moveq   #0,d0
        move.w  FR_ANGLE(a2),d0
        add.w   d1,d0
        divu.w  #3600,d0
        swap    d0
        move.w  d0,FR_ANGLE(a2)
        jsr     place_again
        bra     changed
upright:
        tst.w   sel
        bmi     beep_none
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        bhi     beep_none
        tst.b   FR_LOCK(a2)
        bne     beep_none
        tst.w   FR_ANGLE(a2)
        bne.s   .askew
        jmp     none                            ; (far)
.askew: clr.w   FR_ANGLE(a2)
        jsr     place_again
        bra     changed

do_save:
        tst.b   keep
        beq     save_sheet
        bsr     save_doc
        bne     redraw_only
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; Save As: a sheet, to name it and choose its folder
save_sheet:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        lea     txt_untitled_path,a0
.file:  moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        lea     save_kinds,a1
        lea     txt_t_saveas,a2
        bsr     fs_start
        bra     redraw_only

; Open: a sheet, in its file's folder
open_sheet:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     open_kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw_only

; Place Picture, Place Text: a sheet, in the folder of the last file placed
place_pic_sheet:
        moveq   #S_PIC,d1
        lea     pic_kinds,a1
        lea     txt_t_placepic,a2
        bra.s   place_sheet
place_sym_sheet:                                ; Place Symbol: the symbols, drawn, a category at a time
        clr.w   drag_mode
        bsr     sym_cats_read
        tst.w   sym_ncat
        beq.s   sym_files                       ; (no categories: the file sheet)
        move.w  sym_cat,d0
        cmp.w   sym_ncat,d0
        blo.s   .cat
        clr.w   sym_cat
.cat:   bsr     sym_read
        move.w  #1,sym_on
        bra     redraw_only
sym_files:                                      ; or a file sheet, in the symbols' folder
        clr.w   sym_on
        moveq   #S_PIC,d1
        lea     pic_kinds,a1
        lea     txt_t_placesym,a2
        lea     sym_folder,a0
        moveq   #FS_OPEN,d0
        bsr     fs_start
        bra     redraw_only
place_text_sheet:
        moveq   #S_TEXT,d1
        lea     text_kinds,a1
        lea     txt_t_placetext,a2
place_sheet:
        clr.w   drag_mode
        lea     place_path,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        bsr     fs_start
        bra     redraw_only

; ── Place Symbol's sheet ─────────────────────────────────────────────────────

; The symbols' categories: the folders in sym_folder → sym_cats, sym_ncat
sym_cats_read:
        movem.l d0-d2/a0-a2,-(sp)
        clr.w   sym_ncat
        lea     sym_cats,a2
        moveq   #0,d2
.entry: cmp.w   #SYM_CATS,sym_ncat
        bhs.s   .done
        move.l  #sym_folder,HOST+HOST_ARG0
        move.l  d2,HOST+HOST_ARG1
        move.l  #sym_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble.s   .done
        addq.l  #1,d2
        tst.l   sym_ent                         ; (folders first: a file, and they are over)
        bpl.s   .done
        lea     sym_ent+8,a0
        move.l  a2,a1
        moveq   #SYM_CN-2,d1
.cp:    move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'/',d0
        beq.s   .end
        move.b  d0,(a1)+
        dbf     d1,.cp
.end:   clr.b   (a1)
        lea     SYM_CN(a2),a2
        addq.w  #1,sym_ncat
        bra.s   .entry
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; sym_path: the folder of category sym_cat, its / after → A1 at its end
sym_dir:
        movem.l d0/a0,-(sp)
        lea     sym_folder,a0
        lea     sym_path,a1
.fo:     move.b  (a0)+,(a1)+
        bne.s   .fo
        subq.l  #1,a1
        move.w  sym_cat,d0
        mulu.w  #SYM_CN,d0
        lea     sym_cats,a0
        add.l   d0,a0
.ca:     move.b  (a0)+,(a1)+
        bne.s   .ca
        move.b  #'/',-1(a1)
        clr.b   (a1)
        movem.l (sp)+,d0/a0
        rts

; The symbols of category sym_cat (its .cvg files) read and drawn small: sym_names, sym_n, at sym_bm
; (SYM_T × SYM_T each, as large as fits), their sizes sym_tw, sym_th
sym_read:
        movem.l d0-d7/a0-a3,-(sp)
        clr.w   sym_n
        bsr     sym_dir
        moveq   #0,d7
        lea     sym_names,a3
.entry: cmp.w   #SYM_MAXN,sym_n
        bhs     .done
        move.l  #sym_path,HOST+HOST_ARG0
        move.l  d7,HOST+HOST_ARG1
        move.l  #sym_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d7
        tst.l   sym_ent
        bmi.s   .entry                          ; (a folder)
        lea     sym_ent+8,a0
        move.l  a3,a1
        moveq   #SYM_NAMEL-2,d1
.cp:    move.b  (a0)+,d0
        move.b  d0,(a1)+
        beq.s   .copied
        dbf     d1,.cp
        clr.b   (a1)
.copied:
        move.l  a3,a0
        bsr     sym_file_of                     ; its path, A0
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .entry
        move.l  d0,d6                           ; its bytes
        movem.l d7,-(sp)
        move.l  d6,d7
        move.l  fbuf,a0
        bsr     is_cvg
        movem.l (sp)+,d7
        bne     .entry
        moveq   #0,d4
        move.w  18(a0),d4                       ; its own width and height
        beq     .entry
        moveq   #0,d5
        move.w  20(a0),d5
        beq     .entry
        moveq   #SYM_T,d2                       ; as wide as a cell …
        moveq   #SYM_T,d3
        mulu.l  d5,d3
        divu.l  d4,d3
        cmp.l   #SYM_T,d3
        bls.s   .fit
        moveq   #SYM_T,d3                       ; … or as high
        moveq   #SYM_T,d2
        mulu.l  d4,d2
        divu.l  d5,d2
.fit:   tst.l   d2
        beq     .entry
        tst.l   d3
        beq     .entry
        move.w  sym_n,d1
        add.w   d1,d1
        lea     sym_tw,a1
        move.w  d2,(a1,d1.w)
        lea     sym_th,a1
        move.w  d3,(a1,d1.w)
        move.w  sym_n,d1
        mulu.w  #SYM_T*SYM_T,d1
        move.l  sym_bm,a1
        add.l   d1,a1
        move.l  a1,pic_bm
        move.w  d2,pic_dw
        move.w  d3,pic_dh
        move.w  #(SYM_T*SYM_T/4)-1,d1           ; cleared: see-through
.clear: clr.l   (a1)+
        dbf     d1,.clear
        lea     ramp,a0                         ; in black's greys
        lea     pic_ramp,a1
        moveq   #16,d1
.ramp:  move.b  (a0)+,(a1)+
        dbf     d1,.ramp
        move.l  fbuf,a0
        move.l  d6,d0
        bsr     render_cvg
        lea     SYM_NAMEL(a3),a3
        addq.w  #1,sym_n
        bra     .entry
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The symbol named A0 in category sym_cat: its path → A0 (sym_file)
sym_file_of:
        movem.l a1-a2,-(sp)
        move.l  a0,a2
        bsr     sym_dir
        lea     sym_path,a0
        lea     sym_file,a1
.dr:     move.b  (a0)+,(a1)+
        bne.s   .dr
        subq.l  #1,a1
.nm:     move.b  (a2)+,(a1)+
        bne.s   .nm
        lea     sym_file,a0
        movem.l (sp)+,a1-a2
        rts

; Where the sheet is → D1 left, D2 top
sym_box:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #SYM_W,d1
        asr.l   #1,d1
        bpl.s   .xo
        moveq   #0,d1
.xo:     moveq   #0,d2
        move.w  win_h,d2
        sub.l   #SYM_H,d2
        asr.l   #1,d2
        bpl.s   .yo
        moveq   #0,d2
.yo:     rts

; Its buttons: D6 0 Other File…, 1 Cancel → D1, D2, D3, D4 (from the box at D1, D2)
sym_button:
        add.l   #SYM_W-(2*(SYM_BW+8))-4,d1
        moveq   #0,d0
        move.w  d6,d0
        mulu.w  #SYM_BW+8,d0
        add.l   d0,d1
        add.l   #SYM_H-ABTN_H-12,d2
        moveq   #SYM_BW,d3
        moveq   #ABTN_H,d4
        rts

draw_sym:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     all_clip
        bsr     sym_box
        move.l  d1,a0                           ; (its left)
        movem.l d1-d2,-(sp)
        move.l  #SYM_W,d3
        move.l  #SYM_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp),d1-d2
        lea     txt_t_placesym,a0
        add.l   #SYM_LX,d1
        add.l   #14,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        movem.l (sp),d1-d2                      ; a line between the list and the symbols
        add.l   #SYM_GX-8,d1
        add.l   #SYM_TOP-4,d2
        moveq   #1,d3
        move.l  #SYM_ROWS*SYM_CH,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d6                           ; the categories
.cat:   cmp.w   sym_ncat,d6
        bhs.s   .cats
        movem.l (sp),d1-d2
        add.l   #SYM_LX,d1
        add.l   #SYM_TOP,d2
        move.l  d6,d0
        mulu.w  #SYM_RH,d0
        add.l   d0,d2
        moveq   #C_TEXT,d7
        cmp.w   sym_cat,d6
        bne.s   .name
        movem.l d1-d2,-(sp)
        subq.l  #4,d2
        move.l  #SYM_LW,d3
        moveq   #SYM_RH,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d2
        moveq   #C_WHITE,d7
.name:  addq.l  #6,d1
        move.l  d6,d0
        mulu.w  #SYM_CN,d0
        lea     sym_cats,a0
        add.l   d0,a0
        move.l  d7,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d6
        bra.s   .cat
.cats:  moveq   #0,d6                           ; the symbols
.sym:   cmp.w   sym_n,d6
        bhs     .syms
        movem.l (sp),d1-d2
        bsr     sym_cell                        ; its cell → D1, D2
        movem.l d1-d2,-(sp)
        move.l  d6,d0
        add.w   d0,d0
        lea     sym_tw,a0
        moveq   #0,d3
        move.w  (a0,d0.w),d3
        lea     sym_th,a0
        moveq   #0,d4
        move.w  (a0,d0.w),d4
        moveq   #SYM_CW,d0                      ; in its middle
        sub.l   d3,d0
        asr.l   #1,d0
        add.l   d0,d1
        moveq   #SYM_T,d0
        sub.l   d4,d0
        asr.l   #1,d0
        add.l   d0,d2
        addq.l  #2,d2
        move.l  d6,d0
        mulu.w  #SYM_T*SYM_T,d0
        move.l  sym_bm,a0
        add.l   d0,a0
        rom     ROM_GFXPICTURE
        movem.l (sp)+,d1-d2                     ; its name under it, as much as fits
        movem.l d1-d2,-(sp)
        move.l  d1,d3
        add.l   #SYM_CW-2,d3
        move.l  d2,d4
        add.l   #SYM_CH,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d1-d2
        addq.l  #4,d1
        add.l   #SYM_T+6,d2
        move.l  d6,d0
        mulu.w  #SYM_NAMEL,d0
        lea     sym_names,a0
        add.l   d0,a0
        bsr     sym_label
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     all_clip
        addq.w  #1,d6
        bra     .sym
.syms:  tst.w   sym_n
        bne.s   .buttons
        movem.l (sp),d1-d2
        add.l   #SYM_GX,d1
        add.l   #SYM_TOP,d2
        lea     txt_nosyms,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.buttons:
        moveq   #0,d6
.button:
        movem.l (sp),d1-d2
        bsr     sym_button
        lea     txt_otherfile,a0
        moveq   #0,d5
        tst.w   d6
        beq.s   .label
        lea     txt_cancel,a0
.label: rom     ROM_GUIBUTTON
        addq.w  #1,d6
        cmp.w   #2,d6
        blo.s   .button
        addq.l  #8,sp
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Symbol D6's cell (from the box at D1, D2) → D1, D2
sym_cell:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  d6,d0
        divu.w  #SYM_COLS,d0                    ; its row, and (high) its column
        add.l   #SYM_TOP,d2
        movem.l d0,-(sp)
        mulu.w  #SYM_CH,d0
        add.l   d0,d2
        movem.l (sp)+,d0
        swap    d0
        mulu.w  #SYM_CW,d0
        add.l   d0,d1
        add.l   #SYM_GX,d1
        move.l  (sp)+,d0
        rts

; A symbol's name A0 as shown: without its .cvg → A0 (sym_lab)
sym_label:
        movem.l d0/a1,-(sp)
        lea     sym_lab,a1
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        subq.l  #1,a1
        lea     sym_lab,a0
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #4,d0
        blo.s   .done
        cmp.b   #'.',-4(a1)
        bne.s   .done
        clr.b   -4(a1)
.done:  movem.l (sp)+,d0/a1
        rts

; A press on the sheet (D1, D2): a category, a symbol (placed), a button; outside it, closed
sym_press:
        move.l  d1,d6
        move.l  d2,d7
        ext.l   d6
        ext.l   d7
        bsr     sym_box
        sub.l   d1,d6                           ; in the box
        sub.l   d2,d7
        bmi     .shut
        tst.l   d6
        bmi     .shut
        cmp.l   #SYM_W,d6
        bge     .shut
        cmp.l   #SYM_H,d7
        bge     .shut
        movem.l d1-d2,-(sp)                     ; a button?
        moveq   #0,d5
.btn:   movem.l (sp),d1-d2
        move.l  d6,-(sp)
        move.l  d5,d6
        bsr     sym_button
        move.l  (sp)+,d6
        sub.l   (sp),d1                         ; (as in the box)
        sub.l   4(sp),d2
        cmp.l   d1,d6
        blt.s   .nob
        add.l   d3,d1
        cmp.l   d1,d6
        bge.s   .nob
        cmp.l   d2,d7
        blt.s   .nob
        add.l   d4,d2
        cmp.l   d2,d7
        bge.s   .nob
        addq.l  #8,sp
        tst.w   d5
        beq     sym_files
        bra     .shut
.nob:   addq.w  #1,d5
        cmp.w   #2,d5
        blo.s   .btn
        addq.l  #8,sp
        move.l  d7,d0                           ; a category?
        sub.l   #SYM_TOP-4,d0
        bmi     none2
        cmp.l   #SYM_LX,d6
        blt.s   .grid
        cmp.l   #SYM_LX+SYM_LW,d6
        bge.s   .grid
        divu.w  #SYM_RH,d0
        cmp.w   sym_ncat,d0
        bhs     none2
        cmp.w   sym_cat,d0
        beq     none2
        move.w  d0,sym_cat
        bsr     sym_read
        bra     redraw_only
.grid:  move.l  d6,d1                           ; a symbol?
        sub.l   #SYM_GX,d1
        bmi     none2
        cmp.l   #SYM_COLS*SYM_CW,d1
        bge     none2
        move.l  d7,d0
        sub.l   #SYM_TOP,d0
        bmi     none2
        cmp.l   #SYM_ROWS*SYM_CH,d0
        bge     none2
        divu.w  #SYM_CH,d0
        mulu.w  #SYM_COLS,d0
        divu.w  #SYM_CW,d1
        add.w   d1,d0
        cmp.w   sym_n,d0
        bhs     none2
        mulu.w  #SYM_NAMEL,d0
        lea     sym_names,a0
        add.l   d0,a0
        bsr     sym_file_of
        clr.w   sym_on
        moveq   #S_PIC,d1
        bra     place_file
.shut:  clr.w   sym_on
        bra     redraw_only

none2:  moveq   #0,d0                           ; (none: a nearer one, the first too far for a branch here)
        rts

; A key with the sheet open: Esc closes it, Up and Down choose a category
sym_key:
        cmp.w   #KEY_ESC,d2
        bne.s   .up
        clr.w   sym_on
        bra     redraw_only
.up:    move.w  sym_cat,d0
        cmp.w   #KEY_UP,d2
        bne.s   .down
        tst.w   d0
        beq.s   .none
        subq.w  #1,d0
        bra.s   .cat
.down:  cmp.w   #KEY_DOWN,d2
        bne.s   .none
        addq.w  #1,d0
        cmp.w   sym_ncat,d0
        bhs.s   .none
.cat:   move.w  d0,sym_cat
        bsr     sym_read
        bra     redraw_only
.none:  moveq   #0,d0                           ; (none: too far for a branch)
        rts

; The sheet's file chosen (A0, D1 what for)
fs_chosen:
        cmp.w   #S_FONT,d1                      ; a Calamus font, added
        bne.s   .nofont
        jmp     add_font
.nofont:
        cmp.w   #S_PIC,d1                       ; to be placed
        beq.s   .place
        cmp.w   #S_TEXT,d1
        bne.s   .open
.place: movem.l d1/a0,-(sp)
        lea     place_path,a1
        bsr     copy
        movem.l (sp)+,d1/a0
        bra     place_file
.open:  cmp.w   #S_OPEN,d1
        bne.s   .save
        tst.w   modified                        ; here if this page is empty and has no file
        bne.s   .other
        tst.b   keep
        bne.s   .other
        tst.w   nz
        bne.s   .other
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq     redraw
        clr.b   keep
        jsr     empty                           ; (far)
        bsr     beep
        move.l  #txt_notread,msg
        bra     redraw
.other: moveq   #APP_OPEN|APP_REDRAW,d0         ; else NovaOS opens it in a window of its own
        rts
.save:  lea     new_path,a1
        bsr     copy
        bra     save_to

; The page saved as new_path, its file from now on (or the one it had, if it cannot be)
save_to:
        lea     keep,a0
        lea     old_path,a1
        bsr     copy
        lea     new_path,a0
        lea     keep,a1
        bsr     copy
        bsr     save_doc
        beq.s   .saved
        lea     old_path,a0
        lea     keep,a1
        bsr     copy
        bsr     make_title
        bra     redraw_only
.saved: tst.w   closing
        bne.s   .close
        bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.close: clr.w   closing
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts

; The file A0 placed (D1 S_PIC or S_TEXT, what it was chosen as): a Calamus picture in the picture
; frame chosen or a new one; anything else (chosen as a text) in the text frame chosen or a new one
place_file:
        move.w  d1,d4
        move.l  a0,a3                           ; (its path)
        move.l  fbuf,a1                         ; read first
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .unread
        move.l  d0,d7                           ; its bytes
        move.l  fbuf,a0
        jsr     ol_cvg                          ; (Outline Art's drawing: made one of Calamus's)
        bsr     is_cvg
        beq     .pic
        cmp.l   #32,d7
        blo.s   .nopx
        cmp.l   #$89504E47,(a0)                 ; \x89 P N G
        beq     place_pixels
        cmp.l   #"N68I",(a0)
        beq     place_pixels
.nopx:  cmp.w   #S_PIC,d4
        bne.s   .text
        move.l  a3,HOST+HOST_ARG0               ; one of the Atari ST's or the Amiga's pictures: a PNG
        move.l  fbuf,HOST+HOST_ARG1             ; of it (HOST_PICREAD)
        move.l  #FILE_MAX-1,HOST+HOST_ARG2
        clr.l   HOST+HOST_ARG3
        move.l  #HOST_PICREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi     .notpic
        cmp.l   #FILE_MAX-1,d0                  ; (all of it there?)
        bhi     .big
        move.l  d0,d7
        move.l  fbuf,a0
        cmp.l   #32,d7
        blo     .notpic
        cmp.l   #$89504E47,(a0)
        beq     place_pixels
        bra     .notpic
.text:
        moveq   #K_TEXT,d6                      ; a text
        bsr     target_frame
        bmi     beep_none
        move.l  d0,d5
        bsr     frame_at
        bsr     sty_clear
        bsr     text_of
        move.l  a0,a1
        move.l  #TEXT_MAX-1,d1
        move.l  fbuf,a0
        move.l  d7,d0
        bsr     is_n68w
        beq.s   .write
        jsr     is_1wp                          ; a 1st Word document: its text, its letters' styles
        bne.s   .calam
        jsr     wp_text
        move.w  d0,FR_LEN(a2)
        bra.s   .texted
.calam: bsr     is_cdk
        bne.s   .plain
        bsr     cdk_text
        move.w  d0,FR_LEN(a2)
        bne.s   .texted
        move.l  #txt_nocdk,msg
        bsr     beep
        bra.s   .texted
.plain: bsr     txt_text
        move.w  d0,FR_LEN(a2)
        bra.s   .texted
.write: bsr     write_text                      ; Write's: its text, its letters' bold and italic
        move.w  d0,FR_LEN(a2)
.texted:
        move.w  d5,sel
        move.w  #-1,editing
        clr.w   cur
        bra     changed
.pic:   cmp.l   #PIC_MAX,d7
        bhi.s   .large
        moveq   #K_PICTURE,d6
        bsr     target_frame
        bmi     beep_none
        bsr     frame_at
        bsr     pic_of
        move.l  a0,a1
        move.l  fbuf,a0
        move.l  d7,d1
        subq.l  #1,d1
.cp:    move.b  (a0)+,(a1)+
        dbf     d1,.cp
        move.l  d7,FR_PLEN(a2)
        bsr     drop_pic
        move.w  #-1,editing
        bra     changed
.large: move.l  #txt_large,msg
        bra     beep_none
.big:   move.l  #txt_toobig,msg
        bra     beep_none
.notpic:
        move.l  #txt_notpic,msg
        bra     beep_none
.unread:
        move.l  #txt_notread,msg
        bra     beep_none

; The picture of pixels in fbuf (D7 bytes: a PNG or an .n68i) placed: read as NovaOS's colours, one of
; px_tab's, in the picture frame chosen, or a new one as large as it is
place_pixels:
        bsr     read_pixels                     ; → D0 which (msg says why not)
        bmi     beep_none
        move.l  d0,d5
        moveq   #1,d3                           ; D3 = 1: a new frame
        tst.w   sel
        bmi.s   .pframe
        moveq   #0,d0
        move.w  sel,d0
        bsr     frame_at
        cmp.b   #K_PICTURE,FR_KIND(a2)
        bne.s   .pframe
        moveq   #0,d3
.pframe:
        moveq   #K_PICTURE,d6
        bsr     target_frame
        bmi.s   .pnone
        bsr     frame_at
        bsr     pic_of
        move.l  #"PIXS",(a0)
        clr.l   4(a0)
        clr.l   8(a0)
        clr.l   12(a0)
        clr.l   16(a0)
        clr.l   20(a0)
        move.w  d5,PD_ID(a0)
        lsl.l   #3,d5
        lea     px_tab,a1
        add.l   d5,a1
        move.w  PXT_W(a1),PD_W(a0)
        move.w  PXT_H(a1),PD_H(a0)
        move.l  #PD_SIZE,FR_PLEN(a2)
        tst.w   d3
        beq.s   .psized
        bsr     own_size
.psized:
        bsr     drop_pic
        move.w  #-1,editing
        bra     changed
.pnone: move.l  d5,d0                           ; (no frame for it: let go)
        bsr     px_free
        bra     beep_none

; The copied frame A3's picture of pixels as the scrap's, "FOLI" and a number before its pixels: by
; that number the frame copied is known to be the later (scrap_read) → Z set if it was written
SCRAP_HEAD      equ     40

scrap_put:
        movem.l d0-d5/a0-a2,-(sp)
        moveq   #0,d0
        move.w  FR_SIZE+PD_ID(a3),d0
        lsl.l   #3,d0
        lea     px_tab,a2
        add.l   d0,a2
        tst.l   PXT_PTR(a2)
        beq     .no
        rom     ROM_WAITVBL                     ; (the frames since the start: never the same twice)
        move.l  d0,scrap_no
        lea     scrap_head,a1
        move.l  #"N68I",(a1)+
        move.w  #1,(a1)+
        move.w  #IMGF_INDEXED,(a1)+
        move.w  PXT_W(a2),(a1)+
        move.w  PXT_H(a2),(a1)+
        move.w  #1,(a1)+
        clr.l   (a1)+                           ; (no planes, no palette: NovaOS's colours)
        clr.w   (a1)+
        move.l  #SCRAP_HEAD,(a1)+
        move.w  PXT_W(a2),d5
        mulu.w  PXT_H(a2),d5                    ; D5 its pixels
        move.l  d5,(a1)+
        move.l  d5,(a1)+
        move.l  #"FOLI",(a1)+
        move.l  d0,(a1)+
        lea     txt_scrap,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .no
        move.l  d0,d3
        move.l  d3,d1
        lea     scrap_head,a0
        moveq   #SCRAP_HEAD,d2
        rom     ROM_WRITE
        move.l  d3,d1
        move.l  PXT_PTR(a2),a0
        move.l  d5,d2
        rom     ROM_WRITE
        move.l  d0,d4
        move.l  d3,d1
        rom     ROM_CLOSE
        cmp.l   d4,d5
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts

; The scrap's picture (/system/scrap.n68i: a chart copied in Calc, a brush or a picture in Paint) read
; into fbuf → Z set if there is one, and it is not the one the frame copied here left (it is pasted as
; it is); D7 its bytes
scrap_read:
        movem.l d0-d1/a0-a1,-(sp)
        lea     txt_scrap,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        cmp.l   #32,d0
        blt.s   .no
        move.l  d0,d7
        move.l  fbuf,a0
        cmp.l   #"N68I",(a0)
        bne.s   .done
        cmp.l   #SCRAP_HEAD,IMG_DATA(a0)
        bne.s   .theirs
        cmp.l   #"FOLI",IMG_PALETTE(a0)
        bne.s   .theirs
        move.l  IMG_PALETTE+4(a0),d0
        cmp.l   scrap_no,d0
        bne.s   .theirs
        tst.l   clip_len
        bne.s   .no
.theirs:
        cmp.l   d0,d0                           ; (Z set)
        bra.s   .done
.no:    moveq   #1,d0                           ; (Z clear)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The scrap's picture taken away, if there is one (a frame copied here is what Paste gives next)
scrap_empty:
        movem.l d0-d1/a0-a1,-(sp)
        lea     txt_scrap,a0
        lea     px_head,a1
        moveq   #4,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .done
        lea     txt_scrap,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A Write document at A0 (D7 bytes) → its text at A1 (a frame's), its letters' bold and italic as
; their styles → D0 its length
write_text:
        movem.l d1-d5/a0-a3,-(sp)
        move.l  8(a0),d2                        ; D2 its text's bytes
        move.l  d7,d1
        sub.l   #12,d1
        cmp.l   d1,d2
        bls.s   .len
        move.l  d1,d2
.len:   moveq   #0,d5                           ; D5 = 1: a style for each is after them
        move.l  d2,d1
        add.l   d1,d1
        add.l   #12,d1
        cmp.l   d7,d1
        bhi.s   .none
        moveq   #1,d5
.none:  lea     12(a0),a0                       ; A0 its text, A2 its styles
        lea     (a0,d2.l),a2
        move.l  a1,a3
        add.l   #STY,a3                         ; A3 the styles here
        moveq   #0,d3                           ; D3 how many are put
.byte:  tst.l   d2
        beq.s   .done
        cmp.l   #TEXT_MAX-8,d3                  ; (no room for more: up to a letter's start)
        blo.s   .room
        move.b  (a0),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .done
.room:  subq.l  #1,d2
        moveq   #0,d0
        move.b  (a0)+,d0
        moveq   #0,d4
        tst.l   d5
        beq.s   .plain
        move.b  (a2),d4
.plain: addq.l  #1,a2
        cmp.b   #9,d0                           ; (a tab: kept)
        beq.s   .put
        cmp.b   #10,d0
        beq.s   .put
        cmp.b   #32,d0
        blo.s   .byte
.put:   and.b   #7,d4                           ; (bold, italic and underlined: as LS_BOLD, LS_ITALIC, LS_UNDER)
        cmp.b   #10,d0                          ; (a line feed has none: its paragraph's format)
        bne.s   .lett
        moveq   #0,d4
.lett:  move.b  d0,(a1)+
        move.b  d4,(a3)+
        addq.l  #1,d3
        bra.s   .byte
.done:  move.l  d3,d0
        movem.l (sp)+,d1-d5/a0-a3
        rts

; Whether the bytes at A0 (D7 of them) are a Calamus picture → Z set if they are
is_cvg: cmp.l   #26,d7
        blo.s   .no
        cmp.l   #"CALA",(a0)
        bne.s   .done
        cmp.l   #"MUSC",4(a0)
        bne.s   .done
        cmp.w   #"VG",8(a0)
.done:  rts
.no:    moveq   #1,d0                           ; (Z clear)
        rts

; Whether the bytes at A0 (D0 of them) are a Write document → Z set if they are
is_n68w:
        cmp.l   #12,d0
        blo.s   .no
        cmp.l   #"N68W",(a0)
        rts
.no:    move.l  d0,-(sp)
        moveq   #1,d0
        movem.l (sp)+,d0                        ; (Z clear: from moveq)
        rts

; Whether the bytes at A0 (D0 of them) are a Calamus document → Z set if they are
is_cdk: cmp.l   #16,d0
        blo.s   .no
        cmp.l   #"DMC ",(a0)
        bne.s   .done
        cmp.l   #"CALA",4(a0)
.done:  rts
.no:    move.l  d0,-(sp)
        moveq   #1,d0
        movem.l (sp)+,d0                        ; (Z clear: from moveq)
        rts

; A text file A0 (D0 bytes) put at A1 (D1 bytes at most) as UTF-8 → D0 its bytes: line ends a line
; feed, tabs spaces, other control characters left out; not UTF-8: read as Latin-1
txt_text:
        movem.l d1-d4/a0-a3,-(sp)
        move.l  a1,-(sp)                        ; its start
        lea     -4(a1,d1.l),a3                  ; (room for a letter at its end)
        bsr     utf8_valid
        seq     d4                              ; D4 = $FF: UTF-8
        lea     (a0,d0.l),a2                    ; the file's end
.byte:  cmp.l   a2,a0
        bhs.s   .done
        cmp.l   a3,a1
        bhs.s   .done
        moveq   #0,d0
        move.b  (a0)+,d0
        cmp.b   #13,d0                          ; CR, CR LF: a line feed
        bne.s   .tab
        moveq   #10,d0
        cmp.l   a2,a0
        bhs.s   .put
        cmp.b   #10,(a0)
        bne.s   .put
        addq.l  #1,a0
        bra.s   .put
.tab:   cmp.b   #9,d0                           ; (a tab: kept)
        beq.s   .put
        cmp.b   #10,d0
        beq.s   .put
        cmp.b   #32,d0
        blo.s   .byte
        cmp.b   #$80,d0
        blo.s   .put
        tst.b   d4
        bne.s   .put                            ; (UTF-8: as it is)
        bsr     put_utf8                        ; Latin-1: its letter
        bra.s   .byte
.put:   move.b  d0,(a1)+
        bra.s   .byte
.done:  move.l  a1,d0
        sub.l   (sp)+,d0
        movem.l (sp)+,d1-d4/a0-a3
        rts

; Whether the bytes A0 (D0 of them) are UTF-8 → Z set if they are
utf8_valid:
        movem.l d0-d2/a0-a1,-(sp)
        lea     (a0,d0.l),a1
.byte:  cmp.l   a1,a0
        bhs.s   .yes
        move.b  (a0)+,d0
        cmp.b   #$80,d0
        blo.s   .byte
        moveq   #1,d1                           ; how many after it
        cmp.b   #$C2,d0
        blo.s   .no
        cmp.b   #$E0,d0
        blo.s   .more
        moveq   #2,d1
        cmp.b   #$F0,d0
        blo.s   .more
        moveq   #3,d1
        cmp.b   #$F5,d0
        bhs.s   .no
.more:  cmp.l   a1,a0
        bhs.s   .no
        move.b  (a0)+,d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        bne.s   .no
        subq.l  #1,d1
        bne.s   .more
        bra.s   .byte
.yes:   movem.l (sp)+,d0-d2/a0-a1
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,d0-d2/a0-a1
        move.l  d0,-(sp)
        moveq   #1,d0
        movem.l (sp)+,d0                        ; (Z clear)
        rts

; The texts of a Calamus document A0 (D0 bytes) put at A1 (D1 bytes at most) as UTF-8 → D0 its
; bytes. Its texts are runs of Atari characters that end with $19 ($1B and 7 bytes, $08 and 5
; bytes in them: their letters' looks); a line's end in a paragraph (CR) a space, a paragraph's
; (LF) a line feed; runs that do not look like words left out; a blank line between them
cdk_text:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a1,a5                           ; its start
        lea     -8(a1,d1.l),a3                  ; (room at its end)
        lea     (a0,d0.l),a4                    ; the document's end
        lea     atari,a6
.run:   cmp.l   a4,a0
        bhs     .done
        cmp.l   a3,a1
        bhs     .done
        move.l  a1,a2                           ; (taken back if it is not text)
        moveq   #0,d2                           ; its letters: all,
        moveq   #0,d3                           ; letters,
        moveq   #0,d4                           ; small letters,
        moveq   #0,d5                           ; spaces,
        moveq   #0,d6                           ; digits,
        moveq   #0,d7                           ; signs words do not have
        cmp.l   a5,a1                           ; not the first: a blank line between
        beq.s   .char
        move.b  #10,(a1)+
        move.b  #10,(a1)+
.char:  cmp.l   a4,a0
        bhs     .ended
        cmp.l   a3,a1
        bhs     .ended
        moveq   #0,d0
        move.b  (a0),d0
        cmp.b   #$1B,d0                         ; its looks: passed over
        bne.s   .bs
        addq.l  #8,a0
        bra.s   .char
.bs:    cmp.b   #$08,d0
        bne.s   .cr
        addq.l  #6,a0
        bra.s   .char
.cr:    cmp.b   #13,d0
        bne.s   .lf
        moveq   #32,d0
        addq.l  #1,d5
        bra     .put
.lf:    cmp.b   #10,d0
        beq     .put
        cmp.b   #32,d0
        blo     .ended
        cmp.b   #127,d0
        beq     .ended
        blo.s   .ascii
        sub.w   #128,d0                         ; Atari's letters
        move.w  (a6,d0.w*2),d0
        beq     .ended
        addq.l  #1,d3
        addq.l  #1,d4
        bra     .put
.ascii: cmp.b   #' ',d0
        bne.s   .digit
        addq.l  #1,d5
        bra.s   .put
.digit: cmp.b   #'0',d0
        blo.s   .sign
        cmp.b   #'9',d0
        bhi.s   .upper
        addq.l  #1,d6
        bra.s   .put
.upper: cmp.b   #'A',d0
        blo.s   .sign
        cmp.b   #'Z',d0
        bhi.s   .lower
        addq.l  #1,d3
        bra.s   .put
.lower: cmp.b   #'a',d0
        blo.s   .sign
        cmp.b   #'z',d0
        bhi.s   .sign
        addq.l  #1,d3
        addq.l  #1,d4
        bra.s   .put
.sign:  move.l  a6,-(sp)                        ; a sign words do not have?
        lea     bad_bits,a6
        move.l  d0,d1
        lsr.l   #3,d1
        btst    d0,(a6,d1.l)
        move.l  (sp)+,a6
        beq.s   .put
        addq.l  #1,d7
.put:   addq.l  #1,d2
        addq.l  #1,a0
        bsr     put_utf8
        bra     .char
.ended: cmp.l   a4,a0                           ; the run's end: kept if it ends with $19 and
        bhs.s   .drop                           ; looks like words
        move.b  (a0)+,d0
        cmp.b   #$19,d0
        bne.s   .drop
        cmp.l   #4,d2
        blo.s   .drop
        cmp.l   #3,d3
        blo.s   .drop
        move.l  d7,d0                           ; signs: a twentieth at most
        mulu.l  #20,d0
        cmp.l   d2,d0
        bhi.s   .drop
        move.l  d4,d0                           ; small letters or spaces
        add.l   d5,d0
        beq.s   .drop
        move.l  d2,d0                           ; letters: half the rest at least
        sub.l   d5,d0
        sub.l   d6,d0
        move.l  d3,d1
        add.l   d1,d1
        cmp.l   d0,d1
        blo.s   .drop
        bra     .run
.drop:  move.l  a2,a1
        bra     .run
.done:  move.l  a1,d0
        sub.l   a5,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; The page read from keep → D0 = 0 (Z set), 1 if it is not a page
load_doc:
        movem.l d1/a0-a1,-(sp)
        clr.l   u_top                           ; (another page: nothing to go back to)
        move.l  #UNDO_MAX,r_bot
        lea     keep,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX,d1
        rom     ROM_LOAD
        movem.l (sp)+,d1/a0-a1
        tst.l   d0
        bpl.s   .page
        jsr     empty
        moveq   #1,d0
        rts
.page:  move.l  a0,-(sp)
        bsr.s   .read
        move.l  (sp)+,a0
        tst.l   d0
        rts
.read:  cmp.l   #16,d0
        blo.s   .own
        move.l  fbuf,a0
        cmp.l   #"DMC ",(a0)                    ; a Calamus document ("DMC CALAMUS "): the host reads it
        bne.s   .own                            ; as a page (HOST_DOCREAD), a new one without a file
        cmp.l   #"CALA",4(a0)
        bne.s   .own
        move.l  #keep,HOST+HOST_ARG0
        move.l  a0,HOST+HOST_ARG1
        move.l  #FILE_MAX,HOST+HOST_ARG2
        move.l  #HOST_DOCREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .none
        cmp.l   #FILE_MAX,d0
        bhi.s   .none
        bsr     parse_doc
        bne.s   .done
        clr.b   keep
        move.w  #1,modified
        move.l  #txt_calamus,msg
        moveq   #0,d0
        rts
.none:  jsr     empty
        moveq   #1,d0
        rts
.own:   bsr     parse_doc
        bne.s   .done
        bsr     load_pixels                     ; (its pictures of pixels, after its frames)
        moveq   #0,d0
.done:  rts

; The page in fbuf (D0 its bytes) read → D0 = 0 (Z set), 1 if it is not a page
parse_doc:
        movem.l d1-d7/a0-a4,-(sp)
        cmp.l   #12,d0
        blo     .fail
        move.l  fbuf,a3
        lea     (a3,d0.l),a4                    ; its end
        cmp.l   #"FOLI",(a3)+
        bne     .fail
        cmp.w   #$4F31,(a3)+                    ; ("O1")
        bne     .fail
        move.w  (a3)+,d5                        ; its version
        moveq   #0,d7
        move.w  (a3)+,d7                        ; its frames
        cmp.w   #MAX_FRAMES,d7
        bhi     .fail
        jsr     empty
        cmp.w   #2,d5                           ; (the first had one page, no guides)
        blo     .frames
        move.w  (a3)+,d0                        ; its pages
        beq     .fail
        cmp.w   #MAX_PAGES,d0
        bhi     .fail
        move.w  d0,npages
        move.w  (a3)+,d0                        ; its guides
        cmp.w   #MAX_GUIDES,d0
        bhi     .fail
        move.w  d0,nguides
        lea     guides,a0
        bra.s   .gn
.gl:    move.w  (a3)+,(a0)+
.gn:    dbf     d0,.gl
        cmp.l   a4,a3
        bhi     .fail
        cmp.w   #4,d5                           ; (from version 4: its paper, and its fonts' names)
        blo.s   .frames
        lea     HEAD4(a3),a0
        cmp.l   a4,a0
        bhi     .fail
        move.b  (a3)+,paper
        moveq   #1,d0
        and.b   (a3)+,d0
        move.b  d0,landscape
        move.b  (a3)+,d0
        cmp.b   #2,d0
        bls.s   .dpi
        moveq   #2,d0
.dpi:   move.b  d0,dpi
        addq.l  #1,a3
        jsr     set_page
        lea     fam_names,a0                    ; its own fonts' names (each ended)
        move.w  #FAMS_LEN-1,d0
.fams:  move.b  (a3)+,(a0)+
        dbf     d0,.fams
        lea     fam_names+FAM_NAME-1,a0
        moveq   #NFAM-3,d0
.ended: clr.b   (a0)
        lea     FAM_NAME(a0),a0
        dbf     d0,.ended
.frames:
        moveq   #0,d6
.frame: cmp.w   d7,d6
        bhs     .read
        moveq   #FR_SIZE/2,d2                   ; its record (before version 8: without its curve's points;
        add.l   d2,d2                           ; before version 7: without its paragraphs' formats; before
        cmp.w   #8,d5                           ; version 6: without its shape; before version 5: without
        bhs.s   .whole                          ; its letters' own sizes and fonts; before version 3: the
        move.l  #FR_SIZE7,d2                    ; first 32 bytes of it)
        cmp.w   #7,d5
        bhs.s   .whole
        moveq   #FR_SIZE6,d2
        cmp.w   #6,d5
        bhs.s   .whole
        moveq   #FR_SIZE5,d2
        cmp.w   #5,d5
        bhs.s   .whole
        moveq   #FR_SIZE4,d2
        cmp.w   #3,d5
        bhs.s   .whole
        moveq   #FR_SIZE2,d2
.whole: lea     (a3,d2.l),a0
        cmp.l   a4,a0
        bhi     .fail
        move.l  d6,d0
        jsr     frame_at
        move.l  a2,a1
        moveq   #(FR_SIZE/4)-1,d1
.zero:  clr.l   (a1)+
        dbf     d1,.zero
        move.l  a2,a1
        lsr.w   #2,d2
        subq.w  #1,d2
.rec:   move.l  (a3)+,(a1)+
        dbf     d2,.rec
        cmp.b   #MAX_TABS,FR_TABN(a2)
        bls.s   .tabs
        move.b  #MAX_TABS,FR_TABN(a2)
.tabs:  cmp.w   #3600,FR_ANGLE(a2)
        blo.s   .angle
        clr.w   FR_ANGLE(a2)
.angle: move.b  FR_KIND(a2),d0
        beq     .fail
        cmp.b   #K_LINE,d0
        bhi     .fail
        cmp.b   #K_BOX,d0                       ; (a rectangle or a line: no text, no picture)
        blo.s   .kind
        tst.w   FR_LEN(a2)
        bne     .fail
        tst.l   FR_PLEN(a2)
        bne     .fail
.kind:  cmp.w   #TEXT_MAX,FR_LEN(a2)
        bhs     .fail
        cmp.l   #PIC_MAX,FR_PLEN(a2)
        bhi     .fail
        cmp.b   #NFAM,FR_FONT(a2)
        blo.s   .fontok
        clr.b   FR_FONT(a2)
.fontok:
        and.b   #1,FR_BOLD(a2)
        and.b   #1,FR_ITALIC(a2)
        and.b   #3,FR_ALIGN(a2)
        cmp.w   #PT_MIN,FR_PT(a2)
        bhs.s   .ptlow
        move.w  #PT_MIN,FR_PT(a2)
.ptlow: cmp.w   #PT_MAX,FR_PT(a2)
        bls.s   .pthigh
        move.w  #PT_MAX,FR_PT(a2)
.pthigh:
        jsr     path_valid
        jsr     looks_valid
        jsr     pars_valid
        move.l  d6,d0
        jsr     text_of
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        bsr     take_bytes
        bne     .fail
        move.l  d6,d0
        jsr     sty_clear                       ; its letters' styles, if it has them
        cmp.b   #1,FR_STYLED(a2)
        bne.s   .plain
        jsr     sty_of
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        bsr     take_bytes
        bne     .fail
        jsr     par_old                         ; (a line feed's style named no format before version 7)
.plain: clr.b   FR_STYLED(a2)
        move.l  d6,d0
        jsr     pic_of
        move.l  FR_PLEN(a2),d1
        bsr     take_bytes
        bne     .fail
        lea     zorder,a0
        move.b  d6,(a0,d6.w)
        addq.w  #1,d6
        bra     .frame
.read:  move.w  d7,nz
        jsr     pick_none                       ; (its frames are others now: none chosen with the one)
        move.w  #-2,pick_sel
        move.l  a3,d0                           ; (where its frames end: pictures of pixels after)
        sub.l   fbuf,d0
        move.l  d0,doc_end
        bsr     tidy
        jsr     load_fams                       ; (its own fonts read)
        clr.w   modified
        moveq   #0,d0
        bra.s   .done
.fail:  jsr     empty
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; The frames read made sound: on a page there is, 1–4 columns, a text going on only from a text
; frame to a text frame, one to each, never back round to itself
tidy:   movem.l d0-d3/a0/a2-a3,-(sp)
        lea     part,a0                         ; (part: the frames a text goes on in)
        moveq   #MAX_FRAMES-1,d0
.clr:   clr.b   (a0)+
        dbf     d0,.clr
        lea     part,a0
        moveq   #0,d0
.each:  cmp.w   nz,d0
        bhs     .rings
        jsr     frame_at                        ; (far)
        move.l  a2,a3                           ; A3 it
        move.b  FR_PAGE(a3),d1
        cmp.b   #EVERY_R,d1
        bhs.s   .cols
        cmp.b   npages+1,d1
        blo.s   .cols
        move.b  npages+1,d1
        subq.b  #1,d1
        move.b  d1,FR_PAGE(a3)
.cols:  move.b  FR_COLS(a3),d1
        bne.s   .some
        moveq   #1,d1
.some:  cmp.b   #MAX_COLS,d1
        bls.s   .cset
        moveq   #MAX_COLS,d1
.cset:  move.b  d1,FR_COLS(a3)
        cmp.b   #NCOLOURS,FR_FILL(a3)           ; its colours, its lines
        bls.s   .fill
        clr.b   FR_FILL(a3)
.fill:  cmp.b   #NCOLOURS,FR_INK(a3)
        blo.s   .ink
        clr.b   FR_INK(a3)
.ink:   cmp.b   #LW_MAX,FR_LW(a3)
        bls.s   .lw
        move.b  #LW_MAX,FR_LW(a3)
.lw:    and.b   #1,FR_FLIP(a3)
        and.b   #1,FR_WRAP(a3)
        cmp.b   #2,FR_SHAPE(a3)                 ; its shape, its dashes, its lock
        bls.s   .shp
        clr.b   FR_SHAPE(a3)
.shp:   cmp.b   #2,FR_DASH(a3)
        bls.s   .dsh
        clr.b   FR_DASH(a3)
.dsh:   and.b   #1,FR_LOCK(a3)
        moveq   #0,d1
        move.b  FR_NEXT(a3),d1
        beq.s   .next
        cmp.b   #K_TEXT,FR_KIND(a3)
        bne.s   .cut
        cmp.w   nz,d1
        bhi.s   .cut
        subq.w  #1,d1                           ; D1 the next
        cmp.w   d0,d1
        beq.s   .cut
        tst.b   (a0,d1.w)
        bne.s   .cut
        move.l  d0,d2
        move.l  d1,d0
        jsr     frame_at
        move.l  d2,d0
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .cut
        move.b  #1,(a0,d1.w)
        bra.s   .next
.cut:   clr.b   FR_NEXT(a3)
.next:  addq.w  #1,d0
        bra     .each
.rings: moveq   #0,d0                           ; none back round to itself
.ring:  cmp.w   nz,d0
        bhs.s   .done
        move.l  d0,d1
        move.w  nz,d3
.walk:  move.l  d0,d2
        move.l  d1,d0
        jsr     frame_at                        ; (far)
        move.l  d2,d0
        moveq   #0,d1
        move.b  FR_NEXT(a2),d1
        beq.s   .rnext
        subq.w  #1,d1
        cmp.w   d0,d1
        beq.s   .rcut
        dbf     d3,.walk
.rcut:  jsr     frame_at                        ; (far)
        clr.b   FR_NEXT(a2)
.rnext: addq.w  #1,d0
        bra.s   .ring
.done:  movem.l (sp)+,d0-d3/a0/a2-a3
        rts

; D1 bytes from A3 (the file, its end A4) to A0; A3 after them (and a byte, if they were odd)
; → D0 = 0 (Z set), 1 if the file ends before them
take_bytes:
        move.l  a3,d0
        add.l   d1,d0
        cmp.l   a4,d0
        bhi.s   .beyond
        move.l  d1,-(sp)
        bra.s   .cp
.cpl:   move.b  (a3)+,(a0)+
.cp:    subq.l  #1,d1
        bpl.s   .cpl
        move.l  (sp)+,d1
        btst    #0,d1
        beq.s   .even
        addq.l  #1,a3
.even:  moveq   #0,d0
        rts
.beyond:
        moveq   #1,d0
        rts

; The page as a .folio at fbuf (flen bytes): "FOLIO1", its version, its frames, each with its text
; and picture, the lowest first
make_doc:
        movem.l d0-d3/a0-a2,-(sp)
        move.l  fbuf,a1
        move.l  #"FOLI",(a1)+
        move.w  #$4F31,(a1)+
        move.w  #8,(a1)+
        move.w  nz,(a1)+
        move.w  npages,(a1)+
        move.w  nguides,(a1)+
        lea     guides,a0
        move.w  nguides,d1
        bra.s   .gn
.gl:    move.w  (a0)+,(a1)+
.gn:    dbf     d1,.gl
        move.b  paper,(a1)+                     ; its paper, lying or not, how fine it is printed
        move.b  landscape,(a1)+
        move.b  dpi,(a1)+
        move.b  #NFAM-2,(a1)+                   ; and its own fonts' names
        lea     fam_names,a0
        move.w  #FAMS_LEN-1,d1
.fn:    move.b  (a0)+,(a1)+
        dbf     d1,.fn
        moveq   #0,d3
.frame: cmp.w   nz,d3
        bhs.s   .end
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d3.w),d0
        jsr     frame_at                        ; (far)
        move.l  a2,a0
        moveq   #(FR_SIZE/4)-1,d1
.rec:   move.l  (a0)+,(a1)+
        dbf     d1,.rec
        moveq   #0,d1                           ; the frame its text goes on in: by its place here
        move.b  FR_NEXT(a2),d1
        beq.s   .linked
        subq.w  #1,d1
        bsr     zpos
        addq.w  #1,d1
        move.b  d1,(FR_NEXT-FR_SIZE)(a1)
.linked:
        clr.b   (FR_STYLED-FR_SIZE)(a1)
        jsr     styled                          ; letters with a style of their own: a byte for each
        sne     d2                              ; of its text's after it
        beq.s   .text
        move.b  #1,(FR_STYLED-FR_SIZE)(a1)
.text:  jsr     text_of                         ; (far)
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        bsr     put_bytes
        tst.b   d2
        beq.s   .plain
        jsr     sty_of                          ; (far)
        bsr     put_bytes
.plain: jsr     pic_of                          ; (far)
        move.l  FR_PLEN(a2),d1
        bsr     put_bytes
        addq.w  #1,d3
        bra.s   .frame
.end:   move.l  a1,d0
        sub.l   fbuf,d0
        move.l  d0,flen
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Frame D1 → D1 its place among the frames, the lowest first
zpos:   movem.l d0/a0,-(sp)
        lea     zorder,a0
        moveq   #0,d0
.find:  cmp.b   (a0,d0.w),d1
        beq.s   .found
        addq.w  #1,d0
        cmp.w   nz,d0
        blo.s   .find
.found: move.l  d0,d1
        movem.l (sp)+,d0/a0
        rts

; D1 bytes from A0 to A1, then a 0 if they were odd
put_bytes:
        move.l  d1,-(sp)
        bra.s   .cp
.cpl:   move.b  (a0)+,(a1)+
.cp:    subq.l  #1,d1
        bpl.s   .cpl
        move.l  (sp)+,d1
        btst    #0,d1
        beq.s   .even
        clr.b   (a1)+
.even:  rts

; The page saved to keep → D0 = 0 (Z set), −1 if it could not be
save_doc:
        movem.l d1-d3/a0-a1,-(sp)
        bsr     make_doc
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        move.l  flen,d2
        rom     ROM_WRITE
        move.l  d0,-(sp)
        bsr     save_pixels                     ; its pictures of pixels after it
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   flen,d1
        bne.s   .fail
        tst.w   px_bad
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        bsr     make_title
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        tst.l   d0
        rts

; The menu's tick: On Every Page, as the frame chosen is
ticks:  jsr     more_ticks
        and.w   #$FFFF-MENU_CHECKED,mi_every
        and.w   #$FFFF-MENU_CHECKED,mi_wrap
        and.w   #$FFFF-MENU_CHECKED,mi_arch
        and.w   #$FFFF-MENU_CHECKED,mi_bowl
        and.w   #$FFFF-MENU_CHECKED,mi_curve
        tst.w   sel
        bmi.s   .done
        movem.l d0/a2,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        cmp.b   #EVERY_R,FR_PAGE(a2)
        blo.s   .no
        or.w    #MENU_CHECKED,mi_every
.no:    tst.b   FR_WRAP(a2)
        beq.s   .nw
        or.w    #MENU_CHECKED,mi_wrap
.nw:    cmp.b   #1,FR_CURVE(a2)
        bne.s   .na
        or.w    #MENU_CHECKED,mi_arch
.na:    cmp.b   #2,FR_CURVE(a2)
        bne.s   .nb
        or.w    #MENU_CHECKED,mi_bowl
.nb:    cmp.b   #3,FR_CURVE(a2)
        bne.s   .nc
        or.w    #MENU_CHECKED,mi_curve
.nc:    movem.l (sp)+,d0/a2
.done:  rts

; The Text menu's ticks: Bold and Italic as the bar shows them, Underline, Superscript and Subscript
; as the letters are (ls_ticks)
style_ticks:
        jsr     ls_ticks
        and.w   #$FFFF-MENU_CHECKED,mi_bold
        and.w   #$FFFF-MENU_CHECKED,mi_italic
        tst.b   at_bold
        beq.s   .upright
        or.w    #MENU_CHECKED,mi_bold
.upright:
        tst.b   at_italic
        beq.s   .done
        or.w    #MENU_CHECKED,mi_italic
.done:  rts

; Its title: its file's name, a star after it when it has changes
make_title:
        movem.l d0/a0-a1,-(sp)
        lea     keep,a0
        move.l  a0,a1
.find:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a0,a1
        bra.s   .find
.found: tst.b   (a1)
        bne.s   .named
        lea     txt_folio,a1
.named: move.l  a1,a0
        lea     title,a1
        bsr     copy
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Printed ──────────────────────────────────────────────────────────────────

; Print: each page drawn as the printer's dots, as large as the printer's sheet takes (print_size), its
; letters and pictures at the dots an inch chosen (Page Setup), greys as more or fewer dots; then the
; Printer shows it
print_doc:
        clr.w   size_focus
        clr.w   laser                           ; a laser printer, or pins?
        clr.w   colour
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .pins
        btst    #6,d0                           ; (PRN_LASER)
        beq.s   .pins
        move.w  #1,laser
        btst    #5,d0                           ; (with PRN_24PIN: PRN_COLOUR, a colour laser printer)
        beq.s   .pins
        move.w  #1,colour
.pins:  move.l  scale,pr_scale                  ; (the screen's, back after)
        move.l  cv_base,pr_base
        move.l  cv_bpl,pr_bpl
        move.w  page_x0,pr_x0
        move.w  page_y0,pr_y0
        move.w  cv_w,pr_w
        move.w  cv_h,pr_h
        move.w  editing,pr_edit
        move.w  #-1,editing
        move.w  #1,printing
        bsr     flush_pics                      ; (pictures drawn for the paper, and again after)
        lea     inv,a0                          ; NovaOS's colours → how dark (0–16): each by how
        lea     VID+VID_PALETTE,a1              ; light it is (a picture of pixels) …
        move.w  #255,d2
.lum:   move.l  (a1)+,d1
        moveq   #0,d0
        move.b  d1,d0
        mulu.w  #29,d0                          ; blue
        lsr.l   #8,d1
        moveq   #0,d3
        move.b  d1,d3
        mulu.w  #150,d3                         ; green
        add.l   d3,d0
        lsr.l   #8,d1
        and.l   #$FF,d1
        mulu.w  #77,d1                          ; red
        add.l   d1,d0
        lsr.l   #8,d0
        not.b   d0                              ; how dark, 0–255
        and.l   #$FF,d0
        lsl.l   #4,d0
        add.l   #127,d0
        divu.w  #255,d0
        move.b  d0,(a0)+
        dbf     d2,.lum
        lea     ramp,a1                         ; … the greys a Calamus picture is drawn in exactly
        lea     inv,a0
        moveq   #1,d0
.inv:   moveq   #0,d1
        move.b  (a1,d0.w),d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,d0
        cmp.w   #17,d0
        blo.s   .inv
        bsr     print_tables
        bsr     print_size                      ; how large, how fine
        lea     xmap,a0                         ; each column of the printer's: its pixel
        moveq   #0,d0
.xm:    move.l  d0,d1
        cmp.w   #3,pb_mode                      ; (240 columns an inch of 216 pixels: 9/10 on)
        bne.s   .xsame
        mulu.w  #9,d1
        tst.b   landscape
        bne.s   .xone
        divu.w  #10,d1
        bra.s   .xsame
.xone:  addq.l  #5,d1                           ; a lying page: a pixel in the column nearest it only (each
        divu.w  #10,d1                          ;   10th left blank), so that, the page turned onto the paper,
        and.l   #$FFFF,d1                       ;   each is a row of the pins' own, a 216th apart
        move.l  d1,d2
        mulu.w  #20,d2
        add.l   #9,d2
        divu.w  #18,d2
        cmp.w   d0,d2
        beq.s   .xsame
        moveq   #-1,d1
        bra.s   .xok
.xsame: cmp.w   pb_w+2,d1
        blo.s   .xok
        move.w  pb_w+2,d1
        subq.w  #1,d1
.xok:   move.w  d1,(a0)+
        addq.w  #1,d0
        cmp.w   pb_cols+2,d0
        blo.s   .xm
        tst.b   landscape                       ; a lying page: laid out sideways, whatever the printer is set to
        beq.s   .upright
        lea     prn_lying,a0
        bsr     prn_str
.upright:
        lea     prn_reset,a0
        bsr     prn_str
        move.w  pd_copies,d6                    ; the pages chosen (Print's sheet), as many times
.copy:  move.w  pr_first,d7
.page:  cmp.w   pr_last,d7
        bhi.s   .copied
        cmp.w   npages,d7
        bhs.s   .copied
        bsr     print_page
        addq.w  #1,d7
        bra.s   .page
.copied:
        subq.w  #1,d6
        bgt.s   .copy
        move.l  pr_scale,scale
        move.l  pr_base,cv_base
        move.l  pr_bpl,cv_bpl
        move.w  pr_x0,page_x0
        move.w  pr_y0,page_y0
        move.w  pr_w,cv_w
        move.w  pr_h,cv_h
        move.w  pr_edit,editing
        clr.w   printing
        bsr     flush_pics
        bsr     dirty
        lea     keep,a0                         ; printed under its name
        move.l  a0,a2
.last:  tst.b   (a0)
        beq.s   .name
        cmp.b   #'/',(a0)+
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.name:  tst.b   (a2)
        bne.s   .named
        lea     txt_folio,a2
.named: move.l  a2,HOST+HOST_ARG0
        move.l  #prn_path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .none
        lea     prn_path,a0                     ; its .prn beside the PDF: opened, in the Printer
.end:   tst.b   (a0)+
        bne.s   .end
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        lea     prn_path,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts
.none:  move.l  #txt_noprinter,msg
        bra     redraw

; Page D7 drawn at prbuf (a byte a pixel: how dark, 0–16) and sent to the printer
print_page:
        movem.l d0-d7/a0-a4,-(sp)
        move.w  d7,show_page
        move.w  d7,pg_num
        addq.w  #1,pg_num
        move.l  pb_scale,scale                  ; its size, as the printer prints (print_size)
        move.l  pb_bpl,cv_bpl
        move.w  pb_bpl+2,cv_w
        move.w  pb_h+2,cv_h
        tst.w   colour
        bne.s   .toners
        bsr     page_drawn
        tst.w   laser
        bne.s   .laser
        bsr     print_bands
        bra.s   .sent
.laser: bsr     laser_bands
        bra.s   .sent
; A colour laser printer: the page drawn and sent a toner at a time, black first and then, where the
; page has a colour, cyan, magenta and yellow: each in its ink (ESC r), over the sheet from its top
; (ESC <)
.toners:
        bsr     page_chroma                     ; → D5
        moveq   #0,d4                           ; D4 the toner
.toner: move.w  d4,plane
        bsr     plane_set
        bsr     flush_pics                      ; (a Calamus picture is kept as dark as its ink is in the toner)
        bsr     page_drawn
        lea     prn_buf,a0
        move.l  a0,a1
        tst.w   d4
        beq.s   .first
        move.b  #27,(a1)+
        move.b  #'<',(a1)+
.first: move.b  #27,(a1)+
        move.b  #'r',(a1)+
        lea     plane_ink,a2
        move.b  (a2,d4.w),(a1)+
        move.l  a1,d0
        sub.l   a0,d0
        bsr     prn_bytes
        bsr     laser_bands
        tst.w   d5
        beq.s   .sent
        addq.w  #1,d4
        cmp.w   #4,d4
        blo.s   .toner
.sent:
        lea     prn_ff,a0
        bsr     prn_str
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The page show_page drawn as the printer's dots (prbuf): white, then each frame on it, the lowest first
page_drawn:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  prbuf,a0                        ; white
        move.l  cv_bpl,d0
        mulu.w  cv_h,d0
        add.l   #15,d0
        lsr.l   #4,d0
        moveq   #0,d1
.white: move.l  d1,(a0)+
        move.l  d1,(a0)+
        move.l  d1,(a0)+
        move.l  d1,(a0)+
        subq.l  #1,d0
        bne.s   .white
        clr.w   page_x0
        clr.w   page_y0
        move.l  prbuf,cv_base
        moveq   #0,d6                           ; each frame on it, the lowest first
.frame: cmp.w   nz,d6
        bhs     .drawn
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        move.w  d0,cur_frame
        jsr     frame_at
        jsr     on_page                         ; (far)
        bne     .next
        jsr     frame_px
        move.w  d1,fr_l
        move.w  d2,fr_t
        move.w  d3,fr_r
        move.w  d4,fr_b
        subq.l  #2,d1                           ; its clip: it (a little more), on the page
        bpl.s   .cl
        moveq   #0,d1
.cl:    tst.l   d2
        bpl.s   .ct
        moveq   #0,d2
.ct:    addq.l  #2,d3
        moveq   #0,d0
        move.w  cv_w,d0
        cmp.l   d0,d3
        ble.s   .cr
        move.l  d0,d3
.cr:    move.w  cv_h,d0
        cmp.l   d0,d4
        ble.s   .cb
        move.l  d0,d4
.cb:    moveq   #0,d0
        move.w  cur_frame,d0                    ; (D0 the frame again)
        move.w  d1,clip_l
        move.w  d2,clip_t
        move.w  d3,clip_r
        move.w  d4,clip_b
        cmp.b   #K_BOX,FR_KIND(a2)              ; (a line's width beyond it)
        blo.s   .drawn1
        jsr     lw_px
        lsr.l   #1,d0
        addq.l  #2,d0
        sub.w   d0,clip_t
        bpl.s   .ctop
        clr.w   clip_t
.ctop:  add.w   d0,clip_b
        move.w  cv_h,d0
        cmp.w   clip_b,d0
        bge.s   .drawn1
        move.w  d0,clip_b
.drawn1:
        jsr     draw_contents                   ; (too far for a branch)
.next:  addq.w  #1,d6
        bra     .frame
.drawn: movem.l (sp)+,d0-d7/a0-a4
        rts

; Has the page show_page a colour: an ink or a ground that is no grey, or a picture of pixels? → D5 = 1, or 0
page_chroma:
        movem.l d0/d6/a0/a2,-(sp)
        moveq   #0,d5
        moveq   #0,d6
.frame: cmp.w   nz,d6
        bhs.s   .done
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d6.w),d0
        move.w  d0,cur_frame
        jsr     frame_at
        jsr     on_page
        bne.s   .next
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        bsr     chroma
        bne.s   .has
        moveq   #0,d0
        move.b  FR_FILL(a2),d0
        beq.s   .pict
        subq.w  #1,d0
        bsr     chroma
        bne.s   .has
.pict:  tst.l   FR_PLEN(a2)
        beq.s   .next
        move.w  cur_frame,d0
        jsr     pic_of
        cmp.l   #"PIXS",(a0)
        bne.s   .next
.has:   moveq   #1,d5
        bra.s   .done
.next:  addq.w  #1,d6
        bra.s   .frame
.done:  movem.l (sp)+,d0/d6/a0/a2
        rts

; Is colour D0 one of the colours (not black, a grey or white)? → Z clear
chroma: cmp.w   #CHROMA_0,d0
        blo.s   .grey
        cmp.w   #CHROMA_N,d0
        bhs.s   .grey
        tst.w   d0                              ; (not 0: Z clear)
        rts
.grey:  cmp.w   d0,d0
        rts

; The printer's tables as a printer with one ink has them: Folio's colours each as dark as it is, the
; greys' pattern of dots; and, for a colour laser printer (plane_set, toner by toner, does the rest), a
; Calamus picture's greys → how dark, exactly
print_tables:
        movem.l d0-d1/a0-a1,-(sp)
        lea     col_dark,a0
        lea     dark_now,a1
        moveq   #NCOLOURS-1,d0
.dark:  move.b  (a0)+,(a1)+
        dbf     d0,.dark
        move.l  #bayer,pr_dots
        clr.w   plane
        lea     inv_ramp,a0
        moveq   #63,d0
.none:  clr.l   (a0)+
        dbf     d0,.none
        lea     ramp,a1
        lea     inv_ramp,a0
        moveq   #1,d0
.grey:  moveq   #0,d1
        move.b  (a1,d0.w),d1
        move.b  d0,(a0,d1.w)
        addq.w  #1,d0
        cmp.w   #17,d0
        blo.s   .grey
        movem.l (sp)+,d0-d1/a0-a1
        rts

; A colour laser printer's toner (plane: 0 black, 1 cyan, 2 magenta, 3 yellow) printed next: how much of
; it each of Folio's colours takes (dark_now: black, the greys and white are black toner alone, as dark
; as they are; a colour by its red, green and blue) and each of NovaOS's (inv: a picture of pixels), and
; its pattern of dots: black's the other way round, in the dots the colours leave
plane_set:
        movem.l d0-d2/a0-a2,-(sp)
        lea     col_dark,a0
        lea     dark_now,a1
        lea     col_rgb,a2
        moveq   #0,d2
.col:   moveq   #0,d0
        move.b  (a0)+,d0
        cmp.w   #CHROMA_0,d2
        blo.s   .grey
        cmp.w   #CHROMA_N,d2
        bhs.s   .grey
        moveq   #0,d1
        move.b  (a2),d1
        lsl.l   #8,d1
        move.b  1(a2),d1
        lsl.l   #8,d1
        move.b  2(a2),d1
        bsr     toner_of
        bra.s   .put
.grey:  tst.w   plane
        beq.s   .put
        moveq   #0,d0
.put:   move.b  d0,(a1)+
        addq.l  #3,a2
        addq.w  #1,d2
        cmp.w   #NCOLOURS,d2
        blo.s   .col
        lea     inv,a0
        lea     VID+VID_PALETTE,a2
        move.w  #255,d2
.pal:   move.l  (a2)+,d1
        bsr     toner_of
        move.b  d0,(a0)+
        dbf     d2,.pal
        move.l  #bayer,pr_dots
        tst.w   plane
        bne.s   .done
        move.l  #bayer_k,pr_dots
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; The colour D1 (red, green, blue: a byte each) → D0 how much of the toner printed now it takes, 0–16:
; of cyan, magenta and yellow (what is not its red, its green, its blue) the least is black's, and the
; others' what they have over that
toner_of:
        movem.l d1-d4,-(sp)
        moveq   #0,d2
        move.b  d1,d2
        not.b   d2                              ; D2 yellow
        lsr.l   #8,d1
        moveq   #0,d3
        move.b  d1,d3
        not.b   d3                              ; D3 magenta
        lsr.l   #8,d1
        and.l   #$FF,d1
        not.b   d1                              ; D1 cyan
        move.l  d1,d0                           ; D0 black
        cmp.l   d3,d0
        bls.s   .least
        move.l  d3,d0
.least: cmp.l   d2,d0
        bls.s   .black
        move.l  d2,d0
.black: move.w  plane,d4
        beq.s   .part
        sub.l   d0,d1
        sub.l   d0,d3
        sub.l   d0,d2
        move.l  d1,d0
        subq.w  #1,d4
        beq.s   .part
        move.l  d3,d0
        subq.w  #1,d4
        beq.s   .part
        move.l  d2,d0
.part:  lsl.l   #4,d0
        add.l   #127,d0
        divu.w  #255,d0
        and.l   #$FFFF,d0
        movem.l (sp)+,d1-d4
        rts

; The picture A0 (D3 × D4 bytes of NovaOS's colours, 0 see-through) at D1, D2 on the page printed, as
; how dark (in the clip)
blit_dark:
        movem.l d0-d7/a0-a6,-(sp)
        lea     inv,a3
        tst.w   colour                          ; (a colour laser printer: pixels each as much of the toner as
        beq.s   .tab                            ; its colour takes; a Calamus picture's greys exactly, as dark
        tst.w   pic_own                         ; as its ink is in the toner)
        bne.s   .tab
        lea     inv_ramp,a3
.tab:   move.l  d3,a5                           ; A5, A6 a row of it, and of the page's
        move.l  cv_bpl,a6
        moveq   #0,d5                           ; its rows and columns in the clip: D5 the first row …
        move.w  clip_t,d0
        ext.l   d0
        sub.l   d2,d0
        ble.s   .top
        move.l  d0,d5
.top:   move.w  clip_b,d7                       ; … D7 how many
        ext.l   d7
        sub.l   d2,d7
        cmp.l   d4,d7
        ble.s   .bottom
        move.l  d4,d7
.bottom:
        sub.l   d5,d7
        ble     .done
        moveq   #0,d6                           ; D6 the first column …
        move.w  clip_l,d0
        ext.l   d0
        sub.l   d1,d0
        ble.s   .left
        move.l  d0,d6
.left:  move.w  clip_r,d0                       ; … D3 how many
        ext.l   d0
        sub.l   d1,d0
        cmp.l   d3,d0
        bge.s   .right
        move.l  d0,d3
.right: sub.l   d6,d3
        ble     .done
        move.l  a5,d0                           ; A0 the first of them
        mulu.l  d5,d0
        add.l   d0,a0
        add.l   d6,a0
        add.l   d5,d2                           ; A4 its place on the page
        muls.l  cv_bpl,d2
        add.l   d6,d1
        add.l   d2,d1
        move.l  cv_base,a4
        add.l   d1,a4
        move.l  d3,d5                           ; D5 the columns
        moveq   #0,d1                           ; D1 the four pixels before, D4 how dark they are
        moveq   #0,d2
.row:   move.l  a0,a2
        move.l  a4,a1
        move.l  d5,d6                           ; four at a time
        lsr.l   #2,d6
        subq.w  #1,d6
        bmi.s   .rest
.four:  move.l  (a2)+,d0
        beq.s   .none                           ; (see-through)
        cmp.l   d1,d0
        beq.s   .same
        move.b  -4(a2),d2
        beq.s   .a0
        move.b  (a3,d2.w),(a1)+
        move.b  -3(a2),d2
        beq.s   .a1
        move.b  (a3,d2.w),(a1)+
        move.b  -2(a2),d2
        beq.s   .a2
        move.b  (a3,d2.w),(a1)+
        move.b  -1(a2),d2
        beq.s   .a3
        move.b  (a3,d2.w),(a1)+
        move.l  d0,d1
        move.l  -4(a1),d4
        dbf     d6,.four
        bra.s   .rest
.none:  addq.l  #4,a1
        dbf     d6,.four
        bra.s   .rest
.same:  move.l  d4,(a1)+
        dbf     d6,.four
        bra.s   .rest
.a0:    addq.l  #1,a1                           ; (one of them see-through)
        move.b  -3(a2),d2
        beq.s   .a1
        move.b  (a3,d2.w),(a1)+
        bra.s   .b2
.a1:    addq.l  #1,a1
.b2:    move.b  -2(a2),d2
        beq.s   .a2
        move.b  (a3,d2.w),(a1)+
        bra.s   .b3
.a2:    addq.l  #1,a1
.b3:    move.b  -1(a2),d2
        beq.s   .a3
        move.b  (a3,d2.w),(a1)+
        bra.s   .b4
.a3:    addq.l  #1,a1
.b4:    dbf     d6,.four
.rest:  moveq   #3,d6                           ; the last ones
        and.w   d5,d6
        bra.s   .restgo
.one:   move.b  (a2)+,d2
        beq.s   .skip
        move.b  (a3,d2.w),(a1)
.skip:  addq.l  #1,a1
.restgo:
        dbf     d6,.one
        add.l   a5,a0
        add.l   a6,a4
        subq.l  #1,d7
        bne     .row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; How large and how fine the page is printed: as large as the 8 by 10 inches a printer prints of a sheet
; take (a lying page: 10 by 8, sideways), its own size at most, at the dots an inch chosen in Page Setup:
; pins 216 (three passes a band, 240 columns an inch) or 72 (a pass), a laser printer 300, 150 or 75
; (a pixel 1, 2 or 4 of its dots either way) → pb_scale, pb_w, pb_h, pb_bpl, pb_cols, pb_left …
print_size:
        movem.l d0-d5,-(sp)
        moveq   #0,d0
        move.b  landscape,d0
        move.l  page_wl,d1
        move.l  page_hl,d2
        jsr     fit_of                          ; → D0 how much of its size (16.16)
        moveq   #8,d4                           ; D4, D5 the inches of line and of page
        moveq   #10,d5
        tst.b   landscape
        beq.s   .up
        exg     d4,d5
.up:    moveq   #0,d3                           ; D3 the dots an inch
        move.b  dpi,d3
        tst.w   laser
        beq.s   .pins
        move.w  #LZ_EDGE,pr_edge                ; (its letters sharp)
        tst.w   d3
        bne.s   .lz
        move.w  #LOW_EDGE,pr_edge
.lz:    moveq   #2,d1
        sub.w   d3,d1
        move.w  d1,pb_shift
        moveq   #75,d1
        lsl.l   d3,d1
        move.l  d1,d3
        bra.s   .dpi
.pins:  clr.w   pb_shift
        clr.w   pr_edge                         ; (pins a 216th apart: a letter's edges as fewer dots)
        cmp.w   #2,d3
        blo.s   .coarse
        move.l  #216,d3
        move.w  #3,pb_mode
        move.w  #3,pb_step
        move.w  #3,pb_passes
        bra.s   .dpi
.coarse:
        moveq   #72,d3
        move.w  #5,pb_mode
        move.w  #1,pb_step
        move.w  #1,pb_passes
        move.w  #LOW_EDGE,pr_edge
.dpi:   mulu.l  d3,d0                           ; pixels a tenth of a mm
        divu.l  #254,d0
        move.l  d0,pb_scale
        move.l  page_wl,d1                      ; the page in them, in the line and the page at most
        mulu.l  d0,d1
        add.l   #$8000,d1
        clr.w   d1
        swap    d1
        move.l  d4,d2
        mulu.w  d3,d2
        cmp.l   d2,d1
        bls.s   .wide
        move.l  d2,d1
.wide:  move.l  d1,pb_w
        addq.l  #3,d1
        and.l   #-4,d1
        move.l  d1,pb_bpl
        move.l  page_hl,d1
        mulu.l  d0,d1
        add.l   #$8000,d1
        clr.w   d1
        swap    d1
        move.l  d5,d2
        mulu.w  d3,d2
        cmp.l   d2,d1
        bls.s   .high
        move.l  d2,d1
.high:  move.l  d1,pb_h
        move.l  pb_w,d1                         ; its columns: a laser printer's dots, pins' 240 an inch
        move.l  d4,d2                           ;   (10 for 9 pixels) or 72; D2 the line's
        tst.w   laser
        beq.s   .pcols
        move.w  pb_shift,d0
        lsl.l   d0,d1
        mulu.w  #300,d2
        bra.s   .cols
.pcols: mulu.w  #72,d2
        cmp.w   #3,pb_mode
        bne.s   .cols
        mulu.w  #10,d1
        addq.l  #8,d1
        divu.w  #9,d1
        and.l   #$FFFF,d1
        move.l  d4,d2
        mulu.w  #240,d2
.cols:  cmp.l   d2,d1
        bls.s   .fits
        move.l  d2,d1
.fits:  move.l  d1,pb_cols
        sub.l   d1,d2                           ; in the line's middle
        lsr.l   #1,d2
        move.l  d2,pb_left
        movem.l (sp)+,d0-d5
        rts

; Which rows of the page drawn have ink → rowink, a byte each, and D6 the last that has (−1: none)
ink_rows:
        movem.l d0-d3/d7/a0-a2,-(sp)
        lea     rowink,a1
        move.l  prbuf,a2
        moveq   #0,d7
        moveq   #-1,d6
        move.l  pb_w,d2                         ; 16 pixels at a time, then the last ones
        lsr.l   #4,d2
        moveq   #15,d3
        and.l   pb_w,d3
.row:   cmp.l   pb_h,d7
        bhs.s   .done
        move.l  a2,a0
        move.w  d2,d0
        bra.s   .go
.many:  move.l  (a0)+,d1
        or.l    (a0)+,d1
        or.l    (a0)+,d1
        or.l    (a0)+,d1
        bne.s   .has
.go:    dbf     d0,.many
        move.w  d3,d0
        bra.s   .ones
.one:   tst.b   (a0)+
        bne.s   .has
.ones:  dbf     d0,.one
        clr.b   (a1)+
        bra.s   .next
.has:   st      (a1)+
        move.l  d7,d6
.next:  add.l   pb_bpl,a2
        addq.l  #1,d7
        bra.s   .row
.done:  movem.l (sp)+,d0-d3/d7/a0-a2
        rts

; The page drawn (prbuf) to the printer: bands of 24 rows, each struck in three passes of its 8
; pins a 216th of an inch apart (ESC * 3: 240 columns an inch, each a pixel's 9/10 on), the paper
; fed a 216th between them and on to the next band after; or, 72 dots an inch, bands of 8 rows in a
; pass (ESC * 5: 72 columns an inch); greys as some dots of their 4 × 4. The rows after the last
; with ink are not fed.
print_bands:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     ink_rows                        ; which rows have ink, D6 the last that has
        moveq   #0,d7                           ; D7 the band's first row
.band:  cmp.l   d6,d7
        bgt     .done
        moveq   #0,d5                           ; D5 the pass
.pass:  lea     rowink,a1                       ; any of its 8 rows with ink?
        move.l  d7,d0
        add.l   d5,d0
        moveq   #0,d4
        moveq   #7,d1
        moveq   #0,d2
        move.w  pb_step,d2
.any:   cmp.l   pb_h,d0
        bhs.s   .anyd
        or.b    (a1,d0.l),d4
        add.l   d2,d0
        dbf     d1,.any
.anyd:  lea     prn_buf,a2
        tst.b   d4
        beq     .feed
        move.b  #27,(a2)+                       ; ESC * 3 (or 5), its count (later), the margin
        move.b  #'*',(a2)+
        move.b  pb_mode+1,(a2)+
        addq.l  #2,a2
        move.l  pb_left,d0
        bra.s   .marn
.mar:   clr.b   (a2)+
.marn:  dbf     d0,.mar
        move.l  a2,a4                           ; A4 its columns, cleared
        move.w  pb_cols+2,d0
        subq.w  #1,d0
.zero:  clr.b   (a2)+
        dbf     d0,.zero
        moveq   #0,d4                           ; D4 the pin (0 the top: bit 7)
.pin:   move.l  d4,d0
        mulu.w  pb_step,d0
        add.l   d7,d0
        add.l   d5,d0                           ; its row
        cmp.l   pb_h,d0
        bhs     .pinned
        lea     rowink,a1
        tst.b   (a1,d0.l)
        beq     .pinned
        move.l  prbuf,a0
        move.l  d0,d1
        mulu.l  pb_bpl,d1
        add.l   d1,a0                           ; A0 the row
        and.w   #7,d0
        lsl.w   #3,d0
        lea     bayer,a3
        add.w   d0,a3                           ; A3 its row's thresholds
        moveq   #7,d3
        sub.w   d4,d3
        moveq   #0,d2
        bset    d3,d2                           ; D2 its bit
        move.l  d6,-(sp)
        lea     xmap,a1
        move.l  a4,a2
        move.w  pb_cols+2,d3
        move.l  a5,-(sp)
        lea     dots,a5
        cmp.w   #1,pb_passes                    ; (72 an inch: a dot fills its place and no more)
        bne.s   .eight
        lea     sharp,a5
.eight: cmp.w   #8,d3                           ; eight columns, of eight pixels at most: all white?
        blo.s   .few
        move.w  (a1),d0
        bpl.s   .from
        move.w  2(a1),d0                        ; (a blank column: from the next)
.from:  tst.l   (a0,d0.w)
        bne.s   .inkd
        tst.l   4(a0,d0.w)
        bne.s   .inkd
        lea     16(a1),a1
        addq.l  #8,a2
        subq.w  #8,d3
        bne.s   .eight
        bra.s   .colsd
.inkd:  moveq   #7,d6
        subq.w  #8,d3
        bra.s   .col
.few:   move.w  d3,d6
        moveq   #0,d3
        subq.w  #1,d6
.col:   move.w  (a1)+,d0                        ; its pixel (none: a blank column): dark enough there?
        bmi.s   .nodot
        move.b  (a0,d0.w),d1
        beq.s   .nodot
        ext.w   d1
        move.b  (a5,d1.w),d1                    ; (its dots of 64)
        and.w   #7,d0
        cmp.b   (a3,d0.w),d1
        bls.s   .nodot
        or.b    d2,(a2)
.nodot: addq.l  #1,a2
        dbf     d6,.col
        tst.w   d3
        bne.s   .eight
.colsd: move.l  (sp)+,a5
        move.l  (sp)+,d6
.pinned:
        addq.w  #1,d4
        cmp.w   #8,d4
        blo     .pin
        move.l  a4,a2                           ; blank columns at its end left off
        add.l   pb_cols,a2
.trim:  cmp.l   a4,a2
        bls.s   .trimmed
        tst.b   -1(a2)
        bne.s   .trimmed
        subq.l  #1,a2
        bra.s   .trim
.trimmed:
        move.l  a2,d0
        sub.l   #prn_buf+5,d0                   ; its columns, with the margin
        cmp.l   pb_left,d0
        bhi.s   .count
        lea     prn_buf,a2                      ; (no dots after all: only fed)
        bra.s   .feed
.count: move.b  d0,prn_buf+3
        lsr.w   #8,d0
        move.b  d0,prn_buf+4
        move.b  #13,(a2)+                       ; back to the line's start
.feed:  move.b  #27,(a2)+                       ; the paper on: ESC J
        move.b  #'J',(a2)+
        moveq   #24,d0                          ; (a pass a band: on to the next)
        cmp.w   #1,pb_passes
        beq.s   .fed
        moveq   #1,d0
        cmp.w   #2,d5
        blo.s   .fed
        moveq   #22,d0
.fed:   move.b  d0,(a2)+
        lea     prn_buf,a0
        move.l  a2,d0
        sub.l   a0,d0
        bsr     prn_bytes
        addq.w  #1,d5
        cmp.w   pb_passes,d5
        blo     .pass
        moveq   #8,d0                           ; (a band: its 8 pins' rows)
        mulu.w  pb_step,d0
        add.l   d0,d7
        bra     .band
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Row D4 (0–7) of a band of a laser printer's: the pixels A0, a dot in its columns A4 (bit 7 − D4)
; where one is dark enough for its place in the pattern (dot_tab: eight dots at a time)
laser_row:
        movem.l d0-d6/a0-a3,-(sp)
        move.w  pb_shift,d3                     ; a pixel two or four dots wide: the row so wide first
        beq.s   .wide
        lea     wide_row,a1
        move.w  pb_w+2,d1
        subq.w  #1,d1
.px:    move.b  (a0)+,d0
        move.b  d0,(a1)+
        move.b  d0,(a1)+
        cmp.w   #1,d3
        beq.s   .two
        move.b  d0,(a1)+
        move.b  d0,(a1)+
.two:   dbf     d1,.px
        clr.l   (a1)+                           ; (white after it)
        clr.l   (a1)+
        lea     wide_row,a0
.wide:  lea     dot_tab+128,a3
        move.w  d4,d0
        lsl.w   #8,d0
        add.w   d0,a3                           ; A3 its thresholds, eight times 32: here is the fifth
        moveq   #7,d3
        sub.w   d4,d3
        moveq   #1,d6
        lsl.w   d3,d6
        mulu.l  #$01010101,d6                   ; D6 four dots
        move.l  #$10101010,d4                   ; D4 four black pixels
        move.l  a4,a2
        move.w  pb_cols+2,d3
        addq.w  #7,d3
        lsr.w   #3,d3
        subq.w  #1,d3
        moveq   #0,d1
.eight: move.l  (a0)+,d0
        beq.s   .white1
        cmp.l   d4,d0
        beq.s   .black1
        move.b  -4(a0),d1
        move.b  -128(a3,d1.w),d0
        or.b    d0,(a2)+
        move.b  -3(a0),d1
        move.b  -96(a3,d1.w),d0
        or.b    d0,(a2)+
        move.b  -2(a0),d1
        move.b  -64(a3,d1.w),d0
        or.b    d0,(a2)+
        move.b  -1(a0),d1
        move.b  -32(a3,d1.w),d0
        or.b    d0,(a2)+
.other: move.l  (a0)+,d0
        beq.s   .white2
        cmp.l   d4,d0
        beq.s   .black2
        move.b  -4(a0),d1
        move.b  (a3,d1.w),d0
        or.b    d0,(a2)+
        move.b  -3(a0),d1
        move.b  32(a3,d1.w),d0
        or.b    d0,(a2)+
        move.b  -2(a0),d1
        move.b  64(a3,d1.w),d0
        or.b    d0,(a2)+
        move.b  -1(a0),d1
        move.b  96(a3,d1.w),d0
        or.b    d0,(a2)+
        dbf     d3,.eight
        bra.s   .done
.white1:
        addq.l  #4,a2
        bra.s   .other
.black1:
        or.l    d6,(a2)+
        bra.s   .other
.black2:
        or.l    d6,(a2)+
        dbf     d3,.eight
        bra.s   .done
.white2:
        addq.l  #4,a2
        dbf     d3,.eight
.done:  movem.l (sp)+,d0-d6/a0-a3
        rts

; The dots of a laser printer's pattern (pr_dots, 8 × 8 thresholds) → dot_tab: for each of its rows,
; each of its columns and each of how dark a pixel is (0–16, of 32) the row's bit, or 0 for no dot
dot_table:
        movem.l d0-d5/a0-a2,-(sp)
        lea     dot_tab,a0
        move.l  pr_dots,a1
        move.w  #$80,d2                         ; D2 the row's bit
.row:   moveq   #7,d3
.col:   move.b  (a1)+,d1                        ; its threshold
        lea     sharp,a2
        moveq   #0,d4
.dark:  moveq   #0,d0
        cmp.w   #17,d4
        bhs.s   .put
        cmp.b   (a2)+,d1                        ; (over it: a dot)
        bhs.s   .put
        move.b  d2,d0
.put:   move.b  d0,(a0)+
        addq.w  #1,d4
        cmp.w   #32,d4
        blo.s   .dark
        dbf     d3,.col
        lsr.w   #1,d2
        bne.s   .row
        movem.l (sp)+,d0-d5/a0-a2
        rts

; The page drawn (prbuf) to a laser printer: bands of 8 rows of its dots, ESC * 30 (300 columns an
; inch, a byte a column, bit 7 its top row), the paper on 8/300 inch after each (ESC + 8; bands with
; no ink only fed, together); greys as some dots of their 8 × 8 (a laser printer's dots are sharp).
; A page drawn at 150 or 75 pixels an inch: a pixel 2 or 4 dots either way (pb_shift).
laser_bands:
        movem.l d0-d7/a0-a5,-(sp)
        bsr     ink_rows                        ; which rows have ink, D6 the last that has
        bsr     dot_table
        move.w  pb_shift,d0                     ; D6 the last row of dots with ink
        addq.l  #1,d6
        lsl.l   d0,d6
        subq.l  #1,d6
        moveq   #0,d7                           ; D7 the band's first row of dots
        moveq   #0,d5                           ; D5 the paper still to be fed (300ths)
.band:  cmp.l   d6,d7
        bgt     .done
        lea     rowink,a1                       ; any of its rows with ink?
        moveq   #0,d4
        moveq   #7,d1
        move.l  d7,d0
        move.w  pb_shift,d3
.any:   move.l  d0,d2
        lsr.l   d3,d2
        cmp.l   pb_h,d2
        bhs.s   .anyd
        or.b    (a1,d2.l),d4
        addq.l  #1,d0
        dbf     d1,.any
.anyd:  tst.b   d4
        beq     .next
        lea     prn_buf,a2                      ; the paper fed to it
.feed:  tst.l   d5
        beq.s   .fed
        move.l  d5,d0
        cmp.l   #255,d0
        bls.s   .some
        move.l  #255,d0
.some:  sub.l   d0,d5
        move.b  #27,(a2)+
        move.b  #'+',(a2)+
        move.b  d0,(a2)+
        bra.s   .feed
.fed:   move.l  a2,a5                           ; A5 its ESC * 30
        move.b  #27,(a2)+
        move.b  #'*',(a2)+
        move.b  #30,(a2)+
        addq.l  #2,a2
        move.l  pb_left,d0
        bra.s   .marn
.mar:   clr.b   (a2)+
.marn:  dbf     d0,.mar
        move.l  a2,a4                           ; A4 its columns, cleared
        move.w  pb_cols+2,d0
        lsr.w   #2,d0
        moveq   #0,d1
.zero:  move.l  d1,(a2)+
        dbf     d0,.zero
        moveq   #0,d4                           ; D4 the row (0 the top: bit 7)
.row:   move.l  d7,d0
        add.l   d4,d0
        move.l  d0,d1                           ; its pixels' row
        move.w  pb_shift,d3
        lsr.l   d3,d1
        cmp.l   pb_h,d1
        bhs.s   .rowed
        lea     rowink,a1
        tst.b   (a1,d1.l)
        beq.s   .rowed
        move.l  prbuf,a0
        mulu.l  pb_bpl,d1
        add.l   d1,a0                           ; A0 the row
        bsr     laser_row
.rowed: addq.w  #1,d4
        cmp.w   #8,d4
        blo     .row
        move.l  a4,a2                           ; blank columns at its end left off
        add.l   pb_cols,a2
.trim4: move.l  a2,d0
        sub.l   a4,d0
        subq.l  #4,d0
        blo.s   .trim
        tst.l   -4(a2)
        bne.s   .trim
        subq.l  #4,a2
        bra.s   .trim4
.trim:  cmp.l   a4,a2
        bls.s   .trimmed
        tst.b   -1(a2)
        bne.s   .trimmed
        subq.l  #1,a2
        bra.s   .trim
.trimmed:
        move.l  a2,d0
        sub.l   a5,d0
        subq.l  #5,d0                           ; its columns, with the margin
        cmp.l   pb_left,d0
        bhi.s   .count
        move.l  a5,a2                           ; (no dots after all)
        bra.s   .send
.count: move.b  d0,3(a5)
        lsr.w   #8,d0
        move.b  d0,4(a5)
        move.b  #13,(a2)+                       ; back to the line's start
.send:  lea     prn_buf,a0
        move.l  a2,d0
        sub.l   a0,d0
        beq.s   .next
        bsr     prn_bytes
.next:  addq.l  #8,d5
        addq.l  #8,d7
        bra     .band
.done:  movem.l (sp)+,d0-d7/a0-a5
        rts

; The text A0 to the printer
prn_str:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,a1
.len:   tst.b   (a1)+
        bne.s   .len
        sub.l   a0,a1
        move.l  a1,d0
        subq.l  #1,d0
        bsr     prn_bytes
        movem.l (sp)+,d0/a0-a1
        rts

; D0 bytes at A0 to the printer
prn_bytes:
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        rts


; ── The page's paper ─────────────────────────────────────────────────────────

; The page's size from its paper and whether it lies: page_wl, page_hl (tenths of a mm), in millimetres for
; the rulers, and the small pages' size: the page's shape, in TH_W by TH_H
set_page:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d0
        move.b  paper,d0
        cmp.b   #NPAPERS,d0
        blo.s   .known
        moveq   #0,d0
        clr.b   paper
.known: lea     papers,a0
        moveq   #0,d1
        moveq   #0,d2
        move.w  (a0,d0.w*4),d1
        move.w  2(a0,d0.w*4),d2
        tst.b   landscape
        beq.s   .up
        exg     d1,d2
.up:    move.l  d1,page_wl
        move.l  d2,page_hl
        move.l  d1,d0
        addq.l  #5,d0
        divu.w  #10,d0
        move.w  d0,page_w10
        move.l  d2,d0
        addq.l  #5,d0
        divu.w  #10,d0
        move.w  d0,page_h10
        move.l  d1,d0                           ; TH_H high and as wide as its shape, or (wider than
        mulu.w  #TH_H,d0                        ; TH_W so) TH_W wide and as high
        divu.w  d2,d0
        cmp.w   #TH_W,d0
        bhi.s   .wide
        move.w  d0,th_w
        move.w  #TH_H,th_h
        bra.s   .done
.wide:  move.w  #TH_W,th_w
        move.l  d2,d0
        mulu.w  #TH_W,d0
        divu.w  d1,d0
        move.w  d0,th_h
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The page's paper's name → A0
paper_name:
        move.l  d0,-(sp)
        lea     txt_papers,a0
        moveq   #0,d0
        move.b  paper,d0
        bra.s   .next
.skip:  tst.b   (a0)+
        bne.s   .skip
.next:  dbf     d0,.skip
        move.l  (sp)+,d0
        rts

; Each frame kept on the page (its paper changed): no wider or higher than it, and all of it on it (one
; turned stays where it is)
frames_in:
        movem.l d0-d4/a2,-(sp)
        moveq   #0,d0
.each:  jsr     frame_at                        ; (far)
        tst.b   FR_KIND(a2)
        beq.s   .next
        tst.w   FR_ANGLE(a2)
        bne.s   .next
        moveq   #0,d3
        move.w  FR_W(a2),d3
        cmp.l   page_wl,d3
        bls.s   .wide
        move.l  page_wl,d3
        move.w  d3,FR_W(a2)
.wide:  move.w  FR_X(a2),d1
        ext.l   d1
        move.l  page_wl,d4
        bsr     keep_in
        move.w  d1,FR_X(a2)
        moveq   #0,d3
        move.w  FR_H(a2),d3
        cmp.l   page_hl,d3
        bls.s   .high
        move.l  page_hl,d3
        move.w  d3,FR_H(a2)
.high:  move.w  FR_Y(a2),d1
        ext.l   d1
        move.l  page_hl,d4
        bsr     keep_in
        move.w  d1,FR_Y(a2)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        movem.l (sp)+,d0-d4/a2
        rts

; How much of its size a page D1 wide and D2 high (tenths of a mm) is printed at, on the 8 by 10 inches a
; printer prints of a sheet (D0 = 1, lying: 10 by 8) → D0 (16.16: 1 at most, its own size)
fit_of: movem.l d1-d4,-(sp)
        move.l  #2032<<16,d3                    ; 8 inches, 10 inches
        move.l  #2540<<16,d4
        tst.b   d0
        beq.s   .up
        exg     d3,d4
.up:    divu.l  d1,d3
        divu.l  d2,d4
        move.l  d3,d0
        cmp.l   d4,d0
        bls.s   .least
        move.l  d4,d0
.least: cmp.l   #$10000,d0
        bls.s   .done
        move.l  #$10000,d0
.done:  movem.l (sp)+,d1-d4
        rts

; Is the printer chosen (in the Printer) a laser printer? → D0 = 1, or 0: pins
laser_now:
        move.l  #-1,HOST+HOST_ARG0
        move.l  #HOST_PRNPAPER,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .pins
        and.l   #PRN_LASER,d0
        beq.s   .pins
        moveq   #1,d0
        rts
.pins:  moveq   #0,d0
        rts

; ── Page Setup: the paper, upright or lying, and how fine it is printed ─────

setup_open:
        clr.w   drag_mode
        move.b  paper,su_paper
        move.b  landscape,su_land
        move.b  dpi,su_dpi
        bsr     laser_now
        move.w  d0,su_laser
        move.w  #1,setup_on
        bra     redraw_only

; The sheet → D1, D2 its top left
su_box: moveq   #0,d1
        move.w  win_w,d1
        sub.l   #SU_W,d1
        asr.l   #1,d1
        bpl.s   .xo
        moveq   #0,d1
.xo:    moveq   #0,d2
        move.w  win_h,d2
        sub.l   #SU_H,d2
        asr.l   #1,d2
        bpl.s   .yo
        moveq   #0,d2
.yo:    rts

; Its button D6 (0 OK, 1 Cancel), from the sheet at D1, D2 → D1 … D4
su_button:
        add.l   #SU_W-(2*(BTN_W+8))-8,d1
        tst.w   d6
        beq.s   .y
        add.l   #BTN_W+8,d1
.y:     add.l   #SU_H-ABTN_H-12,d2
        moveq   #BTN_W,d3
        moveq   #ABTN_H,d4
        rts

; The dots an inch's segment chosen → D0: pins' 72 and 216 (the finest, or not), a laser printer's 75, 150, 300
su_seg: moveq   #0,d0
        move.b  su_dpi,d0
        tst.w   su_laser
        bne.s   .done
        lsr.w   #1,d0
.done:  rts

draw_setup:
        movem.l d0-d7/a0-a2,-(sp)
        jsr     all_clip                        ; (far)
        bsr     su_box
        movem.l d1-d2,-(sp)
        move.l  #SU_W,d3
        move.l  #SU_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp),d1-d2
        lea     txt_t_setup,a0
        add.l   #SU_LX,d1
        add.l   #14,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        lea     txt_su_paper,a0                 ; its three rows: a name, and the choices
        moveq   #SU_Y1,d6
        bsr     .name
        lea     txt_papers,a0
        moveq   #SU_PW,d3
        moveq   #0,d5
        move.b  su_paper,d5
        rom     ROM_GUISEGMENTS
        lea     txt_su_lying,a0
        moveq   #SU_Y2,d6
        bsr     .name
        lea     txt_lyings,a0
        moveq   #SU_OW,d3
        moveq   #0,d5
        move.b  su_land,d5
        rom     ROM_GUISEGMENTS
        lea     txt_su_dots,a0
        moveq   #SU_Y3,d6
        bsr     .name
        lea     txt_dpi_pins,a0
        lea     txt_su_pins,a2
        moveq   #2*SU_DW+10,d7                  ; (D7 where the printer's name goes, after them)
        tst.w   su_laser
        beq.s   .dots
        lea     txt_dpi_laser,a0
        lea     txt_su_laser,a2
        move.l  #3*SU_DW+10,d7
.dots:  moveq   #SU_DW,d3
        bsr     su_seg
        move.l  d0,d5
        rom     ROM_GUISEGMENTS
        move.l  a2,a0                           ; which printer they are
        add.l   d7,d1
        addq.l  #6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     su_buf,a1                       ; the paper's size, and how large it is printed
        lea     papers,a0
        moveq   #0,d0
        move.b  su_paper,d0
        moveq   #0,d1
        moveq   #0,d2
        move.w  (a0,d0.w*4),d1
        move.w  2(a0,d0.w*4),d2
        tst.b   su_land
        beq.s   .up
        exg     d1,d2
.up:    move.l  d1,d0
        addq.l  #5,d0
        divu.w  #10,d0
        and.l   #$FFFF,d0
        bsr     number
        lea     txt_su_by,a0
        bsr     append
        move.l  d2,d0
        addq.l  #5,d0
        divu.w  #10,d0
        and.l   #$FFFF,d0
        bsr     number
        lea     txt_su_mm,a0
        bsr     append
        moveq   #0,d0
        move.b  su_land,d0
        bsr     fit_of
        mulu.l  #100,d0
        add.l   #$8000,d0
        clr.w   d0
        swap    d0
        bsr     number
        lea     txt_su_pct,a0
        bsr     append
        movem.l (sp),d1-d2
        lea     su_buf,a0
        add.l   #SU_SX,d1
        add.l   #SU_Y3+30,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d6                           ; OK, Cancel
.button:
        movem.l (sp),d1-d2
        bsr     su_button
        lea     txt_ok,a0
        moveq   #1,d5
        tst.w   d6
        beq.s   .label
        lea     txt_cancel,a0
        moveq   #0,d5
.label: rom     ROM_GUIBUTTON
        addq.w  #1,d6
        cmp.w   #2,d6
        blo.s   .button
        addq.l  #8,sp
        movem.l (sp)+,d0-d7/a0-a2
        rts
; (a row's name A0 at D6 down the sheet, whose corner is under the return address → D1, D2, D4 its choices' place)
.name:  movem.l 4(sp),d1-d2
        add.l   #SU_LX,d1
        add.l   d6,d2
        addq.l  #6,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l 4(sp),d1-d2
        add.l   #SU_SX,d1
        add.l   d6,d2
        moveq   #BAR_H,d4
        rts

; A press on the sheet (D1, D2): a choice, or a button
setup_press:
        move.l  d1,d5
        move.l  d2,d6
        bsr     su_box                          ; a paper
        add.l   #SU_SX,d1
        add.l   #SU_Y1,d2
        move.l  #NPAPERS*SU_PW,d3
        moveq   #BAR_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .lying
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #SU_PW,d0
        move.b  d0,su_paper
        bra     redraw_only
.lying: bsr     su_box                          ; upright, lying
        add.l   #SU_SX,d1
        add.l   #SU_Y2,d2
        move.l  #2*SU_OW,d3
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .dots
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #SU_OW,d0
        move.b  d0,su_land
        bra     redraw_only
.dots:  bsr     su_box                          ; dots an inch
        add.l   #SU_SX,d1
        add.l   #SU_Y3,d2
        move.l  #2*SU_DW,d3
        tst.w   su_laser
        beq.s   .two
        move.l  #3*SU_DW,d3
.two:   rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .btns
        move.l  d5,d0
        sub.l   d1,d0
        divu.w  #SU_DW,d0
        tst.w   su_laser
        bne.s   .fine
        add.w   d0,d0                           ; (pins: 72, or as fine as they print)
.fine:  move.b  d0,su_dpi
        bra     redraw_only
.btns:  moveq   #0,d7
.each:  bsr     su_box
        move.l  d6,-(sp)
        move.w  d7,d6
        bsr     su_button
        move.l  (sp)+,d6
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        addq.w  #1,d7
        cmp.w   #2,d7
        blo.s   .each
        bra     none2
.hit:   tst.w   d7
        beq.s   setup_ok
setup_shut:
        clr.w   setup_on
        bra     redraw_only

; A key with the sheet open: Return takes it, Esc forgets it
setup_key:
        cmp.w   #KEY_ESC,d2
        beq.s   setup_shut
        cmp.w   #KEY_RETURN,d2
        bne     none2
        ; (on to setup_ok)

; The sheet's choices the page's: its frames kept on it
setup_ok:
        clr.w   setup_on
        move.b  su_paper,d0
        cmp.b   paper,d0
        bne.s   .new
        move.b  su_land,d0
        cmp.b   landscape,d0
        bne.s   .new
        move.b  su_dpi,d0
        cmp.b   dpi,d0
        beq     redraw_only
.new:   bsr     remember                        ; (as it was, to go back to)
        move.b  su_paper,paper
        move.b  su_land,landscape
        move.b  su_dpi,dpi
        bsr     set_page
        bsr     frames_in
        clr.l   scroll_x
        clr.l   scroll_y
        bra     changed

; ── Print: NovaOS's sheet first (the printer, which pages, how many times) ──

; Print's sheet asked (ROM_PRINTASK: the pages there are and the one shown; what is chosen comes in
; pd_from, pd_to and pd_copies, as the pages are printed here and not cut out by the printer),
; then those pages printed
print_open:
        clr.w   drag_mode
        clr.w   size_focus
        moveq   #0,d1
        move.w  npages,d1
        moveq   #0,d2
        move.w  page,d2
        addq.l  #1,d2
        lea     pd_from,a1
        rom     ROM_PRINTASK
        tst.l   d0
        beq     none2
        move.w  pd_to,d1                        ; the last (0: to the end), among its pages
        beq.s   .end
        cmp.w   npages,d1
        bls.s   .last
.end:   move.w  npages,d1
.last:  subq.w  #1,d1
        move.w  d1,pr_last
        move.w  pd_from,d0                      ; the first
        subq.w  #1,d0
        bpl.s   .first
        moveq   #0,d0
.first: move.w  d0,pr_first
        cmp.w   d1,d0
        bhi     none2                           ; (no such pages)
        tst.w   pd_copies
        bne.s   .some
        move.w  #1,pd_copies
.some:  jmp     print_doc

; ── The page's own fonts ─────────────────────────────────────────────────────

; The page's own fonts read, where their names are not those read already: each family's upright file and
; its bold one (system/fonts: name.n68o, name_bold.n68o)
load_fams:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d7                           ; D7 the family, among its own
        moveq   #0,d5                           ; D5: any read
.fam:   lea     fam_names,a0
        lea     fam_have,a1
        move.w  d7,d0
        mulu.w  #FAM_NAME,d0
        add.l   d0,a0
        add.l   d0,a1
        jsr     same_text
        beq     .next
        moveq   #1,d5
        move.l  a0,a2                           ; A2 its name
        moveq   #FAM_NAME-1,d0
.cp:    move.b  (a0)+,(a1)+
        dbf     d0,.cp
        moveq   #0,d6                           ; D6 0 its upright, 1 its bold
.one:   move.w  d7,d0
        add.w   d0,d0
        add.w   d6,d0
        ext.l   d0
        move.l  d0,d1
        mulu.l  #FONT_MAX,d1
        move.l  fam_mem,a4
        add.l   d1,a4                           ; A4 its file's room
        addq.w  #NBUILT,d0
        mulu.w  #FN_SIZE,d0
        lea     fonts,a3
        add.l   d0,a3                           ; A3 the font
        clr.l   FN_DATA(a3)
        tst.b   (a2)
        beq.s   .none
        lea     font_path,a1
        lea     fonts_dir,a0
        jsr     append
        move.l  a2,a0
        jsr     append
        tst.w   d6
        beq.s   .ext
        lea     txt_ubold,a0
        jsr     append
.ext:   lea     txt_n68o,a0
        jsr     append
        lea     font_path,a0
        move.l  a4,a1
        move.l  #FONT_MAX,d1
        rom     ROM_LOAD
        tst.l   d0
        ble.s   .none
        cmp.l   #"N68O",(a4)
        bne.s   .none
        move.l  a4,FN_DATA(a3)
        jsr     font_ready
.none:  addq.w  #1,d6
        cmp.w   #2,d6
        blo     .one
.next:  addq.w  #1,d7
        cmp.w   #NFAM-2,d7
        blo     .fam
        tst.w   d5
        beq.s   .done
        jsr     flush_glyphs
        jsr     dirty
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Family D0 of the page (0 Serif, 1 Sans, then its own) → A0 its file's name
fam_file:
        lea     txt_serif_f,a0
        tst.b   d0
        beq.s   .done
        lea     txt_sans_f,a0
        cmp.b   #1,d0
        beq.s   .done
        move.l  d0,-(sp)
        and.l   #$FF,d0
        subq.l  #2,d0
        mulu.w  #FAM_NAME,d0
        lea     fam_names,a0
        add.l   d0,a0
        move.l  (sp)+,d0
.done:  rts

; … → A0 its name as the bar shows it
fam_label:
        bsr     fam_file
        tst.b   d0
        bne.s   .n1
        lea     txt_serif,a0
.n1:    cmp.b   #1,d0
        bne.s   .n2
        lea     txt_sans,a0
.n2:    tst.b   (a0)                            ; (no font there: Serif's letters)
        bne.s   .done
        lea     txt_serif,a0
.done:  rts

; Font D2 of the bar's menu → A0 its file's name (serif, sans, then those found)
fl_file:
        lea     txt_serif_f,a0
        tst.w   d2
        beq.s   .done
        lea     txt_sans_f,a0
        cmp.w   #1,d2
        beq.s   .done
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  d2,d0
        subq.l  #2,d0
        mulu.w  #FAM_NAME,d0
        lea     fl_names,a0
        add.l   d0,a0
        move.l  (sp)+,d0
.done:  rts

; The fonts of system/fonts listed: each family's upright file's name without its .n68o (Serif's and Sans's,
; always there, and the bold ones left out) → fl_n, fl_names
list_fonts:
        movem.l d0-d2/d7/a0-a3,-(sp)
        clr.w   fl_n
        moveq   #0,d7
.entry: cmp.w   #FL_MAX,fl_n
        bhs     .done
        move.l  #fonts_folder,HOST+HOST_ARG0
        move.l  d7,HOST+HOST_ARG1
        move.l  #sym_ent,HOST+HOST_ARG2
        move.l  #HOST_DIRINFO,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        ble     .done
        addq.l  #1,d7
        tst.l   sym_ent
        bmi.s   .entry                          ; (a folder)
        lea     sym_ent+8,a0                    ; its name: one .n68o?
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1                           ; A1 its end
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #6,d0
        blo.s   .entry
        cmp.l   #FAM_NAME-1+5,d0                ; (a name longer than a page keeps)
        bhi.s   .entry
        lea     -5(a1),a2
        lea     txt_n68o,a3
        moveq   #4,d1
.ext:   move.b  (a2)+,d2
        or.b    #$20,d2
        cmp.b   (a3)+,d2
        bne.s   .entry
        dbf     d1,.ext
        lea     -5(a1),a1
        clr.b   (a1)                            ; (without it)
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #5,d0                           ; a bold one (…_bold)?
        blo.s   .keep
        lea     -5(a1),a2
        lea     txt_ubold,a3
        moveq   #4,d1
.bold:  move.b  (a2)+,d2
        cmp.b   (a3)+,d2
        bne.s   .keep
        dbf     d1,.bold
        bra     .entry
.keep:  lea     txt_serif_f,a1                  ; (Serif's and Sans's own)
        jsr     same_text
        beq     .entry
        lea     txt_sans_f,a1
        jsr     same_text
        beq     .entry
        move.w  fl_n,d0
        mulu.w  #FAM_NAME,d0
        lea     fl_names,a1
        add.l   d0,a1
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        addq.w  #1,fl_n
        bra     .entry
.done:  movem.l (sp)+,d0-d2/d7/a0-a3
        rts

; The bar's font pressed: a menu at the pointer of Serif, Sans and the fonts in system/fonts, the letters' own
; ticked, and Add Calamus Font
font_menu:
        movem.l d1-d3/a1-a3,-(sp)
        bsr     list_fonts
        moveq   #0,d0
        move.b  at_font,d0
        bsr     fam_file
        move.l  a0,a2                           ; A2 the letters' font's file
        lea     fm_items,a3
        moveq   #0,d2
.item:  move.w  fl_n,d0
        addq.w  #2,d0
        cmp.w   d0,d2
        bhs.s   .listed
        bsr     fl_file                         ; → A0
        move.w  d2,d3
        add.w   #M_FONT,d3
        move.l  a2,a1
        jsr     same_text
        bne.s   .plain
        or.w    #MENU_CHECKED,d3
.plain: move.w  d3,(a3)+
        tst.w   d2
        bne.s   .n1
        lea     txt_serif,a0
.n1:    cmp.w   #1,d2
        bne.s   .n2
        lea     txt_sans,a0
.n2:    move.l  a0,(a3)+
        addq.w  #1,d2
        bra.s   .item
.listed:
        clr.w   (a3)+                           ; a line, and Add Calamus Font
        clr.l   (a3)+
        move.w  #M_ADDFONT,(a3)+
        move.l  #txt_addfont,(a3)+
        move.w  #-1,(a3)+
        lea     fm_items,a0
        movem.l (sp)+,d1-d3/a1-a3
        move.l  #APP_POPUP|APP_REDRAW,d0
        rts

; A font of the bar's menu chosen (D1 its item): the letters' (the text frame chosen's), and the next frame's
font_chosen:
        sub.w   #M_FONT,d1
        move.w  d1,d2
        bsr     list_fonts                      ; (as the menu had them)
        move.w  fl_n,d0
        addq.w  #2,d0
        cmp.w   d0,d2
        bhs     none2
        bsr     fl_file                         ; → A0 its file's name
        ; (on to use_font)

; The font whose file's name is A0: the letters'
use_font:
        bsr     fam_of                          ; → D0 its family in the page
        bmi.s   .full
        tst.w   editing                         ; typing: the letters chosen, or those typed next
        bmi.s   .frame
        move.l  d0,d1
        moveq   #-1,d0
        jsr     look_put
        jmp     redraw
.frame: move.b  d0,def_font
        moveq   #FR_FONT,d1
        tst.w   sel                             ; (no frame chosen: the next frame's, and the page has it)
        bpl.s   .set
        jsr     edited
.set:   jmp     set_attr
.full:  jsr     beep
        move.l  #txt_fontsfull,msg
        jmp     redraw

; The font whose file's name is A0 → D0 its family in the page: Serif's 0, Sans's 1, one of the page's own
; (if it is not among them: the first free of them, or the first no frame has); −1, N set: no room
fam_of: movem.l d1/a0-a2,-(sp)
        move.l  a0,a2
        lea     txt_serif_f,a1
        jsr     same_text
        beq     .serif
        lea     txt_sans_f,a1
        jsr     same_text
        beq     .sans
        lea     fam_names,a1                    ; among its own?
        moveq   #2,d0
.own:   jsr     same_text
        beq     .done
        lea     FAM_NAME(a1),a1
        addq.w  #1,d0
        cmp.w   #NFAM,d0
        blo.s   .own
        lea     fam_names,a1                    ; a free one
        moveq   #2,d0
.free:  tst.b   (a1)
        beq.s   .take
        lea     FAM_NAME(a1),a1
        addq.w  #1,d0
        cmp.w   #NFAM,d0
        blo.s   .free
        lea     fam_names,a1                    ; one no frame has
        moveq   #2,d0
.unused:
        bsr     fam_used
        beq.s   .take
        lea     FAM_NAME(a1),a1
        addq.w  #1,d0
        cmp.w   #NFAM,d0
        blo.s   .unused
        moveq   #-1,d0
        bra.s   .done
.take:  move.l  a2,a0                           ; its name there
        moveq   #FAM_NAME-2,d1
.cp:    move.b  (a0)+,(a1)+
        dbeq    d1,.cp
        clr.b   (a1)
        bra.s   .done
.serif: moveq   #0,d0
        bra.s   .done
.sans:  moveq   #1,d0
.done:  movem.l (sp)+,d1/a0-a2
        tst.l   d0
        rts

; Has a frame family D0 (2 on)? → Z set if none has
fam_used:
        movem.l d1/a2,-(sp)
        lea     frame_tab,a2
        move.w  #MAX_FRAMES-1,d1
.each:  tst.b   FR_KIND(a2)
        beq.s   .next
        cmp.b   FR_FONT(a2),d0
        beq.s   .used
        movem.l d1-d2,-(sp)                     ; (nor letters of their own font in one)
        moveq   #NLOOKS-1,d1
        move.b  d0,d2
        addq.b  #1,d2
.look:  cmp.b   FR_LOOKS(a2,d1.w*2),d2
        dbeq    d1,.look
        movem.l (sp)+,d1-d2
        beq.s   .used
.next:  lea     FR_SIZE(a2),a2
        dbf     d1,.each
        movem.l (sp)+,d1/a2
        cmp.w   d0,d0
        rts
.used:  movem.l (sp)+,d1/a2
        tst.w   d0
        rts

; Add Calamus Font: a sheet for its file (.cfn), in the folder of the last one added
font_sheet:
        clr.w   drag_mode
        moveq   #S_FONT,d1
        lea     font_kinds,a1
        lea     txt_t_addfont,a2
        lea     cfn_path,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        jsr     fs_start
        jmp     redraw_only

; The Calamus font A0 (a .cfn) made one of Folio's: the host makes its outlines an .n68o (HOST_FONTREAD,
; FONT_OUTLINE), kept in system/fonts under its file's name (TIME__50: Time 50), and so the bold font that
; goes with it by Calamus's names (TIME_100, if it is beside it) as its bold; then it is the letters' font
add_font:
        lea     cfn_path,a1
        jsr     copy
        lea     cfn_path,a0
        bsr     cfn_name                        ; → fam_new
        tst.b   fam_new
        beq     .bad
        moveq   #0,d6                           ; D6 0 it, 1 its bold
.one:   move.l  #cfn_path,HOST+HOST_ARG0
        move.l  fbuf,HOST+HOST_ARG1
        move.l  #FONT_MAX,HOST+HOST_ARG2
        move.l  #FONT_OUTLINE,d0
        add.l   d6,d0
        move.l  d0,HOST+HOST_ARG3
        move.l  #HOST_FONTREAD,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d5             ; D5 its bytes
        ble.s   .none
        cmp.l   #FONT_MAX,d5
        bhi.s   .none
        lea     font_path,a1                    ; kept
        lea     fonts_dir,a0
        jsr     append
        lea     fam_new,a0
        jsr     append
        tst.w   d6
        beq.s   .ext
        lea     txt_ubold,a0
        jsr     append
.ext:   lea     txt_n68o,a0
        jsr     append
        lea     font_path,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .notkept
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        move.l  d5,d2
        rom     ROM_WRITE
        move.l  d0,d4
        move.l  d3,d1
        rom     ROM_CLOSE
        cmp.l   d5,d4
        bne.s   .notkept
        bra.s   .next
.none:  tst.w   d6                              ; (no bold one beside it: it alone)
        beq.s   .bad
.next:  addq.w  #1,d6
        cmp.w   #2,d6
        blo     .one
        lea     fam_have,a1                     ; (one of its name read before: read again)
        moveq   #NFAM-3,d0
.again: lea     fam_new,a0
        jsr     same_text
        bne.s   .other
        clr.b   (a1)
.other: lea     FAM_NAME(a1),a1
        dbf     d0,.again
        lea     fam_new,a0
        bra     use_font
.bad:   jsr     beep
        move.l  #txt_notfont,msg
        jmp     redraw
.notkept:
        jsr     beep
        move.l  #txt_fontkept,msg
        jmp     redraw

; The name a Calamus font's file A0 gives its font → fam_new: its name without its folders and its .cfn, each
; run of _ and spaces a space, a word's first letter a capital and its others small (TIME__50: Time 50)
cfn_name:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,a1                           ; A1 its name: after the last /
.find:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a0,a1
        bra.s   .find
.found: lea     fam_new,a2
        moveq   #0,d1                           ; D1 its letters so far
        moveq   #1,d2                           ; D2 1: a word begins (2: after a space)
.ch:    move.b  (a1)+,d0
        beq.s   .end
        cmp.b   #'.',d0
        beq.s   .end
        cmp.b   #'_',d0
        beq.s   .gap
        cmp.b   #' ',d0
        bne.s   .letter
.gap:   tst.w   d1                              ; (none before its first letter)
        beq.s   .ch
        moveq   #2,d2
        bra.s   .ch
.letter:
        cmp.w   #FAM_NAME-3,d1
        bhs.s   .end
        cmp.w   #2,d2
        bne.s   .nosp
        move.b  #' ',(a2)+
        addq.w  #1,d1
.nosp:  cmp.b   #'A',d0
        blo.s   .cased
        cmp.b   #'Z',d0
        bhi.s   .cased
        add.b   #32,d0
.cased: tst.w   d2
        beq.s   .put
        cmp.b   #'a',d0
        blo.s   .put
        cmp.b   #'z',d0
        bhi.s   .put
        sub.b   #32,d0
.put:   move.b  d0,(a2)+
        addq.w  #1,d1
        moveq   #0,d2
        bra.s   .ch
.end:   clr.b   (a2)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; (files.s goes on to the app's events at fs_app: here, as the app's own start is too far for a branch)
fs_app: pea     app_event
        rts

        include "../files.s"

; PNG: png_decode, as NovaOS reads them
        include "../png.s"

; ---- A text frame's lines along an arc ----
; FR_CURVE: its lines lie along an arch (1: over the top of a circle) or a bowl (2: under it), each letter
; standing on the arc where its middle is; more lines than one, on arcs of the same centre. A frame whose
; text goes on in another has one line. Its text is typed in there too: the cursor stands on the arc, a
; press finds the letter it is on, and those chosen have their ground along it

; Frame A2 → D1 its arc (1, 2, or 3 a curve of its own; 0 and Z set: none)
curve_of:
        moveq   #0,d1
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .done
        move.b  FR_CURVE(a2),d1
.done:  tst.l   d1
        rts

; Frame A2 about to be drawn: arc_on its arc
arc_frame:
        move.l  d1,-(sp)
        bsr     curve_of
        move.w  d1,arc_on
        move.l  (sp)+,d1
        rts

; The frame D7 that is drawn, its text laid out: if it lies along an arc, the arc made ready, and its
; own turn kept (arc_pen changes gl_cos and gl_sin for each letter)
arc_ready:
        tst.w   arc_on
        beq.s   .done
        movem.l d0-d1/a2,-(sp)
        moveq   #0,d0
        move.w  d7,d0
        jsr     frame_at
        moveq   #0,d1
        move.w  arc_on,d1
        bsr     arc_set
        clr.w   arc_i                           ; (its first line next: arc_line)
        move.w  rot_a,arc_fa
        move.w  gl_cos,arc_fc
        move.w  gl_sin,arc_fs
        movem.l (sp)+,d0-d1/a2
.done:  rts

; The line at A1 of the text A4 (A2 its first frame) about to be drawn, D3 its pen and D4 what a
; space grows: along an arc, where the arc starts (arc_x0); and justified, its letters are spread along
; all of the arc: arc_gap after each, half of it before the first, and no space grows (not along an
; arc: no gap). D1 and D5 are not kept
arc_line:
        clr.l   arc_gap
        tst.w   arc_on
        beq.s   .done
        move.w  arc_i,d1                        ; (the lines come in their order: each on its own)
        bsr     arc_use
        addq.w  #1,arc_i
        move.l  LN_X(a1),arc_x0
        cmp.b   #3,par_al
        bne.s   .done
        move.l  LN_X(a1),d3                     ; (from the arc's start)
        moveq   #0,d4
        move.l  d0,-(sp)
        bsr.s   arc_spread
        move.l  d0,arc_gap
        lsr.l   #1,d0
        add.l   d0,d3
        move.l  (sp)+,d0
.done:  rts

; Line A1 of the text A4, spread along all of its arc → D0 the gap after each of its letters
arc_spread:
        movem.l d1-d3/d5/a0,-(sp)
        move.l  LN_COLW(a1),d0
        sub.l   LN_WIDTH(a1),d0                 ; D0 what is left over
        ble.s   .none
        moveq   #0,d1
        move.w  LN_START(a1),d1
        lea     (a4,d1.l),a0
        move.w  LN_END(a1),d5
        sub.w   d1,d5
        beq.s   .none
        subq.w  #1,d5
        moveq   #0,d2                           ; D2 its letters: the bytes that begin one
.count: move.b  (a0)+,d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .more
        addq.l  #1,d2
.more:  dbf     d5,.count
        tst.l   d2
        beq.s   .none
        divu.l  d2,d0
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d1-d3/d5/a0
        rts

; A line a place is looked for in (pos_x, x_pos: line A1, the text A4), D0 where it starts and D1 what its spaces
; grow, as line_origin gives them: justified along an arc, as arc_line has it instead, and pos_gap the gap
; after each of its letters (0: none)
arc_even:
        clr.l   pos_gap
        cmp.b   #3,par_al
        bne.s   .flat
        movem.l d2/a2,-(sp)
        move.l  d0,d2
        moveq   #0,d0
        move.w  LN_FRAME(a1),d0
        jsr     frame_at
        tst.b   FR_CURVE(a2)
        beq.s   .level
        bsr.s   arc_spread
        move.l  d0,pos_gap
        lsr.l   #1,d0
        add.l   LN_X(a1),d0
        moveq   #0,d1
        bra.s   .done
.level: move.l  d2,d0
.done:  movem.l (sp)+,d2/a2
.flat:  rts

; Line A1 → D1 which of its frame's lines it is (0 the first)
arc_index:
        movem.l d0/a0,-(sp)
        moveq   #0,d1
        move.l  a1,a0
.back:  cmp.l   #lines,a0
        bls.s   .done
        move.w  LN_FRAME-LN_SIZE(a0),d0
        cmp.w   LN_FRAME(a1),d0
        bne.s   .done
        lea     -LN_SIZE(a0),a0
        addq.l  #1,d1
        bra.s   .back
.done:  movem.l (sp)+,d0/a0
        rts

; The place D0 along the arc arc_use made ready (from its line's start) and D1 over it (tenths of a mm,
; 16.16) → D0 its pixel across, D1 its pixel down
arc_at: bsr     arc_where                       ; → FP0, FP1, FP2
        fmove.l d1,fp4
        fdiv.l  #65536,fp4
        fsin.x  fp0,fp3
        fmul.x  fp4,fp3
        fadd.x  fp3,fp1
        fcos.x  fp0,fp3
        fmul.x  fp4,fp3
        fsub.x  fp3,fp2
        fmul.l  #65536,fp1
        fmul.l  #65536,fp2
        fmove.l fp2,d0
        jsr     px_y
        move.l  d0,d1
        fmove.l fp1,d0
        jmp     px_x

; The cursor at byte D2 of line A1 (frame A2, text A4, along an arc): across the line there, from its
; letters' tops to under them
arc_cursor:
        movem.l d0-d6,-(sp)
        bsr.s   arc_index
        bsr     arc_use
        jsr     pos_x
        sub.l   LN_X(a1),d0
        move.l  d0,d6
        move.l  LN_ASC(a1),d1
        bsr.s   arc_at
        move.l  d0,d3
        move.l  d1,d4
        move.l  d6,d0
        move.l  LN_ASC(a1),d1
        sub.l   LN_AD(a1),d1
        bsr.s   arc_at
        exg     d1,d2
        move.l  d0,d1
        moveq   #C_BLACK,d5
        jsr     line_px
        movem.l (sp)+,d0-d6
        rts

; The ground of the letters chosen, bytes D5 up to D6 of line A1 (the next to be drawn; frame A2, text
; A4), along their arc: in pieces, each a 64th of the arc
arc_ground:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d1
        move.w  arc_i,d1
        bsr     arc_use
        move.l  d5,d2
        jsr     pos_x
        sub.l   LN_X(a1),d0
        move.l  d0,d7                           ; D7 from here
        move.l  d6,d2
        jsr     pos_x
        sub.l   LN_X(a1),d0
        move.l  d0,d6                           ; D6 to here
        bsr.s   .across
.piece: cmp.l   d6,d7
        bge.s   .done
        move.l  tr_pts+4,tr_pts                 ; the last one's end: its start (and the ring closed there)
        move.l  tr_pts+8,tr_pts+12
        move.l  tr_pts,tr_pts+16
        move.l  arc_len,d0
        lsr.l   #6,d0
        addq.l  #1,d0
        add.l   d0,d7
        cmp.l   d6,d7
        ble.s   .on
        move.l  d6,d7
.on:    bsr.s   .across
        move.l  #SEL_COL,d5
        jsr     quad_fill
        bra.s   .piece
.done:  movem.l (sp)+,d0-d7/a0
        rts
.across:                                        ; (at D7: over the letters, and under them)
        move.l  d7,d0
        move.l  LN_ASC(a1),d1
        bsr     arc_at
        move.w  d0,tr_pts+4
        move.w  d1,tr_pts+6
        move.l  d7,d0
        move.l  LN_ASC(a1),d1
        sub.l   LN_AD(a1),d1
        bsr     arc_at
        move.w  d0,tr_pts+8
        move.w  d1,tr_pts+10
        rts

; The point D1, D2 on the page (tenths of a mm, 16.16) in frame D7, its text (A4) laid out: along an arc,
; D6 the line nearest it and D1 how far across that is where it is nearest → Z clear; Z set (and nothing
; changed): not along an arc, or no line in it
arc_place:
        movem.l d0/d2-d5/a1-a2,-(sp)
        move.l  d1,d4
        move.l  d2,d5
        move.l  d7,d0
        jsr     frame_at
        bsr     curve_of
        beq     .flat
        lea     lines,a1
        move.w  nlines,d3
.first: subq.w  #1,d3
        bmi     .flat
        cmp.w   LN_FRAME(a1),d7
        beq.s   .here
        lea     LN_SIZE(a1),a1
        bra.s   .first
.here:  move.l  a1,a2                           ; (its frame's record is done with once the arc is set)
        movem.l a1,-(sp)
        move.l  d7,d0
        jsr     frame_at
        bsr     arc_set
        movem.l (sp)+,a1
        fmove.l d4,fp6                          ; FP6, FP7 the point
        fdiv.l  #65536,fp6
        fmove.l d5,fp7
        fdiv.l  #65536,fp7
        move.l  a1,d6
        sub.l   #lines,d6
        divu.l  #LN_SIZE,d6                     ; D6 the first line's number
        move.l  d6,d5                           ; (D5 the nearest one's, D4 its place)
        moveq   #0,d1
.each:  bsr     arc_use
        bsr     arc_near                        ; → FP0 how far along it, FP1 how far from it
        tst.l   d1
        beq.s   .take
        fcmp.x  fp5,fp1
        fbge    .next
.take:  fmove.x fp1,fp5
        fmul.l  #65536,fp0
        fmove.l fp0,d4
        add.l   LN_X(a1),d4
        move.l  d6,d5
.next:  addq.l  #1,d1
        addq.l  #1,d6
        lea     LN_SIZE(a1),a1
        subq.w  #1,d3
        bmi.s   .found
        cmp.w   LN_FRAME(a1),d7
        beq.s   .each
.found: move.l  d5,d6
        move.l  d4,d1
        movem.l (sp)+,d0/d2-d5/a1-a2
        moveq   #1,d0                           ; (Z clear; D0 changed)
        rts
.flat:  move.l  d4,d1
        movem.l (sp)+,d0/d2-d5/a1-a2
        cmp.w   d0,d0
        rts

; The point FP6, FP7 (tenths of a mm) and line A1 on the arc arc_use made ready → FP0 how far along it the point
; is (0 to its length), FP1 how far it is from the middle of the line's letters. FP2 to FP4 are not kept
arc_near:
        tst.w   arc_sgn
        beq     path_near
        fmove.x fp6,fp2                         ; FP2 across from the arc's centre, FP3 towards its middle
        fsub.d  arc_mx,fp2                      ; (an arch: up, a bowl: down)
        fmove.x fp7,fp3
        fsub.d  arc_my,fp3
        fmove.l LN_AD(a1),fp1                   ; the letters' middle, out from the arc (a bowl: in)
        fdiv.l  #131072,fp1
        fneg.x  fp1,fp1
        fmove.l LN_ASC(a1),fp0
        fdiv.l  #65536,fp0
        fadd.x  fp0,fp1
        tst.w   arc_sgn
        bmi.s   .bowl
        fneg.x  fp3,fp3
        fneg.x  fp1,fp1
.bowl:  fmove.x fp2,fp0
        fmul.x  fp2,fp0
        fmove.x fp3,fp4
        fmul.x  fp3,fp4
        fadd.x  fp4,fp0
        fsqrt.x fp0,fp0                         ; how far it is from the centre
        fsub.d  arc_r,fp0
        fadd.x  fp0,fp1
        fabs.x  fp1,fp1
        bsr.s   atan2                           ; FP0 how far round, from the middle
        fadd.d  arc_phi,fp0
        fmul.d  arc_r,fp0
        fcmp.l  #0,fp0                          ; (before the arc's start, past its end)
        fbge    .from
        fmove.l #0,fp0
.from:  fmove.l arc_len,fp4
        fdiv.l  #65536,fp4
        fcmp.x  fp4,fp0
        fble    .to
        fmove.x fp4,fp0
.to:    rts

; FP2 across, FP3 along → FP0 the angle from along towards across (radians, −π to π). FP4 is not kept
atan2:  fcmp.l  #0,fp3
        fbeq    .side
        fmove.x fp2,fp0
        fdiv.x  fp3,fp0
        fatan.x fp0,fp0
        fcmp.l  #0,fp3
        fbgt    .done
        fmove.d #3.141592653589793,fp4
        bra.s   .half
.side:  fmove.l #0,fp0
        fmove.d #1.5707963267948966,fp4
.half:  fcmp.l  #0,fp2
        fbge    .add
        fneg.x  fp4,fp4
.add:   fadd.x  fp4,fp0
.done:  rts

; Up or Down from the place D2 across line A1 to line D5: along an arc, the same way round it → D2 as far
; across that line (and else as it is)
arc_across:
        movem.l d0-d1/a0-a2,-(sp)
        move.l  a1,a0
        move.l  d5,d0
        jsr     line_at                         ; A1 the line gone to, A0 the one left
        moveq   #0,d0
        move.w  LN_FRAME(a1),d0
        cmp.w   LN_FRAME(a0),d0
        bne.s   .done
        jsr     frame_at
        bsr     curve_of
        beq.s   .done
        tst.l   LN_COLW(a0)
        ble.s   .done
        sub.l   LN_X(a0),d2
        bpl.s   .in
        moveq   #0,d2
.in:    mulu.l  LN_COLW(a1),d1:d2
        divu.l  LN_COLW(a0),d1:d2
        add.l   LN_X(a1),d2
.done:  movem.l (sp)+,d0-d1/a0-a2
        rts

; The box of frame A2 set to be filled (box_set): along an arc each of its lines is a box of its own (as
; a column is), as long as its arc
arc_box:
        movem.l d0-d1,-(sp)
        bsr     curve_of
        beq.s   .done
        bsr     arc_set
        move.w  arc_n,lay_cols
        move.w  lay_bc,d1
        bsr     arc_use
        move.l  arc_len,lay_bw
        move.l  lay_ad,lay_bh
        move.w  #1,lay_arc
        moveq   #0,d0
        move.w  FR_X(a2),d0
        swap    d0
        move.l  d0,lay_bx
.done:  movem.l (sp)+,d0-d1
        rts

; The text being laid out (layout), whose last frame is lay_bf, does not fit: if that frame lies along
; an arc, its text laid out in a line more (arc_lines), if the frame is as high as so many lines and the
; innermost of them does not come too near the arc's centre → Z clear if so
arc_more:
        movem.l d0-d2/a2,-(sp)
        cmp.w   #MAX_LINES,nlines
        bhs.s   .no
        moveq   #0,d0
        move.w  lay_bf,d0
        jsr     frame_at
        tst.b   FR_NEXT(a2)
        bne.s   .no
        bsr     curve_of                        ; → D1
        beq.s   .no
        cmp.b   #3,d1                           ; (a curve of its own: one line)
        beq.s   .no
        moveq   #1,d0
        add.w   arc_lines,d0
        cmp.w   #ARC_LINES,d0
        bhi.s   .no
        move.l  lay_lh,d2
        lsr.l   #8,d2
        mulu.l  d0,d2
        lsr.l   #8,d2
        cmp.w   FR_H(a2),d2
        bhi.s   .no
        move.w  d0,arc_lines
        bsr     arc_set
        fmove.d arc_ro,fp0
        fsub.d  arc_e,fp0
        fsub.d  arc_p,fp0
        fcmp.l  #0,fp0
        fbge    .yes
        subq.w  #1,arc_lines
.no:    moveq   #0,d0
        bra.s   .done
.yes:   moveq   #1,d0
.done:  movem.l (sp)+,d0-d2/a2
        rts

; Line D1 (0 the first) of the arc arc_set made ready: arc_r its radius and arc_len its length. The
; lines of an arch lie under its first, those of a bowl above its last
arc_use:
        movem.l d0-d1,-(sp)
        and.l   #$FFFF,d1
        tst.w   arc_sgn
        beq.s   .set                            ; (a curve of its own: one line, as arc_set made it ready)
        bpl.s   .under
        moveq   #-1,d0
        add.w   arc_n,d0
        sub.w   d1,d0
        bpl.s   .some
        moveq   #0,d0
.some:  move.w  d0,d1
.under: fmove.l d1,fp0
        fmul.d  arc_p,fp0
        fneg.x  fp0,fp0
        fadd.d  arc_ro,fp0
        fmove.d fp0,arc_r
        fmul.d  arc_phi,fp0                     ; its length: 2 φ r
        fmul.l  #131072,fp0
        fmove.l fp0,arc_len
.set:   movem.l (sp)+,d0-d1
        rts

; Frame A2 along an arc (D1: 1 an arch, 2 a bowl), its letters' sizes in lay_asc and lay_ad: the arc
; its outermost baseline is: arc_ro its radius and arc_mx, arc_my its centre (tenths of a mm), arc_phi
; half its angle (radians), arc_sgn 1 an arch, −1 a bowl; arc_n how many lines it has (arc_lines, but
; one where the text goes on in another frame), arc_p from one to the next and arc_e from the first to
; the last (arc_use: each line's own). Its chord is the frame's width but an ascent each side, its rise
; the frame's height but a line, and less so much that the ends of the other lines are in the frame too:
; the part of a circle through those; and in a frame higher than half its chord the circle as wide as
; the chord, as far round as the rise goes: all the way round in a frame as high as it is wide
arc_set:
        cmp.b   #3,d1
        beq     path_set
        move.l  d0,-(sp)
        move.w  #1,arc_n
        tst.b   FR_NEXT(a2)
        bne.s   .lines
        move.w  arc_lines,arc_n
.lines: fmove.l lay_lh,fp0
        fdiv.l  #65536,fp0
        fmove.d fp0,arc_p
        moveq   #-1,d0
        add.w   arc_n,d0
        fmul.l  d0,fp0
        fmove.d fp0,arc_e
        move.w  #1,arc_sgn
        cmp.b   #2,d1
        bne.s   .arch
        move.w  #-1,arc_sgn
.arch:  fmove.l lay_asc,fp2
        fdiv.l  #65536,fp2                      ; FP2 the ascent
        fmove.l lay_ad,fp3
        fdiv.l  #65536,fp3                      ; FP3 a line: the ascent and the descent
        moveq   #0,d0
        move.w  FR_W(a2),d0
        fmove.l d0,fp0
        fsub.x  fp2,fp0
        fsub.x  fp2,fp0                         ; FP0 the chord
        fcmp.l  #ARC_MIN,fp0
        fbge    .wide
        fmove.l #ARC_MIN,fp0
.wide:  moveq   #0,d0
        move.w  FR_H(a2),d0
        fmove.l d0,fp1
        fsub.x  fp3,fp1                         ; FP1 the rise
        fmove.d fp1,arc_s
        moveq   #5,d0                           ; (more lines: found in a few turns)
        cmp.w   #1,arc_n
        beq.s   .rise
        fsub.d  arc_e,fp1
.rise:  fmove.x fp0,fp4                         ; (a 32nd of the chord at least: all but straight)
        fdiv.l  #32,fp4
        fcmp.x  fp4,fp1
        fbge    .high
        fmove.x fp4,fp1
.high:  fmove.x fp1,fp4
        fadd.x  fp1,fp4                         ; FP4 twice the rise
        fcmp.x  fp0,fp4
        fbgt    .round
        fmove.x fp4,fp5                         ; half a circle or less: through the three points, its
        fdiv.x  fp0,fp5                         ; radius (c² + 4s²) / 8s, half its angle 2 atan(2s / c)
        fatan.x fp5,fp5
        fadd.x  fp5,fp5
        fmove.x fp0,fp6
        fmul.x  fp0,fp6
        fmove.x fp4,fp7
        fmul.x  fp4,fp7
        fadd.x  fp7,fp6
        fdiv.x  fp4,fp6
        fdiv.l  #4,fp6
        bra.s   .have
.round: fmove.x fp0,fp6                         ; more: the circle as wide as the chord, as far round as
        fdiv.l  #2,fp6                          ; the rise goes: half its angle 2 atan(√(s / (c − s)))
        fmove.l #1,fp5
        fatan.x fp5,fp5
        fmul.l  #4,fp5                          ; (all the way round: π)
        fmove.x fp0,fp7
        fsub.x  fp1,fp7
        fcmp.d  #0.01,fp7
        fble    .have
        fmove.x fp1,fp5
        fdiv.x  fp7,fp5
        fsqrt.x fp5,fp5
        fatan.x fp5,fp5
        fadd.x  fp5,fp5
.have:  cmp.w   #1,arc_n                        ; several lines: the last one's ends are so much lower
        beq.s   .set
        subq.w  #1,d0
        bmi.s   .set
        fcos.x  fp5,fp7                         ; (more than half round: they are not)
        fcmp.l  #0,fp7
        fbge    .lower
        fmove.l #0,fp7
.lower: fmul.d  arc_e,fp7
        fmove.d arc_s,fp1
        fsub.x  fp7,fp1
        bra     .rise
.set:   fmove.d fp6,arc_ro
        fmove.d fp5,arc_phi
        moveq   #0,d0                           ; its centre: under the frame's middle (a bowl: over it)
        move.w  FR_W(a2),d0
        fmove.l d0,fp4
        fdiv.l  #2,fp4
        moveq   #0,d0
        move.w  FR_X(a2),d0
        fadd.l  d0,fp4
        fmove.d fp4,arc_mx
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        fmove.l d0,fp4
        tst.w   arc_sgn
        bmi.s   .bowl
        fadd.x  fp2,fp4                         ; an arch: its top an ascent under the frame's
        fadd.x  fp6,fp4
        bra.s   .centre
.bowl:  moveq   #0,d0                           ; a bowl: its bottom a descent over the frame's
        move.w  FR_H(a2),d0
        fadd.l  d0,fp4
        fsub.x  fp3,fp4
        fadd.x  fp2,fp4
        fsub.x  fp6,fp4
.centre:
        fmove.d fp4,arc_my
        move.l  (sp)+,d0
        rts

; The place D0 along the arc arc_use made ready (from its line's start, tenths of a mm, 16.16) → FP1 and FP2 where
; it is on the page (tenths of a mm) and FP0 how the line is turned there (radians, as the clock goes).
; FP3 and FP4 are not kept
arc_where:
        tst.w   arc_sgn
        beq     path_where
        fmove.l d0,fp0
        fdiv.l  #65536,fp0
        fdiv.d  arc_r,fp0
        fsub.d  arc_phi,fp0                     ; how far round it is from the arc's middle: as the
        fmove.d arc_r,fp3                       ; clock goes (a bowl: against it), radians
        tst.w   arc_sgn
        bpl.s   .over
        fneg.x  fp0,fp0
        fneg.x  fp3,fp3
.over:  fsin.x  fp0,fp1
        fmul.x  fp3,fp1
        fadd.d  arc_mx,fp1
        fcos.x  fp0,fp2
        fmul.x  fp3,fp2
        fneg.x  fp2,fp2
        fadd.d  arc_my,fp2
        rts

; The letter D2 with the pen at D3 (its line starts at arc_x0) in a frame along its arc → D0 its pixel
; across and base_px its pixel down, gl_rot, gl_cos and gl_sin how it is turned. Its middle is on the
; arc and it stands on the arc there, turned to the nearest ARC_STEP (so that a letter drawn is found
; again: glyph_cell), and the frame's own turn (arc_fa) turns it and its place too
arc_pen:
        movem.l d1-d5,-(sp)
        move.l  d2,d0
        jsr     advance
        move.l  d0,d4                           ; D4 its width
        lsr.l   #1,d0
        add.l   d3,d0
        sub.l   arc_x0,d0                       ; its middle, along the arc from the arc's start
        bsr     arc_where                       ; → FP0 how it is turned there, FP1 and FP2 where that is
        fmove.x fp0,fp3                         ; how it is turned (tenths of a degree, anticlockwise):
        fmul.d  #-572.9577951308232,fp3         ; to the nearest step
        fmove.l fp3,d1
        add.l   #3600+(ARC_STEP/2),d1
        divu.w  #ARC_STEP,d1
        mulu.w  #ARC_STEP,d1
        move.l  d1,d5                           ; D5 that + 3600
        fmove.l lay_rise,fp4                    ; (a raised letter: so far above the arc, a lowered one below)
        fdiv.l  #65536,fp4
        fsin.x  fp0,fp3
        fmul.x  fp4,fp3
        fadd.x  fp3,fp1
        fcos.x  fp0,fp3
        fmul.x  fp4,fp3
        fsub.x  fp3,fp2
        move.l  d5,d0                           ; its origin: half its width back along its baseline,
        sub.l   #3600,d0                        ; as it is turned
        fmove.l d0,fp3
        fdiv.d  #-572.9577951308232,fp3
        fmove.l d4,fp4
        fdiv.l  #131072,fp4
        fcos.x  fp3,fp5
        fmul.x  fp4,fp5
        fsub.x  fp5,fp1
        fsin.x  fp3,fp5
        fmul.x  fp4,fp5
        fsub.x  fp5,fp2
        fmul.l  #65536,fp1
        fmul.l  #65536,fp2
        fmove.l fp1,d0
        fmove.l fp2,d1
        tst.w   arc_fa                          ; the frame turned: its place turned with it
        beq.s   .still
        move.w  arc_fc,gl_cos
        move.w  arc_fs,gl_sin
        jsr     turn_du
.still: move.l  d0,-(sp)
        move.l  d1,d0
        jsr     px_y
        move.w  d0,base_px
        moveq   #0,d0
        move.w  d5,d0
        add.w   arc_fa,d0
        divu.w  #3600,d0
        clr.w   d0
        swap    d0
        move.w  d0,gl_rot
        jsr     sincos10
        move.w  d1,gl_cos
        move.w  d2,gl_sin
        move.l  (sp)+,d0
        jsr     px_x
        movem.l (sp)+,d1-d5
        rts

; Letter D0 of gl_font at gl_em, turned gl_rot → A1 where its place in the pool + 1 is kept (0 there:
; not drawn yet): in the table of its font, size and turn (find_slot); but a letter along an arc, each
; turned its own way, in a list of their own (arc_list; full, all the letters drawn are forgotten)
glyph_cell:
        tst.w   arc_on
        bne.s   .arc
        jsr     find_slot
        lea     SL_TABLE(a1,d0.w*4),a1
        rts
.arc:   movem.l d1-d3,-(sp)
        move.w  gl_font,d1
        or.w    gl_hol,d1
        swap    d1
        move.w  gl_rot,d1                       ; D1 its font and its turn
        move.l  gl_em,d2
.again: lea     arc_list,a1
        move.w  ac_n,d3
        bra.s   .next
.each:  cmp.l   AC_KEY(a1),d1
        bne.s   .step
        cmp.l   AC_EM(a1),d2
        bne.s   .step
        cmp.w   AC_GLYPH(a1),d0
        beq.s   .found
.step:  lea     AC_SIZE(a1),a1
.next:  dbf     d3,.each
        cmp.w   #AC_MAX,ac_n                    ; not among them: one more (A1 is after the last)
        blo.s   .new
        jsr     flush_glyphs
        bra.s   .again
.new:   move.l  d1,AC_KEY(a1)
        move.l  d2,AC_EM(a1)
        move.w  d0,AC_GLYPH(a1)
        clr.l   AC_AT(a1)
        addq.w  #1,ac_n
.found: lea     AC_AT(a1),a1
        movem.l (sp)+,d1-d3
        rts

; ---- … or along a curve of its own ----
; FR_CURVE 3: from its first point to its fourth (FR_PATH), the two between pulling it: a cubic curve, made
; into CV_N straight pieces (cv_tab). arc_sgn is 0 then, and arc_set, arc_use, arc_where and arc_near as
; for an arc, of one line

; Frame A2's curve made ready: cv_tab, its length (arc_len)
path_set:
        movem.l d0-d2/a0-a1,-(sp)
        clr.w   arc_sgn
        move.w  #1,arc_n
        lea     FR_PATH(a2),a0
        lea     cv_co,a1                        ; across: x = ((a t + b) t + c) t + d
        moveq   #0,d0
        move.w  FR_X(a2),d0
        moveq   #0,d1
        move.w  FR_W(a2),d1
        bsr     .poly
        moveq   #0,d0                           ; down
        move.w  FR_Y(a2),d0
        moveq   #0,d1
        move.w  FR_H(a2),d1
        addq.l  #2,a0
        bsr     .poly
        lea     cv_tab,a1
        fmove.l #0,fp7                          ; FP7 how long it is so far
        moveq   #0,d2
.each:  fmove.l d2,fp0                          ; FP0 t
        fdiv.l  #CV_N,fp0
        lea     cv_co,a0
        bsr     .at
        fmove.d fp1,CV_X(a1)
        bsr     .at
        fmove.d fp1,CV_Y(a1)
        tst.l   d2
        beq.s   .put
        fmove.d CV_X(a1),fp1
        fsub.d  CV_X-CV_SIZE(a1),fp1
        fmul.x  fp1,fp1
        fmove.d CV_Y(a1),fp2
        fsub.d  CV_Y-CV_SIZE(a1),fp2
        fmul.x  fp2,fp2
        fadd.x  fp2,fp1
        fsqrt.x fp1,fp1
        fadd.x  fp1,fp7
.put:   fmove.d fp7,CV_S(a1)
        lea     CV_SIZE(a1),a1
        addq.l  #1,d2
        cmp.l   #CV_N,d2
        ble.s   .each
        fmul.l  #65536,fp7
        fmove.l fp7,d0
        cmp.l   #ARC_MIN<<16,d0                 ; (all of its points in one: as a dot)
        bge.s   .long
        move.l  #ARC_MIN<<16,d0
.long:  move.l  d0,arc_len
        movem.l (sp)+,d0-d2/a0-a1
        rts
.at:    fmove.d (a0)+,fp1                       ; (what A0's four numbers are at t: FP1)
        fmul.x  fp0,fp1
        fadd.d  (a0)+,fp1
        fmul.x  fp0,fp1
        fadd.d  (a0)+,fp1
        fmul.x  fp0,fp1
        fadd.d  (a0)+,fp1
        rts
.poly:  bsr.s   .point                          ; (four points of A0's, every other word: FP0 to FP3)
        fmove.x fp4,fp0
        bsr.s   .point
        fmove.x fp4,fp1
        bsr.s   .point
        fmove.x fp4,fp2
        bsr.s   .point
        fmove.x fp4,fp3
        lea     -16(a0),a0
        fmove.x fp1,fp4                         ; a = p3 − p0 + 3 (p1 − p2)
        fsub.x  fp2,fp4
        fmul.l  #3,fp4
        fadd.x  fp3,fp4
        fsub.x  fp0,fp4
        fmove.d fp4,(a1)+
        fmove.x fp0,fp4                         ; b = 3 (p0 − 2 p1 + p2)
        fsub.x  fp1,fp4
        fsub.x  fp1,fp4
        fadd.x  fp2,fp4
        fmul.l  #3,fp4
        fmove.d fp4,(a1)+
        fmove.x fp1,fp4                         ; c = 3 (p1 − p0)
        fsub.x  fp0,fp4
        fmul.l  #3,fp4
        fmove.d fp4,(a1)+
        fmove.d fp0,(a1)+                       ; d = p0
        rts
.point: move.w  (a0),d2                         ; (D0 the frame's edge, D1 how long its side is)
        addq.l  #4,a0
        ext.l   d2
        fmove.l d2,fp4
        fmul.l  d1,fp4
        fdiv.l  #PATH_ONE,fp4
        fadd.l  d0,fp4
        rts

; arc_where's: the place D0 along the curve → FP0, FP1, FP2 (before its start and after its end: straight on)
path_where:
        movem.l d0/a0,-(sp)
        fmove.l d0,fp0
        fdiv.l  #65536,fp0
        lea     cv_tab+CV_SIZE,a0               ; the piece it is on: A0 its end
        moveq   #CV_N-2,d0
.find:  fcmp.d  CV_S(a0),fp0
        fble    .here
        lea     CV_SIZE(a0),a0
        dbf     d0,.find
.here:  fmove.d CV_S(a0),fp3
        fsub.d  CV_S-CV_SIZE(a0),fp3
        fsub.d  CV_S-CV_SIZE(a0),fp0
        fcmp.l  #0,fp3
        fbgt    .long
        fmove.l #1,fp3
.long:  fdiv.x  fp3,fp0                         ; FP0 how much of the piece
        fmove.d CV_X(a0),fp3                    ; FP3 how far the piece goes across, FP2 down
        fsub.d  CV_X-CV_SIZE(a0),fp3
        fmove.d CV_Y(a0),fp2
        fsub.d  CV_Y-CV_SIZE(a0),fp2
        fmove.x fp0,fp1
        fmul.x  fp3,fp1
        fadd.d  CV_X-CV_SIZE(a0),fp1
        fmul.x  fp2,fp0
        fadd.d  CV_Y-CV_SIZE(a0),fp0
        fmove.d fp0,cv_y
        bsr     atan2                           ; how it is turned there
        fmove.d cv_y,fp2
        movem.l (sp)+,d0/a0
        rts

; arc_near's: the point FP6, FP7 and the one line A1 of the curve → FP0 how far along it, FP1 how far from it
path_near:
        movem.l d0/a0,-(sp)
        fmove.l LN_ASC(a1),fp0                  ; the letters' middle, so far over the curve
        fdiv.l  #65536,fp0
        fmove.l LN_AD(a1),fp1
        fdiv.l  #131072,fp1
        fsub.x  fp1,fp0
        fmove.d fp0,cv_m
        fmove.l #$7FFFFFFF,fp0
        fmove.d fp0,cv_best
        fmove.l #0,fp0
        fmove.d fp0,cv_at
        lea     cv_tab,a0
        moveq   #CV_N-1,d0
.each:  fmove.d CV_S+CV_SIZE(a0),fp4            ; FP4 the piece's length
        fsub.d  CV_S(a0),fp4
        fcmp.d  #0.0001,fp4
        fblt    .next
        fmove.d CV_X+CV_SIZE(a0),fp2            ; FP2, FP3 which way it goes
        fsub.d  CV_X(a0),fp2
        fdiv.x  fp4,fp2
        fmove.d CV_Y+CV_SIZE(a0),fp3
        fsub.d  CV_Y(a0),fp3
        fdiv.x  fp4,fp3
        fmove.x fp6,fp0                         ; how far over it the point is, from the letters' middle
        fsub.d  CV_X(a0),fp0
        fmul.x  fp3,fp0
        fmove.x fp7,fp1
        fsub.d  CV_Y(a0),fp1
        fmul.x  fp2,fp1
        fsub.x  fp1,fp0
        fsub.d  cv_m,fp0
        fmul.x  fp0,fp0
        fmove.d fp0,cv_y
        fmove.x fp6,fp0                         ; and how far along it
        fsub.d  CV_X(a0),fp0
        fmul.x  fp2,fp0
        fmove.x fp7,fp1
        fsub.d  CV_Y(a0),fp1
        fmul.x  fp3,fp1
        fadd.x  fp1,fp0
        fmove.x fp0,fp1                         ; (FP1 no further than its ends)
        fcmp.l  #0,fp1
        fbge    .from
        fmove.l #0,fp1
.from:  fcmp.x  fp4,fp1
        fble    .to
        fmove.x fp4,fp1
.to:    fsub.x  fp1,fp0
        fmul.x  fp0,fp0
        fadd.d  cv_y,fp0
        fcmp.d  cv_best,fp0
        fbge    .next
        fmove.d fp0,cv_best
        fadd.d  CV_S(a0),fp1
        fmove.d fp1,cv_at
.next:  lea     CV_SIZE(a0),a0
        dbf     d0,.each
        fmove.d cv_best,fp1
        fsqrt.x fp1,fp1
        fmove.d cv_at,fp0
        movem.l (sp)+,d0/a0
        rts

; A frame read from a file (A2): its curve one there is
path_valid:
        cmp.b   #3,FR_CURVE(a2)
        blo.s   .done
        beq.s   path_give
        clr.b   FR_CURVE(a2)
.done:  rts

; Frame A2, put along a curve of its own: the curve it had, or one like a wave
path_give:
        movem.l d0/a0-a1,-(sp)
        lea     FR_PATH(a2),a0
        moveq   #3,d0
.any:   tst.l   (a0)+
        bne.s   .done
        dbf     d0,.any
        lea     FR_PATH(a2),a0
        lea     path_wave,a1
        moveq   #3,d0
.each:  move.l  (a1)+,(a0)+
        dbf     d0,.each
.done:  movem.l (sp)+,d0/a0-a1
        rts
path_wave:
        dc.w    PATH_ONE/50,(PATH_ONE*13)/20,PATH_ONE/3,-PATH_ONE/10
        dc.w    (PATH_ONE*2)/3,(PATH_ONE*13)/10,(PATH_ONE*49)/50,PATH_ONE/2

; Whether frame A2 has a curve whose points can be dragged → Z clear if it has
path_has:
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .no
        cmp.b   #3,FR_CURVE(a2)
        bne.s   .no
        tst.b   FR_LOCK(a2)
        bne.s   .no
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; Point D0 (0–3) of frame A2's curve → D1, D2 its pixel on the canvas, turned with the frame
path_px:
        movem.l d0/d3/a0,-(sp)
        and.l   #3,d0
        lea     FR_PATH(a2),a0
        move.w  2(a0,d0.l*4),d3
        move.w  (a0,d0.l*4),d0
        ext.l   d0
        ext.l   d3
        moveq   #0,d1
        move.w  FR_W(a2),d1
        muls.l  d1,d0
        lsl.l   #2,d0                           ; (÷ PATH_ONE, × 65536)
        moveq   #0,d1
        move.w  FR_X(a2),d1
        swap    d1
        add.l   d1,d0
        moveq   #0,d1
        move.w  FR_H(a2),d1
        muls.l  d3,d1
        lsl.l   #2,d1
        moveq   #0,d3
        move.w  FR_Y(a2),d3
        swap    d3
        add.l   d3,d1
        jsr     is_turned
        beq.s   .level
        movem.l d1,-(sp)
        jsr     turn_of
        jsr     turn_set
        movem.l (sp)+,d1
        jsr     turn_du
.level: jsr     px_x
        move.l  d0,d3
        move.l  d1,d0
        jsr     px_y
        move.l  d0,d2
        move.l  d3,d1
        movem.l (sp)+,d0/d3/a0
        rts

; The frame chosen (A2), if its text lies along a curve of its own: its points, dragged by, each of the two
; between with a line to the end it pulls
path_draw:
        movem.l d0-d7/a0,-(sp)
        bsr     path_has
        beq     .done
        moveq   #0,d7
.arm:   move.l  d7,d0                           ; from its first point to the second, its last to the third
        bsr     path_px
        move.l  d1,d3
        move.l  d2,d4
        moveq   #1,d0
        eor.l   d7,d0
        bsr     path_px
        move.l  #C_ACCENT,d0
        moveq   #0,d6
        jsr     dash_line
        addq.l  #2,d7
        cmp.l   #2,d7
        beq.s   .arm
        moveq   #0,d7
.point: move.l  d7,d0
        bsr     path_px
        subq.l  #HANDLE/2,d1
        subq.l  #HANDLE/2,d2
        moveq   #HANDLE,d3
        moveq   #HANDLE,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        move.l  d7,d0                           ; (the two that pull: hollow)
        subq.l  #1,d0
        cmp.l   #1,d0
        bhi.s   .next
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
.next:  addq.l  #1,d7
        cmp.l   #4,d7
        blo.s   .point
.done:  movem.l (sp)+,d0-d7/a0
        rts

; The press on a point of the chosen frame's curve: it is dragged from now on → Z clear if it was
path_press:
        movem.l d0-d4/a2,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        bsr     path_has
        beq.s   .no
        moveq   #3,d4
.each:  move.l  d4,d0
        bsr     path_px
        sub.w   press_x,d1
        sub.w   press_y,d2
        move.w  d1,d3
        bpl.s   .ax
        neg.w   d3
.ax:    cmp.w   #HANDLE,d3
        bgt.s   .next
        move.w  d2,d3
        bpl.s   .ay
        neg.w   d3
.ay:    cmp.w   #HANDLE,d3
        ble.s   .this
.next:  dbf     d4,.each
.no:    moveq   #0,d0
        bra.s   .done
.this:  move.w  d4,path_i
        move.w  d1,path_dx                      ; (where it is from the pointer: so all the way)
        move.w  d2,path_dy
        move.w  #9,drag_mode
        moveq   #1,d0
.done:  movem.l (sp)+,d0-d4/a2
        rts

; … dragged (D1, D2 on the canvas): no further from the frame than its own width and height
path_drag:
        moveq   #0,d0
        move.w  sel,d0
        bmi.s   .same
        jsr     frame_at
        add.w   path_dx,d1
        add.w   path_dy,d2
        jsr     to_page
        jsr     unturned
        moveq   #0,d3
        move.w  FR_X(a2),d3
        moveq   #0,d4
        move.w  FR_W(a2),d4
        bsr.s   .part
        move.w  d1,d5
        swap    d5
        move.l  d2,d1
        move.w  FR_Y(a2),d3
        move.w  FR_H(a2),d4
        bsr.s   .part
        move.w  d1,d5
        moveq   #0,d0
        move.w  path_i,d0
        lea     FR_PATH(a2),a0
        cmp.l   (a0,d0.l*4),d5
        beq.s   .same
        move.l  d5,(a0,d0.l*4)
        clr.w   lay_ok
        jmp     changed
.same:  jmp     none
.part:  sub.l   d3,d1                           ; (D1 from the edge D3, of a side D4 long: as FR_PATH has it)
        muls.l  #PATH_ONE,d1
        divs.l  d4,d1
        cmp.l   #-PATH_ONE,d1
        bge.s   .low
        move.l  #-PATH_ONE,d1
.low:   cmp.l   #(2*PATH_ONE)-1,d1
        ble.s   .high
        move.l  #(2*PATH_ONE)-1,d1
.high:  rts

; Along an Arch, Along a Bowl, Along a Curve (D1: 1, 2, 3): the text frame chosen has its line along that arc or
; curve; chosen again, as any other frame
curve_set:
        tst.w   sel
        bmi.s   .none
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .none
        cmp.b   FR_CURVE(a2),d1
        bne.s   .set
        moveq   #0,d1
.set:   move.b  d1,FR_CURVE(a2)
        beq.s   .laid
        cmp.b   #3,d1                           ; (a curve of its own: it starts where the curve does)
        bne.s   .arc
        bsr     path_give
        bra.s   .laid
.arc:
        moveq   #0,d0                           ; (its text set left: centred on the arc instead)
        move.w  sel,d0
        jsr     head_of
        jsr     frame_at
        tst.b   FR_ALIGN(a2)
        bne.s   .laid
        move.b  #1,FR_ALIGN(a2)
.laid:  clr.w   lay_ok
        jmp     changed
.none:  jmp     beep_none

; ── Underlined ───────────────────────────────────────────────────────────────

; A run of letters underlined alike (bold, italic, raised or lowered as each other, chosen or not as
; each other) has
; one line: the font's own underscore, drawn under it from where the run starts to where it ends, as
; many as it takes, each half its width on from the one before and the last ending where the run does.
; They lie over each other, and a piece is drawn only where there is less of the ink (draw_glyph,
; under_max), so its soft edge takes nothing from the one under it. It is a letter as any other: turned
; with a turned frame, each on the arc where an arc has it, in the ink of its letters, printed as
; letters are. A font with no underscore has no line; a run shorter than one has it in its middle.

; Drawing a text frame, the letter at byte D1 of the text A4 at the pen D3: underlined, and no run
; open → one from here (under_on, under_x0; under_sty its style, under_sel whether it is chosen)
under_mark:
        movem.l d0/a0,-(sp)
        move.l  a4,a0
        add.l   #STY,a0
        moveq   #0,d0
        move.b  (a0,d1.l),d0
        btst    #2,d0
        beq.s   .done
        tst.w   under_on                        ; (its run goes on: under_flush saw to that)
        bne.s   .done
        move.w  #1,under_on
        move.l  d3,under_x0
        move.b  d0,under_sty
        bsr.s   under_chosen
        move.b  d0,under_sel
.done:  movem.l (sp)+,d0/a0
        rts

; The letter at byte D1 is among those chosen → D0 (−1, or 0)
under_chosen:
        cmp.l   sel_lo,d1
        blo.s   .not
        cmp.l   sel_hi,d1
        bhs.s   .not
        moveq   #-1,d0
        rts
.not:   moveq   #0,d0
        rts

; … and at the next letter (byte D1 of the text A4, D5 its line's end, the pen D3 there): the run open
; goes on if that letter is underlined as its letters are; else its line is drawn, up to here, in the
; font and ink of the letter before. Nothing is changed but under_on
under_flush:
        tst.w   under_on
        beq     .none
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d7                           ; D7: the next letter has a line too, of another font
        cmp.l   d5,d1
        bhs.s   .ends
        move.l  a4,a0
        add.l   #STY,a0
        moveq   #0,d2
        move.b  (a0,d1.l),d2
        btst    #2,d2
        beq.s   .ends
        bsr.s   under_chosen
        cmp.b   under_sel,d0
        bne.s   .ends
        cmp.b   under_sty,d2
        beq     .goes
        moveq   #1,d7
.ends:  clr.w   under_on
        move.l  d3,d4                           ; D4 where it ends
        moveq   #'_',d0
        jsr     glyph_of
        move.l  d0,d2                           ; D2 the underscore
        bmi     .goes
        jsr     adv_plain
        move.l  d0,d5                           ; D5 its width
        ble     .goes
        tst.b   d7
        beq.s   .ramp
        asr.l   #1,d0                           ; (half a piece on under the next run, so that nothing
        add.l   d0,d4                           ; shows between the two lines)
.ramp:  move.l  ramp_at,a0                      ; how much of the ink each colour of its ramp is
        lea     under_rev,a1
        moveq   #1,d0
.level: moveq   #0,d1
        move.b  (a0,d0.w),d1
        move.b  d0,(a1,d1.w)
        addq.w  #1,d0
        cmp.w   #16,d0
        bls.s   .level
        move.w  #1,under_max
        move.l  under_x0,d3
        move.l  d4,d6
        sub.l   d5,d6                           ; D6 the last one's place
        cmp.l   d3,d6
        bge.s   .each
        add.l   d3,d6                           ; shorter than one: one, in its middle
        asr.l   #1,d6
        bra.s   .last
.each:  cmp.l   d6,d3
        bge.s   .last
        bsr.s   .one
        move.l  d5,d0
        asr.l   #1,d0
        add.l   d0,d3
        bra.s   .each
.last:  move.l  d6,d3
        bsr.s   .one
        clr.w   under_max
        move.l  ramp_at,a0                      ; (the colours' levels: none again)
        lea     under_rev,a1
        moveq   #16,d0
.clear: moveq   #0,d1
        move.b  (a0,d0.w),d1
        clr.b   (a1,d1.w)
        subq.w  #1,d0
        bne.s   .clear
.goes:  movem.l (sp)+,d0-d7/a0-a4
.none:  rts
.one:   jsr     pen_px                          ; (D3 across, D2 the letter → D0, base_px)
        jmp     draw_plain

; Underline (Cmd+U), Superscript, Subscript: D5 the style's bit, D6 the bits it takes the place of (its
; own; a raised letter is not a lowered one too). Typing: the letters chosen, all of them as the first
; is not, or the ones typed next; else all the letters of the text frame chosen's text
toggle_under:
        moveq   #LS_UNDER,d5
        moveq   #LS_UNDER,d6
        bra.s   toggle_ls
toggle_super:
        moveq   #LS_SUPER,d5
        bra.s   toggle_lift
toggle_sub:
        moveq   #LS_SUB,d5
toggle_lift:
        moveq   #LS_SUPER+LS_SUB,d6
toggle_ls:
        not.b   d6                              ; D6 the bits kept
        moveq   #0,d0
        move.w  editing,d0
        bmi.s   .frame
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        jsr     sel_range                       ; → D0 the first's byte, D1 the one after the last's
        beq.s   .next
        add.l   #STY,a0
        add.l   d0,a0
        sub.l   d0,d1                           ; D1 how many
        bra.s   .turn
.next:  jsr     type_style                      ; → D4 as the next letter would be typed
        move.b  d4,d2
        eor.b   d5,d2
        and.b   d5,d2
        and.b   d6,d4
        or.b    d2,d4
        move.b  d4,ty_style
        move.w  cur,ty_at
        move.w  editing,ty_fr
        jmp     redraw
.frame: moveq   #0,d0
        move.w  sel,d0
        bmi.s   .none
        jsr     head_of
        jsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .none
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        beq.s   .none
        jsr     text_of
        add.l   #STY,a0
.turn:  move.b  (a0),d2
        eor.b   d5,d2
        and.b   d5,d2                           ; D2 the bit as theirs is to be
.each:  jsr     sty_turn2                       ; (but a line feed's)
        subq.l  #1,d1
        bne.s   .each
        clr.w   lay_ok                          ; (a raised letter is narrower: laid out again)
        jmp     changed
.none:  jmp     beep_none

; The Text menu's ticks of Underline, Superscript and Subscript. Typing: as the first of the letters
; chosen is, or as the next typed would be; else as the first letter of the text frame chosen's text
ls_ticks:
        movem.l d0-d1/d4/a0/a2/a4,-(sp)
        and.w   #$FFFF-MENU_CHECKED,mi_under
        and.w   #$FFFF-MENU_CHECKED,mi_super
        and.w   #$FFFF-MENU_CHECKED,mi_sub
        moveq   #0,d0
        move.w  editing,d0
        bpl.s   .typing
        move.w  sel,d0
        bmi.s   .done
        jsr     head_of
        jsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .done
        tst.w   FR_LEN(a2)
        beq.s   .done
        jsr     text_of
        add.l   #STY,a0
        move.b  (a0),d4
        bra.s   .have
.typing:
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        jsr     sel_range
        beq.s   .next
        add.l   #STY,a0
        move.b  (a0,d0.l),d4
        bra.s   .have
.next:  jsr     type_style                      ; → D4
.have:  btst    #2,d4
        beq.s   .level
        or.w    #MENU_CHECKED,mi_under
.level: btst    #3,d4
        beq.s   .low
        or.w    #MENU_CHECKED,mi_super
.low:   btst    #4,d4
        beq.s   .done
        or.w    #MENU_CHECKED,mi_sub
.done:  movem.l (sp)+,d0-d1/d4/a0/a2/a4
        rts

; ── Raised and lowered ───────────────────────────────────────────────────────

; A raised letter (a superscript) and a lowered one (a subscript) are five eighths as large as their
; frame's letters, on a baseline of their own: LIFT_UP thousandths of the frame's em higher, or
; LIFT_DOWN lower. letter_font sets it for each letter as it sets its font, so a letter is measured,
; drawn, turned and laid along an arc as small as it is: lay_k (advance) and gl_em (get_glyph) are the
; frame's own (lay_k0, gl_em0) or five eighths of them, lay_rise how far up its baseline is (tenths of
; a mm, 16.16; pen_px, rise_px, arc_pen), lay_lift which of them is set.

; No letter raised or lowered: the frame's own size (frame_font, em_of)
lift_none:
        clr.w   lay_lift
        clr.l   lay_rise
        move.l  lay_k0,lay_k
        move.l  gl_em0,gl_em
        rts

; The letters from here on raised (D0: LS_SUPER), lowered (LS_SUB) or neither (0)
lift_set:
        tst.w   d0
        bne.s   .lift
        bsr.s   lift_none
        move.l  d0,-(sp)                        ; (a level frame's letters: on its line's baseline again)
        move.l  base_du,d0
        jsr     px_y
        move.w  d0,base_px
        move.l  (sp)+,d0
        rts
.lift:  move.l  d1,-(sp)
        move.w  d0,lay_lift
        move.l  lay_k0,d1
        btst    #3,d0
        beq.s   .down
        mulu.l  #LIFT_UP,d1
        bra.s   .rise
.down:  mulu.l  #LIFT_DOWN,d1
        neg.l   d1
.rise:  move.l  d1,lay_rise
        move.l  lay_k0,d1
        mulu.l  #5,d1
        lsr.l   #3,d1
        move.l  d1,lay_k
        move.l  gl_em0,d1
        mulu.l  #5,d1
        lsr.l   #3,d1
        move.l  d1,gl_em
        move.l  (sp)+,d1
        rts

; The pen of a raised or lowered letter in a level frame: D3 across → D0 its pixel across, base_px
; its own baseline's pixel down (pen_px)
rise_px:
        move.l  base_du,d0
        sub.l   lay_rise,d0
        jsr     px_y
        move.w  d0,base_px
        move.l  d3,d0
        jmp     px_x

; ── Sizes and fonts of letters' own ──────────────────────────────────────────
; A letter's style has in its bits 5–7 (LS_LOOK) which of its text's seven looks it is in (0: the
; frame's own size and font); a look (FR_LOOKS of the text's first frame, two bytes) is a font's family
; + 1 and a size in points, each 0 where the frame's own is meant, so that such letters follow the
; frame's. lay_look is the look the letters are measured and drawn in now, lay_fam its family (which
; style_font takes the font of), lay_k0 and gl_em0 its size; a line is as tall as the largest of its
; letters (line_tall: LN_ASC, LN_AD, LN_H).

; Look D0 (a style's bits) of the text whose first frame is A2 → D1 its points, D2 its family
look_vals:
        move.l  d0,-(sp)
        and.w   #LS_LOOK,d0
        lsr.w   #5,d0
        moveq   #0,d1
        move.w  FR_PT(a2),d1
        moveq   #0,d2
        move.b  FR_FONT(a2),d2
        subq.w  #1,d0
        bmi.s   .have
        tst.b   FR_LOOKS(a2,d0.w*2)
        beq.s   .size
        move.b  FR_LOOKS(a2,d0.w*2),d2
        subq.b  #1,d2
.size:  tst.b   FR_LOOKS+1(a2,d0.w*2)
        beq.s   .have
        moveq   #0,d1
        move.b  FR_LOOKS+1(a2,d0.w*2),d1
.have:  cmp.w   #NFAM,d2
        blo.s   .done
        moveq   #0,d2
.done:  move.l  (sp)+,d0
        rts

; The letters from here on in look D0 (a style's bits; 0: the frame's own size and font), A2 their
; text's first frame: lay_k0 and gl_em0 its size, lay_fam its family and the font of that; raised or
; lowered as they were
look_set:
        movem.l d0-d2,-(sp)
        and.w   #LS_LOOK,d0
        move.w  d0,lay_look
        bsr.s   look_vals
        move.l  d1,d0
        mulu.l  #PT_DU,d0
        divu.l  #1000,d0
        move.l  d0,lay_k0
        move.l  d1,d0
        jsr     pt_em
        move.l  d0,gl_em0
        cmp.w   lay_fam,d2
        beq.s   .lift
        move.w  d2,lay_fam
        move.w  lay_cur,d0
        jsr     style_font
.lift:  move.w  lay_lift,d0
        bsr     lift_set
        movem.l (sp)+,d0-d2
        rts

; Line A1 of the text A4 (D6 its length, A2 its first frame): as tall as the largest of its letters
; → LN_ASC, LN_AD, LN_H. A line of none: as the line feed that ends it (the text's end: the letter
; before it; a text of none: the frame's own)
line_tall:
        movem.l d0-d1/d5/d7/a0,-(sp)
        clr.l   LN_ASC(a1)
        clr.l   LN_AD(a1)
        clr.l   LN_H(a1)
        moveq   #0,d1
        move.w  LN_START(a1),d1
        moveq   #0,d5
        move.w  LN_END(a1),d5
        cmp.l   d5,d1
        blo.s   .some
        move.l  d1,d5                           ; none: one byte, the line feed's or the one before
        addq.l  #1,d5
        cmp.l   d6,d1
        blo.s   .some
        moveq   #0,d0
        tst.l   d1
        beq.s   .one
        subq.l  #1,d1
        move.l  d1,d5
        addq.l  #1,d5
.some:  move.l  a4,a0
        add.l   #STY,a0
        moveq   #-1,d7                          ; D7 the look measured last
.each:  move.b  (a4,d1.l),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0                         ; (a letter's later bytes: as its first)
        beq.s   .next
        moveq   #0,d0
        move.b  (a0,d1.l),d0
        and.w   #LS_LOOK,d0
        cmp.w   d7,d0
        beq.s   .next
        move.w  d0,d7
        bsr.s   look_tall
.next:  addq.l  #1,d1
        cmp.l   d5,d1
        blo.s   .each
        tst.l   LN_H(a1)                        ; (nothing but later bytes: the frame's own)
        bne.s   .done
        moveq   #0,d0
.one:   bsr.s   look_tall
.done:  jsr     par_lead                        ; (as far from the next as its paragraph has its lines)
        movem.l (sp)+,d0-d1/d5/d7/a0
        rts

; Look D0's letters' sizes, where they are the largest so far of line A1: LN_ASC, LN_AD, LN_H
look_tall:
        movem.l d0/a3,-(sp)
        cmp.w   lay_look,d0
        beq.s   .same
        bsr     look_set
.same:  tst.w   lay_cur                         ; (its family's own letters': not a bold font's)
        beq.s   .own
        moveq   #0,d0
        jsr     style_font
.own:   move.l  lay_font,a3
        moveq   #0,d0
        move.w  FN_ASC(a3),d0
        mulu.l  lay_k0,d0
        cmp.l   LN_ASC(a1),d0
        bls.s   .asc
        move.l  d0,LN_ASC(a1)
.asc:   moveq   #0,d0
        move.w  FN_ASC(a3),d0
        add.w   FN_DESC(a3),d0
        mulu.l  lay_k0,d0
        cmp.l   LN_AD(a1),d0
        bls.s   .ad
        move.l  d0,LN_AD(a1)
.ad:    moveq   #0,d0
        move.w  FN_ASC(a3),d0
        add.w   FN_DESC(a3),d0
        add.w   FN_GAP(a3),d0
        mulu.l  lay_k0,d0
        cmp.l   LN_H(a1),d0
        bls.s   .h
        move.l  d0,LN_H(a1)
.h:     movem.l (sp)+,d0/a3
        rts

; Typing: the look (a style's bits) of the first of the letters chosen, or of those typed next
; → D0 its points, D1 its family
look_now:
        movem.l d2/d4/a0/a2/a4,-(sp)
        moveq   #0,d0
        move.w  editing,d0
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        jsr     sel_range
        beq.s   .next
        add.l   #STY,a0
        moveq   #0,d4
        move.b  (a0,d0.l),d4
        bra.s   .have
.next:  jsr     type_style                      ; → D4
.have:  move.l  d4,d0
        bsr     look_vals
        move.l  d1,d0
        move.l  d2,d1
        movem.l (sp)+,d2/d4/a0/a2/a4
        rts

; Typing: the size D0 (points; −1: as it is) and the font's family D1 (−1: as it is) for the
; letters chosen, or for those typed next. No look left for them: a beep, and the foot says so
look_put:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d6                           ; D6 the size, D7 the family
        move.l  d1,d7
        moveq   #0,d0
        move.w  editing,d0
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        move.l  a0,a3
        add.l   #STY,a3                         ; A3 its letters' styles
        jsr     sel_range
        beq.s   .next
        move.l  d0,d4                           ; D4 the byte, D5 after the last
        move.l  d1,d5
        moveq   #-1,d3                          ; D3 the look turned last, D2 what it became
.each:  moveq   #0,d0
        move.b  (a3,d4.l),d0
        and.w   #LS_LOOK,d0
        cmp.w   d3,d0
        beq.s   .put
        move.w  d0,d3
        bsr     look_turn
        bmi.s   .full
        move.w  d0,d2
.put:   and.b   #$FF-LS_LOOK,(a3,d4.l)
        or.b    d2,(a3,d4.l)
        addq.l  #1,d4
        cmp.l   d5,d4
        blo.s   .each
        bsr     looks_tidy                      ; (the looks none of its letters are in any more: free again)
        bra.s   .laid
.next:  jsr     type_style                      ; → D4 as the next letter would be typed
        move.l  d4,d0
        and.w   #LS_LOOK,d0
        bsr     look_turn
        bmi.s   .full
        and.b   #$FF-LS_LOOK,d4
        or.b    d0,d4
        move.b  d4,ty_style
        move.w  cur,ty_at
        move.w  editing,ty_fr
        bra.s   .done
.full:  jsr     beep
        move.l  #txt_looksfull,msg
.laid:  jsr     edited
        jsr     dirty
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Look D0 (a style's bits) with the size D6 and the family D7 put on it (−1: as it is) → D0 the
; look that is (a style's bits): one the text has, or a new one of its seven; −1, N set: none left
look_turn:
        movem.l d1-d3/a0,-(sp)
        lsr.w   #5,d0
        moveq   #0,d1                           ; D1 its family + 1, D2 its points (0: the frame's)
        moveq   #0,d2
        subq.w  #1,d0
        bmi.s   .size
        move.b  FR_LOOKS(a2,d0.w*2),d1
        move.b  FR_LOOKS+1(a2,d0.w*2),d2
.size:  tst.l   d6
        bmi.s   .fam
        move.l  d6,d2
        cmp.w   FR_PT(a2),d2
        bne.s   .fam
        moveq   #0,d2
.fam:   tst.l   d7
        bmi.s   .find
        move.l  d7,d1
        addq.l  #1,d1
        cmp.b   FR_FONT(a2),d7
        bne.s   .find
        moveq   #0,d1
.find:  moveq   #0,d0
        move.w  d1,d3
        or.w    d2,d3
        beq.s   .done                           ; the frame's own both: none
        lea     FR_LOOKS(a2),a0
.same:  addq.w  #1,d0
        cmp.b   (a0),d1
        bne.s   .not
        cmp.b   1(a0),d2
        beq.s   .found
.not:   addq.l  #2,a0
        cmp.w   #NLOOKS,d0
        blo.s   .same
        bsr.s   look_free                       ; → D0 one free (1–7), or 0
        beq.s   .none
        move.b  d1,FR_LOOKS-2(a2,d0.w*2)
        move.b  d2,FR_LOOKS-1(a2,d0.w*2)
.found: lsl.w   #5,d0
.done:  movem.l (sp)+,d1-d3/a0
        tst.l   d0
        rts
.none:  moveq   #-1,d0
        bra.s   .done

; A look of the text A4 (A3 its styles, A2 its first frame) that is free → D0 (1–7; 0, Z set:
; none): one never taken, or the first that no letter of the text, nor the next typed, is in
look_free:
        movem.l d1-d2,-(sp)
        moveq   #1,d0
.empty: tst.w   FR_LOOKS-2(a2,d0.w*2)
        beq.s   .done
        addq.w  #1,d0
        cmp.w   #NLOOKS,d0
        bls.s   .empty
        bsr.s   looks_used                      ; → D2
        moveq   #1,d0
.unused:
        btst    d0,d2
        beq.s   .free
        addq.w  #1,d0
        cmp.w   #NLOOKS,d0
        bls.s   .unused
        moveq   #0,d0
        bra.s   .done
.free:  clr.w   FR_LOOKS-2(a2,d0.w*2)
.done:  movem.l (sp)+,d1-d2
        tst.w   d0
        rts

; The looks of the text (A3 its styles, A2 its first frame) that a letter of it, or the next typed
; in it, is in → D2 a bit for each (bit 1 – 7)
looks_used:
        movem.l d1/d3/a0,-(sp)
        moveq   #0,d2
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        move.l  a3,a0
        bra.s   .count
.used:  moveq   #0,d3
        move.b  (a0)+,d3
        lsr.b   #5,d3
        bset    d3,d2
.count: dbf     d1,.used
        move.w  ty_fr,d3                        ; (the next typed: while the cursor is where it was chosen)
        cmp.w   editing,d3
        bne.s   .done
        move.w  ty_at,d3
        cmp.w   cur,d3
        bne.s   .done
        moveq   #0,d3
        move.b  ty_style,d3
        lsr.b   #5,d3
        bset    d3,d2
.done:  movem.l (sp)+,d1/d3/a0
        rts

; … and those none is in: free again
looks_tidy:
        movem.l d0/d2,-(sp)
        bsr.s   looks_used
        moveq   #1,d0
.each:  btst    d0,d2
        bne.s   .next
        clr.w   FR_LOOKS-2(a2,d0.w*2)
.next:  addq.w  #1,d0
        cmp.w   #NLOOKS,d0
        bls.s   .each
        movem.l (sp)+,d0/d2
        rts

; Frame A2 read from a file: its looks as they may be (a family the page has, a size letters have)
looks_valid:
        movem.l d0-d1/a0,-(sp)
        lea     FR_LOOKS(a2),a0
        moveq   #NLOOKS-1,d1
.each:  cmp.b   #NFAM,(a0)
        bls.s   .fam
        clr.b   (a0)
.fam:   moveq   #0,d0
        move.b  1(a0),d0
        beq.s   .next
        cmp.b   #PT_MIN,d0
        bhs.s   .low
        move.b  #PT_MIN,1(a0)
.low:   cmp.b   #PT_MAX,d0
        bls.s   .next
        move.b  #PT_MAX,1(a0)
.next:  addq.l  #2,a0
        dbf     d1,.each
        clr.w   FR_LOOKS+(2*NLOOKS)(a2)
        movem.l (sp)+,d0-d1/a0
        rts

; ── Shapes and dashes ────────────────────────────────────────────────────────

; More of its menu (M_MORE and on): a rectangle's shape, a frame's lines
menu_more:
        cmp.w   #M_PARA,d1
        bhs     para_cmd
        tst.w   sel
        bpl.s   .has
.nope:  jmp     beep_none
.has:   cmp.w   #M_ALIGN,d1
        blo.s   .shapes
        cmp.w   #M_GROUP,d1
        blo     align_frames
        beq     group
        cmp.w   #M_UNGROUP,d1
        beq     ungroup
        cmp.w   #M_LOCK,d1
        beq     lock_toggle
        jmp     none
.shapes:
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        cmp.w   #M_DASH,d1
        bhs.s   .dash
        cmp.b   #K_BOX,FR_KIND(a2)              ; Shape: a rectangle's
        bne.s   .nope
        sub.w   #M_SHAPE,d1
        cmp.b   FR_SHAPE(a2),d1
        beq.s   .same
        move.b  d1,FR_SHAPE(a2)
        jmp     changed
.dash:  cmp.w   #M_DASH+2,d1
        bhi.s   .same
        cmp.b   #K_BOX,FR_KIND(a2)              ; Line Style: a rectangle's, a line's
        blo.s   .nope
        sub.w   #M_DASH,d1
        cmp.b   FR_DASH(a2),d1
        beq.s   .same
        move.b  d1,FR_DASH(a2)
        jmp     changed
.same:  jmp     none

; The Shape and Line Style menus' ticks: as the frame chosen is
more_ticks:
        bsr     at_par                          ; (the Paragraph menu's)
        and.w   #$FFFF-MENU_CHECKED,mi_spread
        tst.w   spread
        beq.s   .single
        or.w    #MENU_CHECKED,mi_spread
.single:
        movem.l d0/a0/a2,-(sp)
        lea     mi_shape,a0
        and.w   #$FFFF-MENU_CHECKED,(a0)
        and.w   #$FFFF-MENU_CHECKED,6(a0)
        and.w   #$FFFF-MENU_CHECKED,12(a0)
        lea     mi_dash,a0
        and.w   #$FFFF-MENU_CHECKED,(a0)
        and.w   #$FFFF-MENU_CHECKED,6(a0)
        and.w   #$FFFF-MENU_CHECKED,12(a0)
        and.w   #$FFFF-MENU_CHECKED,mi_lock
        tst.w   sel
        bmi.s   .done
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        tst.b   FR_LOCK(a2)
        beq.s   .free
        or.w    #MENU_CHECKED,mi_lock
.free:  cmp.b   #K_BOX,FR_KIND(a2)
        blo.s   .done
        moveq   #0,d0
        move.b  FR_DASH(a2),d0
        mulu.w  #6,d0
        or.w    #MENU_CHECKED,(a0,d0.w)
        cmp.b   #K_BOX,FR_KIND(a2)
        bne.s   .done
        lea     mi_shape,a0
        moveq   #0,d0
        move.b  FR_SHAPE(a2),d0
        mulu.w  #6,d0
        or.w    #MENU_CHECKED,(a0,d0.w)
.done:  movem.l (sp)+,d0/a0/a2
        rts

; The rectangle being dragged by a corner made as high as it is wide (the shorter of the two), the
; corner across from the one dragged where it was
square_it:
        movem.l d0-d3,-(sp)
        moveq   #0,d0
        move.w  FR_W(a2),d0
        moveq   #0,d1
        move.w  FR_H(a2),d1
        move.l  d0,d2                           ; D2 its side
        cmp.l   d1,d2
        bls.s   .side
        move.l  d1,d2
.side:  moveq   #0,d3
        move.w  orig_x,d3                       ; across: the edge that stays (as drag has it)
        cmp.w   #3,drag_mode
        beq.s   .fx
        btst    #0,drag_corner+1
        bne.s   .fx
        add.w   orig_w,d3
.fx:    cmp.w   FR_X(a2),d3                     ; it reaches left of that: its left a side from it
        beq.s   .xs
        sub.l   d2,d3
        move.w  d3,FR_X(a2)
.xs:    move.w  d2,FR_W(a2)
        moveq   #0,d3
        move.w  orig_y,d3                       ; down: the same
        cmp.w   #3,drag_mode
        beq.s   .fy
        btst    #1,drag_corner+1
        bne.s   .fy
        add.w   orig_h,d3
.fy:    cmp.w   FR_Y(a2),d3
        beq.s   .ys
        sub.l   d2,d3
        move.w  d3,FR_Y(a2)
.ys:    move.w  d2,FR_H(a2)
        movem.l (sp)+,d0-d3
        rts

; A frame's dashes, from its lines' width D0 (pixels): sh_on a dash, sh_per a dash and its gap (0:
; whole lines). Dashed: three widths, two between; dotted: one, one between
dash_set:
        movem.l d0-d1,-(sp)
        clr.l   sh_per
        tst.b   FR_DASH(a2)
        beq.s   .done
        move.l  #DASH_MIN,d1                    ; no finer than of lines half a millimetre wide (a
        mulu.l  scale,d1                        ; pixel at least)
        add.l   #$8000,d1
        clr.w   d1
        swap    d1
        cmp.l   d1,d0
        bhs.s   .wide
        move.l  d1,d0
.wide:  tst.l   d0
        bne.s   .some
        moveq   #1,d0
.some:  move.l  d0,sh_on
        move.l  d0,d1
        add.l   d0,d1
        cmp.b   #2,FR_DASH(a2)
        beq.s   .set
        mulu.l  #3,d0
        move.l  d0,sh_on
        add.l   d1,d0
        move.l  d0,d1
.set:   move.l  d1,sh_per
.done:  movem.l (sp)+,d0-d1
        rts

; A line's dashes: D0 the step along it (of draw_line's) → D0 = 0 in a gap
line_gap:
        tst.l   sh_per
        bne.s   .dashes
        moveq   #1,d0
        rts
.dashes:
        movem.l d1-d2,-(sp)
        mulu.l  lw_s,d0                         ; how far along it, in pixels
        divu.l  lw_t,d0
        move.l  sh_per,d2
        divul.l d2,d1:d0
        moveq   #0,d0
        cmp.l   sh_on,d1
        bhs.s   .gap
        moveq   #1,d0
.gap:   movem.l (sp)+,d1-d2
        rts

; A rectangle of another shape (FR_SHAPE: 1 rounded corners, 2 an ellipse) or with lines of dashes
; (FR_DASH): its ground and its lines, a row of pixels at a time; its lines are what is between its
; shape and the same shape their width in
draw_shape:
        movem.l d0-d7/a0-a1,-(sp)
        jsr     lw_px
        move.l  d0,sh_lw
        bsr     dash_set
        moveq   #-1,d5                          ; its ground (−1: none), its lines' colour
        moveq   #0,d0
        move.b  FR_FILL(a2),d0
        beq.s   .ng
        subq.l  #1,d0
        jsr     col_value
.ng:    move.l  d5,sh_ground
        moveq   #0,d0
        move.b  FR_INK(a2),d0
        jsr     col_value
        move.l  d5,sh_ink
        jsr     fr_rect
        movem.l d1-d4,sh_o
        moveq   #0,d5                           ; its corners' radius: half its shorter side at most
        cmp.b   #1,FR_SHAPE(a2)
        bne.s   .rad
        move.l  #ROUND_R,d5
        mulu.l  scale,d5
        add.l   #$8000,d5
        clr.w   d5
        swap    d5
        move.l  d3,d0
        sub.l   d1,d0
        asr.l   #1,d0
        cmp.l   d0,d5
        ble.s   .rw
        move.l  d0,d5
.rw:    move.l  d4,d0
        sub.l   d2,d0
        asr.l   #1,d0
        cmp.l   d0,d5
        ble.s   .rh
        move.l  d0,d5
.rh:    tst.l   d5
        bpl.s   .rad
        moveq   #0,d5
.rad:   move.l  d5,sh_rad
        move.l  d2,d6                           ; D6 the row, D7 where the rows end: in the clip
        move.w  clip_t,d0
        ext.l   d0
        cmp.l   d0,d6
        bge.s   .top
        move.l  d0,d6
.top:   move.l  d4,d7
        move.w  clip_b,d0
        ext.l   d0
        cmp.l   d0,d7
        ble.s   .row
        move.l  d0,d7
.row:   cmp.l   d7,d6
        bge     .done
        movem.l sh_o,d1-d4
        move.l  sh_rad,d5
        bsr     shape_row
        cmp.l   d3,d1
        bge     .next
        move.l  d1,sh_l
        move.l  d3,sh_r
        move.l  sh_ground,d5                    ; its ground: all of the row (under its dashes too)
        bmi.s   .lines
        move.l  d6,d2
        move.l  d6,d4
        addq.l  #1,d4
        jsr     fill_px
.lines: move.l  sh_lw,d0
        beq     .next
        movem.l sh_o,d1-d4                      ; the shape its lines' width in: on this row its
        add.l   d0,d1                           ; lines are left and right of that
        add.l   d0,d2
        sub.l   d0,d3
        sub.l   d0,d4
        cmp.l   d3,d1
        bge.s   .all
        cmp.l   d2,d6
        blt.s   .all
        cmp.l   d4,d6
        bge.s   .all
        move.l  sh_rad,d5
        sub.l   d0,d5
        bpl.s   .inner
        moveq   #0,d5
.inner: bsr     shape_row
        cmp.l   d3,d1
        bge.s   .all
        move.l  d3,-(sp)
        move.l  d1,d3                           ; left of it
        move.l  sh_l,d1
        bsr     ink_span
        move.l  (sp)+,d1                        ; right of it
        move.l  sh_r,d3
        bsr     ink_span
        bra.s   .next
.all:   move.l  sh_l,d1                         ; (none of that on this row: its lines all across)
        move.l  sh_r,d3
        bsr     ink_span
.next:  addq.l  #1,d6
        bra     .row
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; A shape's row: D1 left, D2 top, D3 right, D4 bottom of its rectangle, D5 its corners' radius, D6
; the row; frame A2's shape → D1 where it begins on that row, D3 where it ends (D1 ≥ D3: not there)
shape_row:
        move.l  d0,-(sp)
        cmp.b   #2,FR_SHAPE(a2)
        beq     .ellipse
        tst.l   d5                              ; (a rectangle, or no radius: its sides straight)
        beq     .done
        fmove.l d6,fp0
        fadd.d  #0.5,fp0                        ; FP0 the row's middle
        fmove.l d5,fp2                          ; FP2 the radius
        fmove.l d2,fp1
        fadd.x  fp2,fp1
        fsub.x  fp0,fp1                         ; FP1 how far above the top corners' middle it is
        fcmp.l  #0,fp1
        fbgt    .in
        fmove.l d4,fp3                          ; … or below the bottom corners'
        fsub.x  fp2,fp3
        fmove.x fp0,fp1
        fsub.x  fp3,fp1
        fcmp.l  #0,fp1
        fble    .done
.in:    fmul.x  fp1,fp1
        fmove.x fp2,fp3
        fmul.x  fp2,fp3
        fsub.x  fp1,fp3                         ; r² − that²
        fcmp.l  #0,fp3
        fbge    .root
        fmove.l #0,fp3
.root:  fsqrt.x fp3,fp3
        fsub.x  fp3,fp2                         ; the corner takes this much off each side
        fmove.l fp2,d0
        add.l   d0,d1
        sub.l   d0,d3
        bra     .done
.ellipse:
        fmove.l d6,fp0
        fadd.d  #0.5,fp0
        move.l  d2,d0
        add.l   d4,d0
        fmove.l d0,fp1
        fdiv.l  #2,fp1
        fsub.x  fp1,fp0                         ; FP0 the row's middle from the ellipse's
        move.l  d4,d0
        sub.l   d2,d0
        fmove.l d0,fp1
        fdiv.l  #2,fp1
        fdiv.x  fp1,fp0                         ; … as a part of its half height
        fmul.x  fp0,fp0
        fmove.l #1,fp1
        fsub.x  fp0,fp1
        fcmp.l  #0,fp1
        fble    .none
        fsqrt.x fp1,fp1
        move.l  d3,d0
        sub.l   d1,d0
        fmove.l d0,fp2
        fdiv.l  #2,fp2
        fmul.x  fp2,fp1                         ; FP1 half its width on this row
        move.l  d1,d0
        add.l   d3,d0
        fmove.l d0,fp2
        fdiv.l  #2,fp2                          ; FP2 its middle across
        fmove.x fp2,fp3
        fsub.x  fp1,fp3
        fmove.l fp3,d1
        fadd.x  fp1,fp2
        fmove.l fp2,d3
        bra.s   .done
.none:  move.l  d1,d3
.done:  move.l  (sp)+,d0
        rts

; The row D6 from D1 to D3 (not included) in the lines' colour; of dashes: where a dash is
ink_span:
        movem.l d0-d5,-(sp)
        cmp.l   d3,d1
        bge.s   .done
        move.l  d6,d2
        move.l  d6,d4
        addq.l  #1,d4
        move.l  sh_ink,d5
        tst.l   sh_per
        bne.s   .dashes
        jsr     fill_px
        bra.s   .done
.dashes:
        move.w  clip_l,d0                       ; (no more pixels asked about than are seen)
        ext.l   d0
        cmp.l   d0,d1
        bge.s   .cl
        move.l  d0,d1
.cl:    move.w  clip_r,d0
        ext.l   d0
        cmp.l   d0,d3
        ble.s   .cr
        move.l  d0,d3
.cr:    move.l  d3,sh_e
.each:  cmp.l   sh_e,d1
        bge.s   .done
        bsr     dash_at
        tst.l   d0
        beq.s   .gap
        move.l  d1,d3
        addq.l  #1,d3
        jsr     fill_px
.gap:   addq.l  #1,d1
        bra.s   .each
.done:  movem.l (sp)+,d0-d5
        rts

; The pixel D1 across on the row D6 of the shape being drawn (sh_o) → D0 ≠ 0 if a dash is there:
; along its top or bottom or down its sides, whichever it is nearer; round an ellipse by its angle
dash_at:
        movem.l d1-d5,-(sp)
        cmp.b   #2,FR_SHAPE(a2)
        beq.s   .round
        move.l  d1,d0
        sub.l   sh_o,d0                         ; D0 from its left
        move.l  sh_o+8,d2
        subq.l  #1,d2
        sub.l   d1,d2                           ; D2 from its right
        move.l  d6,d3
        sub.l   sh_o+4,d3                       ; D3 from its top
        move.l  sh_o+12,d4
        subq.l  #1,d4
        sub.l   d6,d4                           ; D4 from its bottom
        move.l  d0,d5                           ; D5 from the nearer side, D4 from the nearer of
        cmp.l   d2,d5                           ; its top and bottom
        ble.s   .h
        move.l  d2,d5
.h:     cmp.l   d3,d4
        ble.s   .v
        move.l  d3,d4
.v:     cmp.l   d5,d4
        blt.s   .along
        move.l  d3,d0                           ; (a side: down it)
.along: tst.l   d0
        bpl     .phase
        moveq   #0,d0
        bra     .phase
.round: move.l  sh_o,d0
        add.l   sh_o+8,d0
        fmove.l d0,fp1
        fdiv.l  #2,fp1
        fmove.l d1,fp0
        fadd.d  #0.5,fp0
        fsub.x  fp1,fp0                         ; FP0 across from its middle
        move.l  sh_o+8,d0
        sub.l   sh_o,d0
        fmove.l d0,fp2
        fdiv.l  #2,fp2                          ; FP2 half its width
        move.l  sh_o+4,d0
        add.l   sh_o+12,d0
        fmove.l d0,fp3
        fdiv.l  #2,fp3
        fmove.l d6,fp1
        fadd.d  #0.5,fp1
        fsub.x  fp3,fp1                         ; FP1 down from its middle
        move.l  sh_o+12,d0
        sub.l   sh_o+4,d0
        fmove.l d0,fp3
        fdiv.l  #2,fp3                          ; FP3 half its height
        fmove.x fp2,fp4
        fadd.x  fp3,fp4
        fdiv.l  #2,fp4                          ; FP4 how far a radian is round it, about
        fdiv.x  fp2,fp0
        fdiv.x  fp3,fp1
        fadd.d  #0.000001,fp0                   ; (never straight above its middle)
        fmove.x fp1,fp5
        fdiv.x  fp0,fp5
        fatan.x fp5,fp5                         ; its angle: −90 to 270 degrees
        fcmp.l  #0,fp0
        fbge    .east
        fadd.d  #3.14159265,fp5
.east:  fadd.d  #1.57079633,fp5
        fmul.x  fp4,fp5
        fmove.l fp5,d0
.phase: move.l  sh_per,d2
        divul.l d2,d1:d0                        ; D1 where in a dash and its gap
        moveq   #0,d0
        cmp.l   sh_on,d1
        bhs.s   .done
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d5
        rts

; ── Several frames chosen: as one, in a group, locked, aligned ──────────────

; None chosen besides the one of sel (picked all clear)
pick_none:
        movem.l d0/a0,-(sp)
        lea     picked,a0
        moveq   #MAX_FRAMES-1,d0
.clr:   clr.b   (a0)+
        dbf     d0,.clr
        movem.l (sp)+,d0/a0
        rts

; The frame of sel alone chosen
pick_only:
        movem.l d0/a0,-(sp)
        bsr     pick_none
        move.w  sel,d0
        bmi.s   .done
        lea     picked,a0
        move.b  #1,(a0,d0.w)
.done:  move.w  sel,pick_sel
        movem.l (sp)+,d0/a0
        rts

; Before every event: the frames chosen are frames there are, on the page shown; the frame of sel
; chosen some other way than by a press (a new one, one pasted, none): it alone
pick_tidy:
        movem.l d0/a0/a2,-(sp)
        move.w  sel,d0
        bmi.s   .alone
        cmp.w   pick_sel,d0
        beq.s   .valid
.alone: bsr     pick_only
        bra.s   .done
.valid: lea     picked,a0
        move.b  #1,(a0,d0.w)
        moveq   #0,d0
.each:  tst.b   (a0,d0.w)
        beq.s   .next
        cmp.w   sel,d0
        beq.s   .next
        jsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .drop
        jsr     on_page
        beq.s   .next
.drop:  clr.b   (a0,d0.w)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
.done:  movem.l (sp)+,d0/a0/a2
        rts

; A press on frame D0 (−1: beside them all): it is chosen, and its group with it; one of those chosen
; already: they stay chosen, to be dragged as one. With Shift it is chosen too, or no longer
pick_press:
        movem.l d0-d1/a0,-(sp)
        lea     picked,a0
        tst.l   d0
        bpl.s   .hit
        btst    #0,press_mods+1                 ; (beside them with Shift: as they were)
        bne.s   .done
        bsr     pick_none
        move.w  #-1,sel
        bra.s   .done
.hit:   btst    #0,press_mods+1
        bne.s   .shift
        tst.b   (a0,d0.w)
        bne.s   .first
        bsr     pick_none
.first: move.b  #1,(a0,d0.w)
        move.w  d0,sel
        bsr     pick_group
        bra.s   .done
.shift: tst.b   (a0,d0.w)
        beq.s   .first
        clr.b   (a0,d0.w)                       ; no longer; the first of them: another the first now
        cmp.w   sel,d0
        bne.s   .done
        moveq   #MAX_FRAMES-1,d1
.seek:  tst.b   (a0,d1.w)
        dbne    d1,.seek
        move.w  d1,sel
.done:  move.w  sel,pick_sel
        movem.l (sp)+,d0-d1/a0
        rts

; The frames of the group the frame of sel is of, on this page: chosen with it
pick_group:
        movem.l d0-d1/a0/a2,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        move.b  FR_GROUP(a2),d1
        beq.s   .done
        lea     picked,a0
        moveq   #0,d0
.each:  jsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        cmp.b   FR_GROUP(a2),d1
        bne.s   .next
        jsr     on_page
        bne.s   .next
        move.b  #1,(a0,d0.w)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
.done:  movem.l (sp)+,d0-d1/a0/a2
        rts

; Cmd+A (no text typed in): all the frames of the page shown chosen
pick_all:
        lea     picked,a0
        moveq   #0,d0
        moveq   #-1,d1                          ; D1 the highest of them: the first, if none is
.each:  jsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        jsr     on_page
        bne.s   .next
        move.b  #1,(a0,d0.w)
        move.l  d0,d1
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        tst.l   d1
        bmi.s   .none
        tst.w   sel
        bpl.s   .set
        move.w  d1,sel
.set:   move.w  sel,pick_sel
        jmp     redraw
.none:  jmp     none

; Cmd+A, Cmd+G, Shift+Cmd+G, Cmd+L with no text typed in (D2 the key, D3 what is held)
frames_key:
        cmp.w   #KEY_A,d2
        beq     pick_all
        cmp.w   #KEY_G,d2
        bne.s   .kl
        jsr     remember
        btst    #0,d3
        bne     ungroup
        bra     group
.kl:    cmp.w   #KEY_L,d2
        bne.s   .no
        jsr     remember
        bra     lock_toggle
.no:    jmp     none

; All the frames' places kept (orig_all), and the chosen one's (keep_orig), to move them from
keep_all:
        movem.l d0-d1/a0/a2,-(sp)
        tst.w   sel
        bmi.s   .all
        jsr     keep_orig
.all:   lea     orig_all,a0
        moveq   #0,d0
.each:  jsr     frame_at
        move.l  FR_X(a2),(a0)
        move.w  FR_TX(a2),d1                    ; (turned: where it is seen)
        add.w   d1,(a0)+
        move.w  FR_TY(a2),d1
        add.w   d1,(a0)+
        addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        movem.l (sp)+,d0-d1/a0/a2
        rts

; The others chosen moved as far as the frame of sel is from where it was (orig_x, orig_y), each from
; its own place then (orig_all) and kept on the page; the locked stay
move_others:
        movem.l d0-d6/a0-a2,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        move.w  FR_X(a2),d5
        add.w   FR_TX(a2),d5
        sub.w   orig_x,d5
        sub.w   orig_tx,d5
        ext.l   d5                              ; D5 across
        move.w  FR_Y(a2),d6
        add.w   FR_TY(a2),d6
        sub.w   orig_y,d6
        sub.w   orig_tx+2,d6
        ext.l   d6                              ; D6 down
        lea     picked,a0
        lea     orig_all,a1
        moveq   #0,d0
.each:  tst.b   (a0,d0.w)
        beq.s   .next
        cmp.w   sel,d0
        beq.s   .next
        jsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        tst.b   FR_LOCK(a2)
        bne.s   .next
        move.w  (a1,d0.w*4),d1
        ext.l   d1
        add.l   d5,d1
        move.w  2(a1,d0.w*4),d2
        ext.l   d2
        add.l   d6,d2
        jsr     place_at
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        movem.l (sp)+,d0-d6/a0-a2
        rts

; The frames chosen taken away, but the locked → D0 how many
delete_chosen:
        movem.l d1-d2/a0/a2,-(sp)
        lea     picked,a0
        moveq   #0,d2
        moveq   #0,d1
.each:  tst.b   (a0,d1.w)
        beq.s   .next
        move.l  d1,d0
        jsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .next
        tst.b   FR_LOCK(a2)
        bne.s   .next
        jsr     remove_frame
        clr.b   (a0,d1.w)
        addq.l  #1,d2
.next:  addq.w  #1,d1
        cmp.w   #MAX_FRAMES,d1
        blo.s   .each
        move.l  d2,d0
        movem.l (sp)+,d1-d2/a0/a2
        rts

; Group: the frames chosen (two at least) a group of their own, chosen and moved as one from now on
group:  lea     picked,a0
        moveq   #0,d0
        moveq   #0,d1                           ; D1 how many are chosen, D2 the highest group there is
        moveq   #0,d2
.count: jsr     frame_at
        tst.b   FR_KIND(a2)
        beq.s   .cnext
        cmp.b   FR_GROUP(a2),d2
        bhs.s   .low
        move.b  FR_GROUP(a2),d2
.low:   tst.b   (a0,d0.w)
        beq.s   .cnext
        addq.l  #1,d1
.cnext: addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .count
        cmp.l   #2,d1
        bhs.s   .some
        jmp     beep_none
.some:  cmp.b   #255,d2
        beq.s   .set
        addq.b  #1,d2
.set:   moveq   #0,d0
.each:  tst.b   (a0,d0.w)
        beq.s   .next
        jsr     frame_at
        move.b  d2,FR_GROUP(a2)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        jmp     changed

; Ungroup: the frames chosen of no group
ungroup:
        lea     picked,a0
        moveq   #0,d0
        moveq   #0,d1
.each:  tst.b   (a0,d0.w)
        beq.s   .next
        jsr     frame_at
        tst.b   FR_GROUP(a2)
        beq.s   .next
        clr.b   FR_GROUP(a2)
        moveq   #1,d1
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        tst.l   d1
        bne.s   .were
        jmp     none
.were:  jmp     changed

; Lock: the frames chosen kept where they are, or free again (all as the frame of sel is not now)
lock_toggle:
        moveq   #0,d0
        move.w  sel,d0
        bpl.s   .has
        jmp     beep_none
.has:   jsr     frame_at
        moveq   #1,d1
        tst.b   FR_LOCK(a2)
        beq.s   .to
        moveq   #0,d1
.to:    lea     picked,a0
        moveq   #0,d0
.each:  tst.b   (a0,d0.w)
        beq.s   .next
        jsr     frame_at
        move.b  d1,FR_LOCK(a2)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .each
        jmp     changed

; Align (D1 the menu's choice: left, centre, right, top, middle, bottom): the frames chosen to the
; left-most of their left edges, the middle of them all …; one frame alone: on the page
align_frames:
        sub.w   #M_ALIGN,d1
        move.w  d1,al_how
        lea     picked,a0
        move.l  #$7FFFFFFF,d4                   ; D4 … D7 what they all are within; D3 how many
        move.l  d4,d5
        moveq   #0,d6
        moveq   #0,d7
        moveq   #0,d3
        moveq   #0,d0
.box:   tst.b   (a0,d0.w)
        beq.s   .bnext
        jsr     frame_at
        addq.l  #1,d3
        moveq   #0,d1
        move.w  FR_X(a2),d1
        cmp.l   d1,d4
        ble.s   .bl
        move.l  d1,d4
.bl:    moveq   #0,d2
        move.w  FR_W(a2),d2
        add.l   d2,d1
        cmp.l   d1,d6
        bge.s   .br
        move.l  d1,d6
.br:    moveq   #0,d1
        move.w  FR_Y(a2),d1
        cmp.l   d1,d5
        ble.s   .bt
        move.l  d1,d5
.bt:    moveq   #0,d2
        move.w  FR_H(a2),d2
        add.l   d2,d1
        cmp.l   d1,d7
        bge.s   .bnext
        move.l  d1,d7
.bnext: addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo.s   .box
        cmp.l   #1,d3
        bhi.s   .several
        moveq   #0,d4                           ; one alone: on the page
        moveq   #0,d5
        move.l  page_wl,d6
        move.l  page_hl,d7
.several:
        moveq   #0,d0
.each:  tst.b   (a0,d0.w)
        beq     .next
        jsr     frame_at
        tst.b   FR_LOCK(a2)
        bne     .next
        moveq   #0,d1
        move.w  FR_W(a2),d1
        moveq   #0,d2
        move.w  FR_H(a2),d2
        move.w  al_how,d3
        cmp.w   #3,d3
        bhs.s   .down
        move.l  d4,d2                           ; across: D2 where its left goes
        tst.w   d3
        beq.s   .ax
        move.l  d6,d2
        sub.l   d1,d2
        cmp.w   #2,d3
        beq.s   .ax
        add.l   d4,d2
        asr.l   #1,d2
.ax:    tst.l   d2
        bpl.s   .axp
        moveq   #0,d2
.axp:   move.w  d2,FR_X(a2)
        bra.s   .next
.down:  move.l  d5,d1                           ; down: D1 where its top goes
        cmp.w   #3,d3
        beq.s   .ay
        move.l  d7,d1
        sub.l   d2,d1
        cmp.w   #5,d3
        beq.s   .ay
        add.l   d5,d1
        asr.l   #1,d1
.ay:    tst.l   d1
        bpl.s   .ayp
        moveq   #0,d1
.ayp:   move.w  d1,FR_Y(a2)
.next:  addq.w  #1,d0
        cmp.w   #MAX_FRAMES,d0
        blo     .each
        jmp     changed

; The status line's name of frame A2 (A0 its kind's): a rectangle of another shape by its own
shape_name:
        cmp.b   #K_BOX,FR_KIND(a2)
        bne.s   .done
        cmp.b   #1,FR_SHAPE(a2)
        blo.s   .done
        lea     txt_roundframe,a0
        beq.s   .done
        lea     txt_ellframe,a0
        move.l  d0,-(sp)
        move.w  FR_W(a2),d0
        cmp.w   FR_H(a2),d0
        movem.l (sp)+,d0
        bne.s   .done
        lea     txt_circframe,a0
.done:  rts

; … and after its place and size: that it is locked, of a group, and how many more are chosen
status_more:
        movem.l d0-d1/a0/a3,-(sp)
        tst.b   FR_LOCK(a2)
        beq.s   .free
        lea     txt_locked,a0
        jsr     append
.free:  tst.b   FR_GROUP(a2)
        beq.s   .single
        lea     txt_grouped,a0
        jsr     append
.single:
        lea     picked,a3
        moveq   #0,d0
        moveq   #MAX_FRAMES-1,d1
.count: tst.b   (a3)+
        beq.s   .cnext
        addq.l  #1,d0
.cnext: dbf     d1,.count
        subq.l  #1,d0
        ble.s   .done
        lea     txt_andmore,a0
        jsr     append
        jsr     number
        lea     txt_more,a0
        jsr     append
.done:  movem.l (sp)+,d0-d1/a0/a3
        rts

; ── A frame turned with the mouse ────────────────────────────────────────────

; The point D0, D1 (across, and up) seen from 0, 0 → D0 which way it is: tenths of a degree
; anticlockwise from the right (0–3599)
angle_of:
        movem.l d1-d7,-(sp)
        moveq   #0,d3
        move.l  d0,d4
        or.l    d1,d4
        beq.s   .none
.quad:  tst.l   d0                              ; turned back a quarter at a time until it is up to the
        ble.s   .back                           ; right
        tst.l   d1
        bge.s   .in
.back:  exg     d0,d1
        neg.l   d1
        add.l   #900,d3
        bra.s   .quad
.in:    move.l  d0,d6                           ; D6 across, D7 up
        move.l  d1,d7
        moveq   #0,d4                           ; between D4 and D5: halved until they are neighbours
        move.l  #900,d5
.half:  move.l  d5,d0
        sub.l   d4,d0
        cmp.l   #1,d0
        ble.s   .found
        lsr.l   #1,d0
        add.l   d4,d0
        jsr     sincos10
        ext.l   d1
        ext.l   d2
        muls.l  d7,d1
        muls.l  d6,d2
        cmp.l   d2,d1                           ; (up × cos − across × sin ≥ 0: it is further on)
        blt.s   .less
        move.l  d0,d4
        bra.s   .half
.less:  move.l  d0,d5
        bra.s   .half
.found: add.l   d4,d3
        cmp.l   #3600,d3
        blo.s   .none
        sub.l   #3600,d3
.none:  move.l  d3,d0
        movem.l (sp)+,d1-d7
        rts

; Which way the point D1, D2 on the canvas is from the middle of frame A2 → D0
pointer_angle:
        movem.l d1-d4,-(sp)
        move.l  d1,d3
        move.l  d2,d4
        jsr     turn_of
        jsr     turn_set
        move.l  rot_oy,d0
        jsr     px_y
        sub.l   d4,d0
        move.l  d0,d1
        move.l  rot_ox,d0
        jsr     px_x
        sub.l   d0,d3
        move.l  d3,d0
        bsr     angle_of
        movem.l (sp)+,d1-d4
        rts

; The handle frame A2 is turned by, off the middle of its top (or of its bottom, if there is no room
; on the view above it) → D1, D2 its middle on the canvas, D3, D4 where its line to it begins; Z set:
; it has none (locked, or a rectangle or a line)
turner_at:
        movem.l d0/d5-d7,-(sp)
        tst.b   FR_LOCK(a2)
        bne     .none
        cmp.b   #K_PICTURE,FR_KIND(a2)
        bhi     .none
        jsr     turn_of
        jsr     turn_set
        moveq   #0,d6
        move.w  FR_Y(a2),d6
        moveq   #TURN_AT,d7
.side:  move.l  rot_cx,d0
        move.l  d6,d1
        swap    d1
        jsr     turn_du
        jsr     px_x
        move.l  d0,d3
        move.l  d1,d0
        jsr     px_y
        move.l  d0,d4
        moveq   #14,d5
        move.w  gl_sin,d1
        muls.w  d7,d1
        neg.l   d1
        asr.l   d5,d1
        add.l   d3,d1
        move.w  gl_cos,d2
        muls.w  d7,d2
        neg.l   d2
        asr.l   d5,d2
        add.l   d4,d2
        tst.w   d7
        bmi.s   .has
        moveq   #HANDLE,d0                      ; on the view?
        add.w   view_y,d0
        cmp.l   d0,d2
        blt.s   .other
        moveq   #HANDLE,d0
        add.w   view_x,d0
        cmp.l   d0,d1
        blt.s   .other
        moveq   #-HANDLE,d0
        add.w   view_x,d0
        add.w   view_w,d0
        ext.l   d0
        cmp.l   d0,d1
        bgt.s   .other
        moveq   #-HANDLE,d0
        add.w   view_y,d0
        add.w   view_h,d0
        ext.l   d0
        cmp.l   d0,d2
        ble.s   .has
.other: add.w   FR_H(a2),d6
        moveq   #-TURN_AT,d7
        bra     .side
.has:   moveq   #1,d0
        bra.s   .done
.none:  moveq   #0,d0
.done:  movem.l (sp)+,d0/d5-d7
        rts

; … drawn: a ring on a stalk
draw_turner:
        movem.l d0-d6/a0,-(sp)
        bsr     turner_at
        beq     .done
        move.l  #C_ACCENT,d0
        moveq   #1,d6
        exg     d1,d3
        exg     d2,d4
        jsr     dash_line
        exg     d1,d3
        exg     d2,d4
        subq.l  #4,d1
        subq.l  #3,d2
        moveq   #8,d3
        moveq   #6,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        subq.l  #1,d2
        moveq   #6,d3
        moveq   #8,d4
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #2,d2
        moveq   #4,d3
        moveq   #4,d4
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d6/a0
        rts

; The corners' handles of frame A2, turned (tr_pts as turned_rect left them), in hd_col
turned_handles:
        movem.l d0-d5/d7/a0,-(sp)
        lea     tr_pts,a0
        moveq   #3,d7                           ; (the ROM answers in D0)
.each:  move.w  (a0)+,d1
        ext.l   d1
        subq.l  #HANDLE/2,d1
        move.w  (a0)+,d2
        ext.l   d2
        subq.l  #HANDLE/2,d2
        moveq   #HANDLE,d3
        moveq   #HANDLE,d4
        move.l  hd_col,d5
        rom     ROM_GFXFILL
        dbf     d7,.each
        movem.l (sp)+,d0-d5/d7/a0
        rts

; The press (press_x, press_y) on a corner of frame A2 as it is turned → D0 the corner (bit 0 right,
; bit 1 bottom), or −1
turned_corner:
        movem.l d1-d2/a0,-(sp)
        jsr     turn_points
        lea     tr_pts,a0
        moveq   #0,d2
.each:  move.w  (a0)+,d0
        sub.w   press_x,d0
        bpl.s   .ax
        neg.w   d0
.ax:    move.w  (a0)+,d1
        sub.w   press_y,d1
        bpl.s   .ay
        neg.w   d1
.ay:    cmp.w   #HANDLE,d0
        bgt.s   .next
        cmp.w   #HANDLE,d1
        ble.s   .hit
.next:  addq.w  #1,d2
        cmp.w   #4,d2
        blo.s   .each
        moveq   #-1,d0
        bra.s   .done
.hit:   move.w  d2,d0                           ; (round from the top left: 0 1 3 2)
        lsr.w   #1,d0
        eor.w   d2,d0
.done:  movem.l (sp)+,d1-d2/a0
        rts

; The press on the handle the frame chosen is turned by: turned with it from now on → Z clear if it was
turner_press:
        movem.l d0-d4/a2,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        bsr     turner_at
        beq.s   .no
        sub.w   press_x,d1
        bpl.s   .ax
        neg.w   d1
.ax:    sub.w   press_y,d2
        bpl.s   .ay
        neg.w   d2
.ay:    cmp.w   #HANDLE+1,d1
        bgt.s   .no
        cmp.w   #HANDLE+1,d2
        bgt.s   .no
        move.w  press_x,d1
        ext.l   d1
        move.w  press_y,d2
        ext.l   d2
        bsr     pointer_angle                   ; (its angle and the pointer's: so far apart)
        sub.w   FR_ANGLE(a2),d0
        bpl.s   .pos
        add.w   #3600,d0
.pos:   move.w  d0,turn_base
        move.w  #8,drag_mode
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d0-d4/a2
        rts

; … dragged (D1, D2 on the canvas): to whole degrees, a quarter's when it is near one; with Shift to
; every fifteenth
turner_drag:
        moveq   #0,d0
        move.w  sel,d0
        bmi     .same
        jsr     frame_at
        ext.l   d1
        ext.l   d2
        bsr     pointer_angle
        sub.w   turn_base,d0
        bpl.s   .pos
        add.w   #3600,d0
.pos:   and.l   #$FFFF,d0
        btst    #0,INP+INP_MODS+1
        beq.s   .fine
        add.l   #75,d0
        divu.w  #150,d0
        mulu.w  #150,d0
        bra.s   .round
.fine:  move.l  d0,d3                           ; within 3 degrees of a quarter
        add.l   #30,d3
        divu.w  #900,d3
        move.l  d3,d4
        swap    d4
        cmp.w   #60,d4
        bhi.s   .whole
        mulu.w  #900,d3
        move.l  d3,d0
        bra.s   .round
.whole: addq.l  #5,d0
        divu.w  #10,d0
        mulu.w  #10,d0
.round: cmp.l   #3600,d0
        blo.s   .in
        sub.l   #3600,d0
.in:    cmp.w   FR_ANGLE(a2),d0
        beq.s   .same
        move.w  d0,FR_ANGLE(a2)
        bsr     place_again
        jmp     changed
.same:  jmp     none

; Frame A2 put with its left at D1 and its top at D2 (signed; as it was before it was turned): on the
; page, or, turned, with its middle on it (what is then off the page of its own rectangle is in FR_TX
; and FR_TY)
place_at:
        movem.l d0-d4,-(sp)
        moveq   #0,d3
        move.w  FR_W(a2),d3
        move.l  page_wl,d4
        bsr.s   .one
        move.w  d1,FR_X(a2)
        move.w  d0,FR_TX(a2)
        move.l  d2,d1
        moveq   #0,d3
        move.w  FR_H(a2),d3
        move.l  page_hl,d4
        bsr.s   .one
        move.w  d1,FR_Y(a2)
        move.w  d0,FR_TY(a2)
        movem.l (sp)+,d0-d4
        rts
.one:   move.l  d1,d0                           ; D1, as long as D3, on the page's D4 → D1, D0 the rest
        tst.w   FR_ANGLE(a2)
        beq.s   .level
        move.l  d3,-(sp)
        lsr.l   #1,d3
        neg.l   d3
        cmp.l   d3,d0
        bge.s   .low
        move.l  d3,d0
.low:   add.l   d4,d3
        cmp.l   d3,d0
        ble.s   .high
        move.l  d3,d0
.high:  move.l  (sp)+,d3
        move.l  d0,d1
        jsr     keep_in
        sub.l   d1,d0
        rts
.level: jsr     keep_in
        moveq   #0,d0
        rts

; … where it is, its angle another
place_again:
        movem.l d1-d2,-(sp)
        move.w  FR_X(a2),d1
        add.w   FR_TX(a2),d1
        ext.l   d1
        move.w  FR_Y(a2),d2
        add.w   FR_TY(a2),d2
        ext.l   d2
        bsr     place_at
        movem.l (sp)+,d1-d2
        rts

; The frame chosen taken by its corner drag_corner: where the one across from it is kept (turn_fx,
; turn_fy; tenths of a mm, 16.16), for a frame turned
keep_corner:
        movem.l d0-d2/a2,-(sp)
        moveq   #0,d0
        move.w  sel,d0
        jsr     frame_at
        jsr     turn_of
        jsr     turn_set
        moveq   #0,d0
        move.w  FR_X(a2),d0
        moveq   #0,d1
        move.w  FR_Y(a2),d1
        btst    #0,drag_corner+1
        bne.s   .xs
        add.w   FR_W(a2),d0
.xs:    btst    #1,drag_corner+1
        bne.s   .ys
        add.w   FR_H(a2),d1
.ys:    swap    d0
        swap    d1
        jsr     turn_du
        move.l  d0,turn_fx
        move.l  d1,turn_fy
        movem.l (sp)+,d0-d2/a2
        rts

; Frame A2, turned, dragged to D1, D2 on the page: moved (drag_mode 1, the others chosen with it), or
; sized by a corner (2), the one across from it where it is
turned_drag:
        move.l  FR_X(a2),d6                     ; (as it was)
        move.l  FR_W(a2),d7
        move.l  FR_TX(a2),a3
        cmp.w   #1,drag_mode
        bne     .size
        sub.l   pg_x,d1
        move.w  orig_x,d0
        add.w   orig_tx,d0
        ext.l   d0
        add.l   d0,d1
        jsr     snap
        move.l  d1,d3
        move.l  d2,d1
        sub.l   pg_y,d1
        move.w  orig_y,d0
        add.w   orig_tx+2,d0
        ext.l   d0
        add.l   d0,d1
        jsr     snap
        move.l  d1,d2
        move.l  d3,d1
        bsr     place_at
        jsr     move_others
        bra     .seen
.size:  move.l  d1,d4                           ; D4, D5 the pointer from the corner that stays, in
        move.l  d2,d5                           ; sixteenths of a tenth of a mm
        jsr     turn_of
        jsr     turn_set
        lsl.l   #4,d4
        move.l  turn_fx,d0
        asr.l   #8,d0
        asr.l   #4,d0
        sub.l   d0,d4
        lsl.l   #4,d5
        move.l  turn_fy,d0
        asr.l   #8,d0
        asr.l   #4,d0
        sub.l   d0,d5
        move.w  gl_cos,d2
        ext.l   d2
        move.w  gl_sin,d3
        ext.l   d3
        move.l  d4,d1                           ; turned back: across and down in the frame itself
        muls.l  d2,d1
        move.l  d5,d0
        muls.l  d3,d0
        sub.l   d0,d1
        muls.l  d2,d5
        muls.l  d3,d4
        add.l   d4,d5
        moveq   #18,d0
        asr.l   d0,d1
        asr.l   d0,d5
        btst    #0,drag_corner+1
        bne.s   .wide
        neg.l   d1
.wide:  btst    #1,drag_corner+1
        bne.s   .high
        neg.l   d5
.high:  move.l  page_wl,d0
        bsr     .fit
        move.w  d1,FR_W(a2)
        move.l  d5,d1
        move.l  page_hl,d0
        bsr     .fit
        move.w  d1,FR_H(a2)
        btst    #0,INP+INP_MODS+1               ; (with Shift: as high as it is wide, the less of them)
        beq.s   .free
        cmp.w   FR_W(a2),d1
        bls.s   .less
        move.w  FR_W(a2),d1
.less:  move.w  d1,FR_W(a2)
        move.w  d1,FR_H(a2)
.free:  moveq   #0,d4                           ; half its width and height from that corner, turned:
        move.w  FR_W(a2),d4                     ; its middle
        lsl.l   #3,d4
        btst    #0,drag_corner+1
        bne.s   .right
        neg.l   d4
.right: moveq   #0,d5
        move.w  FR_H(a2),d5
        lsl.l   #3,d5
        btst    #1,drag_corner+1
        bne.s   .down
        neg.l   d5
.down:  move.l  d4,d1
        muls.l  d2,d1
        move.l  d5,d0
        muls.l  d3,d0
        add.l   d0,d1
        asr.l   #2,d1
        add.l   turn_fx,d1
        muls.l  d2,d5
        muls.l  d3,d4
        sub.l   d4,d5
        asr.l   #2,d5
        add.l   turn_fy,d5
        moveq   #0,d0                           ; … and from it its left and its top
        move.w  FR_W(a2),d0
        moveq   #15,d4
        lsl.l   d4,d0
        sub.l   d0,d1
        add.l   #$8000,d1
        swap    d1
        ext.l   d1
        moveq   #0,d0
        move.w  FR_H(a2),d0
        lsl.l   d4,d0
        sub.l   d0,d5
        add.l   #$8000,d5
        swap    d5
        ext.l   d5
        move.l  d5,d2
        bsr     place_at
.seen:  cmp.l   FR_W(a2),d7
        beq.s   .moved
        moveq   #0,d0
        move.w  sel,d0
        jsr     drop_pic
        jmp     changed
.moved: cmp.l   FR_X(a2),d6
        bne.s   .new
        cmp.l   FR_TX(a2),a3
        bne.s   .new
        jmp     none
.new:   jmp     changed
.fit:   jsr     snap                            ; D1 on a whole mm, no less than a frame can be, no more
        cmp.l   #MIN_SIZE,d1                    ; than D0
        bge.s   .least
        move.l  #MIN_SIZE,d1
.least: cmp.l   d0,d1
        ble.s   .most
        move.l  d0,d1
.most:  rts

; Frame A2's ground (FR_FILL), turned as it is: a row at a time, between its edges
turned_ground:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d0
        move.b  FR_FILL(a2),d0
        beq     .done
        subq.l  #1,d0
        jsr     col_value
        tst.w   printing
        beq.s   .seen
        clr.w   clip_l
        clr.w   clip_t
        move.w  cv_w,clip_r
        move.w  cv_h,clip_b
        bra.s   .open
.seen:  jsr     view_clip
.open:  jsr     turn_points
        bsr.s   quad_fill
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The four points of tr_pts (and the first again) filled with colour D5, in the clip
quad_fill:
        movem.l d0-d7/a0-a1,-(sp)
        lea     tr_pts,a0                       ; D6 its top row, D7 after its last
        move.w  2(a0),d6
        move.w  d6,d7
        moveq   #2,d0
.rows:  addq.l  #4,a0
        move.w  2(a0),d1
        cmp.w   d6,d1
        bge.s   .top
        move.w  d1,d6
.top:   cmp.w   d7,d1
        ble.s   .bottom
        move.w  d1,d7
.bottom:
        dbf     d0,.rows
        cmp.w   clip_t,d6
        bge.s   .ct
        move.w  clip_t,d6
.ct:    cmp.w   clip_b,d7
        ble.s   .row
        move.w  clip_b,d7
.row:   cmp.w   d7,d6
        bge     .done
        move.l  #$7FFF,tg_l                     ; where the row's middle crosses its edges
        move.l  #-$7FFF,tg_r
        lea     tr_pts,a0
        moveq   #3,d0
.edge:  move.w  (a0)+,d1
        move.w  (a0)+,d2
        move.w  (a0),d3
        move.w  2(a0),d4
        cmp.w   d2,d4
        beq.s   .next
        bgt.s   .way
        exg     d1,d3
        exg     d2,d4
.way:   cmp.w   d2,d6
        blt.s   .next
        cmp.w   d4,d6
        bge.s   .next
        sub.w   d2,d4
        ext.l   d4
        add.l   d4,d4
        sub.w   d1,d3
        move.w  d6,a1
        sub.w   d2,a1
        move.l  a1,d2
        add.l   d2,d2
        addq.l  #1,d2
        ext.l   d3
        muls.l  d2,d3
        divs.l  d4,d3
        ext.l   d1
        add.l   d3,d1
        cmp.l   tg_l,d1
        bge.s   .right
        move.l  d1,tg_l
.right: cmp.l   tg_r,d1
        ble.s   .next
        move.l  d1,tg_r
.next:  dbf     d0,.edge
        move.l  tg_l,d1
        move.l  tg_r,d3
        addq.l  #1,d3
        cmp.l   d3,d1
        bge.s   .rowed
        move.w  d6,d2
        ext.l   d2
        move.l  d2,d4
        addq.l  #1,d4
        jsr     fill_px
.rowed: addq.w  #1,d6
        bra     .row
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; ── A picture frame turned ───────────────────────────────────────────────────

; The picture A0 (D2 × D3 pixels of NovaOS's colours, 0 see-through, as draw_picture has made it to
; lie in the middle of frame A2) drawn turned about the frame's middle, if the frame is turned → Z
; clear if it was drawn here. Each pixel of the canvas it may reach is turned back to find the
; picture's pixel there; it is seen beyond the frame's own rectangle too
pic_turned:
        movem.l d0-d7/a0-a3,-(sp)
        jsr     turn_of
        beq     .not
        move.l  d2,pt_w
        move.l  d3,pt_h
        moveq   #0,d0
        move.w  d1,d0
        jsr     sincos10
        ext.l   d1
        ext.l   d2
        move.l  d1,pt_cos
        move.l  d2,pt_sin
        tst.w   printing
        beq.s   .seen
        clr.w   clip_l
        clr.w   clip_t
        move.w  cv_w,clip_r
        move.w  cv_h,clip_b
        bra.s   .open
.seen:  jsr     view_clip
.open:  moveq   #15,d7
        move.l  pt_w,d0                         ; half its width as it is turned: D5
        muls.l  pt_cos,d0
        bpl.s   .wc
        neg.l   d0
.wc:    move.l  pt_h,d4
        muls.l  pt_sin,d4
        bpl.s   .ws
        neg.l   d4
.ws:    add.l   d4,d0
        asr.l   d7,d0
        addq.l  #2,d0
        move.l  d0,d5
        move.l  pt_w,d0                         ; … and half its height: D6
        muls.l  pt_sin,d0
        bpl.s   .hs
        neg.l   d0
.hs:    move.l  pt_h,d4
        muls.l  pt_cos,d4
        bpl.s   .hc
        neg.l   d4
.hc:    add.l   d4,d0
        asr.l   d7,d0
        addq.l  #2,d0
        move.l  d0,d6
        jsr     turn_of                         ; (its middle moved, to lie off the page in part: so far)
        jsr     turn_set
        move.l  rot_ox,d0
        jsr     px_x
        move.l  d0,d1
        move.l  rot_cx,d0
        jsr     px_x
        sub.l   d0,d1
        add.l   d1,d1
        move.w  fr_l,d0
        ext.l   d0
        add.l   d1,d0
        move.w  fr_r,d1
        ext.l   d1
        add.l   d1,d0
        move.l  d0,pt_cx2
        asr.l   #1,d0
        move.l  d0,d1
        sub.l   d5,d1                           ; D1 the first pixel across, D3 after the last: in the clip
        move.l  d0,d3
        add.l   d5,d3
        move.w  clip_l,d0
        ext.l   d0
        cmp.l   d0,d1
        bge.s   .xl
        move.l  d0,d1
.xl:    move.w  clip_r,d0
        ext.l   d0
        cmp.l   d0,d3
        ble.s   .xr
        move.l  d0,d3
.xr:    move.l  rot_oy,d0
        jsr     px_y
        move.l  d0,d2
        move.l  rot_cy,d0
        jsr     px_y
        sub.l   d0,d2
        add.l   d2,d2
        move.w  fr_t,d0
        ext.l   d0
        add.l   d2,d0
        move.w  fr_b,d2
        ext.l   d2
        add.l   d2,d0
        move.l  d0,pt_cy2
        asr.l   #1,d0
        move.l  d0,d2
        sub.l   d6,d2                           ; D2 the first row, D4 after the last
        move.l  d0,d4
        add.l   d6,d4
        move.w  clip_t,d0
        ext.l   d0
        cmp.l   d0,d2
        bge.s   .yt
        move.l  d0,d2
.yt:    move.w  clip_b,d0
        ext.l   d0
        cmp.l   d0,d4
        ble.s   .yb
        move.l  d0,d4
.yb:    cmp.l   d3,d1
        bge     .drawn
        cmp.l   d4,d2
        bge     .drawn
        move.l  d1,pt_x0
        move.l  d3,pt_x1
        move.l  d4,pt_y1
        move.l  d1,d5                           ; the first pixel's middle from the frame's, in half
        add.l   d5,d5                           ; pixels: D5 across, D6 down
        addq.l  #1,d5
        sub.l   pt_cx2,d5
        move.l  d2,d6
        add.l   d6,d6
        addq.l  #1,d6
        sub.l   pt_cy2,d6
        move.l  d5,d0                           ; turned back (× 16384): across cos − down sin …
        muls.l  pt_cos,d0
        move.l  d6,d4
        muls.l  pt_sin,d4
        sub.l   d4,d0
        asr.l   #1,d0
        move.l  pt_w,d4                         ; (from the picture's left: half its width on)
        moveq   #13,d7
        lsl.l   d7,d4
        add.l   d4,d0
        move.l  d0,pt_rx
        move.l  d5,d0                           ; … and across sin + down cos
        muls.l  pt_sin,d0
        move.l  d6,d4
        muls.l  pt_cos,d4
        add.l   d4,d0
        asr.l   #1,d0
        move.l  pt_h,d4
        lsl.l   d7,d4
        add.l   d4,d0
        move.l  d0,pt_ry
        lea     inv,a3                          ; printed: how dark (as blit_dark)
        tst.w   colour
        beq.s   .row
        tst.w   pic_own
        bne.s   .row
        lea     inv_ramp,a3
.row:   cmp.l   pt_y1,d2
        bge     .drawn
        move.l  cv_base,a1
        move.l  d2,d0
        muls.l  cv_bpl,d0
        add.l   d0,a1
        move.l  pt_rx,d6
        move.l  pt_ry,d7
        move.l  pt_x0,d1
.col:   cmp.l   pt_x1,d1
        bge.s   .nextr
        move.l  d6,d0                           ; the picture's pixel there, if it has one
        bmi.s   .nc
        asr.l   #8,d0
        asr.l   #6,d0
        cmp.l   pt_w,d0
        bge.s   .nc
        move.l  d7,d4
        bmi.s   .nc
        asr.l   #8,d4
        asr.l   #6,d4
        cmp.l   pt_h,d4
        bge.s   .nc
        mulu.l  pt_w,d4
        add.l   d0,d4
        moveq   #0,d0
        move.b  (a0,d4.l),d0
        beq.s   .nc
        tst.w   printing
        beq.s   .put
        move.b  (a3,d0.w),d0
.put:   move.b  d0,(a1,d1.l)
.nc:    add.l   pt_cos,d6
        add.l   pt_sin,d7
        addq.l  #1,d1
        bra.s   .col
.nextr: move.l  pt_sin,d0
        sub.l   d0,pt_rx
        move.l  pt_cos,d0
        add.l   d0,pt_ry
        addq.l  #1,d2
        bra     .row
.drawn: movem.l (sp)+,d0-d7/a0-a3
        moveq   #1,d0                           ; (Z clear; D0 is draw_picture's to lose)
        rts
.not:   movem.l (sp)+,d0-d7/a0-a3
        cmp.l   d0,d0                           ; (Z set)
        rts

; ── Paragraphs ───────────────────────────────────────────────────────────────

; A text's paragraphs each have a format: how its lines are set (left, centred, right, justified), how
; far its first line and its left edge are in from its column's, how far apart its lines and its
; letters are, and whether its letters are hollow or shadowed. A text's first frame has eight of them
; (FR_PARS): the first is the frame's own, that of every paragraph that names no other (its lines set
; as FR_ALIGN says), and seven more, each in use (PF_USED) while a paragraph names it. The line feed
; before a paragraph names its format in the three lowest bits of its style (a line feed is not bold,
; italic or underlined: those bits are its paragraph's), FR_PAR0 the first paragraph's.

; The format D0 (0–7) of the text's first frame A2 → A0
pf_at:  move.l  d0,-(sp)
        and.l   #7,d0
        mulu.w  #PF_SIZE,d0
        lea     FR_PARS(a2,d0.w),a0
        move.l  (sp)+,d0
        rts

; The line A1 of the text whose first frame is A2: its paragraph's format is the one letters are
; measured and drawn in from here on (pf_set)
par_use:
        movem.l d0/a0,-(sp)
        move.w  LN_PAR(a1),d0
        bsr.s   pf_at
        bsr.s   pf_set
        movem.l (sp)+,d0/a0
        rts

; The format at A0, D0 its number, of frame A2 → par_al how its lines are set, lay_trk how far apart
; its letters are (font units), lay_fx its letters' looks (PF_HOLLOW, PF_SHADOW), gl_hol for the
; letters kept (find_slot: a hollow letter is another than a whole one)
pf_set: movem.l d0-d1,-(sp)
        and.w   #7,d0
        moveq   #3,d1
        and.b   PF_FLAGS(a0),d1
        tst.w   d0
        bne.s   .own
        move.b  FR_ALIGN(a2),d1
.own:   move.b  d1,par_al
        move.b  PF_TRACK(a0),d1
        ext.w   d1
        muls.w  #10,d1                          ; hundredths of an em → font units
        move.l  d1,lay_trk
        moveq   #PF_HOLLOW+PF_SHADOW,d1
        and.b   PF_FLAGS(a0),d1
        move.w  d1,lay_fx
        clr.w   gl_hol
        btst    #PF_B_HOLLOW,d1
        beq.s   .whole
        move.w  #$4000,gl_hol
.whole: movem.l (sp)+,d0-d1
        rts

; Laying out: the line A1 about to be made from byte D5 of the text A4 (A2 its first frame; lay_rx,
; lay_rw the row it has): its paragraph's format noted (LN_PAR, bit 8 on its first line) …
par_indent:
        movem.l d0-d1/a0,-(sp)
        moveq   #0,d1
        tst.l   d5
        bne.s   .later
        move.b  FR_PAR0(a2),d1
        bra.s   .first
.later: lea     -1(a4,d5.l),a0
        cmp.b   #10,(a0)
        bne.s   .goes
        add.l   #STY,a0
        move.b  (a0),d1
.first: and.w   #7,d1
        or.w    #$100,d1
        bra.s   .have
.goes:  tst.w   nlines                          ; (not its first: as the line before)
        beq.s   .have
        move.w  LN_PAR-LN_SIZE(a1),d1
        and.w   #7,d1
.have:  move.w  d1,LN_PAR(a1)
        movem.l (sp)+,d0-d1/a0
; … and used (the row found anew: from here): the row narrower by how far its left edge is in, and
; its first line more, if that leaves it WRAP_MIN
par_again:
        move.l  #-1,lay_hyat                    ; (no soft hyphen in it yet: lay_letter)
        movem.l d0-d2/a0,-(sp)
        move.w  LN_PAR(a1),d0
        bsr     pf_at
        bsr     pf_set
        moveq   #0,d1
        move.b  PF_LEFT(a0),d1
        btst    #0,LN_PAR(a1)
        beq.s   .in
        move.b  PF_FIRST(a0),d2
        ext.w   d2
        add.w   d2,d1
        bpl.s   .in
        moveq   #0,d1
.in:    mulu.w  #5,d1                           ; half millimetres → tenths
        beq.s   .done
        swap    d1
        clr.w   d1
        move.l  lay_rw,d2
        sub.l   d1,d2
        cmp.l   #WRAP_MIN<<16,d2
        blt.s   .done
        add.l   d1,lay_rx
        move.l  d2,lay_rw
.done:  movem.l (sp)+,d0-d2/a0
        rts

; line_tall's: the line A1 (A2 its text's first frame), as tall as its letters, is as far from the next
; as its paragraph has its lines apart
par_lead:
        movem.l d0-d1/a0,-(sp)
        move.w  LN_PAR(a1),d0
        bsr     pf_at
        move.b  PF_LEAD(a0),d0
        beq.s   .done
        ext.w   d0
        add.w   #100,d0                         ; percent
        and.l   #$FFFF,d0
        move.l  LN_H(a1),d1
        lsr.l   #4,d1
        mulu.l  d0,d1
        divu.l  #100,d1
        lsl.l   #4,d1
        move.l  d1,LN_H(a1)
.done:  movem.l (sp)+,d0-d1/a0
        rts

; advance's: a letter's advance in font units, D0 (a word), with what its paragraph has its letters
; apart → D0 in tenths of a millimetre (16.16)
adv_k:  and.l   #$FFFF,d0
        add.l   lay_trk,d0
        bpl.s   .on
        moveq   #0,d0
.on:    mulu.l  lay_k,d0
        rts

; … the underscore's of an underline: as it is
adv_plain:
        move.l  lay_trk,-(sp)
        clr.l   lay_trk
        jsr     advance
        move.l  (sp)+,lay_trk
        rts

; A piece of an underline drawn: whole, though its letters be hollow
draw_plain:
        move.w  gl_hol,-(sp)
        clr.w   gl_hol
        jsr     draw_glyph
        move.w  (sp)+,gl_hol
        rts

; The letter D2 drawn with its pen at D0 (base_px down) as its paragraph has its letters. Shadowed:
; a whole one first, a fourteenth of its em to the right and down, in the shadow's grey (shd_ramp);
; hollow with that, its inside as the ground then (gnd_ramp), so that the shadow is not seen through
; it. Then the letter itself (hollow: get_glyph has it so). Letters chosen have no shadow
draw_fx:
        btst    #PF_B_SHADOW,lay_fx+1
        beq.s   .letter
        cmp.l   #sel_ramp,ramp_at
        beq.s   .letter
        movem.l d0-d1,-(sp)
        move.l  ramp_at,-(sp)
        move.w  gl_hol,-(sp)
        move.w  base_px,-(sp)
        move.l  gl_em,d1
        divu.l  #224,d1
        bne.s   .far
        moveq   #1,d1
.far:   add.l   d1,d0
        add.w   d1,base_px
        clr.w   gl_hol
        move.l  #shd_ramp,ramp_at
        jsr     draw_glyph
        sub.l   d1,d0
        move.w  (sp)+,base_px
        tst.w   (sp)
        beq.s   .back
        move.l  #gnd_ramp,ramp_at
        jsr     draw_glyph
.back:  move.w  (sp)+,gl_hol
        move.l  (sp)+,ramp_at
        movem.l (sp)+,d0-d1
.letter:
        jmp     draw_glyph

; Drawing a text frame (A2 its text's first, D1 its ground: a colour, −1 none): the ramps of a
; shadow and of the ground itself, if a paragraph of it has its letters shadowed
fx_ramps:
        movem.l d0-d2/a0-a1,-(sp)
        lea     FR_PARS(a2),a0
        moveq   #NPARS-1,d2
        moveq   #0,d0
.any:   or.b    PF_FLAGS(a0),d0
        addq.l  #PF_SIZE,a0
        dbf     d2,.any
        btst    #PF_B_SHADOW,d0
        beq.s   .done
        moveq   #COL_SHADOW,d0
        jsr     make_ramp
        lea     shd_ramp,a1
        bsr.s   .keep
        move.l  d1,d0                           ; the ground on itself (none: white)
        bpl.s   .gnd
        moveq   #COL_WHITE,d0
.gnd:   jsr     make_ramp
        lea     gnd_ramp,a1
        bsr.s   .keep
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts
.keep:  lea     ink_ramp,a0
        moveq   #16,d2
.cp:    move.b  (a0)+,(a1)+
        dbf     d2,.cp
        rts

; get_glyph's: where the pool ends if the letter of D1 bytes is drawn now → D2 (a hollow one is
; worked out in as much room again after it)
pool_need:
        move.l  pool_at,d2
        add.l   d1,d2
        tst.w   gl_hol
        beq.s   .done
        add.l   d1,d2
.done:  rts

; render_glyph's: the letter just drawn at A4 (gb_w × gb_h, a byte a pixel: how much of it is
; covered) made hollow, if letters are (gl_hol): its edge alone, a thirty-second of its em wide (a
; pixel at least). What of it is as far as that inside its edge is found (for each pixel the least of
; its row's that near, kept after the letter; then the least of those in its column that near) and
; taken away from it. No room after it in the pool: left whole
hollow_out:
        tst.w   gl_hol
        beq     .none
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d6
        move.w  gb_w,d6                         ; D6 its width
        moveq   #0,d7
        move.w  gb_h,d7                         ; D7 its height
        move.l  d6,d4
        mulu.l  d7,d4                           ; its pixels
        beq     .done
        lea     (a4,d4.l),a1                    ; A1 the rows' least, after it
        move.l  a1,d0
        add.l   d4,d0
        move.l  pool,d1
        add.l   #POOL_MAX,d1
        cmp.l   d1,d0
        bhi     .done
        move.l  gl_em,d5
        lsr.l   #8,d5
        lsr.l   #1,d5                           ; D5 how wide its edge is
        bne.s   .wide
        moveq   #1,d5
.wide:  moveq   #1,d2                           ; along its rows
        move.l  a4,a0
        move.l  a1,a2
        moveq   #0,d3
.hrow:  moveq   #0,d1
.hcol:  cmp.l   d5,d1
        blo.s   .hzero
        move.l  d1,d0
        add.l   d5,d0
        cmp.l   d6,d0
        bhs.s   .hzero
        bsr     .least
        bra.s   .hput
.hzero: moveq   #0,d0
.hput:  move.b  d0,(a2)+
        addq.l  #1,a0
        addq.l  #1,d1
        cmp.l   d6,d1
        blo.s   .hcol
        addq.l  #1,d3
        cmp.l   d7,d3
        blo.s   .hrow
        move.l  d6,d2                           ; down its columns, and taken away
        move.l  a1,a0
        move.l  a4,a2
        moveq   #0,d3
.vrow:  moveq   #0,d1
.vcol:  cmp.l   d5,d3
        blo.s   .vnext
        move.l  d3,d0
        add.l   d5,d0
        cmp.l   d7,d0
        bhs.s   .vnext
        bsr     .least
        sub.b   d0,(a2)
.vnext: addq.l  #1,a2
        addq.l  #1,a0
        addq.l  #1,d1
        cmp.l   d6,d1
        blo.s   .vcol
        addq.l  #1,d3
        cmp.l   d7,d3
        blo.s   .vrow
.done:  movem.l (sp)+,d0-d7/a0-a3
.none:  rts
; The least of the pixels from D5 before A0 to D5 after it, D2 bytes from one to the next → D0
.least: movem.l d1/a0,-(sp)
        move.l  d5,d1
        mulu.l  d2,d1
        sub.l   d1,a0
        move.l  d5,d1
        add.l   d1,d1
        moveq   #16,d0
.l1:    cmp.b   (a0),d0
        bls.s   .l2
        move.b  (a0),d0
        beq.s   .l3
.l2:    add.l   d2,a0
        dbf     d1,.l1
.l3:    movem.l (sp)+,d1/a0
        rts

; type_style's: the style of the letter at byte D4 of the text A4 (A0 its styles) → D4. A line feed
; has none of its own (its bits name its paragraph's format): the letter before it, and of a line
; feed at the text's start what size and font it has alone
ts_near:
.back:  cmp.b   #10,(a4,d4.l)
        bne.s   .letter
        tst.l   d4
        beq.s   .feed
        subq.l  #1,d4
        bra.s   .back
.letter:
        move.b  (a0,d4.l),d4
        and.l   #$FF,d4
        rts
.feed:  move.b  (a0,d4.l),d4
        and.l   #LS_LOOK,d4
        rts

; insert_char's: the style the letter D0 typed at the cursor of frame A2 (text A4) is given → D4. A
; line feed's: the format of the paragraph it is typed in, so that the one after it is as that one
type_ins:
        jsr     type_style
        cmp.l   #10,d0
        bne.s   .done
        movem.l d0-d1,-(sp)
        and.l   #LS_LOOK,d4
        moveq   #0,d0
        move.w  cur,d0
        bsr.s   par_of
        or.b    d0,d4
        movem.l (sp)+,d0-d1
.done:  rts

; The paragraph byte D0 of the text A4 is in (A2 its first frame) → D0 its format's number, D1 its
; first byte
par_of: move.l  a0,-(sp)
        move.l  d0,d1
.back:  tst.l   d1
        beq.s   .first
        cmp.b   #10,-1(a4,d1.l)
        beq.s   .feed
        subq.l  #1,d1
        bra.s   .back
.first: moveq   #0,d0
        move.b  FR_PAR0(a2),d0
        bra.s   .have
.feed:  lea     -1(a4,d1.l),a0
        add.l   #STY,a0
        moveq   #0,d0
        move.b  (a0),d0
.have:  and.l   #7,d0
        move.l  (sp)+,a0
        rts

; style_typed's: the style of byte D0 of the text A4 (A0 its styles) turned (D3 the bits kept, D2
; the bit as it is to be); a line feed's is left as it is
sty_turn:
        cmp.b   #10,(a4,d0.l)
        beq.s   .feed
        and.b   d3,(a0,d0.l)
        or.b    d2,(a0,d0.l)
.feed:  rts

; toggle_ls's: the style at A0 (D6 the bits kept, D2 the bit) → A0 the next
sty_turn2:
        move.l  a1,-(sp)
        move.l  a0,a1
        sub.l   #STY,a1
        cmp.b   #10,(a1)
        beq.s   .feed
        and.b   d6,(a0)
        or.b    d2,(a0)
.feed:  addq.l  #1,a0
        move.l  (sp)+,a1
        rts

; D1 bytes of text at A1 joined to another text: their line feeds name no format (those
; paragraphs: as that text's own)
par_strip:
        movem.l d0-d1/a0-a1,-(sp)
        moveq   #-8,d0
        bsr.s   strip_in
        movem.l (sp)+,d0-d1/a0-a1
        rts

; parse_doc's: frame D6 (A2) read from a file of version D5. Before version 7 a line feed's style
; was a letter's: what size and font it has is kept, no more
par_old:
        cmp.w   #7,d5
        bhs.s   .new
        movem.l d0-d1/a0-a1,-(sp)
        move.l  d6,d0
        jsr     text_of
        move.l  a0,a1
        moveq   #0,d1
        move.w  FR_LEN(a2),d1
        moveq   #-32,d0                         ; (LS_LOOK)
        bsr.s   strip_in
        movem.l (sp)+,d0-d1/a0-a1
.new:   rts

; The styles of the line feeds among D1 bytes of text at A1: the bits D0 of them kept
strip_in:
        move.l  a1,a0
        add.l   #STY,a0
        bra.s   .next
.each:  cmp.b   #10,(a1)+
        bne.s   .step
        and.b   d0,(a0)
.step:  addq.l  #1,a0
.next:  subq.l  #1,d1
        bpl.s   .each
        rts

; Frame A2 read from a file: its paragraphs' formats as they may be
pars_valid:
        movem.l d0-d2/a0-a1,-(sp)
        lea     FR_PARS(a2),a0
        moveq   #NPARS-1,d1
.each:  and.b   #PF_USED+15,(a0)+
        lea     pf_lims,a1
        moveq   #3,d2
.fld:   move.b  (a0),d0
        cmp.b   (a1)+,d0
        bge.s   .low
        move.b  -1(a1),d0
.low:   cmp.b   (a1)+,d0
        ble.s   .high
        move.b  -1(a1),d0
.high:  move.b  d0,(a0)+
        dbf     d2,.fld
        dbf     d1,.each
        and.b   #7,FR_PAR0(a2)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; tabs_give's: the paragraphs' formats of the frame at A1 given to the one at A2
pars_give:
        movem.l d0/a1-a2,-(sp)
        lea     FR_PARS(a1),a1
        lea     FR_PARS(a2),a2
        moveq   #((FR_PATH-FR_PARS)/4)-1,d0
.each:  move.l  (a1)+,(a2)+
        dbf     d0,.each
        movem.l (sp)+,d0/a1-a2
        rts

; Typing in frame A2 (text A4): the paragraphs the letters chosen are in, or the cursor is → D0 the
; first's first byte, D1 the last's end (its line feed, or the text's end)
par_span:
        move.l  d2,-(sp)
        jsr     sel_range
        bne.s   .some
        moveq   #0,d0
        move.w  cur,d0
        move.l  d0,d1
        bra.s   .ends
.some:  subq.l  #1,d1                           ; (its last letter)
.ends:  move.l  d1,d2
        bsr     par_of
        move.l  d1,d0
        move.l  d2,d1
        moveq   #0,d2
        move.w  FR_LEN(a2),d2
.fwd:   cmp.l   d2,d1
        bhs.s   .done
        cmp.b   #10,(a4,d1.l)
        beq.s   .done
        addq.l  #1,d1
        bra.s   .fwd
.done:  move.l  (sp)+,d2
        rts

; The paragraph that starts at byte D6 of the text A4 (A2 its first frame) → D0 its format's number
par_idx:
        moveq   #0,d0
        tst.l   d6
        bne.s   .feed
        move.b  FR_PAR0(a2),d0
        bra.s   .have
.feed:  move.l  a0,-(sp)
        lea     -1(a4,d6.l),a0
        add.l   #STY,a0
        move.b  (a0),d0
        move.l  (sp)+,a0
.have:  and.l   #7,d0
        rts

; … is given the format D0
par_name:
        tst.l   d6
        bne.s   .feed
        move.b  d0,FR_PAR0(a2)
        rts
.feed:  move.l  a0,-(sp)
        lea     -1(a4,d6.l),a0
        add.l   #STY,a0
        and.b   #$F8,(a0)
        or.b    d0,(a0)
        move.l  (sp)+,a0
        rts

; The format D0 of frame A2 as it is → the PF_SIZE bytes at A1: how its lines are set in its first
; byte whichever it is (the frame's own: FR_ALIGN), and not whether it is in use
pf_load:
        movem.l d0-d1/a0,-(sp)
        bsr     pf_at
        moveq   #PF_HOLLOW+PF_SHADOW+3,d1
        and.b   (a0),d1
        and.w   #7,d0
        bne.s   .own
        and.b   #PF_HOLLOW+PF_SHADOW,d1
        or.b    FR_ALIGN(a2),d1
.own:   move.b  d1,(a1)
        move.b  1(a0),1(a1)
        move.b  2(a0),2(a1)
        move.b  3(a0),3(a1)
        move.b  4(a0),4(a1)
        movem.l (sp)+,d0-d1/a0
        rts

; … and the format D0 made what is at A1 (the frame's own: FR_ALIGN with it)
pf_store:
        movem.l d0-d1/a0,-(sp)
        bsr     pf_at
        move.b  (a1),d1
        and.w   #7,d0
        bne.s   .own
        moveq   #3,d0
        and.b   d1,d0
        move.b  d0,FR_ALIGN(a2)
        and.b   #PF_HOLLOW+PF_SHADOW,d1
        bra.s   .put
.own:   or.b    #PF_USED,d1
.put:   move.b  d1,(a0)
        move.b  1(a1),1(a0)
        move.b  2(a1),2(a0)
        move.b  3(a1),3(a0)
        move.b  4(a1),4(a0)
        movem.l (sp)+,d0-d1/a0
        rts

; The format at pf_tmp changed: D2 what of it (0 how its lines are set: D3; 1–4 its first line's
; indent, its left edge, its lines apart, its letters apart: by D3, within pf_lims; 5, 6 hollow,
; shadowed: as D4 has the bit; 7 plain, but for how its lines are set)
pf_change:
        movem.l d0-d1/a0-a1,-(sp)
        lea     pf_tmp,a1
        tst.w   d2
        bne.s   .other
        and.b   #$FC,(a1)
        or.b    d3,(a1)
        bra.s   .done
.other: cmp.w   #5,d2
        bhs.s   .looks
        move.b  (a1,d2.w),d0
        ext.w   d0
        add.w   d3,d0
        lea     pf_lims-2,a0
        add.w   d2,a0
        add.w   d2,a0
        move.b  (a0)+,d1
        ext.w   d1
        cmp.w   d1,d0
        bge.s   .low
        move.w  d1,d0
.low:   move.b  (a0),d1
        ext.w   d1
        cmp.w   d1,d0
        ble.s   .high
        move.w  d1,d0
.high:  move.b  d0,(a1,d2.w)
        bra.s   .done
.looks: cmp.w   #7,d2
        beq.s   .plain
        moveq   #PF_HOLLOW,d0
        cmp.w   #5,d2
        beq.s   .bit
        moveq   #PF_SHADOW,d0
.bit:   not.b   d0
        and.b   d0,(a1)
        not.b   d0
        and.b   d4,d0
        or.b    d0,(a1)
        bra.s   .done
.plain: and.b   #3,(a1)
        clr.b   1(a1)
        clr.b   2(a1)
        clr.b   3(a1)
        clr.b   4(a1)
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The format of frame A2 (text A4) that is as pf_tmp → D0 its number: the frame's own, one a paragraph
; names, or one that none names made so; −1 if all seven are some paragraph's
pf_find:
        movem.l d1/a0-a1,-(sp)
        bsr     pf_sweep                        ; (in use: those a paragraph names, and no other)
        moveq   #0,d0
.same:  tst.w   d0
        beq.s   .cmp
        bsr     pf_at
        btst    #PF_B_USED,(a0)
        beq.s   .next
.cmp:   lea     pf_cmp,a1
        bsr     pf_load
        lea     pf_tmp,a0
        cmpm.b  (a0)+,(a1)+
        bne.s   .next
        cmpm.l  (a0)+,(a1)+
        beq.s   .found
.next:  addq.w  #1,d0
        cmp.w   #NPARS,d0
        blo.s   .same
        moveq   #1,d0                           ; none: one not in use
.free:  bsr     pf_at
        btst    #PF_B_USED,(a0)
        beq.s   .make
        addq.w  #1,d0
        cmp.w   #NPARS,d0
        blo.s   .free
        moveq   #-1,d0
        bra.s   .found
.make:  lea     pf_tmp,a1
        bsr     pf_store
.found: movem.l (sp)+,d1/a0-a1
        tst.l   d0
        rts

; The formats of frame A2 (text A4) no paragraph names: not in use, and nothing
pf_sweep:
        movem.l d0-d2/a0-a1,-(sp)
        lea     FR_PARS+PF_SIZE(a2),a0
        moveq   #NPARS-2,d1
.clr:   bclr    #PF_B_USED,(a0)
        addq.l  #PF_SIZE,a0
        dbf     d1,.clr
        moveq   #0,d0
        move.b  FR_PAR0(a2),d0
        bsr.s   .mark
        move.l  a4,a1
        moveq   #0,d2
        move.w  FR_LEN(a2),d2
        bra.s   .nb
.each:  cmp.b   #10,(a1)+
        bne.s   .nb
        move.l  a1,a0
        add.l   #STY-1,a0
        moveq   #0,d0
        move.b  (a0),d0
        bsr.s   .mark
.nb:    subq.l  #1,d2
        bpl.s   .each
        lea     FR_PARS+PF_SIZE(a2),a0          ; (and those not in use are nothing: a file has none of them)
        moveq   #NPARS-2,d1
.none:  btst    #PF_B_USED,(a0)
        bne.s   .kept
        clr.b   (a0)
        clr.b   1(a0)
        clr.b   2(a0)
        clr.b   3(a0)
        clr.b   4(a0)
.kept:  addq.l  #PF_SIZE,a0
        dbf     d1,.none
        movem.l (sp)+,d0-d2/a0-a1
        rts
.mark:  and.w   #7,d0
        beq.s   .own
        bsr     pf_at
        bset    #PF_B_USED,(a0)
.own:   rts

; Paragraphs changed: D2 what of them (pf_change), D3 by what. Typing: the paragraphs the letters
; chosen are in, or the cursor's, each given the format that is as its own with that changed (and no
; other paragraph's is); else every paragraph of the text frame chosen, their formats changed as they
; are. Hollow and Shadowed: all as the first is not
para_do:
        moveq   #0,d0
        move.w  editing,d0
        bmi     .frame
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        bsr     par_span
        move.l  d0,d6                           ; D6 a paragraph's first byte
        move.l  d1,d7                           ; D7 the last one's end
        bsr     par_idx
        bsr     .turn                           ; → D4
.each:  bsr     par_idx
        move.l  d0,d5                           ; D5 its format as it was
        lea     pf_tmp,a1
        bsr     pf_load
        bsr     pf_change
        moveq   #0,d0                           ; (it names none while one is looked for: its own may
        bsr     par_name                        ; be no paragraph's then, and made the new one)
        bsr     pf_find
        bmi     .full
        bsr     par_name
        moveq   #0,d1                           ; the next: after this one's line feed
        move.w  FR_LEN(a2),d1
.fwd:   cmp.l   d1,d6
        bhs     .laid
        cmp.b   #10,(a4,d6.l)
        beq.s   .feed
        addq.l  #1,d6
        bra.s   .fwd
.feed:  cmp.l   d7,d6
        bhs     .laid
        addq.l  #1,d6
        bra.s   .each
.full:  move.l  d5,d0
        bsr     par_name
        move.l  #txt_parfull,msg
        clr.w   lay_ok
        jmp     beep_none
.frame: moveq   #0,d0
        move.w  sel,d0
        bmi     .nope
        jsr     head_of
        jsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne     .nope
        moveq   #0,d0
        bsr.s   .turn
        moveq   #NPARS-1,d5
.all:   move.l  d5,d0
        beq.s   .own                            ; (its own, and those in use)
        bsr     pf_at
        btst    #PF_B_USED,(a0)
        beq.s   .kept
.own:   lea     pf_tmp,a1
        bsr     pf_load
        bsr     pf_change
        bsr     pf_store
.kept:  dbf     d5,.all
.laid:  clr.w   lay_ok
        jmp     changed
.nope:  tst.w   d2                              ; (the bar's Left … Justified with no text frame: nothing)
        bne.s   .beep
        jmp     redraw
.beep:  jmp     beep_none
; The format D0: D4 the bit of Hollow or Shadowed (D2: 5, 6) as it has it not
.turn:  move.l  a0,-(sp)
        bsr     pf_at
        moveq   #PF_HOLLOW,d4
        cmp.w   #6,d2
        bne.s   .which
        moveq   #PF_SHADOW,d4
.which: move.b  (a0),d0
        and.b   d4,d0
        eor.b   d0,d4
        move.l  (sp)+,a0
        rts

; The Paragraph menu's (D1 its item, M_PARA and on): para_how has what each changes and by what
para_cmd:
        sub.w   #M_PARA,d1
        cmp.w   #PARA_ITEMS,d1
        bhs.s   .none
        lea     para_how,a0
        add.w   d1,a0
        add.w   d1,a0
        moveq   #0,d2
        move.b  (a0)+,d2
        move.b  (a0),d3
        ext.w   d3
        ext.l   d3
        bra     para_do
.none:  cmp.w   #M_SOFTHY-M_PARA,d1
        beq     soft_insert
        cmp.w   #M_FIND-M_PARA,d1
        beq     find_open
        cmp.w   #M_SPREAD-M_PARA,d1
        beq     spread_cmd
        jmp     none

; The bar's Left, Centre, Right, Justified (D0: 0–3): the paragraphs typed in, or the frame's
align_cmd:
        moveq   #0,d2
        moveq   #3,d3
        and.l   d0,d3
        bra     para_do

; The bar shows how the lines of the paragraph the cursor is in are set (at_align), and the
; Paragraph menu's Hollow and Shadowed are ticked as it has them; no text typed in: as the frame's own
at_par: movem.l d0-d1/a0/a2/a4,-(sp)
        and.w   #$FFFF-MENU_CHECKED,mi_hollow
        and.w   #$FFFF-MENU_CHECKED,mi_shadow
        moveq   #0,d0
        move.w  editing,d0
        bpl.s   .typing
        move.w  sel,d0
        bmi.s   .done
        jsr     head_of
        jsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .done
        moveq   #0,d0
        bra.s   .have
.typing:
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        moveq   #0,d0
        move.w  cur,d0
        bsr     par_of
.have:  lea     pf_cmp,a1
        bsr     pf_load
        moveq   #3,d0
        and.b   (a1),d0
        move.b  d0,at_align
        btst    #PF_B_HOLLOW,(a1)
        beq.s   .solid
        or.w    #MENU_CHECKED,mi_hollow
.solid: btst    #PF_B_SHADOW,(a1)
        beq.s   .done
        or.w    #MENU_CHECKED,mi_shadow
.done:  movem.l (sp)+,d0-d1/a0/a2/a4
        rts

; ── Tab stops of four kinds, soft hyphens ────────────────────────────────────

; A tab stop is a word: where it is from its column's left (TAB_AT, tenths of a millimetre) and in
; its two highest bits its kind: 0 text starts at it, 1 is centred on it, 2 ends at it, 3 has its
; decimal point at it. A stop double-clicked on the ruler is of the next kind

; The ruler's mark of the tab stop D0 (its word) of frame A2: an arrowhead at the ruler's foot for
; one text starts at; a foot with a stem for the others, the stem in its middle (centred on it; with
; a dot beside it: a decimal point at it) or at its right (ends at it)
tab_mark:
        movem.l d0-d7,-(sp)
        move.l  d0,d7
        rol.w   #2,d7
        and.w   #3,d7                           ; D7 its kind
        and.l   #TAB_AT,d0
        add.w   FR_X(a2),d0
        swap    d0
        jsr     px_x
        move.l  d0,d6                           ; D6 its pixel
        moveq   #C_BLACK,d5
        move.l  d6,d1
        subq.l  #3,d1
        tst.w   d7
        bne.s   .foot
        moveq   #TOP_H+RULER-5,d2
        moveq   #7,d3
        moveq   #1,d4
.arrow: rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        bgt.s   .arrow
        bra.s   .done
.foot:  moveq   #TOP_H+RULER-2,d2
        moveq   #7,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
        move.l  d6,d1
        cmp.w   #2,d7
        bne.s   .stem
        addq.l  #3,d1
.stem:  moveq   #TOP_H+RULER-7,d2
        moveq   #1,d3
        moveq   #5,d4
        rom     ROM_GFXFILL
        cmp.w   #3,d7
        bne.s   .done
        move.l  d6,d1
        addq.l  #2,d1
        moveq   #TOP_H+RULER-4,d2
        moveq   #1,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7
        rts

; tab_press's: the stop D3 of frame A2 (A0 its stops) is taken, to be dragged; double-clicked, it is of
; the next kind instead
tab_take:
        move.w  d3,tab_i
        btst    #4,press_mods+1
        bne.s   .kind
        move.w  #7,drag_mode
        jmp     redraw_only
.kind:  add.w   #$4000,(a0,d3.w*2)
        clr.w   lay_ok
        jmp     changed

; Laying a line out: a tab with the pen at D0 from its column's left, the text after it at A0, the
; text D6 bytes → D0 where the pen goes
tab_lay:
        move.l  d6,tab_lim
        jsr     tab_stop
; A tab's stop D0 (from its column's left, 16.16; tab_stop: tab_kind its kind, tab_pen where the pen
; was) with the text after it at A0 (of the text A4, up to byte tab_lim; A2 its first frame) → D0
; where the pen goes: to the stop, or for a stop text is centred on, ends at or has its decimal
; point at, so far before it as what follows, up to the next tab or the line's end, has of its width
; left of it (half; all; what is before its last point or comma, all if it has none), but not back
tab_fit:
        tst.w   tab_kind
        beq     .done
        movem.l d1-d5/a0,-(sp)
        move.l  d0,d5                           ; D5 the stop
        move.l  a0,d1
        sub.l   a4,d1                           ; D1 the byte
        moveq   #0,d3                           ; D3 its width so far
        moveq   #-1,d4                          ; D4 its width before its last point or comma
.each:  cmp.l   tab_lim,d1
        bhs.s   .ends
        jsr     letter_font
        lea     (a4,d1.l),a0
        jsr     utf8_next
        cmp.l   #9,d0
        beq.s   .ends
        cmp.l   #10,d0
        beq.s   .ends
        cmp.l   #'.',d0
        beq.s   .point
        cmp.l   #',',d0
        bne.s   .wide
.point: move.l  d3,d4
.wide:  jsr     char_adv
        add.l   d0,d3
        move.l  a0,d1
        sub.l   a4,d1
        bra.s   .each
.ends:  move.w  tab_kind,d0
        cmp.w   #3,d0
        bne.s   .all
        tst.l   d4
        bmi.s   .put
        move.l  d4,d3
        bra.s   .put
.all:   cmp.w   #1,d0
        bne.s   .put
        lsr.l   #1,d3
.put:   move.l  d5,d0
        sub.l   d3,d0
        cmp.l   tab_pen,d0
        bge.s   .fits
        move.l  tab_pen,d0
.fits:  move.l  (5*4)(sp),d1                    ; (letters as the tab's own again: the font of the
        sub.l   a4,d1                           ; letter before the next is the tab's)
        subq.l  #1,d1
        jsr     letter_font
        movem.l (sp)+,d1-d5/a0
.done:  rts

; A soft hyphen (U+00AD) is a place a word may be broken at: nothing of it is seen or takes room
; (glyph_of has no letter for it) but at the end of a line broken there, where it is a hyphen.

; lay_line's: the letter D0 at byte D1 of the line being broken (A0 after it; D4 the line's width so
; far, D7 what it may be) → D0 its advance. A soft hyphen: the line may break after it, if a hyphen
; fits there too (D3 its last byte, D2 the width with the hyphen; lay_hyat: it is the place noted)
lay_letter:
        cmp.l   #SOFT_HY,d0
        beq.s   .soft
        jmp     char_adv
.soft:  moveq   #'-',d0
        jsr     char_adv
        add.l   d4,d0
        cmp.l   d7,d0
        bhi.s   .none
        move.l  d0,d2
        move.l  a0,d3
        sub.l   a4,d3
        subq.l  #1,d3
        move.l  d3,lay_hyat
        move.w  lay_sp,lay_spl
.none:  moveq   #0,d0
        rts

; … the line A1 broken after the place D3: it ends there (a space: not in it), or after the soft
; hyphen there (in it: seen as a hyphen)
lay_end:
        move.w  d3,LN_END(a1)
        cmp.l   lay_hyat,d3
        bne.s   .space
        addq.w  #1,LN_END(a1)
.space: rts

; Drawing a text frame (D7): the line A1 of the text A4 is drawn, the pen at D3. Broken at a soft
; hyphen (its last letter, the next line starts after it, its paragraph goes on): a hyphen there
soft_hy:
        cmp.w   LN_FRAME(a1),d7
        bne.s   .none
        tst.w   LN_LAST(a1)
        bne.s   .none
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d1
        move.w  LN_END(a1),d1
        cmp.w   LN_NEXT(a1),d1
        bne.s   .not
        subq.l  #2,d1
        cmp.w   LN_START(a1),d1
        blt.s   .not
        cmp.b   #$C2,(a4,d1.l)
        bne.s   .not
        cmp.b   #$AD,1(a4,d1.l)
        bne.s   .not
        jsr     letter_font
        moveq   #'-',d0
        jsr     glyph_of
        move.l  d0,d2
        bmi.s   .not
        jsr     pen_px
        jsr     draw_fx
.not:   movem.l (sp)+,d0-d2/a0
.none:  rts

; Insert Soft Hyphen: at the cursor
soft_insert:
        move.l  #SOFT_HY,d0
        jmp     page_mark

; ── Found, replaced ─────────────────────────────────────────────────────────

; Find and Replace (Cmd+F): a bar in place of the foot's message, Find and Replace its two fields
; (Tab between them; Return finds the next, or in Replace replaces what is found and finds the
; next), its buttons Next, Replace and All, Esc closes it. What is found is looked for in every text
; of the pages, letters' case aside: from the cursor on through the text typed in, then the texts
; after it as they come (by their first frames' pages) and round to where it started

; Cmd+F: the bar, with the letters chosen (of one line, if they are not too many) to be found
find_open:
        move.w  #1,finding
        move.w  #1,ffocus
        jsr     sel_range
        beq.s   .cur
        move.l  d1,d2
        sub.l   d0,d2
        cmp.l   #FB_ROOM-1,d2
        bhs.s   .cur
        move.l  d0,d1
        moveq   #0,d0
        move.w  editing,d0
        jsr     text_of
        add.l   d1,a0
        lea     find_buf,a1
        subq.l  #1,d2
.cp:    move.b  (a0)+,d0
        cmp.b   #32,d0                          ; (a line feed, a tab: no further)
        blo.s   .end
        move.b  d0,(a1)+
        dbf     d2,.cp
.end:   clr.b   (a1)
.cur:   lea     find_buf,a0
        bsr     f_letters
        move.w  d0,fcur0
        jmp     redraw

; The letters of the UTF-8 at A0 → D0
f_letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.each:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .each
        addq.l  #1,d0
        bra.s   .each
.done:  movem.l (sp)+,d1/a0
        rts

; A press (D1, D2) outside the foot: the bar's fields let go of the keyboard
find_focus:
        move.w  win_h,d0
        sub.w   #STATUS_H,d0
        cmp.w   d0,d2
        bge.s   .foot
        clr.w   ffocus
.foot:  rts

; A key while a field of the bar has the keyboard (D1–D3 as EV_KEY gives it) → Z set if it was the
; bar's
find_key:
        movem.l d0-d5/a0,-(sp)
        tst.l   d1
        bne.s   .field
        cmp.w   #KEY_ESC,d2                     ; Esc closes it
        bne.s   .tab
        clr.w   finding
        clr.w   ffocus
        bra.s   .took
.tab:   cmp.w   #KEY_TAB,d2                     ; Tab: the other field
        bne.s   .ret
        eor.w   #3,ffocus
        bra.s   .took
.ret:   cmp.w   #KEY_RETURN,d2                  ; Return: the next found, or replaced and the next
        beq.s   .go
        cmp.w   #KEY_ENTER,d2
        bne.s   .field
.go:    cmp.w   #2,ffocus
        beq.s   .repl
        bsr     find_next
        bra.s   .took
.repl:  bsr     replace_one
        bra.s   .took
.field: lea     find_buf,a0
        moveq   #0,d5
        move.w  fcur0,d5
        cmp.w   #2,ffocus
        bne.s   .f0
        lea     repl_buf,a0
        move.w  fcur1,d5
.f0:    moveq   #FB_ROOM,d4
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi.s   .not
        cmp.w   #2,ffocus
        beq.s   .c1
        move.w  d0,fcur0
        bra.s   .took
.c1:    move.w  d0,fcur1
.took:  movem.l (sp)+,d0-d5/a0
        cmp.w   d0,d0                           ; (Z set)
        rts
.not:   movem.l (sp)+,d0-d5/a0
        tst.w   finding                         ; (Z clear: it is open)
        rts

; The foot pressed (D5, D6 the point) with the bar in it: a field to type in, Next, Replace, All
; → Z set if it was the bar's
find_press:
        movem.l d0-d4/a0,-(sp)
        moveq   #FB_X1,d1
        bsr     .hit
        bne.s   .f2
        move.w  #1,ffocus
        lea     find_buf,a0
        move.w  fcur0,d4
        bsr     .at
        move.w  d0,fcur0
        bra.s   .took
.f2:    move.l  #FB_X2,d1
        bsr     .hit
        bne.s   .next
        move.w  #2,ffocus
        lea     repl_buf,a0
        move.w  fcur1,d4
        bsr     .at
        move.w  d0,fcur1
        bra.s   .took
.next:  move.l  #FB_NX,d1
        moveq   #FB_NW,d3
        bsr     .btn
        bne.s   .rp
        bsr     .keep
        bsr     find_next
        bra.s   .took
.rp:    move.l  #FB_RX,d1
        moveq   #FB_RW,d3
        bsr     .btn
        bne.s   .all
        bsr     .keep
        bsr     replace_one
        bra.s   .took
.all:   move.l  #FB_AX,d1
        moveq   #FB_AW,d3
        bsr     .btn
        bne.s   .not
        bsr     .keep
        bsr     replace_all
.took:  movem.l (sp)+,d0-d4/a0
        cmp.w   d0,d0                           ; (Z set)
        rts
.not:   movem.l (sp)+,d0-d4/a0
        tst.w   finding                         ; (Z clear)
        rts
.keep:  tst.w   ffocus                          ; (a button of it: the keyboard is the bar's, so that
        bne.s   .kept                           ;   what is typed next is not typed over what was found)
        move.w  #1,ffocus
.kept:  rts
.hit:   moveq   #FB_W,d3                        ; (the field at D1: Z set if pressed)
.btn:   moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H-FB_Y,d2
        moveq   #FB_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        seq     d0                              ; (pressed: 0, Z set)
        tst.b   d0
        rts
.at:    move.l  d5,d2                           ; (where in the field at D1: its letter)
        moveq   #FB_W,d3
        move.w  d4,d5
        ext.l   d5
        rom     ROM_GUIFIELDHIT
        move.l  d2,d5
        rts

; The bar, in the foot: Find and Replace, Next, Replace and All, a message after
find_draw:
        movem.l d0-d6/a0,-(sp)
        moveq   #0,d6
        move.w  win_h,d6
        sub.w   #STATUS_H,d6                    ; D6 the foot's top
        lea     txt_find,a0
        moveq   #FB_FL,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_replace,a0
        move.l  #FB_RL,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     find_buf,a0
        moveq   #FB_X1,d1
        moveq   #-1,d5
        cmp.w   #1,ffocus
        bne.s   .c0
        moveq   #0,d5
        move.w  fcur0,d5
.c0:    bsr.s   .field
        lea     repl_buf,a0
        move.l  #FB_X2,d1
        moveq   #-1,d5
        cmp.w   #2,ffocus
        bne.s   .c1
        moveq   #0,d5
        move.w  fcur1,d5
.c1:    bsr.s   .field
        lea     txt_fnext,a0
        move.l  #FB_NX,d1
        moveq   #FB_NW,d3
        bsr.s   .button
        lea     txt_replace,a0
        move.l  #FB_RX,d1
        moveq   #FB_RW,d3
        bsr.s   .button
        lea     txt_fall,a0
        move.l  #FB_AX,d1
        moveq   #FB_AW,d3
        bsr.s   .button
        move.l  msg,d0
        beq.s   .done
        move.l  d0,a0
        move.l  #FB_MSG,d1
        move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d6/a0
        rts
.field: move.l  d6,d2
        addq.l  #FB_Y,d2
        moveq   #FB_W,d3
        moveq   #FB_H,d4
        rom     ROM_GUIFIELD
        rts
.button:
        move.l  d6,d2
        addq.l  #FB_Y,d2
        moveq   #FB_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        rts

; find_buf's bytes → D3 (Z set: none)
f_len:  move.l  a0,-(sp)
        lea     find_buf,a0
        moveq   #-1,d3
.nb:    addq.l  #1,d3
        tst.b   (a0)+
        bne.s   .nb
        move.l  (sp)+,a0
        tst.l   d3
        rts

; Frame D0 → D0 its place among the texts as they are looked through (its page, then its slot); −1
; (N set) if it has no text of its own: no text frame, or one a text goes on in
f_key:  movem.l d1/a2,-(sp)
        and.l   #$FFFF,d0
        move.l  d0,d1
        jsr     frame_at
        cmp.b   #K_TEXT,FR_KIND(a2)
        bne.s   .none
        jsr     prev_of
        bpl.s   .none
        moveq   #0,d0
        move.b  FR_PAGE(a2),d0
        lsl.l   #8,d0
        or.l    d1,d0
        bra.s   .done
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1/a2
        tst.l   d0
        rts

; The text after frame D0's (−1: the first of all) → D0 its first frame; −1 (N set) none after it
f_after:
        move.l  d4,-(sp)
        moveq   #-1,d4
        tst.l   d0
        bmi.s   .from
        bsr     f_key
        move.l  d0,d4
.from:  bsr.s   f_past
        move.l  (sp)+,d4
        tst.l   d0
        rts

; The first text whose place is after D4 → D0 its first frame; −1 (N set) none
f_past: movem.l d1-d3,-(sp)
        moveq   #-1,d3                          ; D3 the nearest yet, D2 its place
        moveq   #0,d1
.each:  move.l  d1,d0
        bsr     f_key
        bmi.s   .next
        cmp.l   d4,d0
        ble.s   .next
        tst.l   d3
        bmi.s   .take
        cmp.l   d2,d0
        bge.s   .next
.take:  move.l  d0,d2
        move.l  d1,d3
.next:  addq.l  #1,d1
        cmp.l   #MAX_FRAMES,d1
        blo.s   .each
        move.l  d3,d0
        movem.l (sp)+,d1-d3
        rts

; The text of frame D0 (its first) is the one looked through: f_tx, f_tl its bytes
f_text: movem.l d0/a0/a2,-(sp)
        and.l   #$FFFF,d0
        jsr     frame_at
        jsr     text_of
        move.l  a0,f_tx
        moveq   #0,d0
        move.w  FR_LEN(a2),d0
        move.l  d0,f_tl
        movem.l (sp)+,d0/a0/a2
        rts

; The first byte from D0 of the text looked through where what is to be found (D3 bytes) is,
; ending before D2 → D0 (−1: none, N set)
f_scan: move.l  d2,-(sp)
        cmp.l   f_tl,d2
        bls.s   .lim
        move.l  f_tl,d2
.lim:   sub.l   d3,d2                           ; (its last start)
.each:  cmp.l   d2,d0
        bgt.s   .none
        bsr     f_match
        beq.s   .yes
        addq.l  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.yes:   move.l  (sp)+,d2
        tst.l   d0
        rts

; Has the text looked through what is to be found (D3 bytes) at byte D0, letters' case aside? → Z
; set if it has
f_match:
        movem.l d0-d6/a1-a2,-(sp)
        move.l  d0,d6
        add.l   d3,d6
        cmp.l   f_tl,d6
        bhi.s   .no
        move.l  f_tx,a1
        add.l   d0,a1
        lea     find_buf,a2
        moveq   #0,d4                           ; the bytes before (the text's, the found's)
        moveq   #0,d5
        move.l  d3,d2
        subq.l  #1,d2
.each:  move.b  (a1)+,d0                        ; the text's byte, small (D4 the one before)
        move.b  d0,d6
        bsr     f_fold
        move.b  d6,d4
        move.b  d0,d1
        move.b  (a2)+,d0                        ; the found's (D5 the one before)
        move.b  d0,d6
        exg     d4,d5
        bsr     f_fold
        move.b  d6,d4
        exg     d4,d5
        cmp.b   d0,d1
        bne.s   .no
        dbf     d2,.each
        movem.l (sp)+,d0-d6/a1-a2
        cmp.w   d0,d0                           ; (Z set)
        rts
.no:    movem.l (sp)+,d0-d6/a1-a2
        tst.w   finding                         ; (Z clear)
        rts

; The byte D0 (D4 the byte before it) as a small letter: A–Z, and À–Þ in UTF-8 (after $C3)
f_fold: cmp.b   #'A',d0
        blo.s   .c3
        cmp.b   #'Z',d0
        bhi.s   .c3
        add.b   #32,d0
        rts
.c3:    cmp.b   #$C3,d4
        bne.s   .done
        cmp.b   #$80,d0
        blo.s   .done
        cmp.b   #$9E,d0
        bhi.s   .done
        cmp.b   #$97,d0                         ; (× is not a letter)
        beq.s   .done
        add.b   #$20,d0
.done:  rts

; What is to be found, the next of it: from the letters chosen (the cursor) of the text typed in on,
; through the texts after it and round to it again; no text typed in: from the first text on the
; page shown, or after it. Found, it is typed in there with those letters chosen, its frame's page
; shown; nowhere: a beep and "Not found"
find_next:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     f_len
        beq     .none
        moveq   #0,d5                           ; D6 the text it starts in, D5 where in it
        moveq   #0,d6
        move.w  editing,d6
        bmi.s   .page
        jsr     sel_range
        bne.s   .sel
        moveq   #0,d1
        move.w  cur,d1
.sel:   move.l  d1,d5
        bra.s   .first
.page:  moveq   #0,d4
        move.w  page,d4
        lsl.l   #8,d4
        subq.l  #1,d4
        bsr     f_past
        bpl.s   .from
        moveq   #-1,d4
        bsr     f_past
        bmi     .none                           ; (no text at all)
.from:  move.l  d0,d6
.first: move.l  d6,d7                           ; D7 the text looked through
        move.l  d6,d0
        bsr     f_text
        move.l  d5,d0
        move.l  f_tl,d2
        bsr     f_scan
        bpl.s   .found
        moveq   #MAX_FRAMES,d4                  ; (so many texts at most)
.on:    move.l  d7,d0
        bsr     f_after
        bpl.s   .have
        moveq   #-1,d0                          ; (after the last: the first)
        bsr     f_after
        bmi.s   .none
.have:  move.l  d0,d7
        bsr     f_text
        cmp.l   d6,d7
        beq.s   .round
        moveq   #0,d0
        move.l  f_tl,d2
        bsr     f_scan
        bpl.s   .found
        dbf     d4,.on
        bra.s   .none
.round: moveq   #0,d0                           ; round to where it started: what is before it there
        move.l  d5,d2
        add.l   d3,d2
        bsr     f_scan
        bmi.s   .none
.found: move.w  d7,editing
        move.w  d7,anc_fr
        move.w  d0,anchor
        add.l   d3,d0
        move.w  d0,cur
        move.w  #-1,ty_fr
        bsr     f_show
        clr.l   msg
        bra.s   .done
.none:  jsr     beep
        move.l  #txt_notfound,msg
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The cursor of the text typed in is to be seen: the frame its line is in chosen, that frame's page
; shown, and the frame in sight where the page is shown larger than whole
f_show: movem.l d0-d1/a1-a2,-(sp)
        jsr     dirty
        moveq   #0,d0
        move.w  editing,d0
        jsr     layout
        moveq   #0,d0
        move.w  editing,d0
        tst.w   nlines
        beq.s   .frame
        jsr     cursor_line
        jsr     line_at
        move.w  LN_FRAME(a1),d0
.frame: move.w  d0,sel
        jsr     pick_only
        jsr     frame_at
        moveq   #0,d1
        move.b  FR_PAGE(a2),d1
        cmp.w   #EVERY_R,d1
        bhs.s   .shown
        cmp.w   page,d1
        beq.s   .shown
        move.w  d1,page
        clr.l   scroll_y
.shown: clr.w   link_mode
        tst.w   zoom
        beq.s   .done
        moveq   #0,d0
        move.w  FR_X(a2),d0
        mulu.l  scale,d0
        swap    d0
        and.l   #$FFFF,d0
        sub.l   #40,d0
        move.l  d0,scroll_x
        moveq   #0,d0
        move.w  FR_Y(a2),d0
        mulu.l  scale,d0
        swap    d0
        and.l   #$FFFF,d0
        sub.l   #40,d0
        move.l  d0,scroll_y
.done:  movem.l (sp)+,d0-d1/a1-a2
        rts

; Replace: the letters chosen, if they are what is to be found, replaced; then the next found
replace_one:
        movem.l d0-d3,-(sp)
        bsr     f_len
        beq.s   .next
        jsr     sel_range
        beq.s   .next
        move.l  d1,d2
        sub.l   d0,d2
        cmp.l   d3,d2
        bne.s   .next
        move.l  d0,d2                           ; D2 where they start
        moveq   #0,d0
        move.w  editing,d0
        bsr     f_text
        move.l  d2,d0
        bsr     f_match
        bne.s   .next
        jsr     remember
        moveq   #0,d0
        move.w  editing,d0
        move.l  d2,d1
        bsr     f_put
        jsr     edited
.next:  bsr     find_next
        movem.l (sp)+,d0-d3
        rts

; D3 bytes from byte D1 of frame D0's text (its first) replaced by repl_buf, its letters in the
; style of the first taken away: that text is the one typed in, the cursor after them
f_put:  movem.l d0-d4/a0/a2/a4,-(sp)
        move.w  d0,editing
        and.l   #$FFFF,d0
        jsr     frame_at
        jsr     text_of
        move.l  a0,a4
        add.l   #STY,a0
        moveq   #0,d4
        move.b  (a0,d1.l),d4                    ; D4 the style
        move.w  d1,cur
        move.l  d1,d0
        add.l   d3,d1
        jsr     delete_range
        lea     repl_buf,a0
.each:  tst.b   (a0)
        beq.s   .done
        move.b  d4,ty_style                     ; (what is typed here next: in that style)
        move.w  cur,ty_at
        move.w  editing,ty_fr
        jsr     utf8_next
        jsr     insert_char
        bra.s   .each
.done:  move.w  #-1,ty_fr
        movem.l (sp)+,d0-d4/a0/a2/a4
        rts

; All: what is to be found replaced in every text, a step gone back at once; "N replaced"
replace_all:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     f_len
        beq     .none
        jsr     remember
        moveq   #0,d5                           ; D5 how many
        moveq   #-1,d7                          ; D7 each text
.text:  move.l  d7,d0
        bsr     f_after
        bmi.s   .told
        move.l  d0,d7
        moveq   #0,d4                           ; D4 where it is looked on from
.each:  move.l  d7,d0
        bsr     f_text
        move.l  d4,d0
        move.l  f_tl,d2
        bsr     f_scan
        bmi.s   .text
        move.l  d0,d1
        move.l  d7,d0
        bsr     f_put
        moveq   #0,d4
        move.w  cur,d4
        addq.l  #1,d5
        cmp.l   #TEXT_MAX,d5
        blo.s   .each
.told:  tst.l   d5
        beq.s   .none
        move.w  #-1,editing                     ; (no text typed in after it)
        move.w  #-1,anchor
        jsr     edited
        jsr     dirty
        lea     rep_msg,a1                      ; "N replaced"
        move.l  d5,d0
        jsr     number
        lea     txt_replaced,a0
        jsr     append
        move.l  #rep_msg,msg
        bra.s   .out
.none:  jsr     beep
        move.l  #txt_notfound,msg
.out:   movem.l (sp)+,d0-d7/a0-a2
        rts

; ── A 1st Word document's text ───────────────────────────────────────────────

; Whether the bytes at A0 (D0 of them) are a 1st Word (Plus) document of the Atari ST's: its first
; line the page's format ($1F and digits) → Z set if they are
is_1wp: cmp.l   #4,d0
        blo.s   .no
        cmp.b   #$1F,(a0)
        bne.s   .done
        cmp.b   #'0',1(a0)
        blo.s   .no
        cmp.b   #'9',1(a0)
        bhi.s   .no
        cmp.w   d0,d0                           ; (Z set)
.done:  rts
.no:    move.l  d0,-(sp)
        moveq   #1,d0
        movem.l (sp)+,d0                        ; (Z clear: from moveq)
        rts

; A 1st Word document at A0 (D0 bytes) → its text at A1 (a frame's, D1 bytes at most) as UTF-8, its
; letters' bold, italic, underlined, raised and lowered (ESC and a byte: from there on) as their
; styles → D0 its length. The lines that start with $1F (the page's format, its rulers, its headers
; and footers) are left out, and a page break's ($0B, $0C); a line that ends in a space goes on in
; the next, one paragraph, and so does a word broken at a soft hyphen ($19), which stays a soft one;
; its soft spaces ($1E) are spaces, those put in to fill a line out ($1C) or to indent it ($1D)
; nothing; its letters are the Atari ST's
wp_text:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a1,a5                           ; its start
        lea     -8(a1,d1.l),a3                  ; (room at its end)
        lea     (a0,d0.l),a4                    ; the document's end
        move.l  a1,a2
        add.l   #STY,a2                         ; A2 the styles
        lea     atari,a6
        moveq   #0,d4                           ; D4 the style from here on
        moveq   #1,d5                           ; D5 = 1 at a line's start
        moveq   #0,d6                           ; D6 the line's last byte
.byte:  cmp.l   a4,a0
        bhs     .done
        cmp.l   a3,a1
        bhs     .done
        moveq   #0,d0
        move.b  (a0)+,d0
        tst.l   d5
        beq.s   .in
        cmp.b   #$1F,d0                         ; a line of the page's format: left out
        beq     .skip
.in:    cmp.b   #$0B,d0                         ; a page break's too
        beq     .skip
        cmp.b   #$0C,d0
        beq     .skip
        cmp.b   #13,d0
        beq.s   .byte
        cmp.b   #10,d0
        beq     .feed
        moveq   #0,d5
        cmp.b   #$1B,d0                         ; ESC: the letters' style from here
        bne.s   .soft
        cmp.l   a4,a0
        bhs     .done
        move.b  (a0)+,d0
        moveq   #0,d4
        btst    #0,d0
        beq.s   .s1
        or.b    #LS_BOLD,d4
.s1:    btst    #2,d0
        beq.s   .s2
        or.b    #LS_ITALIC,d4
.s2:    btst    #3,d0
        beq.s   .s3
        or.b    #LS_UNDER,d4
.s3:    btst    #4,d0
        beq.s   .s4
        or.b    #LS_SUPER,d4
        bra.s   .byte
.s4:    btst    #5,d0
        beq.s   .byte
        or.b    #LS_SUB,d4
        bra     .byte
.soft:  move.b  d0,d6
        cmp.b   #$1C,d0
        beq     .byte
        cmp.b   #$1D,d0
        beq     .byte
        cmp.b   #$1E,d0
        bne.s   .hy
        moveq   #32,d0
        bra.s   .put
.hy:    cmp.b   #$19,d0
        bne.s   .tab
        move.l  #SOFT_HY,d0
        bra.s   .put
.tab:   cmp.b   #9,d0
        beq.s   .put
        cmp.b   #32,d0
        blo     .byte
        cmp.b   #127,d0
        beq     .byte
        blo.s   .put
        sub.w   #128,d0                         ; the Atari's letters
        move.w  (a6,d0.w*2),d0
        beq     .byte
.put:   move.l  a1,d7
        jsr     put_utf8
        sub.l   a1,d7                           ; (a style for each of its bytes)
.sty:   move.b  d4,(a2)+
        addq.l  #1,d7
        bne.s   .sty
        bra     .byte
.feed:  tst.l   d5                              ; an empty line: a paragraph's end
        bne.s   .hard
        cmp.b   #$19,d6                         ; broken at a soft hyphen: the word goes on
        beq.s   .joined
        cmp.b   #32,d6                          ; ended in a space: its paragraph goes on
        beq.s   .space
        cmp.b   #$1E,d6
        beq.s   .space
        cmp.b   #$1C,d6
        bne.s   .hard
.space: cmp.l   a5,a1                           ; (a space between the two, if there is none)
        beq.s   .joined
        cmp.b   #32,-1(a1)
        beq.s   .joined
        move.b  #32,(a1)+
        move.b  d4,(a2)+
        bra.s   .joined
.hard:  move.b  #10,(a1)+                       ; (a line feed has no style: its paragraph's format)
        clr.b   (a2)+
.joined:
        moveq   #1,d5
        moveq   #0,d6
        bra     .byte
.skip:  cmp.l   a4,a0
        bhs.s   .done
        cmp.b   #10,(a0)+
        bne.s   .skip
        moveq   #1,d5
        moveq   #0,d6
        bra     .byte
.done:  move.l  a1,d0
        sub.l   a5,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; ── Two pages side by side ───────────────────────────────────────────────────

; Page: Two Pages shows the page with the one it lies open with, as in a book: the first page alone
; at the right, then the 2nd and 3rd, the 4th and 5th … a left-hand page at the left. The other one
; (mate, at mate_x0) is drawn beside the page shown; a press on it makes it the page shown

; Two Pages: on, off
spread_cmd:
        eor.w   #1,spread
        clr.l   scroll_x
        jmp     redraw

; geom's: how wide what is shown is, in pixels → D1 (two pages: both)
pair_w: moveq   #0,d1
        move.w  page_pw,d1
        tst.w   spread
        beq.s   .one
        add.l   d1,d1
.one:   rts

; geom's: what is shown starts at D0 across (pixels, on the canvas): where the page is (page_x0),
; its right edge (pair_r), and with two pages the other one (mate; −1 none) and where it is
pair_set:
        move.w  d0,page_x0
        move.w  #-1,mate
        add.w   page_pw,d0
        move.w  d0,pair_r
        tst.w   spread
        beq.s   .done
        move.w  d0,mate_x0                      ; (a left-hand page: the other one at its right)
        add.w   page_pw,d0
        move.w  d0,pair_r
        btst    #0,page+1                       ; the 2nd, 4th … (1, 3 … from 0): left-hand
        bne.s   .left
        move.w  mate_x0,d0                      ; a right-hand page: in the right half, the other
        move.w  page_x0,mate_x0                 ; one the page before it (the first: alone)
        move.w  d0,page_x0
        move.w  page,d0
        subq.w  #1,d0
        bmi.s   .done
        move.w  d0,mate
        bra.s   .done
.left:  move.w  page,d0
        addq.w  #1,d0
        cmp.w   npages,d0
        bhs.s   .done
        move.w  d0,mate
.done:  rts

; draw_view's: with two pages, the other one and its frames, beside the page shown
mate_draw:
        tst.w   mate
        bmi     .none
        movem.l d0-d7/a0-a2,-(sp)
        move.w  page_x0,-(sp)
        move.w  show_page,-(sp)
        move.w  pg_num,-(sp)
        move.w  mate_x0,page_x0
        move.w  mate,d0
        move.w  d0,show_page
        addq.w  #1,d0
        move.w  d0,pg_num
        move.w  page_x0,d1                      ; the page: a shadow, white
        ext.l   d1
        addq.l  #3,d1
        move.w  page_y0,d2
        ext.l   d2
        addq.l  #3,d2
        moveq   #0,d3
        move.w  page_pw,d3
        moveq   #0,d4
        move.w  page_ph,d4
        moveq   #C_GREYDARK,d5
        rom     ROM_GFXFILL
        subq.l  #3,d1
        subq.l  #3,d2
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        moveq   #0,d7                           ; each frame on it, the lowest first
.frame: cmp.w   nz,d7
        bhs.s   .done
        lea     zorder,a0
        moveq   #0,d0
        move.b  (a0,d7.w),d0
        move.w  d0,cur_frame
        jsr     frame_at
        jsr     on_page
        bne.s   .other
        jsr     draw_frame
.other: addq.w  #1,d7
        bra.s   .frame
.done:  move.w  (sp)+,pg_num
        move.w  (sp)+,show_page
        move.w  (sp)+,page_x0
        jsr     view_clip
        movem.l (sp)+,d0-d7/a0-a2
.none:  rts

; A press (D1, D2 on the canvas) in the view: on the other page of the two, that one is the page
; shown from here on (no frame chosen, no text typed in), and the press is one on it
mate_press:
        tst.w   mate
        bmi.s   .none
        movem.l d0/d3,-(sp)
        move.w  mate_x0,d0
        cmp.w   d0,d1
        blt.s   .out
        add.w   page_pw,d0
        cmp.w   d0,d1
        bge.s   .out
        move.w  page_y0,d0
        cmp.w   d0,d2
        blt.s   .out
        add.w   page_ph,d0
        cmp.w   d0,d2
        bge.s   .out
        move.w  mate,d0
        move.w  d0,page
        move.w  d0,show_page
        addq.w  #1,d0
        move.w  d0,pg_num
        move.w  #-1,sel
        move.w  #-1,editing
        jsr     geom
        jsr     pick_tidy
        jsr     dirty
.out:   movem.l (sp)+,d0/d3
.none:  rts

; The bytes at A0 (D7 of them, room for more after them), if they are a drawing of Outline Art's (.ol):
; made a Calamus picture, its records as they are behind a .cvg's head (what an effect was made from, kind
; 34, is there too, and not drawn) → D7 its bytes
ol_cvg: movem.l d0/a1-a2,-(sp)
        cmp.l   #26,d7
        blo.s   .no
        cmp.l   #"CALA",(a0)
        bne.s   .no
        cmp.l   #"MUSO",4(a0)
        bne.s   .no
        cmp.w   #"_L",8(a0)
        bne.s   .no
        lea     (a0,d7.l),a1                    ; its head is 16 bytes, a .cvg's 22: the rest moved up
        lea     6(a1),a2
        move.l  d7,d0
        sub.l   #16,d0
.up:    move.b  -(a1),-(a2)
        subq.l  #1,d0
        bne.s   .up
        addq.l  #6,d7
        move.l  #"MUSC",4(a0)
        move.w  #"VG",8(a0)
        move.w  #1000,10(a0)
        move.w  #3,12(a0)
        move.l  d7,d0
        sub.l   #18,d0                          ; (the bytes after the long)
        move.l  d0,14(a0)
        move.w  #16384,18(a0)                   ; square
        move.w  #16384,20(a0)
.no:    movem.l (sp)+,d0/a1-a2
        rts

        data

menu:   dc.l    txt_menu
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    M_SETUP
        dc.l    txt_m_setup
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    0
        dc.l    0
        dc.w    M_PLACETEXT
        dc.l    txt_m_placetext
        dc.w    M_PLACEPIC
        dc.l    txt_m_placepic
        dc.w    M_SYMBOL
        dc.l    txt_m_symbol
        dc.w    MENU_MORE                       ; Text: beside it in the bar
        dc.l    txt_mt_text
mi_bold:                                        ; (ticked as the bar's B and I are: style_ticks)
        dc.w    M_BOLD
        dc.l    txt_m_bold
mi_italic:
        dc.w    M_ITALIC
        dc.l    txt_m_italic
mi_under:
        dc.w    M_UNDER
        dc.l    txt_m_under
mi_super:
        dc.w    M_SUPER
        dc.l    txt_m_super
mi_sub:
        dc.w    M_SUB
        dc.l    txt_m_sub
        dc.w    0
        dc.l    0
        dc.w    M_LINK
        dc.l    txt_m_link
        dc.w    M_UNLINK
        dc.l    txt_m_unlink
        dc.w    0
        dc.l    0
        dc.w    M_PAGENUM
        dc.l    txt_m_pagenum
        dc.w    M_PAGEROMAN
        dc.l    txt_m_pageroman
        dc.w    M_SOFTHY
        dc.l    txt_m_softhy
        dc.w    0
        dc.l    0
mi_arch:                                        ; (ticked as the frame chosen is: ticks)
        dc.w    M_ARCH
        dc.l    txt_m_arch
mi_bowl:
        dc.w    M_BOWL
        dc.l    txt_m_bowl
mi_curve:
        dc.w    M_CURVE
        dc.l    txt_m_curve
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB                        ; Paragraph: its own menu
        dc.l    para_menu
        dc.w    0
        dc.l    0
        dc.w    M_FIND
        dc.l    txt_m_find
        dc.w    MENU_MORE                       ; Page
        dc.l    txt_mt_page
        dc.w    M_NEWPAGE
        dc.l    txt_m_newpage
        dc.w    M_DELPAGE
        dc.l    txt_m_delpage
        dc.w    0
        dc.l    0
mi_spread:                                      ; (ticked while two pages are shown: more_ticks)
        dc.w    M_SPREAD
        dc.l    txt_m_spread
        dc.w    MENU_MORE                       ; Frame
        dc.l    txt_mt_frame
        dc.w    M_FRONT
        dc.l    txt_m_front
        dc.w    M_BACK
        dc.l    txt_m_back
        dc.w    0
        dc.l    0
mi_wrap:                                        ; (ticked as the frame chosen is: ticks)
        dc.w    M_WRAP
        dc.l    txt_m_wrap
mi_every:
        dc.w    M_EVERY
        dc.l    txt_m_every
        dc.w    0
        dc.l    0
        dc.w    M_TURNL
        dc.l    txt_m_turnl
        dc.w    M_TURNR
        dc.l    txt_m_turnr
        dc.w    M_TURNQ
        dc.l    txt_m_turnq
        dc.w    M_UPRIGHT
        dc.l    txt_m_upright
        dc.w    0
        dc.l    0
        dc.w    MENU_SUB                        ; Shape, Line Style: their own menus
        dc.l    shape_menu
        dc.w    MENU_SUB
        dc.l    lines_menu
        dc.w    MENU_SUB
        dc.l    align_menu
        dc.w    0
        dc.l    0
        dc.w    M_GROUP
        dc.l    txt_m_group
        dc.w    M_UNGROUP
        dc.l    txt_m_ungroup
mi_lock:
        dc.w    M_LOCK
        dc.l    txt_m_lock
        dc.w    0
        dc.l    0
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    -1
shape_menu:
        dc.l    txt_m_shape
mi_shape:                                       ; (ticked as the frame chosen is: more_ticks)
        dc.w    M_SHAPE
        dc.l    txt_m_rect
        dc.w    M_SHAPE+1
        dc.l    txt_m_rounded
        dc.w    M_SHAPE+2
        dc.l    txt_m_ellipse
        dc.w    -1
lines_menu:
        dc.l    txt_m_lines
mi_dash:
        dc.w    M_DASH
        dc.l    txt_m_solid
        dc.w    M_DASH+1
        dc.l    txt_m_dashed
        dc.w    M_DASH+2
        dc.l    txt_m_dotted
        dc.w    -1
para_menu:
        dc.l    txt_m_para
        dc.w    M_PARA
        dc.l    txt_m_firstin
        dc.w    M_PARA+1
        dc.l    txt_m_firstout
        dc.w    M_PARA+2
        dc.l    txt_m_leftin
        dc.w    M_PARA+3
        dc.l    txt_m_leftout
        dc.w    0
        dc.l    0
        dc.w    M_PARA+4
        dc.l    txt_m_closer
        dc.w    M_PARA+5
        dc.l    txt_m_apart
        dc.w    0
        dc.l    0
        dc.w    M_PARA+6
        dc.l    txt_m_tight
        dc.w    M_PARA+7
        dc.l    txt_m_spaced
        dc.w    0
        dc.l    0
mi_hollow:                                      ; (ticked as the paragraph typed in is: at_par)
        dc.w    M_PARA+8
        dc.l    txt_m_hollow
mi_shadow:
        dc.w    M_PARA+9
        dc.l    txt_m_shadow
        dc.w    0
        dc.l    0
        dc.w    M_PARA+10
        dc.l    txt_m_plain
        dc.w    -1
; What each of the Paragraph menu's changes (pf_change), and by what
para_how:
        dc.b    1,5, 1,-5, 2,5, 2,-5, 3,-10, 3,10, 4,-2, 4,2, 5,0, 6,0, 7,0
; A format's first line's indent, left edge, lines apart and letters apart: from, to
pf_lims:
        dc.b    -40,80, 0,100, -40,120, -6,40
align_menu:
        dc.l    txt_m_align
        dc.w    M_ALIGN
        dc.l    txt_m_aleft
        dc.w    M_ALIGN+1
        dc.l    txt_m_acentre
        dc.w    M_ALIGN+2
        dc.l    txt_m_aright
        dc.w    0
        dc.l    0
        dc.w    M_ALIGN+3
        dc.l    txt_m_atop
        dc.w    M_ALIGN+4
        dc.l    txt_m_amiddle
        dc.w    M_ALIGN+5
        dc.l    txt_m_abottom
        dc.w    -1

; Atari's characters $80–$FF: their code points (0: not a letter of the fonts)
atari:  dc.w    $C7,$FC,$E9,$E2,$E4,$E0,$E5,$E7,$EA,$EB,$E8,$EF,$EE,$EC,$C4,$C5
        dc.w    $C9,$E6,$C6,$F4,$F6,$F2,$FB,$F9,$FF,$D6,$DC,$A2,$A3,$A5,$DF,0
        dc.w    $E1,$ED,$F3,$FA,$F1,$D1,$AA,$BA,$BF,0,$AC,$BD,$BC,$A1,$AB,$BB
        dc.w    $E3,$F5,$D8,$F8,0,0,$C0,$C3,$D5,$A8,$B4,0,$B6,$A9,$AE,0
        dc.w    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        dc.w    0,0,0,0,0,0,0,0,0,0,0,0,0,$A7,0,0
        dc.w    0,$DF,0,0,0,0,$B5,0,0,0,0,0,0,0,0,0
        dc.w    0,$B1,0,0,0,0,$F7,0,$B0,0,0,0,0,$B2,$B3,$AF

; The coverage of a pixel (0–16) → the grey nearest it on white, from NovaOS's fixed colours
ramp:   dc.b    0,41,53,67,43,54,52,52,45,45,148,148,112,40,40,76,76

; The colours: black, dark grey, grey, light grey, white, red, orange, yellow, green, blue, violet,
; and four more greys between and beyond those three (pale, silver, slate, charcoal), so that the
; seven rasters of a Calamus page are seven greys; NovaOS's on the screen (those that stay,
; whatever the look), how dark printed (0–16), and their red, green and blue
col_screen:     dc.b    76,40,45,43,255,196,241,246,92,89,174,53,44,148,13      ; (13: NovaOS's ink, a dark ground's)
col_dark:       dc.b    16,13,9,4,0,12,6,4,10,11,10,2,6,11,15
; … and the order they are offered in: the greys from black to white, then the others
pal_order:      dc.b    0,14,1,13,2,12,3,11,4,5,6,7,8,9,10
        even
sines:  dc.w    0,286,572,857,1143,1428,1713,1997,2280,2563,2845,3126,3406  ; of 0–90 degrees, × 16384
        dc.w    3686,3964,4240,4516,4790,5063,5334,5604,5872,6138,6402,6664,6924
        dc.w    7182,7438,7692,7943,8192,8438,8682,8923,9162,9397,9630,9860,10087
        dc.w    10311,10531,10749,10963,11174,11381,11585,11786,11982,12176,12365,12551,12733
        dc.w    12911,13085,13255,13421,13583,13741,13894,14044,14189,14330,14466,14598,14726
        dc.w    14849,14968,15082,15191,15296,15396,15491,15582,15668,15749,15826,15897,15964
        dc.w    16026,16083,16135,16182,16225,16262,16294,16322,16344,16362,16374,16382,16384
col_rgb:        dc.b    0,0,0, 40,44,60, 110,120,142, 186,194,210, 255,255,255, 204,0,0
                dc.b    255,153,0, 255,204,0, 0,153,64, 0,102,191, 153,51,191
                dc.b    214,218,228, 150,160,180, 102,102,128, 24,24,32
white_rgb:      dc.b    255,255,255
sel_rgb:        dc.b    153,204,255
; NovaOS's greys that stay: each its colour, red, green, blue (0 ends)
greys:          dc.b    40,40,44,60, 45,110,120,142, 52,150,154,168, 44,150,160,180, 54,176,182,196
                dc.b    43,186,194,210, 53,214,218,228, 41,232,236,244, 51,252,252,254, 67,206,207,214
                dc.b    255,255,255,255, 0
; The lines' widths offered, in quarter points
lw_vals:        dc.b    0,2,4,8,16
        even

; How dark a pixel of a letter printed is: its coverage as it is (pins; a laser printer: make_ramp)
dark_ramp:
        dc.b    0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16

; Greys printed: an 8 × 8 of thresholds, and how many of its 64 dots each darkness (0–16) has. A dot
; is as large as some 7 places of the printer's grid (it spreads), so a grey has fewer dots than it
; is dark: 64 × −ln(1 − d/16) / 7, all of them for black
bayer:  dc.b    0,32,8,40,2,34,10,42,48,16,56,24,50,18,58,26,12,44,4,36,14,46,6,38,60,28,52,20,62,30,54,22,3,35,11,43,1,33,9,41,51,19,59,27,49,17,57,25,15,47,7,39,13,45,5,37,63,31,55,23,61,29,53,21
; (a colour laser printer's black: the other way round, its dots where the colours' are not)
bayer_k: dc.b   63,31,55,23,61,29,53,21,15,47,7,39,13,45,5,37,51,19,59,27,49,17,57,25,3,35,11,43,1,33,9,41,60,28,52,20,62,30,54,22,12,44,4,36,14,46,6,38,48,16,56,24,50,18,58,26,0,32,8,40,2,34,10,42
plane_ink:      dc.b    0,2,1,4                 ; the toners' inks (ESC r): black, cyan, magenta, yellow
dots:   dc.b    0,1,1,2,3,3,4,5,6,8,9,11,13,15,19,25,64

; … and on a laser printer: as dark as it is
sharp:  dc.b    0,4,8,12,16,20,24,28,32,36,40,44,48,52,56,60,64

prn_reset:      dc.b    27,"@",0
prn_lying:      dc.b    27,"~",1,0              ; (a printout's start: its pages lie, laid out sideways)
prn_ff:         dc.b    12,0

; Signs words do not have (a bit for each of the codes 0–127)
bad_bits:
        dc.b    0,0,0,0,$58,$8C,0,$70,1,0,0,$F8,1,0,0,$78

font_names:
        dc.b    "/system/fonts/serif.n68o",0
        dc.b    "/system/fonts/serif_bold.n68o",0
        dc.b    "/system/fonts/sans.n68o",0
        dc.b    "/system/fonts/sans_bold.n68o",0

txt_menu:       dc.b    "Folio",0
txt_mt_text:    dc.b    "Text",0
txt_mt_page:    dc.b    "Page",0
txt_mt_frame:   dc.b    "Frame",0
txt_m_bold:     dc.b    "Bold",9,"Cmd+B",0
txt_m_italic:   dc.b    "Italic",9,"Cmd+I",0
txt_m_under:    dc.b    "Underline",9,"Cmd+U",0
txt_m_super:    dc.b    "Superscript",0
txt_m_sub:      dc.b    "Subscript",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_placetext:
                dc.b    "Place Text",0
txt_m_placepic: dc.b    "Place Picture",0
txt_m_symbol:   dc.b    "Place Symbol",0
txt_m_wrap:     dc.b    "Text Flows Around",0
txt_m_print:    dc.b    "Print",9,"Cmd+P",0
txt_m_link:     dc.b    "Link Text To",0
txt_m_unlink:   dc.b    "Unlink",0
txt_m_every:    dc.b    "On Every Page",0
txt_m_pagenum:  dc.b    "Insert Page Number",0
txt_m_pageroman: dc.b   "Insert Roman Page Number",0
txt_m_arch:     dc.b    "Along an Arch",0
txt_m_bowl:     dc.b    "Along a Bowl",0
txt_m_curve:    dc.b    "Along a Curve",0
        even
roman_vals:     dc.w    90,50,40,10,9,5,4,1,0
roman_marks:    dc.b    "xc",0,0,"l",0,0,0,"xl",0,0,"x",0,0,0,"ix",0,0,"v",0,0,0,"iv",0,0,"i",0,0,0
        even
txt_m_newpage:  dc.b    "New Page",0
txt_m_delpage:  dc.b    "Delete Page",0
txt_m_turnl:    dc.b    "Turn Left",0
txt_m_turnr:    dc.b    "Turn Right",0
txt_m_turnq:    dc.b    "Quarter Turn",0
txt_m_upright:  dc.b    "Upright",0
txt_m_shape:    dc.b    "Shape",0
txt_m_rect:     dc.b    "Rectangle",0
txt_m_rounded:  dc.b    "Rounded Corners",0
txt_m_ellipse:  dc.b    "Ellipse",0
txt_m_lines:    dc.b    "Line Style",0
txt_m_solid:    dc.b    "Solid",0
txt_m_dashed:   dc.b    "Dashed",0
txt_m_dotted:   dc.b    "Dotted",0
txt_m_align:    dc.b    "Align",0
txt_m_para:     dc.b    "Paragraph",0
txt_m_softhy:   dc.b    "Insert Soft Hyphen",0
txt_m_find:     dc.b    "Find and Replace...",9,"Cmd+F",0
txt_m_spread:   dc.b    "Two Pages",0
txt_find:       dc.b    "Find",0
txt_replace:    dc.b    "Replace",0
txt_fnext:      dc.b    "Next",0
txt_fall:       dc.b    "All",0
txt_notfound:   dc.b    "Not found",0
txt_replaced:   dc.b    " replaced",0
txt_m_firstin:  dc.b    "First Line In",0
txt_m_firstout: dc.b    "First Line Out",0
txt_m_leftin:   dc.b    "Left Edge In",0
txt_m_leftout:  dc.b    "Left Edge Out",0
txt_m_closer:   dc.b    "Lines Closer",0
txt_m_apart:    dc.b    "Lines Further Apart",0
txt_m_tight:    dc.b    "Letters Closer",0
txt_m_spaced:   dc.b    "Letters Further Apart",0
txt_m_hollow:   dc.b    "Hollow",0
txt_m_shadow:   dc.b    "Shadowed",0
txt_m_plain:    dc.b    "Plain",0
txt_parfull:    dc.b    "A text has eight kinds of paragraph at most.",0
txt_m_aleft:    dc.b    "Left Edges",0
txt_m_acentre:  dc.b    "Centres",0
txt_m_aright:   dc.b    "Right Edges",0
txt_m_atop:     dc.b    "Tops",0
txt_m_amiddle:  dc.b    "Middles",0
txt_m_abottom:  dc.b    "Bottoms",0
txt_m_group:    dc.b    "Group",9,"Cmd+G",0
txt_m_ungroup:  dc.b    "Ungroup",9,"Shift+Cmd+G",0
txt_m_lock:     dc.b    "Lock",9,"Cmd+L",0
txt_locked:     dc.b    ", locked",0
txt_grouped:    dc.b    ", in a group",0
txt_andmore:    dc.b    ", and ",0
txt_more:       dc.b    " more chosen",0
txt_roundframe: dc.b    "     a rounded rectangle at ",0
txt_ellframe:   dc.b    "     an ellipse at ",0
txt_circframe:  dc.b    "     a circle at ",0
txt_m_front:    dc.b    "Bring to Front",0
txt_m_back:     dc.b    "Send to Back",0
txt_m_delete:   dc.b    "Delete Frame",9,"Backspace",0
txt_tools:      dc.b    "Pointer",0,"Text",0,"Picture",0,"Box",0,"Line",0,0
txt_ink_l:      dc.b    "Ink",0
txt_fill_l:     dc.b    "Fill",0
txt_lws:        dc.b    "-",0,"0.5",0,"1",0,"2",0,"4",0,0
txt_serif:      dc.b    "Serif",0
txt_sans:       dc.b    "Sans",0
txt_serif_f:    dc.b    "serif",0               ; (their files' names, as a font of the page's own has its)
txt_sans_f:     dc.b    "sans",0
txt_ubold:      dc.b    "_bold",0
txt_n68o:       dc.b    ".n68o",0
fonts_dir:      dc.b    "/system/fonts/",0
fonts_folder:   dc.b    "/system/fonts",0
txt_addfont:    dc.b    "Add Calamus Font...",0
txt_t_addfont:  dc.b    "Add a Calamus Font",0
font_kinds:     dc.b    ".cfn",0,0
txt_notfont:    dc.b    "That is not a Calamus font.",0
txt_fontkept:   dc.b    "The font could not be kept in /system/fonts/.",0
txt_fontsfull:  dc.b    "A page has room for six fonts beside Serif and Sans.",0
txt_looksfull:  dc.b    "A text has room for seven sizes and fonts of its letters' own.",0
txt_aligns:     dc.b    "Left",0,"Centre",0,"Right",0,"Justify",0,0
txt_zooms:      dc.b    "Page",0,"100 %",0,"200 %",0,0
txt_cols_l:     dc.b    "Cols",0
txt_cols:       dc.b    "1",0,"2",0,"3",0,"4",0,0
txt_page:       dc.b    "Page ",0
txt_of:         dc.b    " of ",0
txt_prev:       dc.b    "<",0
txt_next:       dc.b    ">",0
txt_linkhow:    dc.b    "Click the text frame the text is to go on in (any key: not).",0
txt_nottext:    dc.b    "That is not a text frame.",0
txt_linked:     dc.b    "Its text goes on in another frame already (Unlink first).",0
txt_notlinked:  dc.b    "Its text does not go on in another frame.",0
txt_haslink:    dc.b    "Another frame's text goes on in that one already.",0
txt_same:       dc.b    "The text runs through that frame already.",0
txt_toolong:    dc.b    "The two texts together would be too long.",0
txt_noprinter:  dc.b    "There is no printer.",0
txt_pt:         dc.b    "pt",0
txt_b:          dc.b    "B",0
txt_every:      dc.b    "On every page (choose it again: the right-hand pages only)",0
txt_every_r:    dc.b    "On the right-hand pages, 1, 3, 5 ... (again: the left-hand)",0
txt_every_l:    dc.b    "On the left-hand pages, 2, 4, 6 ... (again: this page only)",0
txt_every_1:    dc.b    "On this page only",0
txt_i:          dc.b    "I",0
txt_lying:      dc.b    " landscape",0
txt_m_setup:    dc.b    "Page Setup...",0
txt_t_setup:    dc.b    "Page Setup",0
txt_su_paper:   dc.b    "Paper",0
txt_su_lying:   dc.b    "Orientation",0
txt_su_dots:    dc.b    "Dots an inch",0
txt_papers:     dc.b    "A4",0,"A3",0,"A5",0,"B5",0,"Letter",0,"Legal",0,0
txt_lyings:     dc.b    "Portrait",0,"Landscape",0,0
txt_dpi_pins:   dc.b    "72",0,"216",0,0
txt_dpi_laser:  dc.b    "75",0,"150",0,"300",0,0
txt_su_pins:    dc.b    "on the dot matrix printer",0
txt_su_laser:   dc.b    "on the laser printer",0
txt_su_by:      dc.b    " ",$C3,$97," ",0
txt_su_mm:      dc.b    " mm, printed at ",0
txt_su_pct:     dc.b    " %",0
txt_ok:         dc.b    "OK",0
txt_comma:      dc.b    ", ",0
txt_mm:         dc.b    " mm",0
txt_onarch:     dc.b    ", along an arch",0
txt_inbowl:     dc.b    ", along a bowl",0
txt_turnl:      dc.b    ", turned left ",0
txt_turnr:      dc.b    ", turned right ",0
txt_degrees:    dc.b    " degrees",0
txt_textframe:  dc.b    "     a text frame at ",0
txt_picframe:   dc.b    "     a picture frame at ",0
txt_boxframe:   dc.b    "     a rectangle at ",0
txt_lineframe:  dc.b    "     a line at ",0
        even
kind_names:     dc.l    txt_textframe,txt_picframe,txt_boxframe,txt_lineframe
txt_size:       dc.b    " mm, ",0
txt_times:      dc.b    " × ",0
txt_folio:      dc.b    "Folio",0
txt_star:       dc.b    " *",0
txt_untitled_path:
                dc.b    "/untitled.folio",0
txt_newname:    dc.b    "/untitled",0
txt_dotfolio:   dc.b    ".folio",0
txt_t_open:     dc.b    "Open a Page",0
txt_t_saveas:   dc.b    "Save the Page As",0
txt_t_placepic: dc.b    "Place a Picture",0
txt_t_placesym: dc.b    "Place a Symbol",0
txt_otherfile:  dc.b    "Other File...",0
txt_nosyms:     dc.b    "No symbols in this folder.",0
sym_folder:     dc.b    "/system/symbols/",0
txt_t_placetext:
                dc.b    "Place a Text",0
txt_saved:      dc.b    "Saved.",0
txt_notsaved:   dc.b    "It could not be saved.",0
txt_notread:    dc.b    "That file could not be read.",0
txt_notpic:     dc.b    "That is not a picture Folio can place.",0
txt_large:      dc.b    "That Calamus picture is too large (32 kB at most).",0
txt_toobig:     dc.b    "That picture is too large (2048 x 2048 pixels at most).",0
txt_badpic:     dc.b    "That picture could not be read.",0
txt_nomem:      dc.b    "There is not enough memory for that picture.",0
txt_scrap:      dc.b    "/system/scrap.n68i",0
txt_nocdk:      dc.b    "No text was found in that Calamus document.",0
txt_calamus:    dc.b    "Read from a Calamus document: Save keeps it as a new .folio.",0
txt_nofonts:    dc.b    "The fonts are missing from /system/fonts/.",0
txt_ask:        dc.b    "Save the changes to this page?",0
txt_save:       dc.b    "Save",0
txt_dontsave:   dc.b    "Don't Save",0
txt_cancel:     dc.b    "Cancel",0
exts:           dc.b    "folio",0,"cvg",0,"cdk",0,0
save_kinds:     dc.b    ".folio",0,0
open_kinds:     dc.b    ".folio",0,".cdk",0,0
pic_kinds:      dc.b    ".png",0,".n68i",0,".cvg",0,".pi1",0,".pi2",0,".pi3",0,".pc1",0,".pc2",0,".pc3",0
                dc.b    ".neo",0,".spu",0,".spc",0,".iff",0,".ilbm",0,".lbm",0,".img",0,".crg",0,".ol",0,0
text_kinds:     dc.b    ".txt",0,".n68w",0,".cdk",0,".doc",0,0
        even
pic_exts:       dc.l    $637667,$706E67,$706931,$706932,$706933,$706331,$706332,$706333 ; cvg png pi1–3 pc1–3
                dc.l    $6E656F,$737075,$737063,$696666,$6C626D,0                       ; neo spu spc iff lbm
sizes:          dc.b    8,9,10,11,12,14,16,18,24,30,36,48,60,72,96
        even
papers:         dc.w    PAGE_W,PAGE_H,2970,4200,1480,2100,1760,2500,2159,2794,2159,3556   ; A4, A3, A5, B5, Letter, Legal
        even
dither:         incbin  "../dither.bin"         ; (png.s: the cube's parts for each place in a 4 × 4 matrix)
icon_pic:       incbin  "folio_icon.bin"

        bss
        even
keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
texts:      ds.l    1                           ; where its parts are in its memory
pics:       ds.l    1
fbuf:       ds.l    1
pool:       ds.l    1
pool_at:    ds.l    1
pc_pool:    ds.l    1
pc_at:      ds.l    1
prbuf:      ds.l    1                           ; a page printed
ubuf:       ds.l    1                           ; the pages kept to go back to: from its start,
u_top:      ds.l    1                           ;   to undo (u_top their end); from its end down,
r_bot:      ds.l    1                           ;   to redo (r_bot their start)
clipbuf:    ds.l    1                           ; a frame copied: its record, text, picture
clip_len:   ds.l    1                           ; (0: none)
min_span:   ds.l    1                           ; a frame's least size, dragged
ptr_x:      ds.l    1                           ; the pointer on the page, dragged
ptr_y:      ds.l    1
lw_t:       ds.l    1                           ; a line's width in pixels
lw_s:       ds.l    1                           ; … its span
sh_lw:      ds.l    1                           ; a shape drawn (draw_shape): its lines' width in pixels
sh_ground:  ds.l    1                           ; … its ground's pixel (−1: none), its lines'
sh_ink:     ds.l    1
sh_o:       ds.l    4                           ; … its left, top, right and bottom
sh_rad:     ds.l    1                           ; … its corners' radius
sh_l:       ds.l    1                           ; … a row of it: from, to
sh_r:       ds.l    1
sh_e:       ds.l    1
sh_on:      ds.l    1                           ; dashes: a dash's length in pixels
sh_per:     ds.l    1                           ; … a dash and its gap (0: whole lines)
turn_fx:    ds.l    1                           ; a frame turned, sized: the corner that stays, on the page
turn_fy:    ds.l    1
turn_base:  ds.w    1                           ; … turned by its handle: the pointer's angle less its own
orig_tx:    ds.w    2                           ; … dragged: its FR_TX and FR_TY at the press
tg_l:       ds.l    1                           ; … its ground: a row's left and right
tg_r:       ds.l    1
hd_col:     ds.l    1                           ; the colour of the chosen frame's handles
pt_w:       ds.l    1                           ; a picture drawn turned (pic_turned): its width and height in pixels
pt_h:       ds.l    1
pt_cos:     ds.l    1                           ; … its angle's cosine and sine (× 16384)
pt_sin:     ds.l    1
pt_cx2:     ds.l    1                           ; … twice its middle, across and down
pt_cy2:     ds.l    1
pt_x0:      ds.l    1                           ; … the pixels looked at: from, to (not included)
pt_x1:      ds.l    1
pt_y1:      ds.l    1
pt_rx:      ds.l    1                           ; … where in the picture a row of them begins (× 16384)
pt_ry:      ds.l    1
picked:     ds.b    MAX_FRAMES                  ; the frames chosen (1: chosen), the one of sel among them
orig_all:   ds.w    MAX_FRAMES*2                ; their places (X, Y) at the press, at the key
pick_sel:   ds.w    1                           ; sel as it was when they were chosen (another now: it alone)
al_how:     ds.w    1
spread:     ds.w    1                           ; 1: two pages are shown, side by side
mate:       ds.w    1                           ; … the other one (−1 none),
mate_x0:    ds.w    1                           ; … where it is across,
pair_r:     ds.w    1                           ; what is shown: its right edge (pixels, on the canvas)
f_tx:       ds.l    1                           ; finding: the text looked through,
f_tl:       ds.l    1                           ; … its bytes
finding:    ds.w    1                           ; the find bar is open
ffocus:     ds.w    1                           ; the keyboard is: 0 the page's, 1 its Find's, 2 its Replace's
fcur0:      ds.w    1                           ; their cursors (letters)
fcur1:      ds.w    1
find_buf:   ds.b    FB_ROOM                     ; what is to be found, what it is replaced by
repl_buf:   ds.b    FB_ROOM
rep_msg:    ds.b    24
tab_lim:    ds.l    1                           ; a tab measured (tab_fit): what follows it ends at this byte,
tab_pen:    ds.l    1                           ; … where the pen was,
lay_hyat:   ds.l    1                           ; a line broken: its last soft hyphen a hyphen fits at (its byte; −1 none)
tab_kind:   ds.w    1                           ; … and its stop's kind
            ds.w    1
lay_trk:    ds.l    1                           ; the paragraph measured and drawn (pf_set): its letters apart (font units),
lay_fx:     ds.w    1                           ; … their looks (PF_HOLLOW, PF_SHADOW),
gl_hol:     ds.w    1                           ; … $4000 if they are hollow (with gl_font: which letters are kept),
par_al:     ds.b    1                           ; … how its lines are set
            ds.b    1
pf_tmp:     ds.b    6                           ; a format worked on, and one it is held against
pf_cmp:     ds.b    6
shd_ramp:   ds.b    17                          ; the ramps of a shadow, and of the ground itself
gnd_ramp:   ds.b    17
pr_scale:   ds.l    1                           ; (the screen's, kept while printing)
pr_base:    ds.l    1
pr_bpl:     ds.l    1
lay_bx:     ds.l    1                           ; the box being filled (layout)
lay_by:     ds.l    1
lay_bw:     ds.l    1
lay_bh:     ds.l    1
lay_rx:     ds.l    1                           ; a row's span text can have (row_span)
lay_rw:     ds.l    1
flen:       ds.l    1
msg:        ds.l    1
frames:     ds.l    1
t0:         ds.l    1
scale:      ds.l    1                           ; pixels a tenth of a mm (16.16)
scroll_x:   ds.l    1
scroll_y:   ds.l    1
size_cur:   ds.l    1
pg_x:       ds.l    1                           ; the press on the page
pg_y:       ds.l    1
cv_base:    ds.l    1                           ; the canvas
cv_bpl:     ds.l    1
lay_font:   ds.l    1                           ; the text frame laid out: its font and sizes
lay_k:      ds.l    1
lay_lh:     ds.l    1
lay_asc:    ds.l    1
lay_ad:     ds.l    1
lay_adv:    ds.l    1
gl_em:      ds.l    1
sx:         ds.l    1                           ; outlines: where a contour began, where it is,
sy:         ds.l    1                           ; its curves' points
cx:         ds.l    1
cy:         ds.l    1
qx:         ds.l    1
qy:         ds.l    1
rx:         ds.l    1
ry:         ds.l    1
ex:         ds.l    1
ey:         ds.l    1
lx:         ds.l    1
ly:         ds.l    1
q_n:        ds.l    1
e_top:      ds.l    1
e_bot:      ds.l    1
e_left:     ds.l    1
e_right:    ds.l    1
edge_at:    ds.l    1
ras_dest:   ds.l    1
ras_end:    ds.l    1
ras_row:    ds.l    1
pic_bm:     ds.l    1
px_w:       ds.l    1
px_h:       ds.l    1
av_src:     ds.l    1                           ; (a picture of pixels drawn smaller)
av_sx:      ds.l    1
av_sy:      ds.l    1
av_px:      ds.l    1
av_py:      ds.l    1
av_x:       ds.l    1
av_y:       ds.l    1
av_rows:    ds.l    4
doc_end:    ds.l    1
px_tab:     ds.b    MAX_PX*PXT_SIZE             ; the pictures of pixels
px_rgb:     ds.l    256
px_map:     ds.w    MAX_PX
scrap_no:   ds.l    1                           ; the number of the scrap's picture written here last
scrap_head: ds.b    SCRAP_HEAD
px_head:    ds.b    12
px_used:    ds.b    MAX_PX
px_same:    ds.b    256
px_bad:     ds.w    1
av_kx:      ds.w    1
av_ky:      ds.w    1
av_j:       ds.w    1
av_dx:      ds.w    1
av_dy:      ds.w    1
size_fresh: ds.w    1
win_w:      ds.w    1
win_h:      ds.w    1
view_x:     ds.w    1
view_y:     ds.w    1
view_w:     ds.w    1
view_h:     ds.w    1
page_x0:    ds.w    1
page_y0:    ds.w    1
page_pw:    ds.w    1
page_ph:    ds.w    1
zoom:       ds.w    1
tool:       ds.w    1
nz:         ds.w    1                           ; frames
sel:        ds.w    1                           ; the frame chosen, −1 none
editing:    ds.w    1                           ; the frame typed in, −1 none
cur:        ds.w    1                           ; its cursor (a byte)
anchor:     ds.w    1                           ; the letters chosen: from here to the cursor (−1 none),
anc_fr:     ds.w    1                           ; in this frame's text
ty_at:      ds.w    1                           ; Bold or Italic chosen for what is typed next: where,
ty_fr:      ds.w    1                           ; in which frame's text,
ty_style:   ds.w    1                           ; and the style
drag_fr:    ds.w    1                           ; the frame pressed in while typing
sel_lo:     ds.l    1                           ; the letters chosen in the text being drawn
sel_hi:     ds.l    1
ramp_at:    ds.l    1                           ; the ramp letters are drawn with
def_pt:     ds.w    1
modified:   ds.w    1
asking:     ds.w    1
setup_on:   ds.w    1                           ; Page Setup's sheet open
pd_from:    ds.w    1                           ; what Print's sheet has chosen (ROM_PRINTASK's six bytes): its pages from, to
pd_to:      ds.w    1                           ;   (from 1; to 0: the end), its copies
pd_copies:  ds.w    1
pr_first:   ds.w    1                           ; the pages printed (from 0)
pr_last:    ds.w    1
su_laser:   ds.w    1                           ; … the printer then: 1 a laser printer, 0 pins
page_wl:    ds.l    1                           ; the page's size (tenths of a mm), each a long: its word at + 2
page_hl:    ds.l    1
page_w10:   ds.w    1                           ; … in millimetres (the rulers)
page_h10:   ds.w    1
th_w:       ds.w    1                           ; a small page's size: the page's shape
th_h:       ds.w    1
paper:      ds.b    1                           ; the page's paper (0 A4, A3, A5, B5, Letter, Legal)
landscape:  ds.b    1                           ; 1: lying
dpi:        ds.b    1                           ; printed: 2 as fine as the printer has it, 1 and 0 coarser
su_paper:   ds.b    1                           ; (as the sheet has them)
su_land:    ds.b    1
su_dpi:     ds.b    1
closing:    ds.w    1
blink:      ds.w    1
infront:    ds.w    1
drag_mode:  ds.w    1                           ; 1 moved, 2 a corner, 3 drawn, 4 typed in (5, 6 a guide, 7 a tab stop, 8 turned)
dragged:    ds.w    1
drag_corner:
            ds.w    1
size_focus: ds.w    1
press_x:    ds.w    1
press_y:    ds.w    1
press_mods: ds.w    1
orig_x:     ds.w    1
orig_y:     ds.w    1
orig_w:     ds.w    1
orig_h:     ds.w    1
cv_w:       ds.w    1
cv_h:       ds.w    1
clip_l:     ds.w    1
clip_t:     ds.w    1
clip_r:     ds.w    1
clip_b:     ds.w    1
fr_l:       ds.w    1
fr_t:       ds.w    1
fr_r:       ds.w    1
fr_b:       ds.w    1
cur_frame:  ds.w    1
nlines:     ds.w    1
page:       ds.w    1                           ; the page shown (0 the first)
strip_w:    ds.w    1                           ; the strip of pages in small: its width (0: none)
th_first:   ds.w    1                           ; the first page in it
npages:     ds.w    1
show_page:  ds.w    1                           ; the page drawn (shown or printed)
pg_num:     ds.w    1                           ; … its number
nguides:    ds.w    1
guide_i:    ds.w    1                           ; the guide dragged
guide_kind: ds.w    1                           ; … $8000 down, 0 across
link_mode:  ds.w    1                           ; 1: the next frame pressed is linked to
printing:   ds.w    1
pal_open:   ds.w    1
sym_on:     ds.w    1                           ; Place Symbol's sheet open
sym_cat:    ds.w    1                           ; its category chosen …
sym_ncat:   ds.w    1                           ; … of these many
sym_n:      ds.w    1                           ; the symbols in it
sym_tw:     ds.w    SYM_MAXN                    ; each one's size drawn
sym_th:     ds.w    SYM_MAXN
sym_bm:     ds.l    1                           ; where they are drawn
sym_cats:   ds.b    SYM_CATS*SYM_CN
sym_names:  ds.b    SYM_MAXN*SYM_NAMEL
sym_ent:    ds.b    64
sym_path:   ds.b    128
sym_file:   ds.b    192
sym_lab:    ds.b    SYM_NAMEL
        even
pal_was:    ds.w    1                           ; the colours to choose from: 1 the ink's, 2 the ground's
laser:      ds.w    1                           ; printed on a laser printer
colour:     ds.w    1                           ; … a colour laser printer: a toner at a time
plane:      ds.w    1                           ; … the toner printed now: 0 black, 1 cyan, 2 magenta, 3 yellow
pic_own:    ds.w    1                           ; the picture drawn is of pixels: colours of its own
pr_dots:    ds.l    1                           ; the pattern greys are made of dots by
pr_x0:      ds.w    1
pr_y0:      ds.w    1
pr_w:       ds.w    1
pr_h:       ds.w    1
pr_edit:    ds.w    1
lay_ok:     ds.w    1                           ; the lines laid out are lay_head's, at lay_pg
lay_head:   ds.w    1
lay_pg:     ds.w    1
lay_bf:     ds.w    1                           ; the box: its frame, its column, its lines so far
lay_bc:     ds.w    1
lay_look:   ds.w    1                           ; the look its letters are measured and drawn in now (LS_LOOK) …
lay_fam:    ds.w    1                           ; … and its font's family (style_font)
lay_top:    ds.l    1                           ; the next line's top in the box
lay_from:   ds.l    1                           ; where the line being broken starts
lay_arc:    ds.w    1                           ; the box is a line along an arc (arc_box)
lay_cols:   ds.w    1
lay_guard:  ds.w    1
lay_sp:     ds.w    1
lay_tab:    ds.w    1                           ; the line being laid out has a tab
tab_i:      ds.w    1                           ; the tab stop dragged
lay_off:    ds.l    1                           ; the row's start from its column's left
tab_org:    ds.l    1                           ; where the tab stops of the line walked are counted from
lay_spl:    ds.w    1
lay_fidx:   ds.w    1
lay_cur:    ds.w    1                           ; the style its letters are measured and drawn in now
lay_slant:  ds.w    1                           ; its letters slanted (italic)
gl_font:    ds.w    1
gl_rot:     ds.w    1                           ; the letters drawn are turned so (tenths of a degree; 0: upright)
gl_cos:     ds.w    1                           ; its cosine and sine (× 16384)
gl_sin:     ds.w    1
rot_a:      ds.w    1                           ; the text frame drawn is turned so (pen_px)
arc_on:     ds.w    1                           ; the text frame drawn lies along an arc (1 an arch, 2 a bowl; 0: not)
lay_k0:     ds.l    1                           ; the letters' own lay_k, and gl_em (the frame's or their look's,
gl_em0:     ds.l    1                           ; look_set): a raised or lowered letter's are five eighths of them (lift_set)
lay_rise:   ds.l    1                           ; … its baseline so far above its line's (tenths of a mm, 16.16)
lay_lift:   ds.w    1                           ; … which is set: LS_SUPER, LS_SUB, 0 neither
under_on:   ds.w    1                           ; a run of underlined letters is being drawn, its line still to be
under_x0:   ds.l    1                           ; … from here across
under_sty:  ds.b    1                           ; … its letters' style (LS_), and whether they are among those
under_sel:  ds.b    1                           ; chosen (−1), as its line's ramp is
under_max:  ds.w    1                           ; a line's pieces are being drawn: only where there is less of the ink
under_rev:  ds.b    256                         ; … how much of it (1–16) each colour of their ramp is, 0 any other
arc_sgn:    ds.w    1                           ; the arc made ready (arc_set): 1 an arch, −1 a bowl
arc_fa:     ds.w    1                           ; its frame's own turn, and that's cosine and sine
arc_fc:     ds.w    1
arc_fs:     ds.w    1
lay_ed:     ds.w    1                           ; the lines laid out were so with this typed in, and printing or not
lay_pr:     ds.w    1
arc_x0:     ds.l    1                           ; where the line drawn starts: the arc's start (16.16)
pos_gap:    ds.l    1                           ; … the same, of the line a place is looked for in (arc_even)
arc_gap:    ds.l    1                           ; the gap after each of its letters, spread along the arc (0: none)
ac_n:       ds.w    1                           ; the letters along arcs that are kept: how many, and each
arc_list:   ds.b    AC_MAX*AC_SIZE
arc_len:    ds.l    1                           ; the arc's length (tenths of a mm, 16.16)
arc_lines:  ds.w    1                           ; the text laid out along an arc: in how many lines
arc_n:      ds.w    1                           ; … the arc's (arc_set), and the next to be drawn
arc_i:      ds.w    1
            ds.w    1
cv_y:       ds.l    2                           ; (path_where, path_near: a place kept, the letters' middle over the curve,
cv_m:       ds.l    2                           ;   how near it came and where)
cv_best:    ds.l    2
cv_at:      ds.l    2
cv_co:      ds.l    2*8                         ; a curve: its four numbers across, and down
cv_tab:     ds.b    (CV_N+1)*CV_SIZE            ; … and its pieces' ends
path_i:     ds.w    1                           ; its point that is dragged, and where that is from the pointer
path_dx:    ds.w    1
path_dy:    ds.w    1
            even
arc_ro:     ds.l    2                           ; its outermost line's radius, from one to the next, from the first to the
arc_p:      ds.l    2                           ;   last, the rise there is for them all: doubles
arc_e:      ds.l    2
arc_s:      ds.l    2
arc_r:      ds.l    2                           ; its radius, half its angle (radians), its centre (tenths of a mm): doubles
arc_phi:    ds.l    2
arc_mx:     ds.l    2
arc_my:     ds.l    2
tr_pts:     ds.w    10                          ; a frame turned: its corners on the canvas, and the first again
rot_cx:     ds.l    1                           ; what is turned is turned about this (tenths of a mm, 16.16)
rot_cy:     ds.l    1
rot_ox:     ds.l    1                           ; … and moved to this
rot_oy:     ds.l    1
base_du:    ds.l    1                           ; the baseline of the line drawn (tenths of a mm, 16.16)
base_px:    ds.w    1
gb_left:    ds.w    1
gb_top:     ds.w    1
gb_w:       ds.w    1
gb_h:       ds.w    1
nedges:     ds.w    1
open_c:     ds.w    1
ras_x0:     ds.w    1
ras_y0:     ds.w    1
ras_w:      ds.w    1
ras_h:      ds.w    1
ras_mode:   ds.w    1
acc_min:    ds.w    1
acc_max:    ds.w    1
pic_dw:     ds.w    1
pic_dh:     ds.w    1
grp_n:      ds.w    1                           ; a Calamus picture's groups: how deep, the box of the
grp_x:      ds.w    1                           ; one records are read in (the picture's: 0, 0, 16384,
grp_y:      ds.w    1                           ; 16384), and those it lies in (each its end and its box)
grp_w:      ds.w    1
grp_h:      ds.w    1
grp_stack:  ds.b    GRP_MAX*GRP_SIZE
arc_cx:     ds.w    1                           ; an arc: its middle, its radii, the angle reached, its end
arc_cy:     ds.w    1
arc_rx:     ds.w    1
arc_ry:     ds.w    1
arc_a:      ds.w    1
arc_end:    ds.w    1
rec_kind:   ds.w    1                           ; the record drawn: 4 a path, 1 a line, 5 a circle, 7 an arc
flat_keep:  ds.w    1                           ; level edges are kept (a picture's line is drawn)
nflats:     ds.w    1
flats:      ds.l    MAX_FLATS*3                 ; each from x to x, at y (1/16 px)
rec_x:      ds.w    1
rec_y:      ds.w    1
rec_w:      ds.w    1
rec_h:      ds.w    1
rec_ff:     ds.w    1
rec_fa:     ds.w    1
rec_lf:     ds.w    1
rec_la:     ds.w    1
def_font:   ds.b    1
def_bold:   ds.b    1
def_italic: ds.b    1
def_align:  ds.b    1
at_font:    ds.b    1
at_bold:    ds.b    1
at_italic:  ds.b    1
at_align:   ds.b    1
def_cols:   ds.b    1
at_cols:    ds.b    1
def_ink:    ds.b    1
def_fill:   ds.b    1
def_lw:     ds.b    1
at_ink:     ds.b    1
at_fill:    ds.b    1
at_lw:      ds.b    1
ink_ramp:   ds.b    17
sel_ramp:   ds.b    17                          ; the same on the ground of letters chosen
pic_colour: ds.b    1
        even
frame_tab:  ds.b    MAX_FRAMES*FR_SIZE
zorder:     ds.b    MAX_FRAMES                  ; the frames, the lowest first
fonts:      ds.b    NFONTS*FN_SIZE
fam_mem:    ds.l    1                           ; the page's own fonts' files: room for each (FONT_MAX), from here
fl_n:       ds.w    1                           ; the fonts listed (list_fonts)
fm_items:   ds.b    ((FL_MAX+4)*6)+4            ; the bar's font menu's items
fam_names:  ds.b    FAMS_LEN                    ; the page's own fonts (families 2 on): each its file's name
fam_have:   ds.b    FAMS_LEN                    ; … and those read (load_fams)
fl_names:   ds.b    FL_MAX*FAM_NAME
fam_new:    ds.b    FAM_NAME                    ; a font added: its name
cfn_path:   ds.b    PATH                        ; … its Calamus file (the sheet opens there again)
font_path:  ds.b    PATH
slots:      ds.b    SLOTS*SL_SIZE
pc_tab:     ds.b    MAX_FRAMES*PC_SIZE
lines:      ds.b    MAX_LINES*LN_SIZE
edges:      ds.b    MAX_EDGES*E_SIZE
cross:      ds.b    (MAX_CROSS+1)*8
eorder:     ds.l    MAX_EDGES                   ; the edges by their tops
active:     ds.l    MAX_ACTIVE
acc:        ds.b    ACC_MAX+8
guides:     ds.w    MAX_GUIDES                  ; each its place (tenths of a mm), $8000 if down
part:       ds.b    MAX_FRAMES
inv:        ds.b    256
inv_ramp:   ds.b    256                         ; a Calamus picture's greys → how dark (a colour laser printer's)
dark_now:   ds.b    NCOLOURS+1                  ; the colours as dark as they are printed now (col_dark, or a toner's part)
pic_ramp:   ds.b    18
shape_ok:   ds.b    MAX_FRAMES                  ; each picture frame's shape found
shapes:     ds.b    MAX_FRAMES*SH_N*2           ; … its rows' leftmost and rightmost with ink
shape_bm:   ds.b    SH_N*SH_N                   ; (drawn here to find it)
rowink:     ds.b    PB_ROWS+8
        even
xmap:       ds.w    2400+8
dot_tab:    ds.b    8*8*32                      ; a laser printer's pattern (dot_table)
wide_row:   ds.b    PB_LINE+16                     ; a row of pixels, each two or four dots wide
prn_buf:    ds.b    PB_LINE+(3*20)+32
pb_w:       ds.l    1                           ; the page printed: its pixels across
pb_h:       ds.l    1                           ; … and down
pb_bpl:     ds.l    1                           ; … a row's bytes at prbuf
pb_scale:   ds.l    1                           ; … pixels a tenth of a mm (16.16)
pb_cols:    ds.l    1                           ; its columns on the printer
pb_left:    ds.l    1                           ; … and the columns left blank before them (in the middle)
pr_edge:    ds.w    1                           ; printed: a letter's dot where so many of its 16 parts are its (0: its edges greys)
pb_shift:   ds.w    1                           ; a laser printer: a pixel 1 << this of its dots either way
pb_mode:    ds.w    1                           ; pins: ESC *'s way (3: 240 columns an inch, 5: 72)
pb_step:    ds.w    1                           ; … the rows between two pins (3, or 1)
pb_passes:  ds.w    1                           ; … the passes a band (3, or 1)
prn_path:   ds.b    256
ruler_buf:  ds.b    8
su_buf:     ds.b    64                          ; Page Setup's line: the paper's size, how large it is printed
pgnum_buf:  ds.b    16
title:      ds.b    80
status_buf: ds.b    200
size_buf:   ds.b    8
num_buf:    ds.b    12
ch_buf:     ds.b    8
new_path:   ds.b    PATH
old_path:   ds.b    PATH
place_path: ds.b    PATH
        even
room:                                           ; APP_MEMORY from here
