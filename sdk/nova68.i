; Nova 68 – definitions for programs.
;
;       include "nova68.i"
;
; Build a program with:  nova68-asm prog.s  (the built-in assembler, see docs/manual/32-assembler.md)
;   or rmac -p -m68040 -i<sdk> -o prog.n68 prog.s
;   or vasmm68k_mot -Ftos -m68040 -quiet -I<sdk> -o prog.n68 prog.s
;
; Source code should work in both rmac and vasm: macros as "macro name" … "endm",
; sections with text, data and bss, and no local labels named like size
; suffixes (.b, .w, .l, .s, .d, .p) or short register names (.r, .x).
; See docs/manual/34-rom.md for the API and Part 2 of the manual for the hardware.

        include "hardware.i"

; --- The system ROM's API: function number in D0, then TRAP #1 --------------

ROM_VERSION     equ     0               ; → D0 = version
ROM_PUTCHAR     equ     1               ; D1 = Unicode character
ROM_PRINT       equ     2               ; A0 = UTF-8 string, zero-terminated
ROM_LOCATE      equ     3               ; D1 = column, D2 = row
ROM_CLS         equ     4
ROM_SETCOLOR    equ     5               ; D1 = text colour, D2 = background colour
ROM_WAITVBL     equ     6               ; → D0 = the vblank counter
ROM_PRINTHEX    equ     7               ; D1 = value, D2 = number of digits 1–8
ROM_PRINTDEC    equ     8               ; D1 = signed number
ROM_GETCURSOR   equ     9               ; → D0 = column << 16 | row
ROM_SETVBLHOOK  equ     10              ; A0 = routine (ending with RTS) or 0
ROM_OPEN        equ     11              ; A0 = path, D1 = mode → D0 = handle or error
ROM_CLOSE       equ     12              ; D1 = handle
ROM_READ        equ     13              ; D1 = handle, A0 = buffer, D2 = length → D0 = bytes
ROM_WRITE       equ     14              ; D1 = handle, A0 = buffer, D2 = length → D0 = bytes
ROM_SEEK        equ     15              ; D1 = handle, D2 = position, D3 = origin → D0 = position
ROM_EXIT        equ     16              ; D1 = exit code
ROM_LOAD        equ     17              ; A0 = path, A1 = buffer, D1 = at most this many bytes → D0 = bytes or error
ROM_MUSICPLAY   equ     18              ; A0 = .n68s song in RAM, D1 ≠ 0: start again at the end → D0 = 0 or error
ROM_MUSICSTOP   equ     19
ROM_MUSICPOS    equ     20              ; → D0 = −1 if no song is playing, otherwise position << 16 | row
ROM_GETCHAR     equ     21              ; D1 = 0: at once, ≠ 0: wait → D0 = typed character (Unicode), 0 = none
ROM_RUN         equ     22              ; A0 = a program's path from the drive's top: it starts instead of this
                                        ;   one, which starts again when it ends (D0 = 1 ended, D1 its code;
                                        ;   D0 = 2 could not start, D1 the error). Returns only if not found
ROM_GFXCANVAS   equ     23              ; A0 = pixels (a byte each), D1 = bytes a line, D2 = width, D3 = height
ROM_GFXCLIP     equ     24              ; D1, D2 = top left, D3, D4 = bottom right (not included)
ROM_GFXFILL     equ     25              ; D1 = x, D2 = y, D3 = width, D4 = height, D5 = colour
ROM_GFXFRAME    equ     26              ; the same, a frame a pixel wide
ROM_GFXTEXT     equ     27              ; A0 = UTF-8, D1 = x, D2 = y, D3 = colour, D4 = style → D0 = x after
ROM_GFXTEXTW    equ     28              ; A0 = UTF-8, D1 = style → D0 = its width
ROM_GFXPICTURE  equ     29              ; A0 = pixels (0 see-through), D1 = x, D2 = y, D3 = width, D4 = height
ROM_GUIBUTTON   equ     30              ; A0 = label, D1 = x, D2 = y, D3 = width, D4 = height, D5 = 1 the default
ROM_GUITHEME    equ     31              ; A0 = 8 colours (TH_TEXT …) or 0 → D0 = the theme's address
ROM_GUISEGMENTS equ     32              ; A0 = labels (each ending with 0, then an empty one), D1 = x, D2 = y,
                                        ;   D3 = each one's width, D4 = height, D5 = chosen (−1 none) → D0 = how many
ROM_GUICHECKBOX equ     33              ; A0 = label, D1 = x, D2 = y, D5 ≠ 0 ticked → D0 = its width with the label
ROM_GUISLIDER   equ     34              ; D1 = x, D2 = y, D3 = width, D5 = value 0–1000 (14 high)
ROM_GUIFIELD    equ     35              ; A0 = text, D1 = x, D2 = y, D3 = width, D4 = height, D5 = cursor (−1 none;
                                        ;   the text drawn from a letter far enough on that it is in sight)
ROM_GUILISTROW  equ     36              ; A0 = text, D1 = x, D2 = y, D3 = width, D4 = height, D5 = 0, 1 chosen, 2 stripe
ROM_GUISTEPPER  equ     37              ; A0 = text, D1 = x, D2 = y, D3 = width, D4 = height
ROM_GUIHIT      equ     38              ; D1 = x, D2 = y, D3 = width, D4 = height, D5, D6 = a point → D0 = 1 in it
ROM_LOADAT      equ     39              ; A0 = a program's path, A1 = where (even), D1 = the room there
                                        ;   → D0 = what it takes (text, data, BSS) or an error; moved to run there
ROM_FORMDRAW    equ     40              ; A0 = a form (.form), A1 = its values (a long for each id, from 1) or 0,
                                        ;   D1 = the id of the field with the cursor, or 0 (its upper word: the
                                        ;   cursor before letter n − 1, 0 after its last): its controls drawn, an
                                        ;   open popup's menu over them
ROM_FORMHIT     equ     41              ; A0 = a form, A1 = its values, D1, D2 = a point → D0 = the id there (0
                                        ;   none), in its upper word the part: the segment or option, the slider's
                                        ;   value there, a stepper's side ($FFFF <, 1 >), a list's item (from 0,
                                        ;   $FFFF none; $8000 + the first to show on its scroll bar), a popup's
                                        ;   item in its open menu ($FFFF the popup itself)
ROM_FORMFIND    equ     42              ; A0 = a form, D1 = an id → D0 = its control (CTL_…), or 0
ROM_GFXCANVASGET equ    43              ; D1 = 0 → D0 = the canvas's pixels (its top left), 1 its bytes a line,
                                        ;   2 its width, 3 its height: to draw on it directly, or with the blitter
ROM_MUSICMUTE   equ     44              ; D1 = the channels the song plays not heard (bit n: channel n), 0 all
ROM_MUSICSPEED  equ     45              ; D1 = the song's speed 1–31, D2 = its tempo 32–255 (0: as it is), from
                                        ;   the next tick
ROM_ALERT       equ     46              ; A0 = the message (UTF-8, a line feed a new line, long lines wrapped),
                                        ;   A1 = the buttons ("Save|Don't Save|Cancel", 0 or "" is OK), A2 = a
                                        ;   title or 0, D1 = ALERT_… → D0 = the button pressed (1 the first, the
                                        ;   default: Return; Esc the last). It waits: in a program on the canvas,
                                        ;   what was under it put back; in NovaOS in a window of its own
ROM_ALERTDRAW   equ     47              ; D1, D2 = where on the canvas, D3 = the button pressed (0 none), D4 = 1
                                        ;   without its edge: the last alert's box drawn (for what shows alerts
                                        ;   instead, AlertHook)
ROM_ALERTHIT    equ     48              ; D1, D2 = a point in the last alert's box → D0 = its button there, or 0
ROM_ALERTHOOK   equ     49              ; A0 = what shows alerts instead of the ROM (NovaOS), 0 none: called with
                                        ;   A0 = the alert's layout (AL_W, AL_H its size), it answers D0
ROM_MEMALLOC    equ     50              ; D1 = bytes (−1: → D0 the most there is in one block), D2 = MEM_CLEAR or 0
                                        ;   → D0 = a block of them (on 16 bytes), 0 if there is not room. A
                                        ;   program's from its free RAM's top down; in NovaOS an app's from the
                                        ;   apps' memory, freed when its window closes
ROM_MEMFREE     equ     51              ; A0 = a block MemAlloc gave → D0 = 0, −1 if it is not one
ROM_MEMHOOK     equ     52              ; A0 = what gives memory instead of the ROM (NovaOS's), or 0
MEM_CLEAR       equ     1               ; (MemAlloc) the block cleared to 0
ROM_FORMTEXT    equ     53              ; A0 = a form, D1 = an id, A1 = a text in place of that control's (for
                                        ;   segments, options, a list or a popup: its items, each ending with 0,
                                        ;   an empty one after the last; not copied) → D0 = 0, −1 no such id
ROM_GUIRADIO    equ     54              ; A0 = label, D1 = x, D2 = y, D5 ≠ 0 chosen → D0 = its width with the label
ROM_GUIPOPUP    equ     55              ; A0 = the text chosen, D1 = x, D2 = y, D3 = width, D4 = height: a popup
ROM_GUIPROGRESS equ     56              ; D1 = x, D2 = y, D3 = width, D4 = height, D5 = how far, 0–1000
ROM_APPWINDOW   equ     57              ; (an app, in NovaOS) D1 = a window's number of its own (1–15), D2 × D3 its
                                        ;   contents' size, A0 its title (yours, read each time) or 0, D4 = 1 your
                                        ;   other windows wait while it is open → D0 = 0, −1; in front if open.
                                        ;   D1 = 0: your first window in front (the rest not looked at)
ROM_APPWINCLOSE equ     58              ; D1 = a window's number of its own (0: all of them, the app ends) → D0
ROM_APPWINHOOK  equ     59              ; A0 = what opens an app's own windows instead (NovaOS's), or 0
ROM_GUIFIELDKEY equ     60              ; a key for a text field, as EV_KEY gives it (D1 a character, or 0 and
                                        ;   D2 a key, D3 MOD_…): A0 = its text (UTF-8), D4 = its room (bytes, the
                                        ;   0 too), D5 = its cursor (letters; −1 its end) → D0 = the cursor after
                                        ;   it (bit 16: the text changed), −1 not a field's key (Return, Esc, Tab,
                                        ;   Up, Down …). Letters in at the cursor, Left, Right (Cmd: start, end),
                                        ;   Home, End, Backspace, Delete (Cmd+Backspace: all before it), Cmd+V
                                        ;   pastes the clipboard's first line, Cmd+C copies it all, Cmd+X cuts it
GFK_CHANGED     equ     16              ; (bit) ROM_GUIFIELDKEY: the text changed
ROM_GUIFIELDHIT equ     61              ; A0 = a field's text, D1 = its x, D2 = a press's x, D3 = its width, D5
                                        ;   = its cursor as ROM_GUIFIELD was given it → D0 = the letter the press
                                        ;   is before (the cursor there)
ROM_FONTTEXT    equ     62              ; A0 = UTF-8, A1 = a font (.n68f), D1 = x, D2 = y (its letters' top), D3 =
                                        ;   colour, D4 = style (STYLE_BOLD) → D0 = x after; on the canvas
ROM_FONTTEXTW   equ     63              ; A0 = UTF-8, A1 = a font, D1 = style → D0 = its width
ROM_CONSOLEFONT equ     64              ; A0 = an 8 × 8 font (.n68f) for PRINT and the console, or 0 the ROM's
                                        ;   → D0 = 0, −1 if it is not 8 × 8
ROM_MUSICSYNC   equ     65              ; what the song has just done, for a picture that goes with it. D1 = 0: its
                                        ;   markers (the effect Sxx), 1–255: the notes of that instrument, SYNC_PAD
                                        ;   + 1–16: those of a drum kit's pad → D0 = how many so far (upper word: a
                                        ;   new one when it has changed), the last marker's xx, or the last note << 8
                                        ;   | its volume 0–64 (lower word)
SYNC_PAD        equ     $100
ROM_GUIFONT     equ     66              ; A0 = a font (.n68f) at most 10 rows high, or 0: the ROM's. The text of
                                        ;   the controls, GfxText and GfxTextW are its letters from now on (code's,
                                        ;   all 6 wide, still the ROM's), what it lacks as near as it has → D0 = 0,
                                        ;   −1 if it is no such font. A program started has the ROM's. A button's,
                                        ;   a stepper's or a segment's label too wide for its place in the font
                                        ;   is drawn in the ROM's narrower letters
ROM_PRINTASK    equ     67              ; Print's sheet, asked before a printout is sent: D1 = its pages (0: not
                                        ;   known), D2 = the page shown (0: none), A1 = 0, or six bytes for what
                                        ;   is chosen (words: the first page, the last, 0 to the end, the copies)
                                        ;   → D0 = 1 print it, 0 not (Cancel). In NovaOS: a sheet with the three
                                        ;   printers (the one chosen is set: HOST_PRNPAPER), All, This or From–to
                                        ;   of its pages, and the copies; with A1 = 0 the printer prints those
                                        ;   pages and copies of what is sent next (HOST_PRNPAGES), with a buffer
                                        ;   the program prints them itself. Without NovaOS: 1, all of it once
ROM_PRINTHOOK   equ     68              ; A0 = what shows Print's sheet (NovaOS's), 0 none: called with
                                        ;   ROM_PRINTASK's registers, it answers D0
ROM_GUISHAPE    equ     69              ; the controls' boxes: D1 = 0 round corners, 1 square, 2 square and raised
                                        ;   (D2 = the light colour of their top and left, D3 = the dark one of
                                        ;   their foot and right), any other: only asked → D0 = as they were. A
                                        ;   program started has round ones

; A form (.form): a window's controls, as the form designer lays them out (ROM_FORMDRAW)
FORM_MAGIC      equ     0               ; L  "NFRM"
FORM_VERSION    equ     4               ; W  1
FORM_W          equ     6               ; W  its size: the window's contents
FORM_H          equ     8
FORM_COUNT      equ     10              ; W  its controls, after the header
FORM_TITLE      equ     12              ; L  its title (from the form's start), or 0
FORM_HEAD       equ     16
CTL_KIND        equ     0               ; B  FK_…
CTL_FLAGS       equ     1               ; B  FF_…
CTL_ID          equ     2               ; W  its number (1 on; its value is the id's long), 0: not pressed
CTL_X           equ     4               ; W  its place and size in the window's contents
CTL_Y           equ     6
CTL_W           equ     8
CTL_H           equ     10
CTL_TEXT        equ     12              ; L  its text (from the form's start; segments: one after another,
                                        ;   an empty one after the last), or 0
CTL_NAME        equ     16              ; L  its name (from the form's start), or 0
CTL_SIZE        equ     20
FK_LABEL        equ     1               ; text; its value a text in place of the form's
FK_BUTTON       equ     2               ; its value a text in place of the form's
FK_CHECKBOX     equ     3               ; its value ≠ 0: ticked
FK_SEGMENTS     equ     4               ; its value: the one chosen
FK_SLIDER       equ     5               ; its value 0–1000
FK_FIELD        equ     6               ; its value: its text
FK_STEPPER      equ     7               ; its value a text in place of the form's
FK_BOX          equ     8               ; a frame round others
FK_RADIO        equ     9               ; options, one under another: its value the one chosen
FK_LIST         equ     10              ; a list: its value the one chosen (low word, $FFFF none), the first shown
                                        ;   (upper word)
FK_POPUP        equ     11              ; a popup: its value the one chosen (low word), its menu open (upper ≠ 0)
FK_PROGRESS     equ     12              ; a bar: its value how far, 0–1000
FF_BOLD         equ     1               ; a label's text bold; a button: the default
FF_DIM          equ     2               ; a label's text less seen
FF_RIGHT        equ     4               ; a label's text at its right …
FF_CENTRE       equ     8               ; … or in its middle
FF_FIXED        equ     16              ; a label's letters each 6 wide

; A font (.n68f, the editor's Font Editor makes them; ROM_FONTTEXT draws with one): letters of one height,
; each its own width or all the same, for the Latin-1 codes from FNT_FIRST on. A letter of width 0 is not in
; it (drawn as its ?). Its rows after the widths (FNT_WIDTHS + FNT_COUNT, rounded up to even): FNT_H rows a
; letter, FNT_RB bytes a row, bit 7 of a row's first byte the leftmost pixel
FNT_MAGIC       equ     0               ; L  "N68F"
FNT_H           equ     4               ; W  its letters' rows (1–32)
FNT_RB          equ     6               ; W  bytes a row: 1 (letters up to 8 wide) or 2 (up to 16)
FNT_FIRST       equ     8               ; W  the first letter's code (Latin-1)
FNT_COUNT       equ     10              ; W  how many letters
FNT_FIXED       equ     12              ; W  every letter's width (8 for 8 × 8), 0: each its own
FNT_SPACE       equ     14              ; W  pixels between letters
FNT_WIDTHS      equ     16              ; B  each letter's width

; Text styles (ROM_GFXTEXT)
STYLE_BOLD      equ     1
STYLE_FIXED     equ     2               ; each letter 6 pixels wide

; The theme's colours (palette indices), NovaOS's by default
TH_TEXT         equ     0
TH_TEXTDIM      equ     1
TH_ACCENT       equ     2               ; the default button, a chosen thing
TH_ONACCENT     equ     3               ; text on the accent
TH_BUTTON       equ     4               ; a button's face
TH_EDGE         equ     5               ; a button's edge
TH_WINDOW       equ     6               ; a window's inside
TH_SHADE        equ     7               ; lines, a field's edge

; --- Keys: the codes INP_KEY gives (USB HID usage codes) for some of them -------
KEY_SPACE       equ     $2C
KEY_W           equ     $1A
KEY_M           equ     $10
KEY_LBRACKET    equ     $2F                     ; [ and ]: back and forward
KEY_RBRACKET    equ     $30
KEY_O           equ     $12
; ROM_ALERT's icons, and its layout's size (what AlertHook's routine gets in A0)
ALERT_NONE      equ     0
ALERT_INFO      equ     1
ALERT_WARNING   equ     2
ALERT_QUESTION  equ     3
ALERT_ERROR     equ     4
AL_W            equ     0               ; W  the alert's box: its width …
AL_H            equ     2               ; W  … and its height
AL_COUNT        equ     6               ; W  its buttons (Esc answers the last)

KEY_RETURN      equ     $28
KEY_ESC         equ     $29
KEY_BACKSPACE   equ     $2A
KEY_RIGHT       equ     $4F
KEY_LEFT        equ     $50
KEY_DOWN        equ     $51
KEY_UP          equ     $52
KEY_ENTER       equ     $58
KEY_D           equ     $07
KEY_N           equ     $11
KEY_F2          equ     $3B
KEY_DELETE      equ     $4C
KEY_A           equ     $04
KEY_B           equ     $05
KEY_F           equ     $09
KEY_G           equ     $0A
KEY_S           equ     $16
KEY_T           equ     $17
KEY_X           equ     $1B
KEY_Y           equ     $1C
KEY_C           equ     $06
KEY_V           equ     $19
KEY_Z           equ     $1D

; --- An app (.app): a program NovaOS runs in a window of its own ------------------
; It starts with this header (its first bytes), then NovaOS calls its event routine with D0 =
; what happened, D1, D2 and D3 its values; it answers in D0. It draws with the ROM's drawing
; calls on its window's contents, 0, 0 their top left, which NovaOS has made the canvas.
APP_MAGIC       equ     0               ; L  "NAPP"
APP_EVENT       equ     4               ; L  its event routine
APP_W           equ     8               ; W  its contents' width …
APP_H           equ     10              ; W  … and height
APP_TITLE       equ     12              ; L  its name (UTF-8), for its window's title bar
APP_MEMORY      equ     16              ; L  memory it wants after its BSS (not cleared), or 0
APP_TYPES       equ     20              ; L  the kinds of file it opens, or 0: their extensions in small letters,
                                        ;   each ending with 0, an empty one after the last ("mod",0,"xm",0,0);
                                        ;   an app in system/apps/ opens them when they are double-clicked
APP_ICON        equ     24              ; L  its icon, or 0 (NovaOS's for apps): 32 × 32, a byte a pixel in
                                        ;   NovaOS's palette, 0 see-through; NovaOS makes a small one of it
APP_MENU        equ     28              ; L  its menu in the menu bar while its window is in front, or 0: its
                                        ;   title.l, then items: id.w (1 on), text.l (a tab before its keys);
                                        ;   0, 0 a line between; −1.w after the last (EV_MENU); MENU_SUB,
                                        ;   a menu (title.l, items …) a submenu beside it; an id with
                                        ;   MENU_CHECKED a tick before it (the app sets and clears it).
                                        ;   MENU_MORE.w after the last instead of −1: another menu follows
                                        ;   (title.l, items …), beside it in the bar, up to four in all;
                                        ;   where the bar has no room they are submenus of the first
MENU_SUB        equ     $7FFE           ; (an item's id) a submenu: its text.l a menu, as APP_MENU's
MENU_MORE       equ     -2              ; (after a menu's last item) the app's next menu follows
MENU_CHECKED    equ     $4000           ; (in an item's id, below $4000) a tick before it: the option on,
                                        ;   or the one chosen; EV_MENU gives the id without it
APP_KEEP        equ     32              ; L  APP_KEEPSIZE bytes of its own that NovaOS keeps with its window
                                        ;   (novaos.cfg) and puts back when it starts again (EV_OPEN, D1 = 1),
                                        ;   or 0. They start with the file it shows ("/notes/a.txt"), or 0
APP_FLAGS       equ     36              ; L  APPF_…
APP_HEADER      equ     40              ; (the header's size)
APP_KEEPSIZE    equ     256
APPF_SIZE       equ     1               ; its window can be sized and zoomed (EV_DRAW gives its size)
APPF_DOCS       equ     2               ; a window for each file: a file opened with it opens one of its own,
                                        ;   or brings forward the one whose APP_KEEP names it
APPF_KIND       equ     $F00            ; its kind: where the Apps menu lists it (none: at its foot)
APPK_DEVELOP    equ     $100            ;   Development
APPK_GRAPHICS   equ     $200            ;   Graphics
APPK_MUSIC      equ     $300            ;   Music
APPK_INTERNET   equ     $400            ;   Internet
APPK_GAMES      equ     $500            ;   Games
APPK_TOOLS      equ     $600            ;   Tools
APPK_SYSTEM     equ     $700            ;   System
APPK_OFFICE     equ     $800            ;   Office
APPF_RIGHT      equ     8               ; the right button (and Ctrl+click) in its contents is its own:
                                        ;   EV_PRESS with MOD_RIGHT (without it, NovaOS's window menu)
APPF_FILLS      equ     4               ; it fills all its contents itself (EV_DRAW): NovaOS does not make
                                        ;   them white first
; What happened (D0); D4 = the window it happened in: its number in the app, 0 its first (an app may
; open more of its own, ROM_APPWINDOW)
EV_OPEN         equ     0               ; its window opened: D1 = 1 when NovaOS starts again with it, what
                                        ;   it kept (APP_KEEP) back, 0 new; D2 = NovaOS's information (NI_…)
EV_DRAW         equ     1               ; draw your contents: D1 = width, D2 = height
EV_PRESS        equ     2               ; pressed: D1 = x, D2 = y in its contents, D3 = MOD_… (MOD_DOUBLE:
                                        ;   the second click of a double-click)
EV_KEY          equ     3               ; its window in front: D1 = a character typed, or 0 and D2 = a key
                                        ;   (KEY_…), D3 = MOD_…: Cmd+W and Cmd+M stay NovaOS's
EV_TICK         equ     4               ; once a frame: D1 = 1 if its window is in front, D2, D3 = the
                                        ;   pointer in its contents (its first window's; perhaps outside them)
EV_CLOSE        equ     5               ; its window closes (it may answer APP_STAY, and ask first)
EV_FILE         equ     6               ; a file given to it: D1 = its path ("/Music/song.mod"), D2 = 0 opened
                                        ;   with it (a double-click), 1 dropped on its window (a folder's path
                                        ;   ends with /), D3 = a line to show (1 the first), or 0
EV_SCROLL       equ     7               ; the wheel over its window: D1 = steps, > 0 down; D2, D3 = the pointer
EV_MENU         equ     8               ; an item of its menu (APP_MENU) chosen: D1 = its id
EV_DRAG         equ     9               ; each frame the button is held after a press in it: D1 = x, D2 = y
                                        ;   (outside its contents too)
EV_LEAVE        equ     10              ; NovaOS makes way for a program, starts again or is shut down: save what must be
; The keys held (D3)
MOD_SHIFT       equ     1
MOD_CTRL        equ     2
MOD_ALT         equ     4
MOD_CMD         equ     8
MOD_DOUBLE      equ     16              ; (EV_PRESS) the second click of a double-click
MOD_RIGHT       equ     32              ; (EV_PRESS) the right button, or a Ctrl+click (APPF_RIGHT)
; Its answer (D0): bits
APP_REDRAW      equ     1               ; draw me again (EV_DRAW)
APP_CLOSE       equ     2               ; close my window
APP_STAY        equ     4               ; (to EV_CLOSE) not yet: my window stays open, in front
APP_RUN         equ     8               ; run the program A0 (its path from the drive's top; a source is built
                                        ;   first, if it has to be, and an app opened)
APP_RELOAD      equ     16              ; files changed (one saved, made): NovaOS's folders read again
APP_OPEN        equ     32              ; open the file or folder A0 (its path from the drive's top) as a
                                        ;   double-click opens it (a folder in a window of its own)
APP_EDIT        equ     64              ; open the file A0 as text, in the app for texts (the editor); a picture
                                        ;   in Paint
APP_QUIT        equ     128             ; close window A0 (its number, NI_LIST's) as its close button does:
                                        ;   an app is asked first (EV_CLOSE)
APP_FRONT       equ     256             ; bring window A0 (its number) to the front, out of the Dock
APP_LINE        equ     512             ; (with APP_EDIT) A1 = the line to show, from 1
APP_RESIZE      equ     1024            ; my window's contents this size: A1 = the width in its upper word, the
                                        ;   height in its lower (to EV_OPEN too); drawn whole
APP_POPUP       equ     2048            ; a menu at the pointer: A0 = its items, as APP_MENU's after its title
                                        ;   (id.w, text.l …, −1.w); the one chosen comes as EV_MENU. Held
                                        ;   from a right press, an item let go on is chosen
APP_REDRAWALL   equ     4096            ; all my windows drawn again (EV_DRAW, each its D4)
APP_HIDE        equ     8192            ; my window off the screen, and not in the Dock: the one behind it is in
                                        ;   front, and I have EV_TICK as before (NI_VERSION 4)
APP_SHOW        equ     16384           ; … and there again, in front

; NovaOS's information for apps: EV_OPEN gives its address (D2); NovaOS keeps it up to date, every
; frame, and its shares of the CPU every second
NI_MAGIC        equ     0               ; L  "NOSI"
NI_VERSION      equ     4               ; W  4
NI_WINDOWS      equ     6               ; W  the windows' entries at NI_LIST (window n is entry n)
NI_CPU          equ     8               ; W  the CPU's share used in the last second, in tenths of a percent
                                        ;    (all it did, interrupts too: SYS_IDLE_COUNT)
NI_HISTORY_AT   equ     10              ; W  the newest of NI_HISTORY's (a ring of 128)
NI_HISTORY      equ     12              ; 128 × B: each second's share of the CPU, percent ($FF: before NovaOS)
NI_RAM          equ     140             ; L  the RAM's size
NI_SYSTEM       equ     144             ; L  NovaOS's memory: its start (its program) …
NI_SYSSIZE      equ     148             ; L  … and its size (its program, screens and buffers)
NI_POOL         equ     152             ; L  the apps' memory: its start …
NI_POOLSIZE     equ     156             ; L  … and its size
NI_FRAMES       equ     160             ; L  frames NovaOS has drawn
NI_BLOCKS       equ     164             ; L  the apps' blocks (ROM_MEMALLOC): where their list is …
NI_BLOCKCOUNT   equ     168             ; W  … and how many (BI_SIZE each)
NI_PICTURES     equ     170             ; W  how far into this the windows' pictures are, NI_WINDOWS × NP_SIZE
                                        ;   (from version 4 on; 0 before)
NI_LIST         equ     172             ; NI_WINDOWS × WI_SIZE: its windows
WI_KIND         equ     0               ; W  0 not open, or WK_…
WI_FLAGS        equ     2               ; W  WF_…
WI_ROOM         equ     4               ; L  an app's memory: its start …
WI_ROOMSIZE     equ     8               ; L  … and its bytes (0: not an app)
WI_CPU          equ     12              ; W  its app's share of the CPU in the last second, tenths of a percent
WI_NAME         equ     16              ; 32 B: its title (UTF-8, ending with 0)
WI_BLOCKS       equ     48              ; L  its app's blocks (ROM_MEMALLOC): their bytes
WI_SIZE         equ     52
NP_X            equ     0               ; W  a window's place on the screen, its frame too (signed) …
NP_Y            equ     2
NP_W            equ     4               ; W  … and its size
NP_H            equ     6
NP_PIXELS       equ     8               ; L  what is in it: NP_W × NP_H bytes, NovaOS's colours, 0 see-through (its
                                        ;   corners), also where another window is over it
NP_ORDER        equ     12              ; W  1 the one behind all others, 2 the next …; 0 not on the screen
NP_PATH         equ     16              ; L  its folder's or its file's path, an app's own ("system/apps/paint.app")
NP_SIZE         equ     20
BI_ADDR         equ     0               ; L  a block in NI_BLOCKS's list: where it is …
BI_LEN          equ     4               ; L  … and its bytes
BI_SIZE         equ     12
WK_FOLDER       equ     1
WK_APP          equ     2
WK_PICTURE      equ     3
WK_OTHER        equ     4               ; About, the Control Panel, a question
WF_FRONT        equ     1               ; in front
WF_DOCK         equ     2               ; put away in the Dock

; A tracker song as NovaOS's tracker edits it (HOST_TRACKREAD …, "N68T"): every pattern at a place of
; its own, 256 rows of 32 cells (a cell as in an .n68s); what it does not edit (the instruments …)
; after them as JSON, given back as it is
TRK_MAGIC       equ     0               ; L  "N68T"
TRK_VERSION     equ     4               ; W  1
TRK_CHANNELS    equ     6               ; W  3–32
TRK_SPEED       equ     8               ; W  ticks a row, 1–31
TRK_TEMPO       equ     10              ; W  32–255
TRK_NPOS        equ     12              ; W  positions in the order list, 1–256
TRK_NPAT        equ     14              ; W  patterns, 1–256
TRK_NINST       equ     16              ; W  instruments (their names at TRK_NAMES)
TRK_FLAGS       equ     18              ; W  TRKF_…
TRK_RESTLEN     equ     20              ; L  the JSON's length (with its 0)
TRK_PLAY        equ     24              ; W  what HOST_TRACKSONG makes: TRK_PLAYSONG, …PATTERN, …NOTE or …PLACE
TRK_PLAYA       equ     26              ; W  the song from position …, the pattern …, the note … (MIDI), the position …
TRK_PLAYB       equ     28              ; W  … and row …, … from row …, … with instrument, … from row
TRK_PLAYFLAGS   equ     30              ; W  bit 0: in place, over the song in the buffer (playing), only if it
                                        ;   is laid out the same (else ERR_NOT_SAME): what was changed heard
                                        ;   without starting again
TRK_TITLE       equ     $20             ; 64 B: the song's title (UTF-8, ending with 0)
TRK_TRYLINE     equ     $60             ; L  a 303's line tried (TMB_…): heard in HOST_TRACKSONG's, though not in the image; 0 none
TRK_TRYDRUMS    equ     $64             ; L  a drum groove tried, the same
TRK_LOOPFROM    equ     $68             ; W  a loop: TRK_PLAYSONG plays only the positions from this one, + 1 (0: no loop) …
TRK_LOOPTO      equ     $6A             ; W  … to this one, + 1, round and round (started outside it: from its first)
TRK_LOOPROW     equ     $6C             ; W  a loop of one position: from this row …
TRK_LOOPROWS    equ     $6E             ; W  … so many rows of it (0: all of them)
TRK_PATH        equ     $100            ; 256 B: its file on the drive ("/Music/a.amostrk"), "" none yet
TRK_ORDER       equ     $200            ; 256 × W: the order list, each a pattern
TRK_ROWS        equ     $400            ; 256 × W: each pattern's rows, 1–256
TRK_NAMES       equ     $600            ; 255 × 32 B: the instruments' names (UTF-8, ending with 0)
TRK_PAT         equ     $2800           ; 256 × TRK_PATSIZE: the patterns
TRK_REST        equ     $1002800        ; the rest, JSON, ending with 0
TRK_OWN         equ     $10FE800        ; 256 × 32 × W: the pattern each channel has of its own at each position,
                                        ;   + 1 (0: the position's); only looked at with TRKF_OWNORDER
TRK_PATSIZE     equ     $10000          ; a pattern: 256 rows …
TRK_ROWSIZE     equ     256             ; … of 32 cells …
TRK_CELL        equ     8               ; … of 8 bytes: note (0 none, $FF let go, MIDI), instrument,
                                        ;   volume ($FF none, 0–64), effect, its value, effect 2, its value, 0
TRK_RESTMAX     equ     $FC000
TRK_OWNSIZE     equ     $4000           ; its table: a position's 32 channels are 64 bytes
TRK_SIZE        equ     (TRK_OWN+TRK_OWNSIZE)   ; an image, at most
TRKF_OWNORDER   equ     1               ; channels have patterns of their own (TRK_OWN); the image is TRK_SIZE then
TRKF_YM         equ     2               ; for the Atari's YM chip: not played here
TRK_PLAYSONG    equ     0
TRK_PLAYPATTERN equ     1               ; looped
TRK_PLAYNOTE    equ     2               ; on the first channel, let go after 4 rows
TRK_PLAYPLACE   equ     3               ; a position's pattern looped, the channels' own there with it

; A 303's line or a drum groove of NovaOS's tracker (HOST_TRACKMAKE), all words but the texts. Heard with the song though it is
; not in the image while its block's address is in TRK_TRYLINE or TRK_TRYDRUMS (HOST_TRACKSONG)
TMB_KIND        equ     0               ; 0 a line, 1 a groove
TMB_PATTERN     equ     2               ; the pattern it is for
TMB_CHANNEL     equ     4               ; its channel from 0 (a groove's first of four)
TMB_OTHER       equ     6               ; the other one's (kept away from), −1 none
TMB_NAME        equ     8               ; 32 B: its name
TMB_LENGTH      equ     40              ; its steps: a line's 1–32, a groove's 16 or 32
TMB_INST        equ     42              ; a line's 303 among the song's instruments, 0 none yet (the library's)
TMB_HOMEPAT     equ     44              ; where in the song it is (a line written elsewhere is taken out of there)
TMB_HOMECH      equ     46
; a line
TML_ROOT        equ     48              ; its lowest note (MIDI 24–48)
TML_SCALE       equ     50              ; its scale, 0 – TML_SCALES−1
TML_SCALES      equ     11
TML_NOTES       equ     52              ; how much of each there is by chance, percent …
TML_SLIDES      equ     54
TML_ACCENTS     equ     56
TML_OCTAVES     equ     58
TML_WAVE        equ     60              ; the 303's wave: 0 sawtooth, 1 square
TML_MASK        equ     62              ; the scale's notes: bit n, n semitones over the root
TML_KNOBS       equ     64              ; the 303's knobs, 0–1000: cut off, resonance, env mod, decay, accent, slide, gate, echo, volume
TML_NKNOBS      equ     9
TML_TEXTS       equ     84              ; 9 × 12 B: what they say ("420 Hz")
TML_ROOTNAME    equ     192             ; 8 B: "A-1"
TML_SCALENAME   equ     200             ; 24 B
TML_STEPS       equ     256             ; 32 × 4 B: semitones over the root (0–24), TMS_…, 0.w
TMS_ON          equ     0               ; (bits) it sounds, slides into the next, is accented
TMS_SLIDE       equ     1
TMS_ACCENT      equ     2
; a groove
TMG_KIT         equ     48              ; 24 B: the kit that plays it
TMG_BPM         equ     72              ; the tempo it is at home at
TMG_SWING       equ     74              ; ticks every other step is late, 0–2
TMG_LIFE        equ     76              ; how much the bars after the first differ, percent
TMG_FILL        equ     78              ; 1: its last half bar is a fill
TMG_SEED        equ     80              ; what the life is chosen by
TMG_EACH        equ     82              ; 1: volumes of their own each time round …
TMG_LEAST       equ     84              ; … (and by chance) from this, 1–64 …
TMG_MOST        equ     86              ; … to this
TMG_TEMPO       equ     88              ; 1: its tempo is the song's too
TMG_ROWS        equ     90              ; its drums, 0–10, each:
TMG_MOSTROWS    equ     10
TMG_ROW         equ     96
TMG_ROWSIZE     equ     48
TMR_VOICE       equ     0               ; 4 B: the kit's sound ("BD")
TMR_SHIFTED     equ     4               ; how many steps later than it was made
TMR_CHOSEN      equ     6               ; 1: volumes by chance are for it too
TMR_VOLUMES     equ     8               ; 32 B: each step's volume, 0 (nothing) – 64
TMB_PLACE       equ     600             ; (both) the position it is for + 1: each channel's own pattern there; 0: the pattern
TMB_SIZE        equ     640
; What to do (HOST_TRACKMAKE's ARG2) and its value (ARG3)
TMK_LIST        equ     0               ; the names there are, 32 B each at the address (room for 128) → how many;
                                        ;   in the upper word how many are ready-made (the rest one's own, after them)
TMK_TAKE        equ     1               ; the one at a place in the list
TMK_READ        equ     2               ; what the pattern has (TMB_CHANNEL the cursor's) → 1; 0 nothing: a channel for it
TMK_RANDOM      equ     3               ; by chance: a seed (28 bits), above it a line's part: 0 all, 1 notes, 2 rests,
                                        ;   3 slides, 4 accents (a groove's volumes)
TMK_FIT         equ     4               ; its names as things are; another length (bits 0–7), a line's notes into its scale (bit 8)
TMK_KIT         equ     5               ; the next kit (1), or the one before (−1)
TMK_VOICE       equ     6               ; a drum's sound another (bit 8: the one before); after the last drum: one more
TMK_CHANNEL     equ     7               ; the next channel (1) with room for it, or the one before (−1)
TMK_SOUND       equ     8               ; the 303 as the knobs have it → its number (0: not in the song yet)
TMK_ISIN        equ     9               ; → 1 if the pattern has it as it is
TMK_WRITE       equ     10              ; into the pattern; ERR_EXISTS: other notes there
TMK_KEEP        equ     11              ; kept under its name (/system/Tracker Lines.json, … Grooves.json) → its place in the list
TMK_FORGET      equ     12              ; the one of one's own at a place in the list

; An instrument's parameters as HOST_TRACKINSTGET gives them (words, signed; a choice by its number)
IP_WAVE         equ     0               ; 0 Pulse, Square, Triangle, Sawtooth, Sine, Noise, Sample, PulseSaw,
                                        ;   PulseTri, SawTri, 10 PulseSawTri
IP_VOLUME       equ     2               ; percent
IP_WIDTH        equ     4               ; the pulse's width, percent 1–99
IP_PWM          equ     6               ; its modulation, percent 0–49 …
IP_PWMRATE      equ     8               ; … at tenths of Hz
IP_ATTACK       equ     10              ; ms 1–5000
IP_DECAY        equ     12              ; ms
IP_SUSTAIN      equ     14              ; percent
IP_RELEASE      equ     16              ; ms
IP_FILTER       equ     18              ; 0 Off, Low, High, 3 Band
IP_CUTOFF       equ     20              ; Hz 20–18000
IP_RESONANCE    equ     22              ; percent
IP_VIBRATO      equ     24              ; cents 0–200 …
IP_VIBRATE      equ     26              ; … at tenths of Hz
IP_PAN          equ     28              ; −100 left – 100 right
IP_OSC2         equ     30              ; the second oscillator: 0 Off, Pulse, Square, Triangle, Sawtooth, Sine, 6 Noise
IP_SEMI         equ     32              ; its semitones −24 – 24
IP_DETUNE       equ     34              ; its cents −100 – 100
IP_MIX          equ     36              ; its part in the sound, percent
IP_NAME         equ     40              ; 24 B: the instrument's name (UTF-8, ending with 0)
IP_LFO1         equ     64              ; its LFOs, IPL_… from each
IP_LFO2         equ     78
IP_ECHOMIX      equ     92              ; its echo: how much of it, percent …
IP_ECHOTIME     equ     94              ; … its time, ms 10–2000 …
IP_ECHOFB       equ     96              ; … its feedback, percent 0–90 …
IP_ECHOROWS     equ     98              ; … or its time in the song's rows (0: the time)
IP_FADEOUT      equ     100             ; ms 0–20000 a note let go fades out in (0: as its envelope goes)
IP_ENV          equ     128             ; its volume envelope drawn with points (IPE_…) …
IP_PANENV       equ     240             ; … and its pan envelope (levels: 0 left, 32 the middle, 64 right)
IP_TABLE        equ     352             ; its table: how many steps (one a tick) 0–64 …
IP_TLOOP        equ     354             ; … the step it goes on again from (−1: it stays at the last) …
IP_STEPS        equ     356             ; … and its steps, IPS_SIZE each
IP_SAMPLE       equ     1024            ; 128 B: its sample's file (a path on the drive, or as the song has it) …
IP_SNOTE        equ     1152            ; … the note it sounds at as it was recorded (60: C-4) …
IP_SLOOP        equ     1154            ; … its loop's start and end, tenths of a percent of it (the end
IP_SLOOPEND     equ     1156            ;   0: it is played once) …
IP_SFRAMES      equ     1160            ; … L its frames (0: none, or not found) …
IP_SRATE        equ     1164            ; … L its frames a second …
IP_SPEAKS       equ     1168            ; … and 512 B: how loud each 512th of it is, 0–255
IP_SIZE         equ     2048
IPL_TARGET      equ     0               ; 0 Off, Pitch, Volume, Cutoff, Resonance, Pulse width, Osc 2 pitch,
                                        ;   Osc 2 mix, 8 Pan
IPL_SHAPE       equ     2               ; 0 Sine, Triangle, Square, Saw up, Saw down, 5 Random
IPL_DEPTH       equ     4               ; −1200 – 1200: cents (pitch), semitones (cutoff), percent
IPL_RATE        equ     6               ; hundredths of Hz 5–5000 …
IPL_ROWS        equ     8               ; … or a turn in so many of the song's rows (0: the rate)
IPL_DELAY       equ     10              ; ms before it starts
IPL_RESTART     equ     12              ; 1: from its start at each note
IPE_ON          equ     0               ; 1: drawn with points (made from the ADSR when it is turned on), 0 not
IPE_COUNT       equ     2               ; its points 2–25 …
IPE_SUSTAIN     equ     4               ; … the one a held note stays at (−1 none) …
IPE_LOOPSTART   equ     6               ; … the loop's first and last (−1 none)
IPE_LOOPEND     equ     8
IPE_POINTS      equ     10              ; each point: its tick (the first's 0), its level 0–64
IPE_MAX         equ     25
IPS_WAVE        equ     0               ; 0 as it was, 1 Pulse, Square, Triangle, Sawtooth, Sine, Noise,
                                        ;   PulseSaw, PulseTri, SawTri, 10 PulseSawTri
IPS_SEMI        equ     2               ; semitones from the note, hundredths −9600 – 9600
IPS_WIDTH       equ     4               ; the pulse's width 1–99 (0: as it was)
IPS_OSC2        equ     6               ; osc 2's semitones, hundredths (IPS_NOOSC2: as they were)
IPS_SIZE        equ     8
IPS_MAX         equ     64
IPS_NOOSC2      equ     -9700

; A sound bank as NovaOS's sound effect workshop edits it (HOST_SFXREAD …, "N68X"): its effects'
; numbers, then the bank's JSON, given back as it is. The numbers are those of the editor's workshop
; (Music → Sound Effects), so both make the same instruments of them
BNK_MAGIC       equ     0               ; L  "N68X"
BNK_VERSION     equ     4               ; W  1
BNK_COUNT       equ     6               ; W  its effects, 0–BNK_MAX
BNK_RESTLEN     equ     8               ; L  the JSON's length (with its 0)
BNK_EFFECTS     equ     32              ; BNK_COUNT × EFX_SIZE: the effects
BNK_REST        equ     $8000           ; the bank's JSON, ending with 0
BNK_RESTMAX     equ     $100000
BNK_SIZE        equ     (BNK_REST+BNK_RESTMAX)  ; an image, at most
BNK_MAX         equ     255
EFX_WAVE         equ     0               ; W  0 Square, 1 Pulse, 2 Triangle, 3 Sawtooth, 4 Sine, 5 Noise
EFX_FROM         equ     2               ; W  the bank's instrument it was read from (from 1), 0 a new one
EFX_VOLUME       equ     4               ; L  each number in thousandths: 0–1000 (1000 the loudest)
EFX_WIDTH        equ     8               ; L  the pulse's width, percent 5–95
EFX_PITCH        equ     12              ; L  where the pitch starts: semitones from C-4, −36 – 36
EFX_SLIDE        equ     16              ; L  semitones it slides a tick (50 a second), −3 – 3
EFX_CURVE        equ     20              ; L  what the slide changes by a tick, −0.2 – 0.2
EFX_JUMP         equ     24              ; L  semitones it jumps, −24 – 24 …
EFX_JUMPAFTER    equ     28              ; L  … after so many ms, 0–500
EFX_REPEAT       equ     32              ; L  ms: its slide and jump again every so long, 0–500 (0 once)
EFX_VIBRATO      equ     36              ; L  cents 0–200 …
EFX_VIBRATE      equ     40              ; L  … at Hz 1–30
EFX_ATTACK       equ     44              ; L  ms 0–500
EFX_LENGTH       equ     48              ; L  ms it rings after its attack, dying away, 20–2000
EFX_RELEASE      equ     52              ; L  ms 0–1000
EFX_CUTOFF       equ     56              ; L  a low-pass filter, Hz 100–18000 (18000: none) …
EFX_SWEEP        equ     60              ; L  … starting this many Hz higher (− lower), −8000 – 8000 …
EFX_RESONANCE    equ     64              ; L  … its resonance, percent 0–90
EFX_ECHO         equ     68              ; L  how loud its echo is, percent 0–100 …
EFX_ECHOTIME     equ     72              ; L  … its time, ms 20–1000
EFX_NAME         equ     76              ; 32 B: its name (UTF-8, ending with 0): TRACK SFX "Coin"
EFX_NUMBERS      equ     18              ; (the numbers, EFX_VOLUME on, a long each)
EFX_SIZE         equ     128
EFXK_COIN       equ     0               ; HOST_SFXMAKE's kinds: Coin, Laser, Explosion, Power-up, Hit,
EFXK_RANDOM     equ     7               ;   Jump, Blip, Random …
EFXK_MUTATE     equ     8               ; … and its own changed a little

; Modes for ROM_OPEN
MODE_READ       equ     0
MODE_WRITE      equ     1               ; create or empty
MODE_READWRITE  equ     2               ; existing file
MODE_APPEND     equ     3               ; create if missing, write at the end

; Origins for ROM_SEEK
SEEK_SET        equ     0
SEEK_CUR        equ     1
SEEK_END        equ     2

; Calls a ROM function:  rom ROM_PRINT
        macro   rom
        moveq   #\1,d0
        trap    #1
        endm

; Note (rmac):
; - Expressions are evaluated from left to right, without operator
;   precedence: VID_PALETTE+64*4 becomes (VID_PALETTE+64)*4. Put parentheses
;   around what should be computed first: VID_PALETTE+(64*4), SPR_ON|(2<<SPR_PRIO).
;   Nova 68's assembler warns where rmac would compute another value.
; - Write single-operand FPU instructions with two registers, e.g.
;   "fsin.x fp1,fp1". rmac encodes "fsin.x fp1" as fp1 → fp0.
; - Avoid fmovem.x with data registers: rmac gets the register list wrong
;   (fp0-fp3,-(sp) saves fp4–fp7). Use one fmove.x per register instead.
;   nova68-asm and vasm encode it correctly.
; - ds.d reserves 16 bytes in rmac, not 8: reserve doubles as ds.l n*2.
; - Write FPU constants with a decimal point: rmac encodes fmul.d #27 wrongly, #27.0 right.
; - moveq takes −128…127; rmac (and nova68-asm, like it) turn 128…255 into −128…−1
;   without a word.

; --- A .n68i picture (made by the sprite editor or nova68-convert; incbin it) ----
; The header, big endian; the palette follows it, the pixels are at IMG_DATA from the start.
IMG_MAGIC       equ     0               ; L  "N68I"
IMG_VERSION     equ     4               ; W  1
IMG_FORMAT      equ     6               ; W  IMGF_INDEXED, IMGF_RGB565, IMGF_RGB888 or IMGF_PLANES
IMG_W           equ     8               ; W  width
IMG_H           equ     10              ; W  height
IMG_FRAMES      equ     12              ; W  frames, one after the other
IMG_PLANES      equ     14              ; W  bitplanes: how many (else 0)
IMG_FIRST       equ     16              ; W  the palette's first colour
IMG_COLOURS     equ     18              ; W  the palette's colours (0 = none)
IMG_DATA        equ     20              ; L  where the pixels start, from the picture's start
IMG_SIZE        equ     24              ; L  the pixels' bytes, all frames
IMG_FRAMESIZE   equ     28              ; L  a frame's bytes
IMG_PALETTE     equ     32              ; IMG_COLOURS × L $AARRGGBB, for VID_PALETTE+(IMG_FIRST*4)
IMGF_INDEXED    equ     1               ; a byte a pixel, palette indices (0 = see-through)
IMGF_RGB565     equ     2
IMGF_RGB888     equ     3
IMGF_PLANES     equ     4               ; each frame: its planes after each other, (w+7)/8 bytes a row
