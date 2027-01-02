# Changelog

## Unreleased

### Switchback, a race up a mountain

- *Apps → Games → Switchback*: a race on a road up a mountain and down again, seen from above and behind. The land is in three dimensions, so the road climbs, falls and crosses crests: a car slows up the hills, runs away down them, and flies where the road drops away under it.
- Three laps against five others, from the back of the grid: a count, places, lap times, and the best lap and the best race kept (`switchback.rec`). A car far from the road is put back on it.
- A little map of the road in the corner, with a dot where each car is: yours in a white frame.
- The engine with its gears, the tyres, the wind and the nearest other car are heard.
- A setup sheet, opened under the title by the other games' code (← → ← → ↑ ↑ ↓): the engine, the tyres, the gravity, how many other cars and how hard they drive, the laps, how far off it is seen from, whether the others wait and hurry, the sound, and how sharply a controller's stick steers. Kept in `switchback.cfg`; a record is one driven with the engine, the tyres and the gravity the game came with.
- The car is an object from Solid: open `car.n68m` there and change it. The program makes its pictures from 128 sides at the start (`solid.i`), and the blitter puts them on the page.

### The web in the Browser

- **Browser reads web pages** (`https://`, `http://`), as their text: the computer Nova 68 runs on fetches the page and makes its HTML the Markdown the Browser lays out. Headings, paragraphs, lists, quotes, code and tables of figures; each link a whole address. The page's own text comes first, and its menus and footers after it, under a line. A form that searches is a link that asks for the text. No scripts are run, no styles followed, no cookies kept. An address typed with no `gemini://` or the like before it is now a web page's.
- **A web page as it looks** (a first step, on a Mac): *Text | Page* beside the Browser's buttons chooses how web pages are shown. *Page* has the Mac's own WebKit lay the page out for the window's width, its own scripts not run and nothing of it kept, and shows its picture in NovaOS's colours (greys kept grey): scrolled as a text is, a press on a link going there, Back and Reload as ever, laid out again when the window has another width. A bar that follows the window is put in the page once, a box that asks to agree to something is left out; what a page puts in by its scripts is missing (advertisements, and some pages' pictures). Nothing can be typed in it yet, and a page of more than 12,000 rows is shown so far; what cannot be shown so is read as text. The helper (`mac/webpage`, Swift) is built beside the program where the developer tools are; without it, and on Windows, Linux and the web, the Browser is as it was. The host's part is four new calls: `HOST_NETVIEW`, `NETVIEWDONE`, `NETVIEWROWS` (which writes a page's rows straight into a window's pixels) and `NETVIEWLINK` (82–85).
- **A web page's pictures are drawn in it** (PNG, JPEG, GIF): each before the text it is in, no wider than 400 pixels, in NovaOS's colours; a press on one goes where its link goes, or to the picture itself. They are fetched a few at a time while the page is read, what each shows standing in its place until it has come, and the page keeps its place as they arrive; the host keeps those it has fetched, so going back to a page shows them at once. Up to 40 a page. One of a kind that is not read (WebP, AVIF, SVG), one among the page's menus and one in a table is a link that fetches it, as before; a WebP whose name tells of the JPEG or PNG it was made from (`photo.jpg.webp`) is fetched as that. Pictures a page hides, and those of a few pixels, are left out. New: `HOST_NETPICTURE` (81), and a PNG reader in the host (`PngPicture`: every kind and depth, Adam7, see-through).

### Disks made and written: empty images, drive A written back, real disks

- *New → Disk Image* makes an empty disk's image, formatted as its computer formats one: a PC's of 720 KB or 1.44 MB (`.img`), an Atari ST's of 720 KB (`.st`), an Amiga's of 880 KB with the old file system or the fast one (`.adf`). Its name is typed as a new file's, its ending kept; an Amiga's disk is named as its file (`HOST_DISKNEW`, a new host call).
- An empty disk goes in drive A with *Insert Disk*, to be filled. What is in drive A is changed as in any folder, and when the disk leaves the drive changed (*Eject*, or another disk put in) NovaOS asks: **Write** lays the image out anew from what is in the drive, **Don't Write** leaves the image as it was, **Cancel** keeps the disk in (`HOST_DISKSAVE`, a new host call; flag 4 of `HOST_ARCEXTRACT`).
- Written are a PC's, an Atari ST's and an Amiga's plain images (`.img`, `.st`, `.adf`, FAT12 and the Amiga's two file systems): the boot sector or boot block, the disk's name and the files' order kept, long names on a PC's, TOS's short ones on an Atari ST's. More than the disk holds is said, with how much. The image is replaced only when what was laid out reads back as what is in the drive. A packed image (`.msa`, `.dms`) is only read.
- **A real disk is written** through the Greaseweazle: *Write to Real Disk...*, in the menu on a disk's image, writes the image to the disk in the drive (a PC's of 720 KB and 1.44 MB, an Atari ST's, an Amiga's of 880 KB), and *File → Format Real Disk...* an empty disk of the kind chosen. NovaOS asks first, as all on the disk is gone; every track is read back and checked, and written again if it is not as it should be; a box tells the track, and what is wrong is said (no disk, a write-protected one, a track that never reads back right). `HOST_FLOPPYWRITE`, a new host call.
- **What is changed on a real disk shown in drive A is written to the disk**: a file put there, taken away or changed is asked about a moment later (**Write** or **Later**), the disk's icon has *Write Changes to Disk* in its menu, and it is asked when the disk leaves drive A. The rest of the disk is read, it is laid out anew as an image is, and only the tracks that differ are written, each read back. Nothing is written to a write-protected disk, to one that cannot all be read, to one with too little room, or to another disk than the one shown; a disk taken out with its changes not written stays in drive A, to be put back and written; one left half written leaves drive A, and what was to be on it is kept as an image in *Disks*.
- The box that tells the track of a real disk's reading showed the end of an earlier text after its numbers (*Track 37 of 160es: 3 tracks read*), when a disk's list had been read before.

### Text TV

- **Text TV** (*Apps → Internet → Text TV*) shows SVT Text, Sweden's teletext, as it is now: page 100 first, three digits typed for another, Left and Right for the pages before and after, a page's sub-pages turned with Up and Down, a press on a page's number on the page itself to go there, and *Home* in its bar back to 100. The pages are SVT's own, fetched from `www.svt.se` when they are shown, and again once a minute while the window is in front.
- It is an app in the machine's own assembler (`HD/system/apps/texttv.s`): it writes the HTTP request itself over a `tls://` connection of the host's, finds the page's picture in the answer, and reads it with a GIF reader of its own, `HD/system/gif.s`, which other programs can include as they do `png.s`.

### Info, a window that stays

- *Info* (Cmd+I) opens a small window of its own, with the icon, the name and the kind, instead of a box with OK. It stays till it is closed, so several can lie side by side, and it can be put away in the Dock.
- With several files and folders chosen, Info tells of them together: how many of each, and the size of them all.
- The drive and the Trash have *Info* in their menus: how many things they hold, and the size of all of it.
- The drive's Info tells how much room is free on the disk it is kept on (`HOST_DRIVEFREE`, a new host call), and an app's Info shows the app's own icon.
- A click on the name in an Info window edits it there: Return renames the file or the folder.

### GIF, TIFF and JPEG

- A double-click in NovaOS shows a GIF, a TIFF and a JPEG, as it does the Atari ST's and the Amiga's pictures; **F** shows one on the whole screen in all its colours. Paint opens them (one of 255 colours or fewer in its own palette), Folio places them, and the editor's sprite editor and its preview open them too.
- The readers are the host's own, written for this (`GifPicture`, `TiffPicture`, `JpegPicture` in `src/Nova68.Core`): GIF 87a and 89a, interlaced too; TIFF of either byte order, in strips, not packed or packed by LZW (the first programs' way of it too), PackBits or Deflate, of 1 to 16 bits a colour, a palette's, greys, RGB and four inks; JPEG whole or in passes, with its colours coarser than its light made fine smoothly. Each was compared with other programs' readings of the same files.
- An animation of True Paint's (`.tpa`, HiSoft's paint program for the Atari Falcon) is shown by its first frame, and Paint opens all its frames, to step through, play, paint on and save: those of the Falcon's 65,536 colours in a palette of 255 chosen for them all. For that Paint's frames may together be eight pictures' worth (2.6 million pixels; they were one picture's), and `HOST_PICREAD` gives all the frames with bit 1 of ARG3. The file's layout was worked out from its files and is told in `TpaPicture.cs`: a whole picture, then for each frame the runs of words that differ from the frame before, exclusive-ored into it.
- A picture of these larger than Paint's sheet (640 × 512) is made smaller to fit, its shape kept, and Paint says so in its status line; NovaOS shows one larger than 1280 × 1024 made smaller. `HOST_PICREAD` takes the most a picture may be across and down in ARG3.

### A real disk, in a real drive

- With a [Greaseweazle](https://github.com/keirf/greaseweazle) on a USB port and a disk drive on it, NovaOS reads real disks: a PC's of 720 KB and 1.44 MB, an Atari ST's and an Amiga's. Nothing is written to a disk while it is read (writing one is asked for by itself: see above).
- *Show Real Disk* (the File menu, and the desktop's own) puts the disk in drive A in a couple of seconds: only the tracks that tell of its files are read. A file's own bytes are read from the disk when the file is first used; a copy's box tells how far the drive is.
- *Read Real Disk to an Image...* reads all of it into an `.img`, `.st` or `.adf` in the folder *Disks*, named as the disk is, with a box that tells the track and the sectors that could not be read, and puts the image in drive A.
- A real disk shown in drive A has *Create Image* in its icon's menu: the rest of it is read, what was read before is not read again, and its image is in *Disks*; drive A stays as it is.
- An Amiga's disk is listed sooner: the blocks that tell of its files are fetched a sweep of the heads at a time (a folder's entries together, then what follows them), not one by one in the order they are found; a file's blocks likewise. Every track is read for a turn and one sector more, not a turn and a quarter, so a whole disk is read sooner too.
- The Control Panel's *Drives* has *A Real Disk Is Read: When Put In*: the drive is watched, a disk put in it is shown by itself, and taken out it leaves drive A.
- An `.img` no larger than a disk goes in drive A with *Insert Disk*.
- New host calls `HOST_FLOPPYINFO`, `HOST_FLOPPYREAD`, `HOST_FLOPPYSTEP`, `HOST_FLOPPYSTOP` and `HOST_FLOPPYWATCH` (73–77), and `ERR_FLOPPY`. The reader is a project of its own, `src/Nova68.Floppy`: the device's protocol, MFM decoding for the Amiga's and the PC's sectors, and the drive as NovaOS has it.

### A disk in drive A, a CD in the CD drive

- *Insert Disk*, in the right button's menu on a disk's image (`.st`, `.msa`, `.adf`, `.dms`), puts it in drive A: an icon on the desktop, and a window on what is on the disk, to copy from. *Eject* takes it out.
- A CD's image (`.iso`) goes in the CD drive the same way, beside the disk: ISO 9660 read with Joliet's and Rock Ridge's long names, an image of whole 2352-byte sectors too. Archives opens a `.iso` as well.
- The disk drive is heard: recordings of a real one (an Amiga 600's, by asie at OpenGameArt, in the public domain), in `system/sounds/disk`. The CD drive plays recordings put in `system/sounds/cd`; none come with it yet.
- The Control Panel has a third tab, *Drives*: **Drive Sounds** on or off; **Disk and CD Speed**, *Full Speed* or *As It Was*: a copy from a disk then comes as slowly as the drive gave it (12 KB a second from a disk, 150 from a CD), and the disk drive is heard reading all the while; and **Hard Drive Speed**, the same for a copy on the drive itself (500 KB a second).
- **A copy that takes a while shows a box**: the file at hand, a bar and how far it is in percent, which file of how many and how many are left, how much of how much, and *Stop* (Esc), which ends the copy and removes what was made of the file at hand. Several files pasted or dragged together are counted first. From a slow drive the box has *Full Speed* too. A copy is made a step each frame now (`HOST_COPYSTART`, `HOST_COPYSTEP`, `HOST_COPYSTOP`, new host calls), so NovaOS no longer stands still while a large folder is copied.
- **An Amiga's disk shows its own icon** on the desktop when it has one (`Disk.info`, as a Workbench disk has), in the colours of the Amiga's desktop (`HOST_ICONREAD`, a new host call).
- **A hard disk's image is mounted as a third drive, HD:**, with *Mount Drive* in the right button's menu on it: an Amiga's hardfile (`.hdf`, `.hda`: one partition, or a whole disk with a Rigid Disk Block; OFS and FFS), an Atari's or a PC's (`.img`, `.ima`, `.hd`: the PC's table of partitions or Atari's AHDI, or none; FAT12, 16 and 32 with long names), plain or in a `.vhd`. Several partitions are folders. Read where the files are, not whole, so a disk of a gigabyte lists in a blink; Archives opens them too. One that holds more than the drive has room for is not unpacked (`ERR_FULL`, a new error of `HOST_ARCEXTRACT`'s; a CD's the same).
- A disk with nothing on it that can be read is not put in the drive: a box says so (it was an empty window).
- An Amiga disk whose boot block does not say "DOS" (wiped, or another's) is read all the same when its root block is a root: such disks listed no files. OFS or FFS is then seen from a file's first block.
- An Atari ST disk with every file deleted shows the deleted files, in a folder *Deleted*, each read as the clusters after its first.
- `HOST_DIRSIZE` answers for a file too: itself.

### Orbs, a demo

- 1,440 balls at 1280 × 720 that make a shape in space, turn it, and go over into another, each as large as it is near, with a tune of its own that they swell to. *Apps → Demos → Orbs*, or `/examples/asm/orbs`.

### Themes with icons and a pointer of their own

- A theme may name a set of icons and a pointer (`icons bench`, `pointer bench`): the drive, folders, files and the Trash drawn again in the theme's manner. *Bench Blue* and *Bench Grey* have a set in four colours, *Sixteen* and *Sixteen Mono* one in black lines on white.

### Quicker folders

- Choosing another icon in a folder draws only the icons whose choice changed, not all of them: a click in a folder of a hundred icons took several frames. The same in a list: only its rows.
- A click on an icon, or in an app, no longer writes `novaos.cfg`. The drive's window was read and drawn again after every click in it.

### Skylark, a flying game

- *Apps → Games → Skylark*: the post for nine villages on islands, thrown down from a biplane, with 36 postcards to read. A day takes twelve minutes, and the weather changes. Write your own cards in `my postcards.txt`.
- Twelve rings against the clock, with a best time for each aircraft.
- A biplane or a jet, chosen in the menu. Both are objects from Solid: open `biplane.n68m` or `skylark.n68m` there, change it, and fly it. A part named *Propeller* turns.
- The arrow up climbs or dives, as one likes it.

### NovaOS: themes with other shapes

- Two new themes, *Bench Blue* and *Bench Grey*, as home computers looked in the eighties: square windows, title bars with lines or light and dark edges, and boxes to press at both ends of the bar.
- A theme's file may say it: `frame`, `bar`, `buttons`, `name` and `shadow`, a line each, and bring the desktop's colours (`desktop`, `desktopfoot`) and an accent (`accent orange`). Themes made before look as they did.
- *Sixteen* and *Sixteen Mono*: white windows with black lines and dots in the title bar, on green or on grey. A theme may say `bar dotted`, and bring an accent of its own (`accent #000000`).
- *Panes*, *Panes Teal* and *Pinstripe*: as an office computer's windows looked about 1990 and in the middle of the nineties, and as in 1984. For these a theme may say `bar striped`, `buttons keys` (raised, in the colour `button`) or `right` (all at the right, close last), `signs` (what is on the buttons) and `shadow line`.
- The controls in windows follow, NovaOS's and all its apps': `controls square` or `raised`. ROM 0.22: **GuiShape** (69) is it for a program of one's own.
- A name on a dark title bar is written in white when the theme's text is dark, and the desktop's icons have dark names on a light desktop.
- There may be eighteen themes (there was room for eight in the Control Panel's list, though the manual said twelve).
- The menus may be held out with the right button: the menu bar has a title until it is pressed, a menu opens as the pointer comes to its name, and the item it is let go on is done. The two *Bench* themes have it so (`menus held`), and *Control Panel → General → Menus* chooses it in any theme. A quick right click gives the menu of what is under the pointer, as before.
- The desktop and the accent there were come back when another theme is chosen.
- The menus' names stand as they should at once when the theme changes the letters.

### Draft: flow charts

- *Arrow* (`W`): press one box, then another, and the arrow goes from side to side, round its corners. Its ends stay on the boxes when those are moved, made larger, turned or mirrored, with the mouse, the arrow keys or by numbers. An end is dragged to another box, and the middle part aside. With corners or straight, a head at one end, both or none: *Tools → Arrows*.
- A text in the middle of a box, a circle or a group: press twice in it and type, or press Return when it is chosen. It goes along with its box.
- *Edit → Group* (Cmd+G) and *Ungroup* (Shift+Cmd+G). Parts from the box are grouped when they are put in, so the signs for flow charts take arrows and texts as they are.
- `/examples/drawings/flowchart.n68d`.
- 0.18.0 does not open a drawing with arrows or with texts in boxes; others it opens as before, but without their groups.

### Draft: DXF, to and from other CAD programs

- A `.dxf` is opened as a drawing is, by a double-click too: text files (ASCII) from release 9 to today's. Lines, polylines with bulges, circles, arcs, ellipses, splines, texts in one line and in several, solids, leaders and measures, and blocks put in turned, mirrored, stretched, in rows and in each other. Units, layers with their names, colours and what is turned off, kinds of line. The sheet and the scale are chosen to fit, and the line at the bottom says what was left out. `/examples/drawings/house.dxf` is one to try.
- *Draft → Save as DXF* writes the drawing in millimetres for release 12, which every program reads.
- Up to 16,000 lines and shapes in a drawing, before 4,000 (which 0.18.0 opens at most); scales to 1:1000 and a grid to 10 m, with the rulers in metres when it is seen from that far away.

### Solid: faces, corners and own colours

- *Faces* (`F`) and *Corners* (`C`), beside *Objects* (`O`), are chosen, moved, sized and turned as whole objects are, by the mouse or by numbers. A flat face is one, however many three-cornered ones it is made of.
- A colour for a face alone, and colours of one's own: one of the sixteen pressed twice opens three sliders.
- *Edit → Pull Faces Out* (`E`): `3` out, `-2` in, `0.5,0.3` out and smaller all round, which gives letters slanting edges, `0,2` a smaller face in the middle of it. Short curves close as they should, and when there is no room it says so and nothing is changed.
- *Edit → Corner in the Middle* (`M`): of a face, for a roof; or of the edges between chosen corners. Corners are put together with Cmd+G, and faces deleted.

### Objects from Solid in your own programs

- Basic draws them: `OBJECT LOAD 1, "ship.n68m"`, `OBJECT SHOW` for one alone, `OBJECT 1, x, y, z, turn, tilt, roll` for many in a room, and `OBJECT CAMERA`. Lit, with what is nearest in front pixel by pixel, also where they go through each other.
- `solid.i` in the SDK does the same for assembler.
- *Solid → Make a Program* writes one that turns the object, in Basic or assembler, with the object beside it.
- `/examples/basic/rings.bas`: two ships round three rings.

### Dots, a demo

- After a contest on the Atari ST: as many dots as a frame has room for, every one drawn by the CPU at a new place 60 times a second, at 640 × 480. 171,392 whose light adds up, 300,304 plain ones, and a planet of 58,964 with a place in space each. *Apps → Demos → Dots*, or `/examples/asm/dots`.

### Write

- Spelling: *Write → Spelling → English*, and words that are not in the list are underlined in red once they are typed. Cmd+K goes through them, with a bar of up to five words each may be (Return takes the first, 1 to 5 one of them), and *Next*, *Ignore* and *Learn*; the right button on such a word has the same. The list has 91,000 words, American and British, and the lists are text files in `/system/words`: put another language's there and it is in the menu.
- Swedish spelling, *Write → Spelling → Svenska*: 353,000 words from Den stora svenska ordlistan, and those put together of them (*fotbollsspelare*), which are taken apart to find what is wrong in them. Words with an *s* after them and the first half of a word before a hyphen (*hälso- och sjukvård*) are known, too.
- A text with fonts is printed as it is on the screen: every letter in its font, as large as its points say, and every line where it is on the page, on all four printers. The fonts' letters are drawn in dots as fine as the printer has them (216 an inch with pins, thinner than on a laser printer, for a pin's dot is wide), the typewriter's among them are the printer's own, on the same line. Before, all of a text was printed in the printer's own letters. A text without fonts is printed as it was.

### Calc

- Replace beside Find (Cmd+F, Tab to the second field): one cell after another with Return, or *All* in the cells chosen or the whole sheet, in formulas too, as one step to undo.
- *Format → Number Format*, *Text Colour* and *Cell Colour* are menus of all there are, with a tick at what the cell has. Cmd+1, Cmd+K and Shift+Cmd+K go to the next as before.

### Cards: notes and pictures

- A field can have several lines, up to 4,095 letters: *Field → Several Lines*. A field called Notes has from the start.
- A picture on each card: *Field → Picture...* (Cmd+I), a file dropped on the card, or one pasted. A PNG, an `.n68i` or a drawing of Draft's, by its file's name.
- *Cards → Print Cards* prints all there is on the cards, their notes whole.
- Any CSV with long texts or with lines in them is read whole; before, a field was cut at 63 letters.
- `/examples/cards/recipes.cards` and `workshop.cards`.
- 0.18.0 opens the new files, but cuts the notes at 63 letters: do not save them there.

### Show

- A picture in a folder beside the show is told from the show's folder, so that the two can be moved together.

### Speech

- A modern voice beside those of the 1980s, for games and for everyone who wants to hear what is said at once: `SAY VOICE "Eleanor"` in Basic, with her speed after it if you like, and `SPK_VOICE` in `HOST_SAY`'s block in assembler. She is a small neural network that the host runs (6 MB, and 15 to 35 MB for what runs it): a program and the machine's memory hold only the sound. The old voices are as they were, and `SAY VOICE` alone goes back to them.
- She knows how 250,000 English words are said, and reads numbers, decimals, percent and abbreviations (`HP` letter by letter). A word in LARGE LETTERS is said with weight.
- In the browser the old voice says her words, until she can run there too. On a Mac she needs macOS 13.4 or later.

### The machine

- `fmovem.x` with several registers stores and reads each at a place of its own, in the 68881's order (FP0 at the lowest address). With `(An)`, an absolute or an indexed address all of them were at one place, and with `-(An)` and `(An)+` in the opposite order. The registers can be named in a data register too.
- `fmovem.l` with several of FPCR, FPSR and FPIAR, likewise.
- A reset begins with the FPU rounding to nearest. How the last program rounded went on until Nova 68 was closed, and a saved state did not bring its own back.

## 0.18.0 (preview)

Solid and Draft, first steps in 0.17.1, are workshops now. In Solid objects are made, in four views, with the mouse or by numbers, lit with lamps, and made into pictures in sixteen million colours, with soft shadows and a floor that mirrors. Draft trims, measures, writes and hatches, keeps things in layers, has a box of 129 ready parts, and prints in true size. Both go into what one writes: Write has pictures for the first time, and drawings are pictures in Write, Folio and Show, sharp in every size and on all four printers. Show plays its slides on the whole screen in all the pictures' colours.

NovaOS sees by itself when files change, and Cmd+S, Cmd+P and Cmd+F reach its apps, as their menus say. Two apps are new: Snapshot takes pictures of the screen, a window or a part, and Keyboard Shortcuts lists the keys of them all.

**Older files** open as they did. **Newer ones in 0.17.1:** drawings saved by this Draft, and curves with Z, cannot be opened there; pages and texts with the new pictures open without them. The games over the internet are the same as in 0.17.1, and play with it.

### Solid: making objects

- Four views at the same time, from above, the front, the right and the camera, and each of them alone.
- Nine shapes to begin with, words in every font on the drive, a profile spun round, and an outline given depth. All of them are closed, holes and all, and the views show what is drawn while it is drawn.
- Objects are chosen in any view, moved on a grid, sized and turned with the mouse, or by numbers: `10,0,-5`, `<30`, `*2`, `=20,10,5`. Copies in a row or round the middle, mirrored, put together, sixteen colours, names, and a hundred steps back.
- Saved as `.n68m`. A `.3D2` can be opened, changed, and saved as one.

### Solid: lamps, lenses and pictures

- Three lamps, placed on a small ball, each with its strength and one of eight colours, going with the viewer or staying with the object. A wide and a long lens.
- *Make a Picture* (Cmd+Return) makes one in sixteen million colours, up to 1280 × 720: smooth, with soft shadows, a shine, seven things to have behind it and four floors, one of which mirrors it.
- The picture is saved as a PNG, see-through where there is nothing behind it, or copied for Paint, Folio and Show.
- The lamps, the lens and the picture's looks are kept in the `.n68m`, in bytes that were 0 before: 0.17.1 opens the objects as they are, and older files open as they did.

### Show: pictures

- A slide can have a picture, a PNG or an `.n68i` (Cmd+I), or one pasted from another program (Cmd+V). It has the whole slide to itself, or stands under the title, beside the text, or above the title on a title page.
- What is see-through in a picture shows the slide's colour.
- *Play* has the whole screen, without the menu bar and the Dock, and shows the pictures in sixteen million colours. The right button goes back a slide.
- `/examples/shows/solid.show`, a short talk with four pictures made in Solid.

### Draft: on paper, texts, layers and hatching

- *Print to Scale* prints a drawing in its true size, on its side if that suits it and on as many sheets as it takes, with crosses to lay them together by. *Print to Fit the Paper* prints the sheet with its frame on one. The layers have their colours on the colour laser printer.
- Texts in every font on the drive, 7 to 72 points, bold, italic and turned any way. The numbers of measures are drawn in letters too, as large as on paper, when they are near.
- Eight layers with a colour and a name each, hidden, shown alone or locked.
- Hatching, in four patterns, of whatever lines, arcs, rectangles and circles go all the way round, with holes in it.
- What is chosen is mirrored, turned a quarter or by any angle, and moved as far as is typed: `10,5`, `10<45`, `<30`. Two lines meet in a rounded corner, or a sharp one, and a rectangle's four are rounded at once.
- `/examples/drawings` has a cabin from above with all of it.

### Draft: trimming, parallels, radii and angles

- *Trim* (`X`) takes away the part of a line, a circle, an arc or a rectangle's side between those that cross it, and shows it first. With Shift a line or an arc is made longer to the next one it meets.
- *Parallel* (`O`) draws another beside a line, or a larger or smaller rectangle, circle or arc, where it is pressed or as far away as is typed.
- *Radius* (`U`) measures a circle's diameter or an arc's radius, `Ø 80` and `R 40`, and *Angle* (`N`) the angle of two lines on the side that is pressed.
- The tools are as high as there is room for, so that all of them are seen in the smallest window.

### Draft: a box of ready parts

- The box (`B`) at the window's right has 129 parts of seven kinds: doors and windows, furniture, kitchen and bath, garden and street, screws and nuts, and signs for electrical circuits and flow charts, each with its picture and its size.
- A part is dragged to its place, or taken in the hand and put in as many times as it is wanted, turned (Space, `<30`), mirrored (`M`), or at a place that is typed. Things are as large as in reality; signs are as large on the paper in every scale.
- *Tools → Keep as a Part…* puts what is chosen in the box, with its texts and hatching, held where one says. The parts are drawings in `/system/parts`, and a folder there is a kind.

### Drawings and pictures in Write, Folio and Show

- A drawing of Draft's is a picture in all three: *Place Picture* in Write and Folio and *Picture…* in Show take an `.n68d`. It stays lines, so it is sharp in every size, on the screen, on the whole screen in *Play* and on paper, in its layers' colours where there are colours.
- *Cut*, *Copy* and *Paste* in Draft, there and into another drawing. Pasted in Write, Folio or Show it is a drawing, in Paint pixels.
- **Write has pictures**, for the first time: a drawing, a PNG or an `.n68i` (*Format → Place Picture…*, Shift+Cmd+I), one dropped on the window, or what was copied in another program. A picture has a line to itself, left, in the middle or at the right, and is cut, pasted, deleted and undone as any letter is. Its corner makes it larger or smaller. All four printers print it, as finely as they can.
- Every drawing saved has its picture in its file. The Draft of 0.17.1 cannot open such a file; this one opens the older ones, and saving one gives it its picture. In 0.17.1 a page or a text with these pictures opens without them.
- What is pasted is what was copied last: a picture copied in Draft, Paint, Solid or Calc puts the words copied before it away.
- Write's *Format → Font* and *Size* had lost their names and opened nothing, and the ticks at Left, Centre and Right stayed where they had been. Bold chosen on an empty line is still chosen when a size is chosen after it.
- A page printed on pins could run over to the next by a hair, and with it all that came after.

### Curves: how large, too

- A third curve, **Z**, is how large the thing is that goes the way of X and Y: 256 is its own size (128 in bytes). It is there once it is chosen, and *Height: none* takes it away.
- *Test* shows the ball coming nearer and going away, and the example *A Ball* does it too: by the sprite's scale in assembler, by the circle's radius in Basic. *Copy Both* is *Copy All* then.
- A `.curves` file with Z cannot be opened in 0.17.1; one without it can.

### Snapshot, pictures of the screen

- A new app, *Apps → Tools → Snapshot*: the whole screen, one window, whole even when others cover it, or a part that is dragged round, at once or after 3, 5 or 10 seconds, with the pointer or without.
- Saved as a PNG in `/Pictures`, saved elsewhere, copied for Paint, Folio, Show and Write, or opened in Paint.

### Keyboard Shortcuts

- *NovaOS → Keyboard Shortcuts...* lists what the keys do in NovaOS, in the machine's window and in every app, beginning at the one in front. Type to look for something in all of them, *save as* or `cmd+s`, and print the keys of one program or the whole list.

### NovaOS

- A folder that is shown is read again by itself when something in it changes, also from the computer the drive is on, with what is chosen in it still chosen. *View → Refresh* (Cmd+U) reads them all at once.
- Cmd+S, Cmd+P, Cmd+F, Cmd+T, Cmd+B, Cmd+R and Cmd+G reach NovaOS's apps: Cmd+S saves, Cmd+P prints and Cmd+F finds, as their menus say. The machine's window took them for its own (a screenshot, the scaling, full screen …). While NovaOS runs, the window's need Alt too, Alt+Cmd+S for a screenshot and Alt+Cmd+R for a recording; in a game they are as they were, and work with Alt as well.
- `F` in a picture's window, or *View → On the Whole Screen*, shows it alone on the whole screen in all its colours, not in the 256 the desktop has. Paint does it with Cmd+F.
- Paint's menu is short enough for the smallest screen: its last two lines were under the screen's edge. *New* is a submenu.
- Files and folders with å, ä, ö or any accent in their names, made on a Mac, are shown with them: an å was shown as an a and a sign of its own.
- A recording stops by itself, and is saved, when the disk is nearly full.
- The system's own letters have Ø and °, in every app: they were drawn as Ö and o.
- A quick Cmd+Z, or any key with Cmd, Shift, Ctrl or Alt, is no longer taken for the key alone when an app is busy drawing as it is pressed.

### For those who write apps

- `HOST_POWER` has `POWER_LEAVE`, for a program that sees to the power button and starts another in its place.
- `HOST_DIRSTAMP` gives a number for what is in a folder, another one when that changes.
- `HD/system/printout.s`, included as source, prints pages of dots on any of the four printers.
- `HD/system/vector.s`, included as source, draws a drawing's picture in any size with smooth edges. What a drawing's picture and the scrap are made of is in the manual's chapter on the assembler.
- An app can hide its window and show it again (`APP_HIDE`, `APP_SHOW`), and NovaOS's information (version 4) has every window's place, pixels, order and path (`NI_PICTURES`). `APP_EDIT` opens a picture in Paint.
- `HD/system/pngmake.s`, included as source, makes packed PNG files.
- An item with the number 90 in a menu of an app's own was drawn as the volume's slider.

## 0.17.1 (preview)

Backspace in Write takes one letter again: in 0.16.0 to 0.17.0 it could take the whole text, so this one is worth having for that alone. There is a new game, Three Moons, a fight for three at a time with music, bonus rounds, belts and play over the internet, and two chapters in the manual take one who has never programmed from an empty file to a game to give away. Write has fonts and sizes, and there are two new apps, the first steps of a workshop each: Solid shows objects in three dimensions, and Draft draws to scale, in millimetres. Curves copies a small program with its curves.

The machines that play together need the same version.

### Three Moons, a fighting game

- White, Red and Blue on a deck by the sea, all three against each other at the same time: *Apps → Games → Three Moons*. One or two play, the rest play themselves and are quicker each round.
- Sixteen moves on a stick and two buttons, parries and somersaults. A blow gives a point or two, the first with six wins the round, and who comes last is out.
- Arrows, Z kicks and X punches; player 2 has W A S D, F and G; or two controllers. M turns the music off.
- After every second round a bonus round, by turns: small moons come flying at three heights, each with its own blow, and fireworks are to be swept out over the sea before their fuses burn down. A hundred points each, a thousand more for all of them; alone or two together, not online.
- A round won gives the next belt: white, yellow, orange, green, blue, brown, black, and then the black one's dans. The fighter wears it, and the machine's fighters wear one as good as they are.
- The eight best are kept, with a name, a belt, a round and a score each; with two players each has a score. *The Best* on the title shows them, and they come by themselves when nobody plays. The name is typed, or chosen with the arrows or a controller.
- *Online* on the title: up to three meet in a room by its name, each on a machine of their own, in windows on one computer or over the internet through a server. The computer takes the fighters nobody has, and that of one who leaves. The one who made the room chooses how many rounds win the match.
- An operator's menu for those who know the code.

### Your first game, a chapter in the manual

- A game made from an empty file in eight small steps, in Basic, for one who has not programmed before: a ship, the keys, a star, many stars, points, rocks, a title, and a sky, levels and the best score. A picture and something to try after each.
- Each step is a program of its own: *File → Open Example → First Game* in the editor, `/examples/basic/firstgame` in NovaOS.
- *Make it your own*, the chapter after it, goes on with the tools: a ship drawn in the sprite editor, sounds from the sound workshop, a song from the tracker, shots and a saucer to shoot at, cliffs from the map editor, and how to give the game to a friend. Five more programs, with their pictures, sounds, song and map.

### Curves: an example with what is copied

- *Example: A Ball* copies, or exports, a whole small program that uses the curves, in assembler or Basic: paste it, run it, and a ball goes the way *Test* shows.

### Write: fonts and sizes

- Each letter can have a font and a size of its own: Typewriter, Serif, Sans and the fonts in `/system/fonts`, from 8 to 72 points, chosen in the band, in *Format*, or a size at a time with Shift+Cmd+. and Shift+Cmd+,. Texts from before look, break their lines and are saved as they were. Printed they are in the printer's own letters, so far.
- Typing is quicker, in a long text about four times: only the paragraph changed is laid out again.
- A double-click keeps the whole word chosen while the button is held, and dragged on from there it chooses whole words.

### Solid, objects in three dimensions

- A new app, *Apps → Graphics → Solid*: it opens an object, Nova's own `.n68m` or a `.3D2` of the Atari ST's CAD-3D 2.0, and turns it with the mouse, the arrows or by itself, from any side, near or far, solid, with its edges, or as lines. The first step of a workshop for them.
- `/examples/models` has a ship, a goblet, three linked rings and a castle, and the manual describes the `.n68m` file.

### Draft, drawings to scale

- A new app, *Apps → Graphics → Draft*: lines, rectangles, circles and arcs on an A4 or A3, in millimetres, 1:1 to 1:100, in thick, thin, dashed and centre lines. The pointer goes to the grid and to the ends, middles, centres and crossings of what is drawn, or the next point is typed: `120`, `120,50`, `120<45`.
- Measures with their arrows say how far it is along, up or from point to point.
- What is drawn is chosen, moved, dragged by its points, doubled and taken away, a hundred changes back. The first step of a drawing board; printing, layers and text are to come.
- `/examples/drawings` has a bracket and a bookshelf, and the manual describes the `.n68d` file.

### Small things put right

- The ROM's own screen said System ROM 0.12, and it is 0.21.
- Write: Backspace in the text lost count of how long the text was, and could take all of it away. It takes the letter before the cursor again.
- Grand Slide online: about one race in thirty was stopped soon after its start, a player taken for having left who had not.
- NovaOS: the app a start opened first was given memory that NovaOS could give away again. It is kept for the app now.
- Deep Field: a field charted in less than a second was not kept as the best time.
- A program that goes astray and reads across the end of the system's registers gets a zero, instead of stopping the machine.

## 0.17.0 (preview)

Nova 68s meet over the internet. `link://` links machines anywhere through a server with Nova 68's relay, which the Docker image has: Grand Slide is raced by up to four, Trails and the new Eclipse, a board game of suns and moons, are played by two. NovaOS's Apps menu has all the games. The tracker's arrangement takes several clips at once, and NovaOS's own tracker has an arrangement, a piano roll, curves and loops too. Folio has what Calamus had: shapes, paragraphs of their own, find and replace, frames turned with the mouse and text typed along an arc or a curve; Print's sheet has paper, landscape and a preview. Curves are drawn by hand and saved, pictures go between Paint and Folio, PNGs are read twice as fast, and the pointer says when to wait.

The machines that play together need the same version, and pages of Folio's saved by this one are not opened by 0.16.1.

### Eclipse, a game of suns and moons

- *Apps: Games: Eclipse*: the old board game of turning the other's discs, in space. A row of moons between two suns is eclipsed, each disc's moon sliding over its sun and its corona shining, and is suns; and the other way round.
- Against the computer at four levels (Cadet, Pilot, Captain, Admiral), as the suns or the moons, or two at the same machine. Where you can go is shown; a hint, moves taken back, the game kept when its window is closed.
- The computer thinks a little in each frame, on a stack of its own, so that the other windows go on: how it is done is in `system/apps/eclipse.s`.
- *Game: Over the Net...*: for two at a machine each, on one computer or over the internet (a room of `link://`, as Grand Slide's). They meet by giving the same room; the suns change sides with each game; one whose link broke comes back to the game as it stands. The form says why when there is no link: nobody answers, or a proxy lets no WebSockets through.

### Trails over the internet

- `HD/examples/basic/trails.bas`, the game for two on two machines, asks for a room and a server: the two who give the same meet, on one computer or anywhere. They measure how long a line is on its way and send their keys that far ahead, so the trails run as smoothly far apart. It is written to be read: how a game in Basic is played over the net, in under 300 lines.

### The Apps menu has all the games

- *Games* also has the games that take the whole screen (Dark Corners, The Hill Is Green, Grand Slide, Greenwood, Neon Drive, Nova Blaster, Updraft, Wick, Trails), which were among the demos or not there at all.
- *Assembler Programs*, a new submenu, has the 17 examples in assembler, one for each part of the machine.
- `/examples/demos.txt` takes headings, `[Games]` or another submenu's title, for where the programs under it go.
- Fixed: the menu had room for 64 programs, and the drive has more: the last ones fell away without a word. It has room for 128.

### Grand Slide: up to four over the internet

- *Online* on the title (Up and Down: one player, two, online): give a name, a room and a server, and up to four meet there, each on a machine of their own, with a screen of their own. Those that are missing are driven by the computer. Blank as the server means the Nova 68s on the same computer, or on the web the page's own server.
- The first in the room chooses the track and the weather, and starts. The names are over the cars; when the first is over the line the others have half a minute; after the results all are back in the room.
- One whose connection stops is waited for, and put out after 8 seconds: the computer drives on. Whoever leaves can come back for the next race.
- Two on one split screen, as before.
- The panels behind the corners' words were missing while the lights were red.

### Links between machines: over the internet, and for more than two

- `link://server/name` links two Nova 68s anywhere, on the desktop or in the browser, through a server with Nova 68's relay (the Docker image has it, nothing to set). Asked about the first time.
- `link://name?4` is a room for up to so many (2–16): what one writes all the others read, with the sender's number; the room tells who is there and who has gone.
- `link://` works in the web version too: between the pages of one server.

### The tracker: several clips at once, notes repeated and put in time

- Several clips are chosen in the arrangement (Cmd and a drag, or a click) and dragged, copied and taken out as one; a clip dragged past the song's end makes a new place.
- Cmd+D copies the clips or notes chosen to after themselves; *Edit: Quantise the Notes* (Cmd+U) puts notes on a grid of 2, 3, 4, 6 or 8 rows, and loses none.
- A drag along the piano roll's ruler loops a beat or a bar inside a place.
- Curves: Shift draws a straight line, and *Edit: Smooth the Curve Shown* rounds the steps.
- A note moved, copied, repeated or put in time takes the effects that are its own along (a slide to it, an accent, a hold); the row's curves and the song's effects stay.
- Option and Up or Down turn the volume of the notes chosen; the piano roll scrolls under a band or a note held at its edge; *Edit: Remove the Patterns No Place Plays*.

### NovaOS's tracker: Arrange and Effects

- *Song: Arrange* (F9) shows the song as clips and the one chosen as a piano roll, as the editor's tracker does: clips are chosen, channels muted, and notes put in, moved, made longer and taken away with the mouse.
- Curves under its piano roll (Cmd+K): volume, cut-off, resonance, pulse width and pan. A click on a name shows one alone, and it is drawn with the mouse (Shift: a straight line; Alt or the right button takes values away); *Smooth the Curve Shown* rounds it.
- *Song: The Piano Roll* also has *Duplicate the Notes* (Cmd+D) and *Quantise the Notes* (Cmd+U), to every 2nd, 3rd, 4th, 6th or 8th row.
- Several notes at once in its piano roll: a band (Shift or Cmd and a drag from an empty place), Cmd and a click, Cmd+A; they are moved (with the mouse or the arrows), made longer, copied, cut, pasted and taken away together. A note's own effects go with it, as in the editor's tracker.
- A loop: a drag along the ruler over the clips marks the positions *Play the Song* goes round, one along the roll's ruler some beats of a position; the right button there ends it, and Cmd+L loops the cursor's position. For programs of your own: `TRK_LOOPFROM`, `TRK_LOOPTO`, `TRK_LOOPROW` and `TRK_LOOPROWS` in the image.
- Quick clicks on two clips no longer open the pattern page: only a double-click on one does.
- Clips are dragged to another position or channel (Alt: a copy), and a song arranged in the editor is shown as it is played: the pattern page and the clips show each channel's own pattern (`P09` beside its number, a `+` in the order list), and what is typed goes into it. Alt+Up, Alt+Down and Alt+N choose and make one, as in the editor.
- Undo takes back changes to the order list too. A position put in or taken out takes the channels' own patterns with it: before, they stayed at their old positions.
- *Song: Effects...* shows what every effect does, in a window beside the pattern.

### Folio: what Calamus had

- **Shapes and lines:** *Frame → Shape* makes a rectangle one with rounded corners or an ellipse, *Line Style* its lines, or a line, dashed or dotted; Shift held makes a frame as high as it is wide.
- **Several frames at once:** Shift and a click, or Cmd+A, choose more than one, to be moved and taken away together; *Align* puts them in line, *Group* (Cmd+G) keeps them together, *Lock* (Cmd+L) keeps a frame where it is. A picture frame is turned as a text frame is.
- **Paragraphs of their own:** a paragraph has its own place (left, centred, right, justified), and in *Text → Paragraph* its first line's indent, its left edge, how far apart its lines and its letters are, and its letters hollow or shadowed.
- **Tab stops of four kinds** (a double-click on one: text begins at it, is centred, ends, or has its decimal point there) and **soft hyphens**, seen only where a line is broken at them.
- **Find and Replace** (Cmd+F) through every text of the page's pages, one at a time or all at once.
- **Two Pages** (*Page*) shows a page with the one it lies open with.
- **Place Text** takes a 1st Word document of the Atari ST's (`.doc`), and **Place Picture** a drawing of Outline Art's (`.ol`), as sharp at any size as a `.cvg`.
- **A Calamus document** opened keeps letters underlined, raised and lowered, how each paragraph is set, hollow and shadowed paragraphs, and decimal tab stops.
- A `.folio` is version 8 (a frame's record 144 bytes); older ones are read as before.
- **Turned with the mouse:** a frame chosen has a round handle over it that turns it, a degree at a time (Shift: every fifteenth). A turned frame has its ground, is sized by its corners, and can lie out over the page's edge.
- **Text along an arc in several lines,** one inside the other, as many as the text needs and the frame is high for.
- **Text along an arc is typed in where it lies:** the cursor, the mouse and the letters chosen follow the arc.
- **Text along a curve of its own** (*Text: Along a Curve*): one line along a curve whose four points are dragged with the mouse. It goes with the frame as it is moved, sized and turned, and is printed.
- **Printing starts sooner:** a page is drawn and sent in half the time or less (a page of text and pictures on the laser printer 4.5 seconds instead of 11), the printout the same.
- Fixed: a turned text frame, or one with its line along an arc, that was the fifth or later on the page was drawn turned while it was typed in.

### Print's sheet: paper, landscape and a preview

- **Paper** (green bar, white or sheets, for the printers with pins) and **Page** (portrait or landscape) are chosen in Print's sheet, and no longer only in the Printer.
- **Preview** shows the pages as they will be printed, the paper alone, in the Printer's window. Its *Print* prints them; closed, nothing is printed and nothing is left in `/Printouts`.
- For programs of your own: `PRN_PREVIEW` with `HOST_PRNPAGES`, and `HOST_PRNPRINT`. An app that asks with `ROM_PRINTASK` has the preview without a change.
- Fixed: the close button of the sheet, or of an app's question, pressed and held for a moment went on to the window under it, and could close that too.

### Info and Calc

- *Info* tells a picture's dimensions, and the size of all that is in a folder (`HOST_DIRSIZE`).
- Calc finds (*Cells: Find...*, Cmd+F): the next or the previous cell with what is typed, in its formula or in what it shows.

### Curves: drawn by hand, a second wave, files

- A curve is drawn in the diagram with the mouse; *Edit: Smooth* rounds its corners, and *Undo* takes back sixteen changes.
- New shapes: a ball's bounce, a drop that comes to rest, and an ease in, out, or both, which end exactly where they are going.
- *2nd wave* adds a sine to the shape, so many waves and so high, for a swaying way.
- Any number of entries (2 to 4096), any height and any quarter of a wave: a click on the number types it, and Tab goes on to the next.
- *Each frame* lets X and Y go on by so many entries a frame, each its own, in *Test*.
- The two are saved with their settings (`.curves`), and exported as a source (`.s`, `.bas`) or as bare numbers for `incbin` (`.bin`).
- It has an icon of its own. Fixed: *Test* counted 50 frames to the second, and the machine makes 60.

### Pictures: copied between Paint and Folio, and PNGs read twice as fast

- Cmd+C in Paint copies the brush, or the whole picture, with its colours, and Cmd+V makes what was copied the brush: a picture goes from Paint to Folio and back, and Calc's charts to both.
- A PNG is read in about half the time, in NovaOS, Paint, Folio and the map editor. Fixed: one with a part that is not packed after one that is was refused.

### NovaOS: the pointer says when to wait

- While an app works and does not answer, the pointer is a turning wheel that still follows the mouse, after a third of a second, and at once when *Print* is pressed in Print's sheet.

### GEM's and Calamus's pictures of pixels

- A double-click in NovaOS shows GEM's pictures (`.img`, XIMG's colours too) and Calamus's own (`.crg`), and Folio, Paint and the sprite editor open them; HOST_PICREAD reads them, and Outline Art's drawings (`.ol`) as it does a `.cvg`.

### The tracker's instrument page: four things from the issues

- **A knob double-clicked goes back to its default** (#3): the value a new instrument has, which its tip names; the envelope's faders the same. A double-click on the number under the knob lets you type a value, as a double-click anywhere on a knob did. A knob's tip says what it is for, what MIDI control turns it and where a double-click puts it, all three where there are three.
- **A note tried out keeps its table through its release** (#4): the note keys, the keyboard at the bottom, a note typed into the pattern and a click in the piano roll play a song of one note, which was stopped the moment the note was let go, so the table, the vibrato and the LFOs stood still under the release: a chord made by the table stayed on the note it was let go on. Now the player is given a key-off and plays on until the sound is quiet, as it does in a song.
- **Oscillator 1's wave is one choice** (#5): its two rows of buttons, the waves and the SID's combined ones, each lit their own, so a combined wave stayed lit after a plain one was chosen (and the other way round) until the page was drawn again. The one chosen is lit and the rest are dark, whichever row they are in.
- **Help → Keys fits the screen** (#2): the window was as tall as its text, taller than a 1920 × 1080 screen with its OK button below the edge. It is never taller than the screen it is on, the text scrolling above the button, and wider, so that fewer of its lines are two.

### The manual: three things from the issues

- **A line of the contents is one link** (#10): its title, its dots and its page number all go to the page, where only the title did.
- **The contents' dots are on the text's base line** (#11), where they were half way up the letters.
- **16.16, signed** (#12): the chapter on the 68040 and the glossary say what the name counts (the bits of the long's two words) and what a signed one holds: the whole part from −32,768 to 32,767, the top bit its sign, which some write S15.16.

### NovaOS: Open in Paint

- A picture's menu (the right button on it) and *File* have **Open in Paint**: the picture chosen opened in Paint, to be changed. A double-click shows it, as before.

### NovaOS: an app that cannot be opened says why, and quick double-clicks in a large folder

- An app there is not room for in the memory that is left (a third window of Folio's), or no window for, says so in a box: *folio.app cannot be opened*, and what to do about it. NovaOS only beeped.
- A quick double-click opens what it is on in a large folder too. A folder window as large as the screen, with over a hundred icons, takes several frames to draw again for the first click, and the second click was lost if it came meanwhile; a double-click had to be slow there. NovaOS now takes a second click that was pressed and let go while it drew, and one pressed again and still held as it ended.
- For the second of these the machine tells one thing more about the mouse: **INP_MOUSE_PRESSED** (`$1A`), the buttons pressed since it was last read, held still or not (reading clears it), beside INP_MOUSE_CLICKS. A program that was busy and finds a button held that it had seen held can tell that it was let go and pressed again.

## 0.16.1 (preview)

The tracker's arrangement is a place to work in, and there is a colour laser printer. Clips are dragged to other places and channels and the curves drawn with the mouse; the arrangement and the piano roll have scroll bars; several notes are chosen and moved, copied and pasted as one, a note's volume is turned with the wheel, a place of the song is split in two or joined with the next, and a drag along the ruler loops the places played; Help has the effects at hand. NovaOS has a fourth printer, the Nova CLP-68, a colour laser printer: Folio and Paint print in colour on it, in its own dots. Folio has seven greys, and Info tells what a file or a folder is.

### Info, on a file or a folder

- NovaOS tells what a file or a folder is: **Info** in the right button's menu on it, in *File*, and Cmd+I for the one chosen. A box with its name, then its kind (Folder, Program, App, Basic program, Source, Text, Picture, Music or File), its size (`5 KB (4372 bytes)`; a folder: how many things are in it), when it was changed and where it is. With nothing chosen it is dim in the menu.

### A colour laser printer

- A fourth printer in Print's sheet: the **Nova CLP-68**, a colour laser printer (HOST_PRNPAPER + 96, `PRN_COLOUR`: a laser printer's number and a 24-pin head's together). It is the laser printer with four toners, black, cyan, magenta and yellow: what it is sent in an ink (`ESC r n`) is printed in that toner, whole dots of it, and two toners over each other are a red, a green or a blue. **ESC <** takes the sheet back to its top, for the next toner over what is on it. The Printer shows the sheet come out in colour, its badge says CLP-68, and the PDF is in colour.
- **Folio** prints a page on it in colour, as it is on the screen: drawn and sent a toner at a time, black first and then, where the page has a colour, cyan, magenta and yellow. A colour is as much of each of the three as it takes and the black they share, as an even pattern of dots, black's in the places the colours leave, so that the colour printed is the colour chosen; black, white and the seven greys are black toner alone, so black letters are as sharp as the laser printer's; a picture of pixels keeps its own colours. A page without a colour is sent in black alone.
- **Paint** prints on the laser printers in their own dots, 300 an inch (it printed pins' dots there, 72 an inch, each a square): the picture as large as on pins, a pixel about four dots wide and its colour an even pattern of fine dots. On the colour laser printer every colour of the picture is its own on the paper, as much of each toner as it takes and the black they share (before, a few inks' squares: the dark colours of a picture came out grey); on the laser printer with black alone it is printed in black and white, whichever was asked for.
- A line of letters in an ink (`ESC r n`) and pins' graphics in one come out in that toner on it too, as they are sent to a colour ribbon.
- A laser printer's dots beside each other in a row are kept as one mark (a run) where they were one each: a picture's filled places take a small part of the memory and time they took, and look the same.
- The laser printer with black alone shows a printout made for the colour one in greys (some of each toner's dots, the lighter the ink the fewer), and the Printer says so: *Made for the colour laser printer: its colours are greys on this one* (HOST_PRNVIEW's $2000).

### Folio: seven greys

- **Four more greys** between and beyond the three there were (pale, silver, slate and charcoal), so the bar's Ink and Fill offer 15 colours: the greys in a row from black to white, then the others. Each grey is printed darker than the one after it.
- **A Calamus page's seven rasters** (12 to 87 %) are seven greys when it is opened, where they were three: the squares of a printer's test page are each their own.
- The colours offered stay within the window (they went past its right side when it was not at the screen's left).

### Folio: the text's start and end

- **Cmd+Home and Cmd+End** (Cmd+Up and Cmd+Down too) put the cursor at the start and the end of the text typed in; with Shift the letters as far as that are chosen.

### The tracker: a loop

- **Some places are played round:** a drag along the arrangement's ruler (ARRANGE, F8) marks the places from where it began to where it is let go, and PLAY SONG (F5) plays those round and round; the loop has a bar on the ruler and the rest of the song is dimmed. The right button on the ruler ends it, and *Song → Loop the Place Chosen* (Cmd+L) loops the place the cursor is in, on the pattern page too.

### The tracker: several notes at once, a note's volume, places split and joined

- **Several notes are chosen** in the piano roll (ARRANGE, F8) and handled as one: Cmd and a drag from an empty place draws a band round them (with Shift: added to those chosen), Cmd and a click chooses a note or lets it go, Cmd+A chooses all the clip's, Esc none. A chosen note dragged takes the others with it, by its end they all grow or shrink, the right button or Delete takes them away, and the arrows move them a row or a key (with Shift a beat or an octave).
- **Copy and paste:** Cmd+C and Cmd+X copy and cut the notes chosen, and Cmd+V puts them at the cursor's row, in the same clip or another, each as long as it sounded; they are chosen then, to be moved into place.
- **A note's volume:** Option (Alt) and the wheel over a note turn it up and down, over one of several chosen all of them; the ruler's right says the volume of the note under the pointer. It is the row's volume column, as the VOL curve shows it.
- **A place is split and joined:** *Edit → Split the Place at the Cursor's Row* (Cmd+E) makes a place of the order list two from the cursor's row on, and *Edit → Join the Place with the Next* (Cmd+J) makes two places one (256 rows at most), for every channel; the parts are patterns of their own and the song sounds as it did.
- On the Arrange page Cmd+A no longer chooses the pattern's whole block unseen (Delete after it emptied the pattern): it chooses the clip's notes, which are seen.

### The tracker: clips dragged, curves drawn

- **A clip is dragged** in the arrangement (ARRANGE, F8) to another place on its lane or to another channel's lane: the channel plays it there, and nothing where it was; with Alt held it is a copy. Where it would land is outlined, and the ruler's right says it. The right button on a clip takes it out. On its own lane the place plays the same pattern (one colour: a change to one is a change to both), on another lane a pattern of its own with the column copied. Each is one step for Undo, and no pattern is rubbed out.
- **A curve is drawn** in the piano roll's lane (ARRANGE, F8): a click on a name at the lane's left (VOL, CUT, RES, PW, PAN) shows that curve alone, in a lane twice as tall, and there a press gives the row under the pointer the value at its height and a drag every row it passes, on a straight line from where the pointer was. The right button, or Alt, takes the rows' values away. A drag is one step for Undo.
- The values are the pattern's own: a volume in the cell's volume column, the others as their effect (`Gxx`, `Hxx`, `Ixx`, `8xx`) in the cell's first free effect column. Rows with both effect columns taken by other effects are tinted red and left as they are, and the lane's right says what a press would set (`CUT 7F · row 12`).

### The tracker: scroll bars in the arrangement and the piano roll

- **The arrangement** (ARRANGE, F8) has a scroll bar along the bottom when the song is wider than the view, and one at the right when the channels do not all fit; **the piano roll** has one at the notes' right for the keys, and one under the notes when the rows are wider than the view. A thumb is dragged, and a press beside it goes a view's width that way.
- **A clip dragged** near an edge of the lanes, or past it, scrolls the song under it, faster the further out, so it is taken to a place that was not in view.

### The tracker: the effects at hand

- **Help → Effects…** in the editor's tracker shows what every effect does (the manual's tables, a line each: the pitch, the volume, the sound, the notes, the song) in a window that stays open beside the pattern while you write.

## 0.16.0 (preview)

An office, three printers, and a song seen as a studio shows it. NovaOS has an office of its own: Write, a word processor; Calc, a spreadsheet with a chart; Cards, a card file that prints lists, labels and letters; Base, a database asked as in SQL; Show, slides; and Folio, page layout as on the Atari ST, which opens a Calamus document whole and sets text in its fonts. Print asks first, in a sheet of NovaOS's, and prints on nine pins, on twenty-four or on a laser printer. The tracker shows a song as clips on lanes, with a piano roll and the curves of what the effects set, and starts without the editor. Basic speaks (`SAY`) and reads Aseprite's pictures, Tiled's maps and Calamus' vector pictures. And a packer, a link cable between two machines, input recordings, a program on a web page of its own, a raster in the profiler, a frozen floor in Wick and a radio in Dark Corners.

### The tracker: an arrangement and a piano roll

- **ARRANGE** (F8), a third tab in the editor's tracker, shows the song as a studio program does (a wish of XiA's): a lane for each channel with a clip for each place in the order list, clips of the same pattern in the same colour, and under them the clip chosen as a piano roll. It is the pattern's song, cursor and undo: a click chooses a clip, a double-click opens it on the pattern page, a click on a channel's number mutes it, **ALL** shows the whole song.
- **The piano roll:** a click puts a note of the instrument chosen, a note is dragged by its body to another row and pitch and by its end to another length, the right button takes it away; a drum kit's sounds are hits with their names. Whether a press moves a note or lengthens it is seen before it is made (the pointer, an outline, the ruler's *drag: move* or *drag: length*); Shift is always the length, Cmd and the wheel make the rows wider.
- **The values' curves:** under the notes, what the clip sets of the volume, the cut-off, the resonance, the pulse's width and the pan, drawn as the player plays them (a slope where it glides from row to row, a step where a value lasts); a click on a name shows one alone. The wave in the arrangement's corner shows every clip's curves instead of its notes: a filter opened through a whole song as one line.
- The kit page's text boxes no longer count showing a sound's name as a change to the song, and a sample changed on the disk is read anew (one read last is kept while it is used).
- **The tracker alone:** `--tracker` starts the tracker without the editor (`dotnet run --project src/Nova68.Editor -- --tracker`, `Nova68 --tracker song.amostrk`), a song or a module after it opened in it.
- Cards and Base are built by rmac again: local labels of the database's and of Base's that rmac took for size suffixes (`.b`, `.w`, `.i`, `.q`, `.x`) have other names. The apps are byte for byte what they were.

### Folio: sizes and fonts of letters' own

- **A size and a font for letters alone:** with letters chosen while a text frame is typed in, the bar's size and its font button set those letters alone (a heading's line larger than the text under it, a word in Sans in a text in Serif), and with none chosen what is typed next; the bar shows the size and the font at the cursor. With a frame chosen and not typed in they set the frame's own as before, which every letter without a size or a font of its own follows.
- A line is as tall as the largest of its letters, all standing on one baseline, and the lines after it are as much further down; so it is in a turned frame, along an arc and printed. A text has room for seven such looks beside the frame's own (a size, a font or both); one no letter has any more is free again.
- **A Calamus document** keeps its letters' sizes and families: the frame takes those most of its letters have, and letters of another keep it as their own (of more than seven in one text, the rarest take the nearest in size).
- A `.folio` is version 5: a frame's record is 80 bytes, its last 16 its letters' looks; versions 1 to 4 are read as before.

### The manual: the tracker's effects

- [The effects](docs/manual/11-getting-started.md#the-effects) says what every effect of the tracker does, each with its parameter: the pitch (`0xy`, `1xx`, `2xx`, `3xx`, `4xy`, `Jxy`, `E1y`–`E5y`), the volume (`Cxx`, `Axy`, `5xy`, `6xy`, `7xy`, `Txy`, `Vxx`, `Wxy`, `Xxx`), the sound (`Gxx`, `Hxx`, `Ixx`, `8xx`, `Pxy`, `9xx`, `Lxx`, `E0y`), the notes (`Kxx`, `ECy`, `EDy`, `E9y`, `Rxy`, `Zxx`) and the song (`Fxx`, `Bxx`, `Dxx`, `E6y`, `EEy`, `Sxx`), as the ROM's player plays them. The manual named them and said they all worked, and nothing more.
- [The pattern and the buttons round it](docs/manual/11-getting-started.md#the-pattern-and-the-buttons-round-it): a cell's four columns and how each is typed, Speed and Tempo (a row is Speed ticks, Tempo · 0.4 ticks a second), Octave, Step, Channels and Rows, the order list's INS, DEL, PAT −, PAT + and CLONE PATTERN, a channel's own pattern, muting, Follow, PANIC and SIMPLIFY.

### Folio: underlined, raised and lowered letters

- **Underline:** *Text → Underline* (Cmd+U) draws a line under the letters chosen while typing (all of them as the first is not), under what is typed next, or under all the text of the text frame chosen; the menu ticks it as Bold and Italic are ticked. The line is the font's own underscore, drawn as many times as a run of letters is long, so it is as thick and as low as the font has it, in the letters' ink, unbroken under the spaces between them. It turns with a turned frame, follows a line along an arc (a ring under one spread round a circle) and is printed as the letters are. A letter's style byte keeps it (bit 2), so a `.folio` is read by older Folios as before.
- **Superscript and Subscript:** *Text → Superscript* raises letters and *Subscript* lowers them (the 2 of a square, the 2 of water's formula), chosen as Underline is: the letters chosen, what is typed next, or all of a text frame's. A raised or lowered letter is five eighths as large, on a baseline of its own, and the line is laid out again as narrow as it has become; one takes the other's place. They keep their bold, italic and underline, are turned with a frame, stand further out or in along an arc, and are printed so. A letter's style byte keeps them too (bits 3 and 4).
- **Place Text** takes a Write text's underlining with its bold and italic.

### Folio: a line along an arc

- **A text frame's line lies along an arc:** *Text → Along an Arch* (over the top of a circle) and *Along a Bowl* (under one), each letter standing on the arc where its middle is, on the screen and printed. The arc is as wide as the frame and rises as far as it is high: a low frame gives a shallow arc, a square one the whole circle. *Left*, *Centre* and *Right* place the line along it and *Justify* spreads its letters along all of it; a frame turned turns its arc too. It is typed in as any other frame, and the arc is kept in the `.folio` (a byte of the frame's record that was not used: version 4 still).

### Shut Down

- *NovaOS → Shut Down...* asks **Shut down NovaOS?**: Shut Down (Return) has every app save its work, keeps the windows for next time and switches the machine off; Cancel (Esc) leaves it on.
- Closing the machine's window, or Cmd+Q, is its power button: with NovaOS running it asks the same question instead of closing at once. A program asks for the button with **HOST_POWER** (64: `POWER_BUTTON`, `POWER_STAY`, `POWER_OFF`); one that does not is closed at once, as before.
- An alert's close button answers as Esc does.

### The office's menus

- Write, Calc and Cards have several menus in the bar, as Folio has: **Write** and **Format**; **Calc**, **Cells**, **Sheet** and **Format**; **Cards**, **Card** and **Field**. The items and their keys are as they were. Where the bar has no room NovaOS folds those after the first into it as submenus.

### Print's sheet

- **Print** (Cmd+P) in an app asks first, in a sheet of NovaOS's, as a computer of today does: the **printer**, a list that drops down of the machine's three by the names on them (Nova DMP-68, 9 pins; Nova LQ-68, 24 pins; Nova SLP-68, the laser printer), the **pages** (All, or From … to; in Folio also This, the page shown) and the **copies** (up to 99). Return prints, Esc or its close button does not. Write, Calc, Cards, Folio, Paint, To Do, the editor and the terminal's `lpr` ask.
- The Printer no longer chooses the printer: its bar says which it is (the one chosen last in the sheet), and a laser printer has no paper to choose. Pins chosen after a laser printer print on green-bar fan-fold paper again.
- ROM 0.21: **PrintAsk** (67) is the sheet for a program of one's own (D0 = 1 print, 0 not), PrintHook (68) NovaOS's way to show it. **HOST_PRNPAGES** (63): of the printout ended next the printer prints the pages and copies asked for, its bytes cut where it begins its pages, what set it before them sent first.
- Every page of a printout is laid out as the first is: at six lines an inch 60 lines a page. (The sums' rounding had given some pages further down the paper 61.)
- A laser printer's sheets lie in its tray as they come out: the one before stays where it came to rest, and the next comes up out of the slot over it.
- 24 pins print fine graphics (144 columns an inch or more: a page of Folio's) with their thinner pins: the same page sharper and its greys lighter than 9 pins print it. Until now a page of graphics was dot for dot the same on both.

### Folio: the page's paper, and Calamus fonts

- **Page Setup** (*Folio → Page Setup...*): the paper (A4, A3, A5, B5, Letter, Legal), portrait or landscape, and how fine it is printed in dots an inch (72 or 216 on a dot matrix printer; 75, 150 or 300 on a laser printer). A page larger than the printer's 8 × 10 inches is made to fit. Kept in the file: a `.folio` is version 4.
- A landscape page is printed sideways by itself: its printout begins with `ESC ~ 1`, and the printer lays it out lying whatever its Landscape says, pins' dots a 216th of an inch apart both ways. `ESC * 7` is 144 columns an inch.
- **Fonts:** the bar's font is a menu: Serif, Sans, the outline fonts in `/system/fonts`, and *Add Calamus Font...*, which makes a Calamus font of the Atari ST's (`.cfn`; dropped on the window too) an outline font there, with its bold where Calamus's names have one beside it (HOST_FONTREAD with `FONT_OUTLINE`, `FONT_OUTLINEBOLD`). A page has up to six such fonts of its own.
- Fixed: after a text frame was drawn and typed in, a click on the bar could size it to the pointer.

### The printer, more as one was

- The Printer shows more of a 9-pin printer of its time: the platen's black roller at the paper's sides, the tractors' sprockets with their pins in the paper's holes, the paper bail and its rollers across the paper, the ribbon and the rail the head slides on, the head's heat sink, louvres in the case, and a panel with POWER, PAPER and ON LINE over the keys ON LINE, FF and LF.
- Its sound is made anew, and as it plays (a long printout is heard at once): each blow of the pins rings the head and, lower and longer, the platen and the case, no two alike; the carriage's motor runs up, whines and slows to a knock when it is brought back; the paper's motor clicks a step at a time, with a clunk as it starts and the paper's rustle; and the head is heard where it is, from the left to the right.
- The printer has two heads, 9 pins and 24, chosen in Print's sheet (HOST_PRNPAPER + 32, `PRN_24PIN`, kept with the paper): 9 pins print a draft, each dot to be seen; 24 print letter quality, the same letters with their strokes whole, a column each 1/180 inch, slower (60 letters a second for 80) and with a higher, lighter sound. The PDFs are printed with the head chosen, sideways too.
- A third printer to choose there is a laser printer, the SLP-68 (HOST_PRNPAPER + 64, `PRN_LASER`): 300 dots an inch, a sheet at a time, 8 a minute. Its letters are 24 pins' (NOVA Roman 10) drawn smooth, pica, elite, condensed, wide, bold, italic and sideways; a picture's dots are whole squares, so black is black, and a colour ribbon's inks are greys (a smaller square the lighter the ink: toner is black). Its PDF is 300 dots an inch. Watched, the sheet comes up out of its slot printed; heard, its fan, the mirror's motor run up, each sheet taken in, through its rollers and laid down. It prints on sheets whatever the paper, so the Printer chooses **Sheets** (the paper that was called Laser) with it, and the 24 pins if fan-fold paper is chosen again.
- The laser printer's own graphics: **ESC * 30** is 300 columns an inch, a byte's 8 rows 1/300 inch apart, each bit one of its dots, and **ESC + n** feeds the paper n/300 inch (8 after a band), so a program that draws its page at 300 dots an inch, when HOST_PRNPAPER answers `PRN_LASER`, has it printed dot for dot.
- The two heads' printouts are told apart at a glance: 9 pins' dots stand apart, thin and grey, as its pins do; 24 pins print letters of their own, NOVA Roman 10: a typewriter's, with its serifs and round bowls, drawn as strokes (`src/Nova68.Printer/lqfont.txt`) for all of Latin-1, å, ä and ö too, and so as whole pica, elite, condensed, wide, bold and italic.
- It prints text both ways, as such a printer did: each line from the end of it the head is nearer, so the head goes on from where the line before left it and a page takes a good deal less time. Graphics (and pages printed sideways) are still printed left to right, the carriage brought back for each line, so that their columns stand in line.
- The paper is fed as slowly as such a printer fed it (2.5 inches a second), and a cloth ribbon's dots are not all as dark.

### Symbols in Basic

- `SPRITE LOAD` and `IMAGE LOAD` read a Calamus vector picture (`.cvg`), as NovaOS's 66 symbols are: drawn when the program is compiled, at the size it gives, smooth at any size.
- A picture's name that begins with `/` is from the drive's top: `"/system/symbols/Weather/sun.cvg"`.

### Speech

- `SAY "Hello"` in Basic speaks English, as the speech programs of the 1980s did: the letter-to-sound rules of 1976, a formant synthesizer, numbers and years read as words, phonemes in brackets (`SAY "[HH EH L OW]"`) for the words it reads wrong. Any string, made as the program runs: `SAY "Score " + STR$(S)`.
- `SAY VOICE pitch, speed, throat, melody`: deep, a child's, slow, or a robot's flat voice.
- HOST_SAY gives the same to assembler: a speech block in, a sound out, ready for a voice of the sound chip.
- `HD/examples/basic/speech.bas` speaks in five voices and says what you type.
- `say` in NovaOS's terminal reads its words aloud.

### A click is never lost

- `INP_MOUSE_CLICKS` ($18): a button pressed and let go again without `INP_MOUSE_BTN` being read while it was held, a click too short for a busy program to see, kept until it is read. NovaOS takes such a click as a press and a release where the pointer is, so a click while an app is drawing is no longer lost.

### Folio, page layout

- **Folio** (*Apps → Office → Folio*) lays out an A4 page as the desktop publishing of the Atari ST did: frames of text and of pictures put where they are wanted, moved and made larger with the mouse, on whole millimetres. Text is drawn in outline fonts (Serif and Sans, each bold too) at any size from 4 to 200 points, with smooth edges, at the left, in the middle, at the right or justified; text that does not fit is marked. The page is seen whole, at 100 % or at 200 %. Made for 1280 × 720.
- Calamus files: its vector pictures (`.cvg`) are placed and drawn at any size, and the texts of its documents (`.cdk`) are read from their Atari characters.
- **A Calamus document is opened whole** (*Folio → Open*, a double-click, or dropped on an empty page): its pages, frames, texts with their sizes and faces, lines, rectangles, vector pictures and master pages, as a new page to save as a `.folio`. The host reads it (HOST_DOCREAD, `CalamusDocument`).
- **Tabs:** while typing, Tab goes on to the next tab stop. A text's stops are shown at the foot of the top ruler while it is typed in: a press there sets one (up to 12), dragging moves it, dragged off the ruler it is taken away; with none, a tab goes on to the next whole centimetre.
- **A text frame is turned** about its middle (*Frame → Turn Left*, *Turn Right*, 15 degrees each, *Quarter Turn* and *Upright*), its letters with it, on the screen and printed. It is chosen where it is seen and typed in upright.
- A Calamus document's turned text frames are turned, its tabs go on to the stops of its rulers, and in its vector pictures the lines, circles and arcs are drawn too, and what is grouped (the bubbles and the drawings of the examples). A line of no colour is not drawn.
- On a laser printer Folio's letters are sharp: a dot is the letter's or it is not, where their edges were greys made of dots and the smallest sizes broke up.
- The Printer says when a printout's pictures were made for the other kind of printer (a page Folio printed for pins, shown by the laser printer, and the other way round): *print it again from its app* (`HOST_PRNVIEW` answers `$4000` too).
- `tools/shots.cs` has `fetch`: a file of the drive's copy (a printout) kept with the pictures.
- A `.folio` is version 3: a frame's record is 64 bytes, with its angle and its text's tab stops; version 2 and 1 are read.
- A Calamus picture's points may lie before their box (letters set round a circle were drawn as black blots), and a path that is its line alone is no longer filled (the compass rose was a black disc): in Folio, Paint, Basic's `IMAGE LOAD` and wherever else a `.cvg` is drawn.
- Columns (1–4 in a text frame), text running on from frame to frame (*Link Text To*, *Unlink*), up to 99 pages, frames on every page with the page number (in Roman numerals too), rulers in centimetres with guides dragged from them that frames snap to.
- *Print* (Cmd+P) prints every page on the dot-matrix printer as graphics: smooth letters, greys as more or fewer dots. On a laser printer the page is drawn at 300 dots an inch and printed dot for dot (`ESC * 30`).
- *Text Flows Around*: text keeps 2 mm clear of a picture or rectangle so marked, beside it on its wider side.
- *Place Symbol*: 93 scalable symbols in thirteen kinds (arrows, shapes, signs, office, weather, nature, festive, music, transport, home, food, people, sport), in `system/symbols`, made by `tools/assets/system/make_symbols.py` as Calamus pictures, chosen from a sheet that draws them a kind at a time; a picture is drawn in its frame's ink.
- Rectangles and lines of their own (the bar's **Box** and **Line**), in 11 colours, a rectangle filled or not, lines 0.5–4 points; text in a colour too. Undo and redo (Cmd+Z, Shift+Cmd+Z) as many steps back as fit in 6 MB; frames cut, copied and pasted (Cmd+X, C, V), and text pasted while typing.
- *Place Text* reads Write's `.n68w` too (its text).
- *Place Picture* takes pictures of pixels too: a PNG, an `.n68i`, and the Atari ST's and the Amiga's (DEGAS, NEOchrome, Spectrum 512, IFF), all that Paint opens, up to 2048 × 2048 pixels, in NovaOS's colours. A new frame is as large as the picture at 96 pixels an inch; drawn smaller, each pixel is the mean of those there; what is see-through stays so, and text flows round its shape. Printed, its colours are greys as dark as they are. The pixels are kept after the page's frames in the `.folio` (`RAST`).
- The bar's size field opens the sizes to choose from (8 to 96 points) when pressed; typed in, the first digit takes the place of what was there, Esc leaves the size as it was, and Up and Down step it a point at once.
- A chart in Calc has **Copy** (Cmd+C): it is copied as a picture with a see-through ground, and *Paste* in Folio puts it on the page in a frame of its own. The picture is the scrap's, `/system/scrap.n68i`.
- Words in a text can be **bold or italic on their own**. While typing, letters are chosen with Shift and the arrows, by dragging over them, a word by a double-click, all with Cmd+A; **B** and **I** (Cmd+B, Cmd+I) then turn those letters alone, and with none chosen what is typed next. Typing takes the place of the letters chosen, and Cmd+C and Cmd+X copy and cut them. *Place Text* reads a Write document's bold and italic. A `.folio` keeps the letters' styles after their text.
- Folio has **four menus** in the bar: Folio (its file, Print, what is placed), Text (Bold and Italic, linking, page numbers), Page and Frame.
- The pages in small in a strip at the right (the page whole, more than one page): a click goes to one.
- A `.folio` keeps the pages; the fonts (`system/fonts/*.n68o`) are made from Tinos and Lato.
- NovaOS's Map Editor opens Tiled maps (`.tmx`, `.tmj`): the first tile layer with its tileset, saved as the `.amosmap` beside it, never over it (`HOST_MAPREAD` reads them).
- Paint opens Calamus vector pictures (`.cvg`), such as Folio's symbols: drawn 256 pixels on their longer side, see-through round them, to cut a brush from.
- *Text Flows Around* a picture follows its own shape, not its frame: each line comes as near as the picture's ink there lets it.
- *On Every Page* chosen again: the frame on the right-hand pages only, then the left-hand (a book's heads and feet).
- Italic (**I** in the bar, Cmd+I): a text frame's letters slanted, on the screen and printed.

### Base, a database

- **Base** (*Apps → Office → Base*) keeps a database: tables, each with its fields (Text, Number or Yes/No) and its rows, typed in a grid (Tab to the next cell, Return to the row below, a new row after the last). Tables and fields are added, renamed and deleted, rows added, deleted and sorted by a field, as text or as numbers. Up to 8 tables, each 12 fields and 1000 rows.
- `HD/system/db.s` is the database itself, for any app to include: it reads and saves the file and gives the tables, fields, rows and cells (`db_load`, `db_save`, `db_find`, `db_cell`, `db_addrow`, `db_sort` …). Base is built on it.
- A question is asked as in SQL, in the field at the foot of Base's window (Cmd+F) or by a program with `db_query`: `select Name, Born from People where Born > 1960 and Member = yes order by Name`. Its answer is a table of its own, Result. A question has `select` and the fields (or `*`), `from` a table, and if wanted `where` with up to six conditions (`=`, `<>`, `<`, `>`, `<=`, `>=`, `like`; `and`, `or`) and `order by` a field (`desc` downwards).
- **Cards** opens and saves a table of a database too (a `.base`: the table Cards, or its first; the database's other tables are kept as they are), reading and writing it with `db.s`.
- A `.base` is a text file that a program in any language reads: `table People`, `field number Born`, then a `row` with a tab before each cell.

### Show, slides

- **Show** (*Apps → Office → Show*) makes a talk of slides and shows it: each slide a title and a text under it, as a title page, as points (Tab makes a point one under the one above) or as plain text. The slides are miniatures at the left, the one chosen large beside them and typed in where it is clicked. Five themes (Paper, Night, Slate, Sand, Forest) and two fonts (Sans, Serif) for the whole show; the letters are the outline fonts, drawn at any size with smooth edges. **Play** (F5) shows the slides as large as the screen has room for: Space or a click the next, Left the one before, Esc ends it. Slides are added, duplicated, deleted and moved (Cmd+N, Cmd+D, Cmd+Backspace, Cmd+Up and Cmd+Down). A `.show` is a text file ("--- bullets", "# Title", "- a point"), so the editor reads and writes one too.

### Cards, a card file

- **Cards** (*Apps → Office → Cards*) is the third of NovaOS's office: index cards with up to 8 fields (addresses to begin with), listed by their first field, found by anything in them as they are typed, sorted by any field as Swedish sorts, their fields added, renamed and removed. A file of cards is a CSV with its fields' names first; any CSV opens. It prints the cards found as a list or as labels three across.
- Undo and redo (Cmd+Z, Shift+Cmd+Z), typing on in one field one step.
- On a label the postcode and the city are on one line.
- A search can look in one field: `city: lund` (the start of its name will do).
- Cmd+C with no field in use copies the card as an address, to paste in Write.
- *Print Letters...*: a letter from Write printed to each card found, `{Name}` and the other fields put in.

### Calc, a spreadsheet

- **Calc** (*Apps → Office → Calc*) is the second of NovaOS's office: columns A to Z and 250 rows of numbers, texts and formulas (`+ - * / ^`, comparisons, `SUM`, `AVERAGE`, `MIN`, `MAX`, `COUNT`, `IF`, `ABS`, `INT`, `ROUND`, `SQRT`), worked out again at each change, with `#DIV/0`, `#REF`, `#CIRC` and the rest told in red. Copied cells are pasted with their formulas' cells moved (`$B$3` kept), Fill Down, Fill Right and AutoSum, a range's count, sum and average at the foot. It saves an `.n68c` or a CSV, reads CSVs with commas, semicolons (and decimal commas) or tabs, and prints the cells used.
- The chart printed (its **Print**, or Cmd+P): 7.5 × 5 inches, a dot a pixel, its colours as greys.
- Undo and redo (Cmd+Z, Shift+Cmd+Z); rows and columns put in and taken away (Cmd+=, Cmd+-, or the menu), the formulas' cells moved with them, a range shrinking, a cell taken away #REF; rows sorted by a column (Sort Ascending, Sort Descending), numbers first, texts as Swedish sorts them; number formats (Cmd+1): 0.00, 1 234, 1 234.00, 12.5 %, 1 234.00 kr and a date; bold (Cmd+B, printed bold too), seven colours for the letters (Cmd+K) and six for the ground (Shift+Cmd+K); rows frozen at the top (Freeze Rows Above), kept in the file and printed atop each page; *Chart* (Cmd+G): the cells chosen as bars, lines or a pie, their names over them and at their left; texts in formulas: in quotes, joined with `&`, compared and chosen by `IF`; LEN, LEFT, RIGHT, MID, UPPER, LOWER, TRIM, FIND, VALUE and TEXT; the functions ROUNDUP, ROUNDDOWN, MOD, PI, RAND, RANDBETWEEN, TODAY, DATE, YEAR, MONTH, DAY and WEEKDAY.

### More than one menu for an app

- An app can have up to four menus in the menu bar: `MENU_MORE` after a menu's last item says another follows. Where the bar has no room for them all, NovaOS shows the first with the others as submenus at its foot. Folio is the first to have them.

### An Office in the Apps menu

- NovaOS's Apps menu has an *Office* group (`APPK_OFFICE`, after Games) with Write, Calc, Cards and Folio, which were under Tools.

### Calamus fonts in Fonts

- Fonts opens a Calamus font of the Atari ST's (a `.cfn`: its letters are outlines of lines and Bézier curves) as a bitmap font, 16 rows high at first; *Calamus Font Taller* and *Shorter* (Cmd+Up, Cmd+Down) make it again a row higher or lower, 6 to 32. Mended by hand and saved, it is an `.n68f` as any other, for Basic's `FONT LOAD` and the ROM.
- The letters stand on one row and the small and the capital letters' tops are each a row's edge; a stroke thinner than a pixel and an ä's dots are never lost; a letter wider than a font's 16 pixels is narrowed to them, and the status line says how many were.
- `HOST_FONTREAD` (62) gives a program the same: a `.cfn` in, an `.n68f` of the rows asked for out (`ERR_NOT_FONT` if it is none).

### Curves, tables made by eye

- **Curves** (*Apps → Development → Curves*) makes tables of numbers for a program: a sine, a triangle, a saw or a square of 16 to 4096 entries, so many waves across them, so high, round 0 or from 0 up, begun anywhere in the wave; bytes, words or longs.
- Two curves, **X** and **Y**, each on its own, drawn in one diagram in two colours on one scale.
- **Test** (Space) moves a ball as the two take it, a step a frame, with its whole way as dots behind it and the frames until both begin again; the controls go on working while it moves.
- **Copy** (Cmd+C) puts the curve chosen on the clipboard as assembler (`curve_x:` and `dc.w` lines) or Basic (`DATA`), **Copy Both** (Shift+Cmd+C) X and then Y.

### The Calculator, for who writes programs

- The Calculator's menu has **Programmer** (Cmd+2) beside **Basic** (Cmd+1): whole numbers of 8, 16 or 32 bits, read in hex, decimal and binary at once (decimal with its sign too, when the top bit is set), and typed in the one of the three lines that is pressed. AND, OR, XOR, NOT, shifts (x << y, x >> y), ROL and ROR a bit at a time in the size chosen, MOD, +/− and + − × ÷ on whole numbers; the keys of digits the base has not are dim. Typed: the digits (a–f in hex) and `+ - * / % & | ^ ~ < > =`.
- Cmd+C copies the number as an assembler reads it (`$DEAD`, `%1010`, `255`), and Cmd+V takes one with `$`, `0x` or `%` before it, or in the base chosen. The number goes with it from one side to the other.
- It is no higher than the basic one, so it fits the smallest screen, and opens again as it was left: which side, the base and the size (`/system/calculator.cfg`).

### Write, a word processor

- **Write** (*Apps → Office → Write*) is the first of NovaOS's office: a page 65 letters wide as on 1st Word, paragraphs at the left, in the middle or at the right, letters bold, italic or underlined, a page's end dashed. It saves an `.n68w` (or plain text), opens both, and prints on the dot matrix printer as the screen shows the page, a number under each.
- Undo and redo (Cmd+Z, Shift+Cmd+Z), typing on from one place one step; find and replace (Cmd+F, Cmd+G), letters' case aside, a bar with Next, Replace and All; the words counted in the status line.
- Page Setup: a header and a footer on each printed page (`#` its number), and its lines printed single, 1.5 or double apart, kept in the `.n68w`; a short last page has its footer at its foot too.
- Page Setup's *Width*: a line of 50, 60, 65 or 75 letters, on the screen and printed in the middle of the sheet.

### A look's own letters

- A NovaOS theme may name a font, `font blocky`: all the text of NovaOS and its apps is drawn with it (an `.n68f` from `system/fonts`, at most 10 rows high, drawn with the Fonts app). The new theme *Phosphor* is green on black with the ROM's 8 × 8 font made proportional.
- ROM 0.20: GuiFont (66) gives the controls, GfxText and GfxTextW a font of one's own; the text fields' cursors and presses go by its widths.

### A packer

- `dotnet run tools/pack.cs program.n68` packs a program, as Atomik and Pack-Ice did: a 68k unpacker of some 240 bytes in front of it squeezed, which unpacks it where it was loaded and starts it as the ROM would have. Neon Drive goes from 343 KB to 33 KB, Grand Slide from 4.9 MB to 0.95 MB.
- In the editor *Build → Pack the Program*; in NovaOS *Pack* in a program's menu at the pointer (HOST_PACK).
- A tighter way, of bits, in the manner of ZX0 (Elias gamma codes, the last distance again nearly free, the fewest bits sought): Neon Drive 23.7 KB, Dark Corners 34 KB against 39 KB. Both ways are tried and the smaller kept; `--fast` and `--tight` choose.

### The link cable

- OPEN of `link://name` (in Basic `OPEN NET n, "link://name"`) joins two machines on one computer, as a null-modem cable joined two STs: the two that open the same name read what the other writes. They meet at a switchboard on 127.0.0.1 that the first Nova 68 to need it starts.
- `HD/examples/basic/trails.bas`: a game for two on two machines, each steering a trail; the machines send each other their keys, three frames ahead, and both work out the same game.

### The profiler's raster

- The profiler's new *Raster* tab shows the last frame from top to bottom, a 360th of its cycles a line, coloured by the routine the CPU was in, as raster bars once did; beside it the routines in the order they ran, with the lines they took.
- The system ROM's routines are named in the raster (*ROM: g_fill*), and the routines' System ROM row says which of them it was in most: the editor assembles the ROM's source beside it with the built-in assembler, which gives the ROM's very bytes.

### Aseprite pictures
- `SPRITE LOAD`, `IMAGE LOAD` and `TILE LOAD` read Aseprite pictures (`.aseprite`, `.ase`): RGBA, grayscale and indexed, each frame its visible layers put together (groups, opacity, linked cels). The sprite editor opens them as a new picture, the map editor as a tileset.
- A sprite sheet's JSON (Aseprite's Export Sprite Sheet, as a hash or an array, and TexturePacker's) is read as its frames, trimmed ones put back, and its tags: `SPRITE LOAD 1, "hero.json"`, and in the sprite editor.
- The project panel's preview shows an Aseprite picture's or a sprite sheet's frames, and plays its tags.
- `SPRITE ANIM no, "tag"` plays an Aseprite tag on a sprite, each frame as long as it was drawn to be, forward, reverse or ping-pong, its repeats too; `SPRITE#ANIM(no)` says whether it still plays. The example `walk.bas` walks and jumps Bean (`pictures/bean.aseprite`).

### Maps from Tiled
- `MAP LOAD "level.tmx" [, "layer"]` reads a layer of a map made in Tiled (`.tmx`, `.tmj`), and `TILE LOAD "level.tmx" [, "layer"]` the tileset it uses, cut as Tiled cuts it (margin, spacing, a colour to see through). CSV, Base64 with zlib or gzip, XML cells and infinite maps; tilesets in the map or in `.tsx` and `.tsj` files.
- `MAP OBJECTS "level.tmx", "coin", X(), Y() [, count]` puts the places of a Tiled map's objects with that name or type (or in a layer of that name) in arrays.
- `HD/examples/basic/meadow.bas`: Bean walks and jumps over a meadow made in Tiled, two layers with him between them, picking up the coins its objects place.
- Tiles flipped in Tiled are turned over on the screen too (the video chip's MAP_FLIPX, MAP_FLIPY, each tile's parts put the other way round).
- The map editor opens Tiled maps as new maps (a layer of them, with their tiles); the project panel shows their layers, tilesets and objects.
- A picture, tileset or map that cannot be read is an error in Basic, where the compiler stopped before.

### Export for the Web
- *File → Export for the Web…* in the editor (and `tools/export_web.cs`) puts a program on a web page of its own, as a zip for itch.io: only the machine, a click starts it, its folder's files as the drive, what it saves kept in the browser (apart from other games on the same site).
- The game's own picture on its page until it is clicked (`wick-cover.png` or `cover.png` beside it, or `--cover`), and *Play … again* when it ends, not the ROM's list of its files.

### Input recordings
- Shift+F5 in the machine's window records the input (keys, text, the mouse, the controllers) from the machine's state then; Shift+F9 plays it again exactly as it went, picture for picture. Kept as *program*`.n68tape` beside the saved state; `tools/record.cs --tape` makes a film of it.

### Wick

- A frozen fourth floor, before the tower, in a cold light of its own: four rooms (the Frozen Hall, the Ice Cellar, the Frost Gallery and the Crypt) and nine braziers. On the ice Wick slides, and stops but slowly; only what stands on it gives him a hold. A crate pushed on the ice goes on by itself till something stops it, and a gust from a window drives him before it, unless he holds against it or stands in the lee of something.
- A floor can have its own light at night (`FL_LIGHT` in `floor_list`).

### Dark Corners

- A radio, near the cell you wake in: it hisses, and now and then a voice from outside comes through, its words under the picture. The listener hears it too; R (or the left shoulder button) turns it off.
- A creature that has lost your way, at a shut door with you near behind it, stays there and scratches at it, heard from its side.
- The fastest way out is kept (`darkcorners.hi`, not when the operator has made you invincible), and shown on the title and at the end.

### And else

- NovaOS: *New → File* makes an empty file in the folder in front, `untitled.txt`, with its whole name ready to be typed over: a file of any name and any extension (also in the menu of a folder's empty part).
- NovaOS: the green button makes an app's window that can be sized as large as the screen, and back (Write, Calc, the Terminal, the editor and the others: the button was drawn, and a press on it did nothing; only folders' worked).
- NovaOS: the menu of a folder's empty part has room on the smallest screen (640 × 360: its last items, Find in Folder and Paste, were under the screen's edge): what New makes from a template is in a menu beside it, *New from Template*, after New Folder and New File.
- NovaOS: a menu opened with the right button stays open when the button is let go where it went down, also where the menu had no room under or over the pointer and opened on top of it (the item that came under the pointer was chosen at once: on a small screen, a right click in a folder changed its view).
- NovaOS: an app's window that can be sized has its corner to size it by again (Write, Calc, the Terminal and the others had none since the system began to draw with the ROM's calls: only folders' windows showed theirs).
- Write shows what is typed again: its page stayed blank, the text only in the file saved.
- NovaOS: a menu's corners are rounded on its frame, not inside it, and an app's window has its whole name in its title ("About NovaOS" was cut short for arrows only a folder's window has).
- `tools/shots.cs` drives NovaOS from a script and saves pictures of its screen, in any look, with a controller connected if asked: for looking over how the system and its apps look.
- NovaOS's menus: an item with nothing to work on now is dim and is not chosen (Rename with no file chosen, Back with nowhere to go back to, Paste with nothing copied, Open with an app in front; they beeped or did nothing), and View ticks the order the folder is in, as it does the view.
- A folder's list has its columns as wide as the look's letters make a date and a size: Phosphor's wider letters had the date cut off at the window's edge.
- The file sheet (Open, Save As) fades what the app drew beside it and under it: a strip of a toolbar beside it looked like part of it.
- Base: a new table's and a new field's name is all chosen, so what is typed is its name (it went after it: "TablePeople"). Show: a letter typed with nothing typed in begins the slide's title (typing did nothing till Return or a click). Cards: the card's fields are white with black text in every look (dark looks drew them dark on the white card).
- Looked over, and put right: the Controllers' text over its count, the Designer's new form over its properties (cut to its area, the window wider), Sound Effects' two lines of Basic under its status line and "Sawtooth" too wide for its button, the Mixer's M and S (white on them out, black on them lit), the Mixer's and the Controllers' bars in the window's colour as every app's, check boxes level with the buttons beside them (Printer, Calendar), the Map Editor's zoom, the Control Panel's headings nearer their own controls and its "640 x 480 (4:3)", Archives' empty bar while nothing is open, and To Do's long rows, which end with two dots after a whole letter.
- A test for every app that it draws in its window, and for eight that what is typed is seen.
- Phosphor's wider letters have their room in the apps. The ROM's controls draw a label too wide for its button, its segment or the place between a stepper's ends in the ROM's own narrower letters (a row of segments all in them, not one alone), so no label runs into what is beside it, in your own forms either. Sound Effects measures the look's letters: its sliders' names and values have the room they take, and its kinds' buttons each their name's share of the row. The Designer's tools are wider, the Printer's Landscape is in its window, the Activity Monitor's three memories fit beside its buttons, the Mixer's strips have their numbers in letters each as wide, the Controllers' advice and Base's are two lines, the Map Editor says "No tileset" in its column, and a page in Help and the Browser is laid out again when the letters change (it was broken for the ROM's letters when NovaOS opened it before it had the look's font).
- … (an ellipsis) is three dots in NovaOS's letters: it was drawn as one. In a look's font that has none it is three of its full stops.
- A menu's ticks stand clear of the names they tick, two pixels further.
- The file sheet fades what is behind it more (three pixels of four): a light scroll bar behind it was a bright chessboard in a dark look.
- `tools/shots.cs`: `keep` and `shot name changed` cut a picture to what has changed since (an app's window opened since).
- `SPRITE HANDLE` counts with `SPRITE ZOOM`: the chip zooms a sprite about its middle, and the handle stayed where it was unzoomed, so a figure zoomed by its feet stood in the ground (Bean in `walk.bas` sank 20 pixels into it). The handle is now zoomed and turned over with the picture.
- Little Hours: fireworks at the turn of the year, in Nova 68's village and the Mac's.
- Little Hours in Nova 68: the wedding day is heard too, on the sound chip: the six bells pealed in rounds after noon's strokes and at a quarter to three, and the fiddle's waltz under the tree from three to five.
- Little Hours on the Mac: the wedding day is heard (10 July 2027): the church's six bells peal at noon, two hours early, and as the two come out at a quarter to three, and from three to five a fiddle under the tree plays the one waltz it knows.
- Little Hours: days of their own. A season's file may have `[somebody on 06-20]` (every year), `[somebody on 2027-07-10]` (that day only) or `[somebody on midsummer]` (the Friday between the 19th and the 25th of June): what they do on that day, instead of their own lines. On Midsummer Eve the village dresses the maypole and dances round it; on the 13th of December Lucia and the star boy sing their way through the dark, from the bakery to Hedda's; and on Saturday the 10th of July 2027 the clockmaker and the teacher are married, in Nova 68's village and the Mac's.
- Little Hours: lights carried in the dark. A line may say what somebody carries after how they are there (`06.15 bakery stands candles : …`): a crown of candles, a star on a stick or a lantern, with a soft shine round it while it is dark. Lucia and the star boy carry theirs on the 13th of December, in Nova 68's village and the Mac's.

## 0.15.0 (preview)

A silver box, and a village. The tracker has a TB-303 and a drum machine: lines that slide and accent, by chance or drawn by hand, and grooves whose volumes and shifts are played with until they are right, all heard with the song before anything is written in it, in the editor's tracker and in NovaOS's own. A song for two of them and two demos to it. Little Hours, a small village that lives by the clock and by the year, in the machine and on a Mac's screen saver and desktop. And a third level in Updraft.

### A TB-303 and a drum machine in the tracker

- *Create → 303 Line…* (or **303** in the toolbar): a bass line as Roland's TB-303 plays one. **RANDOM** makes one, or only its notes, rests, slides or accents, and it is drawn and changed by hand; thirteen ready-made lines to begin with, and your own kept under names.
- *Create → Drum Groove…* (or **DRUMS**): thirty drum patterns for an 808, a 909 and two other kits, to change step by step. Volumes by chance between two you choose, for the drums you choose; the whole groove or one drum shifted by sixteenths; swing, a fill, and a little life in the bars after the first.
- Both are heard with the song as they are changed, and are in the pattern only when **WRITE IT** puts them there. They never write over other instruments' notes, a ready-made one is never changed, and each window has its own undo.
- The same in NovaOS's own tracker, on the web too: *Song → 303 Line…* and *Drum Groove…*, in windows of their own.
- The sound chip has what a TB-303 has: a low-pass that is a ladder of four poles (`FILTER` bit 7), a glide to a new pitch (`AUD_GLIDE`) and an accent for the next note struck (`AUD_ACCENT`). Any instrument can have them: the effect X00 accents a note, Z00 holds it and slides into the next, and an instrument's gate lets go of a note by itself (ROM 0.19). Songs without them sound as before, sample for sample.
- *Silver Box* (`HD/examples/asm/music/silver_box.amostrk`), a song for two 303s.

### Two demos to it

- *Silver Box* ([in the browser](https://mrskutt.github.io/Nova68/?run=examples/asm/silverbox/silverbox.n68)): a desk at night, where a silver box plays by itself and the light in the room is its filter. A small round lamp wakes as the cut off opens, sings with it, and falls asleep again.
- *Acid Box* ([in the browser](https://mrskutt.github.io/Nova68/?run=examples/asm/acidbox/acidbox.n68)): an old-school one, with a distorted logo and scroller, raster bars, shapes of balls, a twisting pillar, and sixteen balls that leap at the steps of the bass line.
- Both are in *Apps → Demos*, and have a secret menu (← → ← → ↑ ↑ ↓).

### Little Hours

- `HD/examples/asm/littlehours` ([in the browser](https://mrskutt.github.io/Nova68/?run=examples/asm/littlehours/littlehours.n68)): a small village that lives by the computer's clock and by its date. There is nothing to win; one looks in now and then. The sun goes up and down over it when it does so at 59 degrees north, the moon is tonight's, weather comes and goes, and those who live there go about their days and their years.
- The same village drawn by a Mac's graphics card (`mac/littlehours`, built from the source with `install.sh`): an app, a screen saver, and the desktop behind your icons, where the mouse resting on somebody tells who it is.

### Updraft

- A third level, the circuits: square corridors in a circuit board, with lights running along its traces, enemies of its own, and a processor for a boss.

### And else

- NovaOS's tracker: its *Song* menu was longer than the screen, so that the last of it could not be reached; it has submenus now. Where one was in the song, and the octave, are kept if Nova 68 is closed without leaving NovaOS.
- The file sheet in NovaOS's apps showed no files the first time it was opened with a file open already, and its list's left edge was not drawn.
- An app in NovaOS can bring its first window to the front (`ROM_APPWINDOW` with D1 = 0).
- The window keeps a frame or two more of sound ahead when a program keeps the computer busy, so that it does not crackle.

## 0.14.0 (preview)

A candle in the dark. Wick, an isometric game in assembler in the spirit of the mid-eighties' castle mazes, in which you are the light: a small stub of a candle walks a keep gone dark and lights its braziers, and everything on the screen is lit as it is drawn, with shadows of all that stands in the way. Three floors, a hall, a flooded kitchen and a library under an attic full of bats, each with a danger of its own, and then the top of the tower.

### Wick, the last light in the keep

- `HD/examples/asm/wick` (and *Apps → Demos* in NovaOS, or [in the browser](https://mrskutt.github.io/Nova68/?run=examples/asm/wick/wick.n68)): the arrows walk along the room's sides, Space (or A on a controller) jumps, a crate is pushed by walking into it, and a brazier is lit by going near it. When all of a floor's braziers burn the keep is awake: its rooms turn warm, the waltz goes over into major, and a gate sinks before the stairs to the next floor.
- Your flame is your life, and how far you see; there is no meter. By itself it grows back most of the way, and to its full by a brazier that burns. When it goes out you wake by the last one.
- The first floor: water that drips (a crate over the pool takes it), draughts with snow in them (nothing in the lee of a crate or a pillar feels them), and shades that creep up when you look another way, back off when you turn, and melt in a brazier's light.
- The second floor stands under water: rafts to ride, stones to leap between, and a cistern whose tide lifts what floats. Falling in costs much of the flame, but Wick leaps out again.
- The third floor: bookcases to climb, loose planks under the roof, and bats that fan the flame with their wings. They want the strongest light there is, so a brazier has them all, and a leap at the bell's rope sends them home.
- How it is lit: each pixel of a room's pieces has its colour, its depth, which way it faces and which small cube of the room it is in. The light of your flame is looked up by where a pixel is and how it faces, 11 cycles a pixel, and a ray from the flame to each cube, past what is in the way, makes the shadows. Water is another tile layer in which each pixel is a number for its height, so that a tide is 34 colours a frame. 60 frames a second, at about 70 % of the processor.
- The floors are a list in the source: a new one is its rooms, how many braziers they have, where you start and which room has the gate.
- An operator's menu, as the other games' (← → ← → ↑ ↑ ↓ on the title), kept in `wick.cfg`: four difficulties, or each danger by itself, how dark the night is, never going out, the floor a game starts on, the music, a sound test.
- `make_graphics.cs` models all of it as solids and sees them by rays from the game's camera, and paints the land round the tower; `make_song.py` writes the waltz, in minor and in major.

## 0.13.0 (preview)

A shoot 'em up, a Christmas card, and nothing lost. Updraft, a shooter in assembler in which the tunnel bends and right becomes up: two levels, a mountain and the deep ice, each with a boss and a song of its own. Christmas, a red cottage in the snow, whose snow writes your greetings, and a tool that films it. A look through the editor, the machine and NovaOS for what could lose work, and what was found put right: a file is never emptied before the new one is there, so a full disk leaves the old one as it was, the editor sees what other programs change and keeps copies of what is not saved, and a damaged song or archive no longer ends the machine. NovaOS's To Do can hide what is done, and has a new neighbour that tries your game controllers. And the machine rests when nothing moves on its screen: NovaOS with the picture tube on takes a twentieth of the processor time it did.

### Updraft, a shoot 'em up where right becomes up

- `HD/examples/asm/updraft` (and *Apps → Demos* in NovaOS): you fly right through a mountain until the tunnel bends, and then you fly and shoot straight up a shaft, to a boss in the cave at its top. The second level, the deep ice, goes left, down, aslant, right, round in a circle and down across the tunnel you came through, to a boss that comes up out of the floor. Drones, hunters (from behind too) and cannons, four songs, a title behind which the camera flies the level, score, ships and a record.
- Powers: the last drone of some lines is gold, and shot down it leaves a capsule to fly into: wide shots (three at a time), rapid fire, or a shield that takes one blow, the rock's too. One you have already becomes one you have not, and a lost ship takes them with it.
- The camera flies along a path worked out beforehand: for each frame where the screen's middle is and which way is forwards. The ship, its shots and the enemies are kept by where they are along the path and across it, so they turn when it does. The code knows no right or up: a level is a record in a table, and its path a list of pieces in `make_assets.py`. The arrows are always the screen's.
- A secret operator's menu, as Grand Slide's and Dark Corners' (← → ← → ↑ ↑ ↓ on the title), kept in `updraft.cfg`: the ships, your speed and fire rate, the powers on or off, the enemies' speed, hits and shots, the bosses, invincible, where a game starts (the bend, the shaft, the bosses, the ice, its circle), a sound test.

### Christmas, and a film of it

- "Christmas" (`HD/examples/asm/christmas`, and *Apps → Demos* in NovaOS): greetings to your friends, written by the snow over a red cottage in 24-bit colour, from a text file (`greetings.txt`, or your own `my-greetings.txt` beside it, a line each, å, ä and ö too; a long line becomes two). Its lights go by the song's beats, the picture, the letters and the sprites are made by C# scripts with Skia and the medley of four old tunes by `make_song.py`.
- `tools/record.cs`: records a program as an MP4 with its sound, without a window and faster than it runs, fading out at the end: `dotnet run tools/record.cs HD/examples/asm/christmas/christmas.n68 90 "God Jul.mp4"`.

### Controllers

- NovaOS's app *Controllers* (*Apps → System*): tries the game controllers. The one chosen is drawn with its buttons lit as they are held, its sticks and triggers moving; what works is ticked off, each stick shows where it has been and the ways to its edge it has reached, and one that does not come back to the middle is told of.

### Nothing lost, and a machine that rests

- Saving never empties the old file first: the new contents are written beside it and take its name when they are all there, in the editor, the tracker, the sprite, map and font editors, the settings, and for every program in the machine that writes over a file (its `ROM_CLOSE` puts the new one in place). On a full disk the file was gone; now it is as it was.
- The editor sees that a file has been changed by another program (NovaOS's editor, git …): one with nothing unsaved is read again, the caret and the breakpoints where they were, else it asks which to keep.
- The editor keeps copies of the texts that are not saved and offers them at the next start, should it have ended without asking. An error in the editor itself is told, and written in `errors.log` beside its settings, instead of ending it.
- Old sources from the Atari and the Amiga keep their characters (a byte each) and their line ends when the editor saves them; å, ä, ö and © were lost.
- What is typed while a text is being saved still counts as not saved, and *Save As* takes the new name only when the file is there.
- A damaged song, picture or archive (`.xm`, `.ym`, `.zip`, `.tar`, `.gz` …) is told of as damaged: it ended the whole machine, or in the tracker the editor, and a YM song that said it was a gigabyte held the machine for a minute.
- Files whose names are longer than programs in the machine have room for (55 bytes) can be opened, moved and copied there: they are listed by a short name with their extension (`A_very_long_na~3f0c.sid`).
- A saved state opens only files on the drive.
- NovaOS's To Do keeps every line of its list as it is but the one changed, however long, with the spaces and empty lines: lines were cut at 240 bytes, and those after the 400th were gone, as soon as anything was ticked. The Calendar keeps long and many events too (57 bytes and 256 before). A list or a calendar too long to be read whole is shown and never written over, and one that could not be saved is said to be so.
- To Do's **Hide Done** leaves the tasks done out of sight, and the headings with nothing left under them, until **Show Done**; they stay in the file. **Clear Done**, which takes them away for good, asks first.
- NovaOS's editor, Paint, Fonts, form designer, terminal and Term look at what `ROM_CLOSE` answers: on a full disk they said "Saved".
- NovaOS: a file far down among folders with long names no longer writes past the room for its path, and opens in its app with its whole path; a folder too far down for a window (over 127 bytes) is not opened, with a beep, instead of another being shown. A picture on the desktop that is very long and narrow is tiled instead of dividing by nothing. The editor's cursor blinks as it should after nine hours too, and Find takes emoji.
- The machine rests when nothing happens on its screen: a picture that would be the last one again is not drawn, nor sent through the picture tube or to the graphics card. The video chip notes what each picture was made from (its registers and the memory it read) and compares it byte for byte, so nothing looks different. NovaOS at rest took 3.3 of a Mac's processor cores with the picture tube on in a 2560 × 1440 window; now it takes 0.17. The web version does the same.
- The blitter's copies make no garbage (up to 25 MB a second in Dark Corners).

## 0.12.0 (preview)

A horror game and a demo. Dark Corners, seen from above in assembler: a bunker in the dark under a mountain, thirty years after the sky burned, its walls rising round you in 3D, with creatures that move only where your torch is not, a blind one that listens, bottles to throw and places to hide, ten logs that tell what happened there, a map that draws itself and four ends. Echo Valley, a demo led by its music, 60 frames a second: a flight along a river, a cave with gates shaped by the sound, a city at night whose windows the notes light, and drops of metal melting together over the sea. A program can now ask what the song has just done, in assembler and in Basic (ROM 0.18), so a picture goes with its music with nothing timed by hand. Fixed: a frame lost every other bar in programs that play music, controllers the web version did not see (it has a panel now that shows them live), and backslashes in the assembler's strings.

### Dark Corners, a horror game seen from above

- `HD/examples/asm/darkcorners` (and *Apps → Demos* in NovaOS): a shell for a horror game in assembler, after the haunted houses seen from above of the 1980s and today's top-down horror. A bunker in the dark seen from straight above, its walls rising round you in 3D as the room turns round you: each wall's sides that face the screen's middle drawn from the farthest cell to the nearest, then the walls' tops, which nothing covers (a top is its foot moved out from the middle by 1/4, `ROOF_SHIFT`). All is dark but what your torch lights: 256 rays from you through the map to the first wall give the shadows (what is round a corner stays black, and whatever waits there), a grid of 4 × 4 pixel cells over the screen its light from each cell's distance and its direction against the torch's (three rows: the beam, its edge, the glow round you), and the darkness is one addition for four pixels, as the palette is 64 colours four times, each time darker (64 more is the same colour darker). The floor is drawn once into a buffer of the whole floor and copied by the blitter while the CPU casts the rays; you, the creatures and the things are sprites, turned by the video chip and as see-through as the light where they are, unseen behind a wall.
- The story: thirty years after the sky burned, in a bunker under a mountain where they dug for water and found a ship older than the mountain. You wake in a cell on level 2 and do not know who you are. Ten logs lie about, their lights blinking in the dark, and tell what happened there and who you are; one is read as you find it, all else waiting, and Tab (or Y on a controller) reads them again, Left and Right turning to the others. Their words are in the source (`log1` …), the digits `1` – `9` and `0` in the maps say where they lie.
- The tanks (`T`) and the consoles (`C`) shine of themselves: each lights the light grid round it, where no wall is between it and you, so a creature passing one is seen without the torch (`lamp_light`). Broken tanks (`t`) do not.
- A shot breaks a tank in its way, and what is behind it is safe: its light goes out, its liquid runs out over the floor, and all hear it who can. What slept in it lies beside it and wakes in two and a half seconds; until then one shot is enough. The other creatures within 24 cells come to drink from it for a while and mind nothing else.
- The ship they dug up lies in the mine on level 3 (`H` its hull, `i` its floor, `Q` its heart): its heart beats, a light that swells and a hum the louder the nearer you are. The tenth log is a splinter of it.
- The final: the splinter hums in your hand, and the listener hears it wherever you are. It comes after you, creep and hide as you will, a little slower than you run; at a shut door it knocks three times and opens it, and by the stairs it follows in the time it has to go to them. Shot down it gets up again, a bottle or a tank smashed takes it from you a while, and the torch shivers when it is near. The splinter can be given back to the ship's heart, and the game has four ends, by that and by the logs you have read. (The way to you through shut doors is a flood of its own, `chase_map`, made anew when you are in another cell.)
- A map in your hand (M, or B on a controller): a paper for each floor on which what you have seen draws itself, the walls, the doors, the stairs, the lockers and bunks to hide in, the tanks, the fuse box and the way out, and you a red arrow. All goes on while you look, and your torch is on the paper and not on what is there; a hurt drops it, a shot or a throw puts it away, and with no light it is hard to read. It is four sprites of 64 × 46 pixels in front of everything, four rows of cells drawn anew each frame.
- A fuse (`F`) lies on level 1, and there is a fuse box (`E`) on every floor: in one with E or A it lights that floor, all you see as bright as the torch's edge, and it can be taken out again for another. In the light the creatures stand still wherever they are on the floor. The power is failing: after five to thirteen seconds the lamps dip twice and go out for one to two, and then they move. The listener does not mind the light, and hears the power come on.
- The torch is aimed at once by whichever is moved, the mouse or a controller's stick: the mouse had it for four seconds after each time it was moved (and from the start), however the stick was pushed. A nudge of the mouse no longer takes it.
- The creatures move only in the dark: in your torch's beam they stand where they are (the glow round you does not hold them), and you can light only one way at a time. Near enough, they hunt you down the way round the walls (a map of the steps to you from every cell, made anew as you move), else they wander; one that touches you hurts you and backs off. Your heart beats faster the nearer one is, one seen near for the first time screams, and the bunker hums. The torch's battery runs down, its beam shorter and at the end flickering; batteries lie about; the director's card opens the hatch on level 3. F (or the right mouse button, or a controller's right shoulder) turns the torch off and on; it points the way you go, at the mouse when it moves, or the way the right stick is pushed.
- Doors (`D` in the map): walking into one opens it, creaking; Space (or a controller's A) facing a door opens it or shuts it, unless someone is in the doorway. The creatures cannot open them, so a door shut behind you holds them (their way round the walls made anew), and the light stops at a shut door as at a wall.
- A controller plays it twin-stick: the left stick walks any way, as fast as it is pushed (a little: creeping), the right stick aims the torch and it stays where it was let go; with the keys it turns the way you go.
- The light's edges are soft: the light is worked out at the corners of the 4 × 4 cells, and each cell's darkness blended across it from its four corners and dithered with a 4 × 4 Bayer pattern (a table of the 256 fours, made by the asset script), so the beam fades out in a stipple instead of steps, as are the walls' shadows.
- A gun: Space (or the left mouse button, or a controller's right trigger) shoots the way the torch points, the first creature on the line before the wall hit (two shots kill one, its blood left on the floor; one knocks it back). Each shot's flash lights the room round you a moment, even with the torch off, and its trace is drawn; bullets are few (6, at most 24, shown under the battery), and boxes of six (`A` in the map) lie about. Doors are now E (or A).
- Three floors, with stairs between them (`<` up and `>` down in the maps, one map a floor): the director's card is on level 1, the quarters, and the way out on level 3, the mine; level 2 is the laboratories. The dark closes as you step onto the stairs and opens on the next floor, at the same place. Each floor is as you left it: its doors, the things taken, the dead and their blood.
- The listener, on level 3: it is blind, so the light does not hold it, and it does not know where you are, but it goes to what it hears and waits there a while. A sound spreads through the rooms and round the walls: a step of yours 6 cells, a door 5 – 6, a shot 30, and a shut door stops it (half as far again with sharp ears in the operator's menu). Creep (the left stick pushed up to half way, or Shift) and it hears nothing. It takes twice as many shots as the others.
- Bottles to throw (Q, X or the left trigger, the middle mouse button), the way the torch points, over the furniture and to the mouse's cross while it aims: one smashes where it lands or at the wall, its glass stays on the floor, and the listener goes there and not to you. You start with two and carry five at the most; more lie about (`O` in the maps).
- Places to hide: lockers (`W`) and bunks (`S` and `s`, its head and foot), with E or A beside one, and out again the same way. Your torch is out while you are there and only your eyes are seen. The creatures come and look for you about there a while, do not find you and go; but one within 4 cells as you hide saw you, and drags you out.
- The title shows the controller's buttons when there is one.
- The creatures' steps are heard from the side they are on, louder and clearer the nearer: a creature's legs patter, the listener's feet are slow and heavy.
- The walls are drawn three times as fast, by fillers of their own for the two shapes a wall's side can have (a general one for any four corners before), so the game keeps 60 frames a second everywhere in the bunker, with time left for more; the darkness goes over four cells at a time where all is black, and words that stand still are drawn once and laid over the picture by the blitter.
- The Space that starts the game is no longer its first shot.
- A secret operator's menu, as Grand Slide's (← → ← → ↑ ↑ ↓ on the title), its settings kept in `darkcorners.cfg`: the creatures' speed (50 – 200 %), the shots that kill one (1 – 5), the bullets at the start and in a box, your lives (1 – 5), the battery (never running down, slow, normal, fast), the torch's reach (60 – 140 %), the darkness (dim, dark, pitch black: the palette's darkest copy made anew), whether the creatures stand still in the light, how near they sense you (6 – 30 cells), the listener's ears (normal, sharp, dull, deaf), the heartbeat and the bunker's hum, invincible, a sound test, and the factory settings.
- The bunker is ASCII maps in the source, one a floor (`#` concrete, `=` steel, `.` deck plates, `,` tiles, `~` linoleum, `:` rock, `*` blood, `D` a door, `P` you, `K` the card, `0` – `9` the logs, `T` a tank, `t` a broken one, `C` a console, `X` the way out, `B` a battery, `A` a box of bullets, `O` a bottle, `F` the fuse, `E` a fuse box, `W` a locker, `Ss` a bunk, `M` a creature, `L` the listener, `<` and `>` stairs up and down): change them and build. Its graphics and tables are made by `tools/assets/examples/asm/darkcorners/make_assets.py`.

### Echo Valley, a demo led by its music

- `HD/examples/asm/echovalley` (and *Apps → Demos* in NovaOS): four scenes in assembler, 2 minutes 37 seconds, 60 frames a second in 320 × 180. The song says what happens (`ROM_MUSICSYNC`), so nothing in the picture is timed by hand. Space or a mouse button goes on to the next part, by starting the song there.
- The valley: a flight along a river between mountains, 63 distances from the nearest to the farthest across a height map and a colour map of 256 × 1024 points, what is higher than all before it drawn. The kick sends waves out through the ground, the snare shakes the camera, the arpeggio lights the villages, and it goes from dusk to night by mixing two palettes, each 30 colours in 8 steps of haze.
- The cave: the ground rolled up, 160 directions by rings that lie still in the rock and glide nearer, laid out on the screen by a table. The gates take the shape of what is heard, from the sound chip's copy of it in RAM (`AUD_TAP`).
- The city: a ray for each of 160 columns through a grid of blocks, 8 facades in four sizes, mirrored in the wet street, with a moon and its light on the water. Each note lights one of 16 groups of windows by changing its colour only. A ray ends when no house farther off could be seen over what is drawn.
- The sea: the fields of six drops added up and made into heights, and the slope of each cell looked up in a picture of what metal that leans so mirrors; the sun behind them and all of it mirrored in the water, the end's texts as sprites.

### Pictures in time with the music (ROM 0.18)

- A program can ask what the song playing has just done (`ROM_MUSICSYNC`, 65): how many notes an instrument, or a pad of a drum kit, has been struck so far, and the last one's note and volume, so a kick can shake the picture with nothing written in the song for it; and the markers it has passed, the tracker's new effect `Sxx`, which is not heard. In Basic `TRACKHIT(n)` and `TRACKPAD(n)` (1 if struck since last asked) and `TRACKSYNC()` (a marker passed since, or −1). A kit's sounds have their pads in the `.n68s` ($2E of an instrument).

### A frame lost now and then with music

- Fixed: a program that waited for the next frame (`ROM_WAITVBL`, Basic's `WAIT VBL`) while a song played could lose a frame at the same place in every other bar, however little it had to do. A vblank that came between the ROM's look at the counter and its `STOP` was slept through until the next interrupt; now interrupts wait while it looks and `STOP` lets them in (ROM 0.18). And in the CPU, a `STOP` with an interrupt already waiting took it but counted the rest of the frame as gone.

### The web version's controllers

- A controller is the machine's first when it is the first one used, whatever number the browser gave it: with another device in the browser's first place, or a controller connected again, a game for one player saw nothing of it. The page says which controller it found (`pads.js`).
- A *Controllers* panel under the screen shows what the browser sees of them, live: their names, the buttons held and the sticks. If it shows none, the browser is what does not see the controller.

### The assembler: backslashes in strings

- In quotes `\n`, `\r`, `\t`, `\b`, `\f`, `\e`, `\"`, `\'` and `\\` are now what they are in rmac, in strings and in characters (`#'\n'`). They were taken as two characters each, without a word, so a program built by the two differed; and `\"` in a string was an error. A backslash before anything else is kept, with a warning, as rmac does. In a macro `\\` is one backslash. The editor's colours and its comment column know of `\"` too.

## 0.11.0 (preview)

Drums and a racing game. The tracker plays drum kits: an instrument of up to 16 sounds, synthesized or sampled, laid out as General MIDI's drums; four ready-made ones (808, 909, analog and chip), a kit from a folder of samples or from a Maschine kit (`.mxgrp`, its pads in their order), and choke groups, so that the closed hi-hat cuts the open one (ROM 0.17). A Maschine's pads play a kit's sounds or an instrument each, and the arpeggiator and chord mode play the keys held. Grand Slide, a racing game seen from above in assembler: eight tracks on tarmac, gravel and snow, jumps and a river to clear, oil and rain, a ghost of the record lap, a season with upgrades, two players on a split screen, and a secret operator's menu. The manual's PDF is now built by the workflows, and the repository's history was written anew without its old versions, so a clone is about 50 MB instead of 590: a clone made before must be made again.

### The tracker's arpeggiator, chord mode, drum pads and drum kits

- *MIDI → Arpeggiator*: the keys held played one at a time instead of together, up, down, up and down (the top and the bottom once each time round), as they were pressed or at random (never the same twice), over 1–4 octaves, a note every 1–4 rows (`Arpeggiator`). It runs in the engine, in the song's time: while the song plays on each row a step falls on, stopped by its tempo and speed (`TrackerEngine.ArpPress`, `ArpRelease`, `ArpStepped`); a key pressed or let go meanwhile goes in or out where it falls, the next note on from the last played. In edit mode while the song plays each note goes on its row in the cursor's channel, a note-off after the last when the keys are let go.
- *Every Tick, as 0xy*: the chip's own arpeggio, the keys held a tick each as the effect `0xy` plays them: the lowest the note, x and y the next two above it (an octave lower while more than 15 above; *Down* the higher first) (`Arpeggiator.Effect`). Heard at once on a voice of its own, its pitch stepped at the song's ticks; written as the note with its `0xy` in the first effect column (whose ticks play), the `0xy` again on each row while the keys are held (it lasts a row), a note-off after; with the song stopped as one cell at the cursor, the chord's keys making it as they are pressed.
- *MIDI → Chord Mode*: each key a chord on it, major, minor, seventh, major seventh, minor seventh, sus2, sus4, a power chord, diminished or augmented (`MidiChords`): heard and written as a chord played (in the channels to the right of the cursor's), or with the arpeggiator on, an arpeggio of it. Both kept in the settings.
- Drum kits: an instrument of up to 16 sounds, a note of it choosing one (C-2 the first … D#3 the 16th, as General MIDI's drums: the kick on C-2, the snare on D-2, the closed hat on F#2), each sound an instrument of its own (synthesized or a sample) at its own note (`TrackerInstrument.Kit`). The instrument page shows a kit as 4 × 4 pads, the first at the bottom left as a Maschine's: click one to hear it and make it with the page's knobs, its name, short name and note beside the pads, + and − sounds; the pattern shows a kit's notes by their sounds' short names (`BD`, `SD` …); the library's Replace puts an instrument in the chosen pad's place; *Instrument → New Drum Kit*. Four ready-made kits in the library's *Kits* (`tools/assets/instruments/make_kits.py`): 808 Style, 909 Style, Analog and Chip, 16 sounds each. A song is converted with its kits made plain (`Nova68.Music.Kits.Expand`: their sounds instruments of their own), so `.n68s` files and the ROM's player are as they were; AMOS Like Basic plays a kit's first sound. With *MIDI → Drum Pads* and pad 1 on a kit, the pads play its sounds, each written in a channel of its own.
- Samples in drum kits: WAV files dropped on a pad (one its sound; several each on the pad its name says, as General MIDI lays the drums out: a kick on 1, a snare on 3, a closed hat on 7, an open one on 11, the toms low to high, the rest on the pads left), **SAMPLES…** beside the pads, and *Instrument → New Kit from a Folder of Samples…* (a folder's WAV files and its folders', as a sample library such as Native Instruments' keeps its drums by kind, 16 at the most: `KitSamples`). A kit may mix samples and synthesized sounds. A song's samples from elsewhere (a full path outside its folder, a kit's or any instrument's) are copied into `Samples/`*instrument*`/` beside it as it is saved, so it takes them with it.
- *MIDI → Drum Pads*: a controller's pads (a Maschine's in MIDI mode) each playing an instrument of its own, as a drum machine's, instead of notes of the instrument chosen (`DrumPads`). *Learn the First Pad…* and pad 1 struck: its note and the 15 above it on that controller only are the pads, so a keyboard beside it still plays notes; *Pads Play Instruments* turns them on and off, *Pad 1 Plays the Instrument Chosen* starts the kit there. Each pad plays at the note the song has its instrument at most often (the kick as low as written, the hat as high). In edit mode each goes in its instrument's own channel (the first with its notes only, or the first empty), pads struck together on one row, no note-offs; kept in the settings.
- *Instrument → New Kit from a Maschine Kit…*: a Maschine kit (`.mxgrp`, in an expansion's `Groups/Kits`) made a kit, its 16 pads in their order (pad 1 first, as on the Maschine), each its sample from the expansion's `Samples` folder (or a library beside it), the hats in choke group 1, short names by kind (a second numbered: C2, O2, P2 …). A pad that is one of Maschine's own drum synths plays the 808 kit's sound of its kind; a plug-in's stays silent, named. NI's file is not documented: `MaschineKits` finds each pad by what comes before its name in the Boost archive (its objects' numbers, one after another, and six small numbers of its own), in both kinds of file the expansions have; tried on 1367 kits of 130 expansions, 1361 read whole, every sample found. A kit not read whole gives its samples in their order.
- Choke groups, as a drum machine's: an instrument (or a kit's sound) in a group, 1–8, cuts the notes of the group's instruments sounding in the other channels as its note starts, in 6 ms, so the closed hi-hat cuts the open one. The ROM's player does it (ROM 0.17: the group a word at $2C of the instrument in a `.n68s`, which ROMs before ignore), so it is heard as the song plays, in games, and as the pads are struck; notes played live while the song plays choke each other in the editor's engine as well. The ready kits' hats and a folder's hats made a kit are in group 1; *CHOKE GROUP* beside the kit's pads and a *CHOKE* knob beside *PAN* set it. A pad struck while the song plays takes a voice that is silent, or the one let go longest ago, so a drum's tail rings on under the next (it took the one just let go).
- Fixed: a drum kit's pads (and its notes from a keyboard) with the song stopped played the kit's first sound at the pads' notes, as the notes went to the ROM's player as they were; now each is its sound at its own note, as in the song. A kit's sampled sounds struck while the song plays are heard too (from the song's own sample), and a drum kit chosen takes the pads, whichever instrument pad 1 is set to play.

### Grand Slide, a racing game seen from above

- `HD/examples/asm/grandslide` (and *Apps → Demos* in NovaOS): four cars and three laps on one of three tracks several screens wide and high, the docks, a pine forest and a red desert, the screen scrolling with your car (ahead of it the way it goes). The ground is tile layer 1, the cars sprites turned by the video chip, a shadow under each and smoke where they slide; tile layer 0 over them has a bridge, the trees' crowns and their shadows. A car's speed is kept along and across the way it faces: the gas and the brake work along it, the tyres take the slide away a little each frame, less on grass and sand, so it slides out of a corner taken fast; it bounces off the walls and off the other cars (pushed apart and their speeds shared out, in the FPU). The computer's three drive round the track's way (a point every 16 pixels with the speed its corners allow), each a lane of its own, a little faster when behind you and slower ahead, and back out when stuck. Three red lights and green, laps, places, the time and the best lap, a minimap in the corner, the results, and on to the next track; the engines, the tyres, bumps and the lights heard. The arrows steer, Up or Z is the gas, Down or X the brake; a controller's left stick steers as far as it is pushed, and its triggers are the gas and the brake as far as they are pressed.
- Rain: as a track is chosen it is wet one time in four, and R on the title changes it. In the rain the asphalt and the gravel are darker (their colours ¾, the asphalt a little blue), the road and all beside it hold less (`surfaces` has a wet row for each ground: gravel turns to mud), the cars throw spray and the tyres do not squeal, the computer drives at 7/8 of its speed, rain falls over the screen (48 streaks, sprites over all, moving with the ground as the camera does) and is heard (a soft hiss on a voice of its own). On the snow it snows instead. On oil a car spun round now stops turning at a wall (it could turn into one and stick there).
- A season: as many races as there are tracks (eight now), the points won in each the standings (shown in the garage), its champion shown after the last with the table, then a new one. The season (the races run, the upgrades, the points to spend and the standings, the ghost on or off) is kept in `grandslide.sav` after each race and on leaving the garage, so the game goes on where it was left. The title says which race of the season is next; N starts a new season, G turns the ghost on or off, Delete (or Backspace) twice clears the track's records and so its ghost.
- Upgrades: every car wins points by its place (3, 2, 1) and spends them in a garage after the results: tyres (1/8 more grip a level), an engine (gas 6/64 and drag 4/64 more: quicker off the mark and a little faster) and a gearbox (drag 3/64 less: a higher top speed), four levels each, the next costing its level + 2. Up and Down choose, Space or Right buys, RACE ON goes on; with two players the second has a column of its own (W and S choose, D buys). The computer's cars spend theirs at once on what they have least of, so the one who wins gets ahead; the computer takes its corners faster on better tyres. They last the season. The font has `#` and `+` now.
- Oil and puddles on the road (mud on gravel), a few on each track but the snowy one, to one side of its middle or the other so they can be driven round (`coll` 8 and 9). On oil the wheels spin and the car slides on as it went, and one going fast spins round by itself (`CR_SPIN`, either way, slowing), to go where it then faces once off it; a puddle slows a car hard and throws up spray, a splash heard for a player's.
- Two tracks on other ground: Hayfields, a gravel rally through mown fields (no kerbs, ruts, round hay bales for walls, hay bales lying about), and Frostbite, a snowy pine forest round a frozen lake (packed snow with ruts, deep snow beside it, snowbanks, ice across the road here and there). Each track's road is tarmac, gravel or snow (`TK_GROUND`), and each has its own gas, drag and grip on the road, beside it, in a trap and on ice (`surfaces`): on gravel the cars slide twice as far as on tarmac and throw dust, on snow more still and slower off the line, on ice they hardly hold at all (`coll` 7). A loose road does not squeal. `make_assets.py` draws each ground's colours and gives the computer slower corners on the loose ones.
- Riverside: a meadow (flowers in the grass, trees) with a river winding across it, the way an M that crosses it four times, no bridges: a big ramp before the water each time and a lip after it, 56 pixels of water to fly (3/4 of the top speed). `make_assets.py` draws a track's `river` along its points (an open curve) over all it crosses, finds where the way goes into the water and out, and puts the ramps there; a track has room for four big jumps now (`TK_LEAPS`), and a car that falls in comes back before the nearest. A season is eight races.
- An operator's menu, as an arcade machine's settings: ← → ← → ↑ ↑ ↓ on the title (keys or a controller; the code changes nothing on the title before its last arrow, the track and the players back where they were). OPERATOR SETTINGS over the cars driving round behind: Up and Down choose a line, Left and Right change it, Space does what a line says, Esc (or EXIT) back, the settings kept in `grandslide.cfg`. The laps (1 – 9), your top speed and the rivals' (70 – 150 %, the drag made less or more), the rivals' skill (easy, normal, hard, maniac) and how much faster they drive behind you and slower ahead (off, low, normal, high), every car's grip (60 – 150 %), how long a jump flies (50 – 200 %), whether the cars bump each other or pass through, the weather (random, always dry, always wet), whether oil spins a car, the title tune on or off, the cars drawn 100, 125 or 150 % big, a sound test, and clearing the records, a new season and the factory settings. Records are kept only of the game as it came (your top speed, the grip, the jumps, oil and bumps as they were; a race's record of three laps), so a lap at 150 % is no record.
- A GIF of it in the README: four cars off the line at the docks, past a patch of oil and over the water (`tools/readme_gifs.cs grandslide`, raced by a bot in a folder of its own).
- A ghost: the record lap as it was driven, a place a frame, kept beside the records (`ghost01.gsg` …). It drives again beside you from the line on each lap, a see-through car (`SPR_ALPHA`), gone if you are slower than it; with two players each has its own from its own line, in its own half (one sprite: the line list moves it to the second's at the bar); beat the record and your lap is the ghost from the next lap on. Each player's lap is recorded as it goes, so a record set by the second player is kept too.
- Big jumps on four tracks: a big ramp before a gap across the way, water at the docks and in the forest, a chasm in the desert, the road on a causeway through it with water beside it. Off the ramp a car flies fwd / 16 frames (over the gap at 4/5 of the top speed, 160 pixels at the most). Too slow, or off the causeway or landing beside it (not going straight), and it falls in: it goes down smaller and turning, a splash or dust round it, and comes back standing on the way 22 points before the jump, blinking a while and passing through the others. `make_assets.py` finds where a car can be going fast and the way is straight from before the ramp to past the longest flight; Dockside's right side and Pine Ridge's bottom are straighter for it, Red Mesa's bridge and Canyon Run's tunnel moved off theirs, and the way's speeds are full through it, so the computer's cars make it too.
- Records: each track's fastest lap and race by a player, kept in `grandslide.rec` beside the game (on the web in the browser's drive, which keeps what is written) and shown on the title. One broken is told there and then (LAP RECORD!, TRACK RECORD! in place of the lap's or the finish's words), shown in yellow on the results, and saved there. The file has room for 16 tracks, so more can come without the old records lost; deleting it starts them again. The tests race on a drive of their own, so as not to write beside the game.
- Jumps on the first three tracks too: one at the docks, two in the forest and in the desert. `make_assets.py` finds the straightest stretches far from the start, the bridge and the tunnel, with room to land after them.
- A title tune: an arcade racer's in A minor at 140 (Am – F – C – G: a four-to-the-floor kick, a pulse bass in eighths, power chords, a chip arpeggio with `J`, a lead with vibrato and echo), written by `make_song.py` as a tracker song (`grandslide.amostrk`, to open in the tracker and change) and converted to `grandslide.n68s`. The ROM's player plays it on the title and the results, round and round (a track chosen does not start it again); in the race only the engines are heard.
- Five tracks: Crossways, a figure eight at the docks that crosses itself on a bridge, and Canyon Run, through a tunnel in the red desert, with jumps. The stretch over the crossing is raised: drawn on the tile layer over the cars, with ramps, railings and a shadow as far off as it is high, and a second map of what it is (`collup`: its road, the rest walls). A car is up there while its point of the way is on that stretch: it meets those walls instead, it is drawn over the deck (priority 3) and it only touches the cars up there too; the cars below drive under it. A jump's ramp (yellow and black, 4 in the map) taken fast throws the car into the air for as long as its speed says, bigger the higher it is, its shadow further off, flying on as it went and landing with a bump. A tunnel is a see-through roof with lamps: the cars in it dimly seen. The generator draws the ground from the way without the raised stretch and the deck from that stretch alone (`field`), and its scenery is the same each time it is run (a seed from the track's name, not Python's `hash`, which changes from run to run).
- Two players: Up and Down on the title choose them, and the race is on a 320 × 240 screen split in two, a half and a camera each, the second player's driven with a second controller or W, A, S and D. The line list splits it: at the bar between the halves it scrolls both tile layers to the second camera and moves every car, its shadow and its smoke to where that camera sees them, so a car is cut at the bar in either half (`build_split`). Each half has its player's lap, place, time and best lap and their messages; the second player's engine and tyres are heard on voices of their own, and the computer's cars keep up with the players' first.
- Its tracks are drawn by `tools/assets/examples/asm/grandslide/make_assets.py` from a curve through a few points: the road, kerbs in the corners, grass and sand traps, a wall and the land beyond, each pixel by its distance from the curve, cut into 16 × 16 tiles (ground that repeats does every 32 pixels, so its tiles are kept once), with what each 8 × 8 is for the cars and the way for the computer's.

### The repository

- The manual's PDF is no longer kept in the repository: its 235 versions made a clone of it about 590 MB. GitHub's workflows build it on macOS (whose fonts it is set in), for the web page ([manual.pdf](https://mrskutt.github.io/Nova68/manual.pdf), which the editor's Help → Manual opens when there is none beside it) and for each release, in its packages and beside them. The history was written anew without it (2026-12-21), so a clone made before must be made again; the releases are as they were.
- README: how Nova 68 was made, and every part from others named in `THIRD_PARTY.md`.

### The tracker

- Cmd+I and Cmd+Backspace (rows in and out) move a block chosen: a row later (a row in at its top, in its channels) or earlier (the row above it out), and what comes after it in its channels, the block chosen going with it; with Shift in every channel. Without a block, as before: at the cursor, in its channel (`TrackerPattern.ShiftRows`).

## 0.10.0 (preview)

Music and the workshop. The editor's tracker takes MIDI: a keyboard or pads play the instrument chosen, chords and all, and in edit mode write it, a chord in the channels beside the cursor's (round a bass or drums), a key let go a note-off; its knobs turn the instrument page's, heard at once on the notes that sound, and while the song plays the cutoff, resonance and pulse width turned are recorded as effects that glide from row to row, as smooth as they were turned. A metronome with a count-in, instruments chosen from the controller, and a note heard about 65 ms after its key. A font editor, in the editor and in NovaOS, and programs' own fonts; the sound effect workshop in NovaOS too; frames, animation and Paint's tools in the sprite editor and NovaOS's Paint, with a picture's own palette and colour cycling. The debugger stops wherever a condition comes to hold or a value changes, breakpoints stop only when you say, its memory finds bytes and follows pointers; the tests run as you save, the outline sits beside the code, Align Columns, and a program can be shared as a link or started from a whole game. ROM 0.16.

### MIDI in the tracker

- The editor's tracker takes MIDI: a keyboard or pads play the instrument chosen, several notes at once (chords), exactly as the song plays them; in edit mode the notes are written at the cursor (it moves on a step), a chord's keys in the channels to the right of it on the same row (`MidiWriting`: pressed within 120 ms of its first), and while the song plays at the row playing. *MIDI → Chord Channels* (1–8, or all): how many channels a chord takes, the cursor's the first; a channel of something else (notes of another instrument) is gone round, not written over or moved, and a chord lets go of the notes of the one before it that it has not (a note-off on its row); a chord is one step to undo. While the song plays a key let go is a note-off at the row playing, in its note's channel if nothing was written there since and no note is there (on the row after when let go on its own row; none when the song has gone round the pattern since; *MIDI → Letting Go Writes a Note-Off*, on at first), with the undo step of the notes before it. The key's velocity is the note's volume (the volume column), as heard and as written (*MIDI → Velocity Sets the Volume*).
- MIDI Learn: the right button on a knob or fader of the instrument page, *Link to a MIDI Control…*, then a knob or fader on the controller turned; from then on it turns the one on the page, heard at once (a light by its name; kept in the settings, `MidiLinks`, by port, channel and controller number). *MIDI → Controllers* lists the inputs, *Unlink All Knobs*.
- Several notes at once: the engine plays notes live (`TrackerEngine.LiveNote`, `LiveRelease`) in a song of their own that goes round, eight channels of a row a tick at the song's tempo (LFOs and echo in time with its rows as fast as in it), each note written into the song in memory in the row the player reads next, its tick brought to the start of the frame to come, and cleared once played, so that they sound as the ROM plays them, tables and samples too; while the song plays, on voices after its channels. `SongWriter.EncodeCell`.
- Heard sooner: on a Mac a note played is heard about 65 ms after the key, not about 160 (by what is queued: the frame to come, the queue, the sound card's buffers). The note is read at once, not a tick or two later; the tracker's sound keeps a frame and the sound card's 5 ms queued, not three or four frames, and on a Mac the sound card is asked for buffers of 5 ms (SDL's are 20 ms, three of them; `AudioOutput.DeviceFrames`), which programs in the machine window are heard sooner by too.

- Instruments chosen from the controller: a program change chooses the instrument of its number (program 1 the first), and *MIDI → Next Instrument Button…* and *Instrument Before Button…* link a button of it (the next one pressed: a controller, its press a value above 0) to the next instrument and the one before, round the list (kept with the knobs' links).

### Knob turns recorded

- In edit mode while the song plays (the pattern shown), the instrument page's cutoff, resonance and pulse width turned, by hand or from a controller, are written as effects at the row playing: `Gxx`, `Hxx`, `Ixx`, in the channels where the instrument sounds (over the same effect, else in an effect column that is empty; none where both have others), and heard there at once. The instrument stays as it was (its knobs show it again when the song stops): the effects last in a channel until its instrument changes, so a sweep holds over the notes after it. While a knob is being turned, what it recorded before on the rows the song comes to is written over, as a DAW's automation in touch mode; let alone, the song plays what is recorded. A turn is one step to undo. The cutoff and resonance are not recorded while the filter is off (an effect would turn one on). *MIDI → Record Knob Turns as Effects* (on at first) turns it off: the knobs then change the instrument, playing or not.
- Smooth sweeps: a `G`, `H` or `I` whose channel has the same effect on the next row glides there over its row's ticks (start + (next − start) · tick / speed), instead of stepping at the next row; a row between, or another effect, and it steps as before (no song had them on rows one after another). The rows between two turns of a knob get the values between (up to 16 rows, while it is being turned), so a sweep recorded is heard as smooth as it was turned.
- The ROM's player (0.16) applies an effect the host gives a channel at its next tick, as if read in a cell of its own (`m_fxnow`, `m_fxnew`; `TrackerEngine.EffectNow`): a knob recorded is heard at once, over what the pattern had there from before. And it plays the second effect column at its row too (it was left out): two knobs can be recorded on one row.

### The tracker's metronome

- *Song → Metronome* (or the toolbar's *Metronome*): a sound on every beat while the song plays, a beat four rows as the pattern marks them and the first of a bar of sixteen a sound of its own; *Metronome Sound*: Click, Wood, Beep, Hi-Hat or Cowbell. The ROM's player plays it in a channel after the song's (`Metronome`, `TrackerEngine.SetMetronome`), so it keeps the song's time exactly, its speed changes too; turned on or off while the song plays it comes in without the song starting again; it is never part of the song, its file or a WAV made of it. Notes played beside the song go on the voices after it.
- *Song → Count In a Bar When Recording*: in edit mode a bar of the metronome before the song or pattern plays (`TrackerEngine.CountingIn`); a key struck in it is heard, not written, but in its last row it goes at the start (a key struck a little early).
- Kept in the settings (`Metronome`, `MetronomeSound`, `CountIn`).

### Fixed in the tracker

- *Play song* (and *Play pattern*) was not followed, often: the window asked whether the song played before the tracker's sound had started it (at its next frame), and from then on did not look. A play asked for counts as playing (`TrackerEngine.IsPlaying`).
- Del on a note takes its volume with it (it was left, a volume change of the note before).

### A knob turned is heard on the notes that sound

- In the tracker, an instrument changed (a knob or fader of the instrument page, by hand or by MIDI) is heard at once on the notes that sound with it, held or playing in the song, not only from the next note on. The ROM's player (0.15) gives the voices their instruments' registers again at its next tick when the host has written them anew (`m_refresh`), as at a note, the table's wave, pulse width and osc 2 pitch kept where its steps set them; a note tried out and the notes beside the song get theirs from the engine.
- The instrument page's scope stays with the instrument chosen, whichever channel its notes go to: a voice that sounds it, the one shown kept while its note is held, else the one struck last, a MIDI key's or a note tried out before the song's (`TrackerEngine.VoiceWithInstrument`); nothing when none sounds it (it showed the cursor's channel, whatever played there).
- The knobs linked and the velocity's choice are kept when the editor closes: its window saved the settings it read as it started, the tracker's from before them (the tracker's recent songs too; `Settings.SaveKeepingTheTrackers`).
- MIDI in (`Nova68.Core.Midi`): `MidiInput.Shared`, its messages from every controller plugged in (`MidiMessage`, `MidiParser`: running status, real-time bytes and system exclusive left out). CoreMIDI on a Mac (a controller plugged in later found by itself; `CoreMidiInput.VirtualSource` sends as a keyboard, for tests), winmm on Windows, ALSA's raw MIDI devices on Linux.

### Fonts, NovaOS's font editor

- *Apps → Graphics → Fonts* (`HD/system/apps/fonts.s`), or a double-click on an `.n68f`: the editor's font editor in NovaOS, the same files. The letters in a grid, the one chosen large (a click draws or rubs out, dragged on; a proportional letter grows when drawn past its width), Narrower, Wider, Clear, Invert, Copy, Paste and Undo, a text drawn with it at the bottom by the ROM (ROM_FONTTEXT, the grid's letters too); New 8 × 8 and New Proportional from `system/fonts` (the ROM's console font and NovaOS's, as `.n68f`), Open, Save and Save As in the file sheet.

### Paint saves a sprite sheet as it was

- NovaOS's Paint: a PNG sheet opened as frames (`walk_W16_H16_B5.png`, cut row by row) is saved as a PNG in the same layout again, its frames side by side, as many across as it had (the cells after the last see-through), not under each other; frames added after them go on in its rows. Cut again into frames of another height, they go under each other as before.

### NovaOS's sound effect workshop: the curve, and Save as Instrument

- *Apps → Music → Sound Effects* draws the effect chosen under the bank's list as the editor's workshop draws it: its pitch the line, its volume the shape under it, C-4 dotted, how long it sounds. The host draws it in the app's colours (HOST_SFXCURVE, `SoundBanks.Curve`), so the two workshops show the same.
- *Save as Instrument* in its menu saves the effect chosen as an `.amosinst` the tracker loads, beside the bank, named as the effect (HOST_SFXINST, `SoundBanks.InstrumentFile`): an instrument made in a tracker and not changed as the file had it.

### Paint's grid: its step, and a brush's corner on it

- NovaOS's Paint: *Grid* is a submenu, **On** (G) and the step, every 2, 4, 8, 16, 32 or 64 pixels (ticked; a step chosen turns it on); the status line says it (`grid of 16`). A brush drawn with on the grid goes with its corner on one of its points, not its middle, so that tiles stamped with it line up, as in the editor's sprite editor; the pencil, lines, boxes, ovals, the spray, polygons and curves do so, the rest take the nearest point as before.

### A font editor, and programs' own fonts

- *Graphics → Font Editor*: a program's own bitmap font, drawn a letter at a time and saved as an `.n68f`: 8 × 8 as the ROM's console's, or proportional as NovaOS's, up to 16 × 32. It starts from the ROM's font or NovaOS's (the letters NovaOS's lacks for you to draw); the letters in a grid (a click or the letter typed chooses one), the one chosen large (drawn past its width it grows), narrower, wider, moved, mirrored, inverted, copied, pasted and undone, and a text of your own drawn with it. Its menus are in the Mac's menu bar. `BitmapFont` (Nova68.Core) reads and writes the format, and an 8 × 8 font of 2048 bytes.
- The ROM (0.14) draws with one: `ROM_FONTTEXT` (62) on the canvas, bold too, `ROM_FONTTEXTW` (63) measures, and `ROM_CONSOLEFONT` (64) gives PRINT and the console an 8 × 8 font of your own. `FNT_…` in `nova68.i`. A letter a font lacks is drawn as its `?`.
- Basic: `FONT LOAD n, "name.n68f"` (read as the program is compiled), `FONT n` for `TEXT` (and `PRINT` with an 8 × 8 font; `FONT 0` the ROM's), and `TEXT WIDTH(text$)`. The example `HD/examples/basic/fonts.bas`, with a large font and a bold 8 × 8 one.

### The tool windows' menus in the Mac's menu bar

- The sound effects' window has its menus there too (*File*: New Bank, Open, Save, Save As, Save as Instrument, Add to the Library, Close; *Edit*: Undo, Copy the Basic Lines; *Effect*: Play, Mutate, New, Duplicate, Delete), and the form designer's (*File*, *Edit*: Undo, Redo); the other tool windows (the sprites and palette, the profiler, the instrument library, the CRT settings, the preview, an array's) have *File → Close* (⌘W), so that the bar is not only the application's menu while they are in front.

- On a Mac, the tracker's, the sprite editor's and the map editor's menus are in the Mac's menu bar while their window is in front (it showed only the application's menu). The tracker's are its own, out of its window; the sprite editor and the map editor have menus now, of their buttons and keys: *File* (New, Open, Save, Save As, Export, Close with ⌘W), *Edit* (Undo, Redo, the spare page), *Tools* (the one chosen ticked), *Brush*, *Frames* and *View*. A key without Cmd stays the window's, written after the item's name (`Line  (L)`). `MacMenus`: each submenu made again as it opens, so what is ticked, what can be chosen and Open Recent are as they are then; tried through AppKit, each key acting once.

### The tests run as you save, and what they ran

- An example of them: `HD/examples/asm/testing` (File → Open Example), routines with 16 tests of every kind (registers, text in memory, flags, cycles, `; tests keep:`, `; tests from:`) and a branch left untested to show what fades; its head says what to change to see a test fail. A test checks that it passes and what it leaves untested.

- Saving a file (Cmd+S, Save All, Alt+S) runs the tests of the program it is part of, quietly in their own process: the status bar says `✓ 12 tests` in green or `✗ 2 of 12 failed` in red (a click shows the tests' messages), only the tests that failed are in the messages, and their lines are marked; a run started again stops the one before. The program is the one tested last, if the file is one of its; else, a file with tests, a tab's that includes it, or the file. *Build → Run the Tests on Save* turns it off.
- Coverage: the lines of the tested routines no test ran are faded in the editor (`CoverageMarks`), so that a branch no test goes down shows; data in them is not counted, nor are routines no test calls. The CPU's profiler counts the instructions the tests run (`RoutineRunner.Run(…, coverage)`, `RoutineCoverage`); Run Tests and the status bar say how much (`8 of 12 lines were run`). *Build → Show the Tests' Coverage* hides it.

### Align Columns

- NovaOS's editor has it too: **Alt+L** (and *Align Columns* in its menu) puts the lines chosen, or all of them, in the same columns by the same rules, one step to undo. The host does it for it (HOST_ALIGNASM); `AsmColumns` is in Nova68.Assembler now, its own split of a line (the same as the editor's tokens, checked over all of Nova 68's sources, 98 780 lines alike).

- *Edit → Align Columns* (Cmd+Alt+L): the assembler of the lines chosen, or of the file, in Devpac's columns: the label at the start, the instruction at 8, its operands at 16, the comment where most of the stretch's are (at the nearest eighth; 40 if none are). Equates (at 16) and data are blocks at the column nearly all of their labels need, one already in one column staying there; tabs if the file has them. Only the space between the parts changes (the programs assemble to the same bytes), one step to undo (`AsmColumns`). Run over Nova 68's own sources it changes 0.7 % of the lines, the ones out of line.

### The outline beside the code

- *View → Outline* (Cmd+7): beside the code, the file's headings and under them its labels, macros and constants (in Basic its PROCs, FUNCTIONs and labels). A heading is a comment with a rule round it (`; ── Drawing ──`) or a line between two rules (`; ════`). A click goes to one; it follows the caret, the routine it is in marked with its locals under it; its filter finds names, locals with their routine. Read again a moment after typing stops; shown or hidden, and its width, kept (`Navigation.Outline`, `Navigation.Headings`, `OutlinePanel`).

### Stop When: wherever a condition comes to hold, or a value changes

- *Debug → Stop When…* (Alt+F9): the machine stops wherever a condition comes to hold (`d0 = 1232`, `(score).l > 99`), right after the instruction that made it so; the line is marked and the messages name it (`d0 = 1232: made so by line 214 of game.s`). F5 goes on to the next time it becomes so. Tested in the program's code, or (ticked) in the ROM's routines and interrupts too; *Never* ends it. It is kept for the next run.
- A value that **changes**, in the conditions of Stop When and of breakpoints alike: `d3 changes`, `(score).l changes`, `lives changes and lives = 0` (`BreakCondition`'s `changes`: not what it was at the test before).
- The CPU's core tests it before each instruction (`nova68cpu.c`: `n68_set_condition`, the condition compiled by `BreakCondition.Compile` to a small stack code; `Cpu.SetCondition`, `Machine.LastCondition`), so the program runs at full speed still; the debugger's `stopWhen` command and its stop `condition`. A state loaded, or run back to by Step Back, is not taken for a change.

### The debugger's memory: found, and pointers followed

- **Cmd+click** (Ctrl+click) a register in the debugger to see the memory it points at; Cmd+click a byte in the memory to follow the long from it, as a pointer; **◀** back. The right button has a menu on each: *Show the Memory at A0*, *Show the Code at A0*, *Change A0…*; *Follow the Long at …*, *Show the Code at …*, *Change the Long at …*, *Find Where … Is Kept*. The address box takes registers and offsets too (`a0+16`, `buffer-4`).
- **Find** in the memory: text, bytes in hex (`$4E75`, `4E 75 00`) or a number of a size (`1000.l`, `-1.w`), from the address shown on; marked where found, said with its label (`line_buf+136`); again, the next, round to the start. The machine finds them in its RAM and ROM (`find`, `found`; `MachineDebugger.Find`), running or not.
- (The registers' and the memory's text takes clicks between its letters too; their right button opens their menu only, not the text's Copy over it.)

### Breakpoints that stop only when …

- The right button on a breakpoint's dot (Ctrl+click on a Mac) has a menu: *Stop Only When…* (a condition, and from which time it stops), *Stop Every Time*, *Remove the Breakpoint*; on a line without one, *Add a Breakpoint* and *Add a Breakpoint That Stops Only When…*. A condition compares registers (`d0`, `d1.w`, `a0`, `pc` …), memory (`(a0).b`, `4(a1).w`, `(buffer+12).l`, `(x).d`), numbers and the program's names (a label's address, a Basic variable's value), joined by `and` and `or` (`Nova68.Host.BreakCondition`, which the dialog checks as it is typed). The machine tests it where it stops (`MachineDebugger`: the breakpoint run past until it holds, and until its nth time), so the program runs at its speed until then; the editor sends it with its names written out (`DebugBreak`), and the messages say how many times it held. The dot of one is orange with a ?; the pointer on it says when it stops.

### The sound effect workshop in NovaOS

- *Apps → Music → Sound Effects* (`HD/system/apps/sfx.s`): the editor's sound effect workshop as a NovaOS app, opening and saving the same sound banks. The kinds (1–8), the waves, Mutate (M), Undo, a slider for each of an effect's 18 numbers (heard when let go), Play (Space), New, Copy, Delete, its name, and the Basic lines that play it; New Bank, Open, Save and Save As in the file sheet; a bank dropped on its window opens.
- The host's sound banks (`Nova68.Music.SoundBanks`, through `ITrackFiles`): HOST_SFXREAD (a bank as its effects' numbers, "N68X", `BNK_…`/`EFX_…` in `nova68.i`), HOST_SFXWRITE (an effect not changed written as the file had it: an instrument made in a tracker stays as it is), HOST_SFXSOUND (an effect as an .n68s, as TRACK SFX plays it) and HOST_SFXMAKE (a kind, or mutated, with the editor's own chance).
- `SoundEffect` is in `Nova68.Music` now, its instrument made as JSON (`ToInstrumentJson`, `Of(JsonNode)`), so that the editor's workshop and NovaOS's make the same instruments; the editor's `SoundEffects.ToInstrument` and `Of` wrap it.

### Frames and animation in Paint

- NovaOS's Paint draws pictures of frames, as Deluxe Paint IV's animations and the sprite editor's: an `.n68i` of frames (under each other) and a PNG whose name gives their size (`hero_W32_H48_B8.png`, cut row by row, as `SPRITE LOAD` reads it) open as frames, one shown and drawn on as if it were the whole picture (`pic` and `ph` are the frame, `sheet` all of them; `whole` and `parts` around what works on all: saving, exporting, printing, its colours renumbered, the spare page). **1** and **2** step through them, **4** plays them, ten a second; *Picture → Frames* has New Frame, Copy Frame, Delete Frame and the sheet cut into frames as tall as wide, of 8 to 64 rows, or one picture. Each step undone goes back to its own frame (`uframe`). The status line says which frame. An `.n68i` may hold up to 8192 rows of frames (a frame up to 512).

### Paint's Open shows every picture it opens

- NovaOS's Paint: *Open*'s file sheet showed only `.n68i` and PNG files, though Paint opens the Atari ST's and the Amiga's pictures (dropped on its window they opened). It shows DEGAS (`.pi1`–`.pi3`, `.pc1`–`.pc3`), NEOchrome (`.neo`), Spectrum 512 (`.spu`, `.spc`) and IFF (`.iff`, `.ilbm`, `.lbm`) too; Save As keeps to the kinds it writes.

### Its own palette and colour cycling in the sprite editor

- The sprite editor keeps a picture's own palette, as NovaOS's Paint does: its pixels colour numbers (`SpriteSheet.Palette`, 0 see-through), a colour changed with R, G and B or its `#RRGGBB` changed wherever it is, **+ Colour** a new one. An `.n68i` of a palette opens so, its numbers as they are (saved again byte for byte), and DEGAS, NEOchrome and Deluxe Paint pictures too (`SpriteSheet.Load(…, ownPalette: true)`; the map editor still takes colours); **Its own palette** gives any picture one, or takes it away (Cmd+Z brings it back).
- **Colour cycling**: Shift+click a colour (or **Range**, C) and the colours from the one chosen before cycle; Tab stops and starts them; each range on or off, its speed, the other way, four at most. They turn as Paint turns them (`Palettes.Cycled`), shown on the picture, magnified and in the animation.
- `.n68i`: the CRNG block Paint writes after the palette (its ranges) is read and written (`N68Image.Ranges`); `N68Image.FromIndexed` makes one of colour numbers and a palette (from the lowest colour used), `Indices` gives a frame's numbers. A brush keeps its numbers (`Brush.Palette`, `For`), the nearest colours on a picture of another kind. Export for Assembler writes a palette picture's numbers as they are.
- The sprite editor's colours come right after its tools (the palette was below the window's edge), its spare page by the frames.

### The sprite editor gets Paint's tools

- The editor's sprite editor has NovaOS's Paint's tools (and Deluxe Paint's before them): **Polygon** (W; its corners clicked, closed by the first again, the last twice or Return), **Curve** (V; a line dragged, then bent so its middle follows the pointer), **Spray** (S), **Brush** (B; a box drawn round a part of the picture, which the pencil, lines, shapes' edges, polygons, curves and the spray then draw with, shown at the pointer; X, Y, Z, H, Shift+H turn it and size it, Esc gives the pixel back) and **Text** (T; in the ROM's 8 × 8 font, as `PRINT` writes, or NovaOS's, as Paint writes, from `rom/uifont.bin`). **Grid** (G; a step to choose, a brush's corner on it), **Magnify** (M; four times larger beside it, the arrows move it, drawn in too), the **spare page** (J, Shift+J copies to it; both asked about when the window closes). Shift with R, E/O and W picks them filled, as in Paint; / draws mirrored. Esc and Cmd+Z leave a polygon, a curve or text undrawn. The tools' logic (`Shapes.Polygon`, `Curve`, `Spray`, `Snap`; `Brush`; `PixelFont`) is in `Graphics/PaintTools.cs`, tested.
- Tool keys with Cmd (Cmd+P …) no longer choose tools.

### The editor's tracker and sprite editor, as NovaOS's

- The editor's tracker opens ProTracker and FastTracker 2 modules (`.mod`, `.xm`), as NovaOS's does: its Open offered them, and failed ("not valid JSON"). A module becomes a new song, not saved yet (`ModuleImport`, from ModImport and XmImport, as the host's TrackFiles makes one for NovaOS): its patterns, order and instruments, its samples kept and played from memory (`TrackerEngine.Unsaved`, `SampleFinder.Kept`) until it is saved; then the song (`module.amostrk` beside the module to start with) and its samples as WAV files in `Samples/<module>/` beside it, never outside its folder; the module is never written. *Instrument → Take the instruments from…*, as NovaOS's *Take the Instruments From*: another song's or module's instruments in place of this one's (their samples kept until it is saved), its patterns kept, undone with Undo. A song or a module dropped on its window opens. Its Open no longer offers YM, SNDH and SID, which it never read.
- The editor's sprite editor opens the Atari ST's and the Amiga's pictures, as NovaOS's Paint does (`OldPictures`): DEGAS and DEGAS Elite, NEOchrome, Spectrum 512 and IFF. One opens as a new picture of its colours, saved beside it as a PNG or an `.n68i`, never over it; its colour cycling is not kept there (it says so). A picture dropped on its window opens; the project folder's preview shows them, with *Open in the Sprite Editor*.
- (`MessageRow.Theme()` is `Recolour()`: it hid Avalonia's own `Theme`.)

### Sound effects

- The sound effect workshop, *Music → Sound Effects* in the editor (Shift+Cmd+J, the speaker in the bar): a game's sounds made with a press on their kind, Coin, Laser, Explosion, Power-up, Hit, Jump, Blip or Random, a new one of that kind each press (its numbers chosen by chance within the kind's), Mutate to change one a little, Undo (Cmd+Z) for the one before, its name too. Sliders for its numbers: the wave; the pitch from C-4, its slide, the slide's curve, a jump after so many ms, all of it repeated every so long, vibrato; attack, length and release; a low-pass filter's cutoff, its sweep and resonance; volume, the pulse's width, echo. A picture of its pitch and volume over its time. Space plays it, as the ROM's player does, and each change is heard at once. The effects are a sound bank, a tracker file (`.amostrk`) whose instruments are the sounds, which Basic's `TRACK SFX LOAD` reads (the lines to copy are shown) and both trackers open; an effect saved as an instrument (`.amosinst`) or added to the instrument library under Effects.
- An effect is an instrument of the synth (`SoundEffect.ToInstrument`): the synth's envelope (sustain 0: it dies away), filter with its envelope, vibrato and echo, and a table of a step a tick (50 a second) for its pitch, as long as the sound (TRACK SFX plays a sound with a table until the table ends). The instrument keeps the workshop's numbers (`Effect`, left out of a file when there are none), so that a bank opens with them; one made otherwise opens as near as its envelope, filter and table come. Tested by sound: as the ROM plays them, a laser falls ten semitones in 200 ms (1047 to 588 Hz) and a coin jumps from C-5 to C-6; every kind over 25 chances makes an instrument the player takes; a bank keeps its numbers; Basic plays one with TRACK SFX.

### A program as a link

- *File → Share as a Link…* in the editor: a link that opens the program in front in Nova 68 in the browser, builds it there and runs it, `https://mrskutt.github.io/Nova68/#share=…`. The program (Basic or assembler, as it is in the editor, changes not yet saved too) and the files it reads beside it are in the link itself, deflated and base64url after the `#`, which no browser sends to a server: nothing goes anywhere but where the link is sent. `ShareLink` in Nova68.Core packs and unpacks it (`N68L`, a version, then each file's path and bytes; the first the one to run), for the editor and the web page alike. The files a source reads are found by the names in quotes in it that are files in its folder, and those an included assembler file names in turn; one the program writes (a Basic program's `OPEN OUT` or `OPEN APPEND`, an assembler program's `.txt`) is shown not ticked, one outside its folder named and left out. The editor builds it first (a program, not an app), then shows each file to tick and how long the link is (over 32,000 characters: a mail or a chat may cut it off), **Copy Link** or **Open in the Browser**. A game made from the template is about 6,000 characters with its pictures in Basic, 11,000 in assembler.
- The web page opens such a link: *Start* and the program's name, then it is unpacked where an opened program goes, built as a dropped source is, and run; it is kept on the drive too, in `Shared/` and its name, to read and change in NovaOS. A link pasted into the address field while it runs is opened at once. One that is not whole (cut off by a mail, say) says so, and NovaOS starts as usual. Every path in a link is checked to be inside the program's folder, and it may hold 16 MB at most, stopped as it is unpacked. Tested in Chrome through its DevTools: the game template's link, in Basic and in assembler, built and running.
- Fixed: the explanation under New App's and New Game's name and folder ("Its folder: …") did not show while all was right: its colour was set to none.

### A game to start from

- New Game: *File → New Basic Game* and *New Assembler Game* in the editor (and on its start page), *New → Basic Game* and *Assembler Game* in NovaOS (and with the right button in a folder), a whole game that runs as it is, to make your own, the same in both languages: a title screen with the game's name and the best score; a ship flown with the arrows (a controller's d-pad or left stick) through falling stars, caught for points, and rocks that cost a ship, turning as they fall; sound effects and an explosion; a new level every 100 points, everything faster; game over, and the best score kept in `best.txt` beside it. Space or A starts, Esc on the title leaves. In 320 × 180, a sky of falling dots behind it, double buffered. Its numbers under SETTINGS, each part commented. Made in a folder of its own (the editor asks its name and where, as New App does, and remembers the folder; NovaOS makes `untitled game`), its source named as it, and its pictures beside it: a ship, a star, a rock and an explosion, 16 × 16, drawn for it (`tools/assets/system/templates/make_game_graphics.py`), Basic's as PNGs and the assembler's as `.n68i` (each its colours in a place of its own in the palette, from 16, 32, 48 and 64), to draw over in the sprite editor or Paint. From templates, `system/templates/Basic Game.bas`, `Assembler Game.s` (`{name}` the game's) and `Game/`. The assembler's is the same bytes with rmac; it plays its effects on the sound chip's voices itself (a table of notes for each), tests the hits pixel for pixel with `VID_HIT`, and writes its text with the ROM's drawing calls. `AppTemplate.MakeGame`; NovaOS's templates may be 64 KB now.

## 0.9.0 (preview)

The editor as a workshop: the debugger steps back, an instruction or a frame at a time, watches memory for a write, shows the calls that led to where the program stopped and a label's value under the pointer; a program's own routines are tested by a line above their labels (`; test: d0=7 d1=6 => d0=42`), run with Cmd+T or followed in the debugger; the file is checked as it is typed, with the assembler's warnings and where rmac computes an expression otherwise; Find All References, Rename, Find in Files, Go to Definition and the cycles of the lines chosen. A fresher look in every theme, with its own icons, a start page, messages with icons and filters, the code in JetBrains Mono, and on a Mac the menus in the Mac's own menu bar. In NovaOS, Term's addresses, ticks in apps' menus, and New's templates as files.

### NovaOS and its apps

- The tracker's steppers at its top are as wide as their widest text (Speed 31, Tempo 255, Pattern 255, Rows 256, Step 16, measured in the ROM's font) between their ends, its buttons as wide as their labels: a text no longer runs in under the < and > (Pattern, Step and Octave did). The octave's is "Oct 4", so that the top's two rows still fit in its window.
- What the new warnings found: Markdown's link (Help, the Browser) was copied with `moveq #254` as its count, −2, so it had no end; To Do's and Archives' scroll bars took their thumb's size from D0 after a ROM call, which had put its number there (25), not the track's height; colours and telnet's bytes given with `moveq` past 127 in Stardust, Term, the mixer and the Map Editor (right by luck: only their low byte is read).
- An app is given `EV_OPEN` before anything else: NovaOS drew its new window (`EV_DRAW`) first, before the app had shared out its memory or set itself up, so each app had to guard against it (the Map Editor divided by a zoom not yet set). The window is white for that moment now, and drawn by the app once it is opened.
- Term's addresses: *Term → Addresses* lists those in `system/Term Addresses.txt` (a line each: a name | the address | a user | a password, the last two if wanted; Telehack and Synchronet's BBS in it to start with), one chosen connects; *Add This Address* puts the field's there, *Edit Addresses* opens the file in the editor. Connected to one, its user is given at a `login:` (`user:`, `username:`, `name:`) and its password at `password:`, each once. Its menu ticks the characters used and what Backspace sends. Its welcome shows at last: the codes in it lost the rest of the text.
- Ticks in apps' menus: an item whose id has `MENU_CHECKED` ($4000) has a tick before it, the option on or the one chosen, and `EV_MENU` gives its id without it. Paint ticks the tool chosen (its Tool submenu), Magnify, Grid, Mirror, Change This Colour, Cycling and the colours used (its own or NovaOS's), the tracker Edit and Follow the Song, the Map Editor Grid.
- To Do: a line longer than a task holds (it held 120 bytes) wrote over the list's first row when the list was read, and that row was lost when it was saved (`moveq #128` is −128: the line had no end). A task holds 240 bytes now, and a longer line is cut where a letter ends, never in the middle of one (UTF-8).
- IRC connects to IRCnet first (*IRC → Connect to IRCnet*: `irc.ircnet.com`, port 6667, not encrypted), and to Libera.Chat with the item under it.
- Everything *New* makes comes from its template in `system/templates`: a Basic Program (`Basic Program.bas`), an Assembler Source (`Assembler Source.s`) and a Form (`Form.form`) too, as the apps do; change one and what is made after starts from yours. The editor's *File → New* and *New Basic Program* use the same ones. *New* has the Form last, under the apps it is a window of.

### The editor

- On a Mac, the menus in the Mac's own menu bar at the top of the screen (Avalonia's NativeMenu, made from the same menus and kept in step with Open Recent and the theme ticked), *About Nova 68* and *Quit* in the application's menu; the window's title bar one with the top bar: its buttons at the bar's left and in its middle (an empty unified, compact toolbar makes the title bar 38 points high, `MacWindow`), the file's name in the bar's middle, the bar's empty part dragging the window (`WindowDecorationsElementRole.TitleBar`; a double-click zooms it). The menus' keys are the menu bar's own there, none bound in the window too, so none acts twice; a punctuation mark's (`/ [ + −`), which the menu bar would take as another key on a keyboard laid out otherwise (a Swedish one's ⌘/ as ⌘´), stays the window's and is written after the item's name. Undo and Redo, which the menu bar takes before the text does, undo in the field typed in, else in the file. The Mac's Dictation and Emoji & Symbols, which AppKit added to Edit again each time the menu bar was made (twice and three times), are left out. Tested through AppKit: the menu bar as AppKit has it, the buttons' place, and keys made as the keyboard makes them (`CGEvent`), each command once.
- Fixed: the Mac's save panel showed a new Basic program as `untitled.bas.s` (and saved it as `.bas` only thanks to the fix before). Avalonia takes as chosen each type whose extension the default extension ends with, and "bas" ends with "s": on a Mac no default extension is given now, only the type. Then it showed `program.bas.bas`: a Mac's panel adds the type's extension to the name again, even when the name ends with it, for a type the Mac does not know (`.bas`, `.form`, `.amosmap`, `.amosinst`, `.amostrk`; read from the panel through AppKit: `untitled.bas` would have been saved as `untitled.bas.bas`). Every save panel of the editor goes through `SavePanel` now: on a Mac it is given the name without its type's extension, and what it gives is made right on every computer, an extension twice once, a name without one of its types' given the type's (`program`, `game v1.2` → `.bas`), asked about first when that is a file that is there. The form designer's, the map editor's, the sprite editor's, the tracker's and the instruments' too.
- The messages as rows with icons: ⓘ what the editor tells, ⊗ an error, ⚠ a warning, ✓ done or a test passed, ›_ the program's output, ↳ a place found; a line that says more about the one above (why a test failed) indented under it, without one. The filters in its head: All, Errors (the errors and the tests that failed), Warnings and Tests (all the tests said), each with how many, and a Filter field for words (any case; Esc empties it); a new list starts unfiltered. The right button copies a message or all those shown. A build lists its warnings too, after its errors (the count line gone: the filter counts them). `MessageList.cs`.
- Fixed: *File → New* was only "New"; it is *New Assembler Program*, and the File menu has the start page's order (the new programs and apps, then Open File and Open Folder, Open Recent, Open Example, Close Folder).
- Fixed: a new Basic program saved on a Mac could become `program.bas.s` (the save panel had Assembler chosen and added its extension), and was then assembled as assembler. The panel has the file's own type chosen now, and a name given a second extension of a source's after the one typed keeps the one typed. A new Basic program is also coloured as Basic from the start, not only once saved.
- Fixed: *New Basic App* and *New Assembler App* asked for the name, then for the folder in a panel that a Mac shows without its title (and may show behind the editor), and an error on the way was lost. The name and the folder are in one dialog now (the folder where the last app was made, else the project's, else Documents; *Choose…* for another), checked as they are typed; and an error says so in the messages.
- The code in JetBrains Mono, which comes with the editor (its NL variant, without ligatures, so that `=>` and `<=` stay two characters; regular, italic for the comments, bold; SIL Open Font License, in `Assets/Fonts` with its licence, and in a release's `licenses/fonts`): Nova, Dark Pro, Light Clean and Catppuccin Mocha, the same on every computer. It is also what a font that is not there falls back to, the STOS themes' Atari ST font, Courier New, the tracker's and the form designer's Menlo and Consolas (on Linux): Avalonia has no `monospace` of its own, and gave a font of letters of different widths, the code out of line.
- A start page, in a tab of its own when no file is open (at the start, and when the last file is closed), instead of an empty untitled file: a new assembler or Basic program or app, a file or a folder opened, the machine started, the files and project folders opened last with where they are, the examples as chips (a click opens one), the manual, the keyboard shortcuts and GitHub, and a tip, another each time it is shown; the machine's picture and the version at its top, in the theme's colours. A file opened or made takes its place; *Help → Start Page* shows it beside the files, Cmd+W closes it there. F5 and F7 with no file open say so.
- A fresher look, in every theme: the menus and the toolbar in one bar, the toolbar as the editor's own line icons (drawn on a 24-point grid in the theme's colours: `Icons.cs`), Run in the theme's accent, the debugger's buttons there only while the machine runs, the tools at the bar's right end; the files' tabs low, the one chosen in the editor's colour with the accent under it, its close button faint until the tab is chosen or pointed at; the line numbers the editor's own (`LineNumbers`), dim with the caret's line bright and room before the code; the splitters a line; MESSAGES with a head and a button that empties it; the status bar with the keys that fit and a Running or Paused pill; the project folder's head in small capitals with icon buttons, its rows compact; the debugger's panel without the buttons the bar has, its headings as the others; the menus, their drop-downs, the text boxes, the tree's choice and the controls' accent in the theme's colours; buttons rounded, without the accent round them; Dark Pro, Light Clean and Catppuccin Mocha in a modern code font (SF Mono, Menlo, Cascadia Mono, Consolas) instead of Courier. `NOVA68_SETTINGS` names another settings file (pictures of the editor for the manual, a second editor).
- Tests for a program's own routines: `; test: d0=7 d1=6 => d0=42` above a routine's label (a comment to rmac, vasm and Devpac) gives it registers, text and buffers to point at (`a0="hello"`, `a1=ds.b(16)`, `dc.b(…)`), memory and flags, and looks after its return at registers (`d0.w=5`, `a0=a0+5`), memory (`(a1)="ABC"`, `(count).w=3`), flags, cycles (`cycles<=200`) and the registers it keeps (`keeps=d2-d7/a2-a6`, or `; tests keep:` for a file). *Build → Run Tests* (Cmd+T) runs them all in a machine of their own (the editor started again with `--tests`, a line of JSON a test), each in the messages with its cycles, instructions and the registers it changed, or what was not so, a click going to it; `nova68-asm --test` on the command line. The ROM loads the program and it is stopped before its first instruction (or run to `; tests from: label`), and each routine is called from there, the machine put back between them by the rewinding (`Rewind.ToLast`), with the interrupts held off, the registers not given `$DEADBEEF`, guard bytes round each buffer (written past: told), a return address four times on the stack (too much taken off it: told); an exception (division by zero, an illegal instruction) is told with its line, a routine that does not return in 2 s of the machine's time with where it was. *Build → Debug the Test* (Shift+Cmd+T) runs the program in the debugger to where the tests start and stops at the routine, called as the test at the caret calls it (the debugger's `call`), and again at its return, the registers and flags looked at.
- Step Back (Shift+F11, Debug → Step Back, ↑ Back): stopped, the machine as it was an instruction ago, every register, the memory and the chips, again and again as far as the rewinding has kept (a minute); Step Back a Frame (Shift+F8) to the start of the frame, then a frame at a time. The machine is put back at the rewinding's point a few frames ago and run again from there to that instruction, as it ran then: the native CPU counts the instructions it runs (`n68_instructions`, about 1 % of its speed) and stops at a count (`n68_stop_at`, breakpoints and the watch passed meanwhile); the rewinding notes what the host gives (keys, the mouse, text, the pads) with the count it came at and gives it again there, and the clock as it was read (`HostInterface.FromOutside`). It checks that it came to the instruction it should (Musashi's previous PC kept for it), and if something else from outside made it run another way it is left where it was, said in the messages. A point is kept when the machine is changed from outside (a register or memory changed in the debugger, a reset, a state loaded, an app opened again). Tested instruction by instruction against stepping on, through NovaOS too, and with input given between frames and while stopped.
- Watching memory: Debug → Watch Writes To (Shift+F9), a label (its bytes to the next label) or an address and a size; the machine stops right after the first instruction that writes there (the program's, or the ROM's for it), the line that wrote marked and what it wrote where said, `line_buf+136 written: $41 by line 194`; F5 on to the next. The native CPU notes the write in its bus (`n68_set_watch`, `n68_take_watch`), and the machine stops as at a breakpoint.
- The calls that led to where the program stopped, in the debugger: the routine it is in and each bsr or jsr that called, as label+offset and line, a click going there; read from the stack (each address on it just after a call). And a label's value under the pointer when it is stopped (assembler): its address, its byte, word and long, its text.
- F5 on an app while the machine runs it opens it again in NovaOS, rebuilt, without starting the machine again: told that NovaOS makes way (EV_LEAVE), what it keeps kept, its windows closed, the new build opened where its window was and given back what it kept (EV_OPEN, D1 = 1, as when NovaOS starts again), the debugger's lines and breakpoints following it. The machine is asked through the debugger's link (reloadApp), NovaOS by the host each frame (HOST_APPRELOAD, 50); an app not on the machine's drive starts it again as before.
- The cycles of the lines chosen, in the status bar: their instructions (a macro's too, data left out) and cycles on the 68040 as Nova 68's CPU (Musashi) counts them, its table made from Musashi's by `tools/make_cycles.py` (movem's registers added, 4 each), with the time at 100 MHz and the share of a frame. A branch counted as taken, a loop once round; in Basic the program's own code. Tested against what the CPU counts as it runs them, through the profiler.
- Lines moved and duplicated: Alt+Up and Alt+Down move the caret's line, or the lines chosen, past the one above or below, the selection going with them; Cmd+D (Ctrl+D) duplicates the line under itself, or the selection after itself. Each one step to undo.
- Open Recent (File): the twelve files opened last and the project folders, kept between sessions; one no longer there is taken out when chosen; Clear Recent.
- Find All References (Shift+F12): every place the name at the caret is used as code (not in comments or texts), where it is made marked ◆, a click going there; in assembler in the programs it belongs to (those whose sources take in the file it is made in, so that each app's own copy_str stays its own), a local label under its label, the tabs as they are; in Basic the program. Rename (F2) gives it another name in all those places, in tabs, each file one step to undo, none saved; refused for the language's own words, the SDK's names, a form's ID_, a name used already, and a file shared with a program that has a name of its own the same.
- Checked as it is typed: a moment after the typing stops, the file is assembled (or compiled) in the background as it is, its errors marked on their lines, its warnings in the theme's highlight, the caret's line's in the status bar. The assembler warns of a `moveq` past 127 (assembled as rmac does: #128 is −128 in the register), the editor of D0 read after a ROM call that gives nothing back in it (the `rom` macro puts the call's number there). The SDK's help reads a comment that goes on under its line.
- Find in Files (Shift+Cmd+F): a text looked for in every text file of the project's folder and the folders in it, each line it is on listed under the code, a click opening the file there with the text chosen; *Match case* if wanted.
- Comment Lines (Cmd+/, Cmd+Shift+7 on a Swedish keyboard): a `;` before the lines chosen, or taken away when they are all comments already; one step to undo.
- Go to Definition: Cmd+click a name (Ctrl+click on Windows and Linux), or F12, goes to where it is made: a label (a local one under the label before it), a constant, a macro, a Basic PROC, FUNCTION or label, in the file or, in assembler, in the files it includes and the SDK's (opened in a tab). Go Back (Cmd+[) returns. Go to Label (Shift+Cmd+L) lists the file's labels, constants and PROCs, a few letters typed choosing among them.

### The assembler

- rmac's order: rmac computes an expression from left to right, without precedence (`VID_PALETTE+64*4` is `(VID_PALETTE+64)*4` there, `2+3*4` is 20), and the assembler warns where that gives another value than its own precedence, with how rmac reads it and how to write it for both (`VID_PALETTE+(64*4)`): in the editor as it is typed, *Edit → Add rmac's Brackets* writing them in the lines chosen or the file, and printed by `nova68-asm`, which printed no warnings before. Tested against rmac itself: on 1,800 expressions made at random, each one rmac computes otherwise warned about, its reading as said and the brackets given computing the same there. It replaces `tools/rmac-precedence.py`. The warnings come with errors too now, so the editor shows them while a line elsewhere is wrong.

## 0.8.0 (preview)

The net, for every program: connections over TCP, TLS and SSH that a program opens as it opens a file (Basic's `OPEN NET` too), each place asked about first, and on them IRC, Term for BBSes and other computers, and the Browser's SFTP and FTP uploads; on the web page through the server's relay. Rewinding with F8, saved states on the web page, copy and paste with the computer, themes for NovaOS, Paint as Deluxe Paint with the Atari ST's and the Amiga's pictures, the old computers' archives and disks, a Map Editor for levels, three games, a server drive the web page writes to, and New App: a Basic app or an assembler app to start from, in NovaOS and in the editor.

### The net

- Connections over the net for every program: HOST_OPEN of `tcp://host:port` or `tls://host:port` gives a handle as a file's, read and written with HOST_READ and HOST_WRITE, which never wait (READ gives what has come, 0 when nothing has; −13 `ERR_CLOSED` once the other end has closed it and all is read). The host does TLS's encryption (mode `NET_ANYCERT` trusts a certificate signed by itself, as Gemini's); HOST_NETSTATE says whether it is being made, open or closed, and how many bytes wait; CLOSE sends what is left first. A program can now speak IRC, telnet or Gemini itself, without the emulator knowing the protocol.
- Basic: `OPEN NET n, "tls://host:port"`, `PRINT #n` (its lines ending in CR LF), `INPUT #n` (waits for a whole line), `LOC(n)` (the bytes that have come; a file's place in it) and `EOF(n)` (closed and all read).
- IRC, an app in NovaOS (*Apps → Internet → IRC*), written in assembler on those connections: tabs for the server, channels and people, the topic, each nick in a colour of its own, a line that names you yellow, the tabs marked when something new comes; `/server`, `/nick`, `/join`, `/part`, `/msg`, `/query`, `/me`, `/topic`, `/names`, `/away`, `/kick`, `/close`, `/clear`, `/quit`, and any other command sent as it is; Tab completes a name, Ctrl+N and Ctrl+P change tabs; PING and CTCP VERSION answered; the server, nick and channels kept, connected again when NovaOS starts again. *IRC → Connect to Libera.Chat* to begin.
- Asked first: the first time a program connects to a place (a host and its port), Nova 68 asks, Allow, Always Allow or Don't Allow; meanwhile the connection is being made as far as the program can tell, and what it writes waits. Those always allowed are kept in `net.json` beside `window.json` (`"ask": false` asks no more).
- The web version connects too, through its server: the Docker image has a relay beside Caddy (`nova68-relay`, a WebSocket in for each connection, TCP or TLS out), only to the ports `NOVA68_RELAY_PORTS` allows (telnet, Gopher, finger, Gemini, IRC) and not into the server's own network; the page asks as the computer does, in a box of its own, and keeps what is always allowed in the browser. IRC works in the browser.
- The Browser on the web: its Gemini and Gopher pages come through the server's relay (FTP if the relay is let to its ports); the host's own fetching goes through a connector, straight from the computer or through a relay.
- The Browser sends files: an FTP folder has *Upload a file here…* (the file sheet), and a file dropped on its window goes there too; the folder is shown again after it. HOST_NETPUT (45) does it, as NETGET fetches.
- Term, an app in NovaOS (*Apps → Internet → Term*): a VT100/ANSI terminal for telnet BBSes and other computers, in assembler on the new connections. Telnet's options (its type, its size, echo), the cursor and its questions (DSR, DA), erasing, inserting and deleting, scrolling regions, 16, 256 and 24-bit colours, the second screen, DEC's line drawing; UTF-8 or the IBM PC's characters, their boxes, blocks and shades drawn by it; a VT100's keys; 500 rows to scroll back.
- SSH: `ssh://user@host` in HOST_OPEN is an SSH session (the host does it with SSH.NET, D3 the terminal's size, HOST_NETSIZE a new one); it asks through the connection itself whether to trust a host key it does not know (kept in `known_hosts`, one that changed refused) and for the password. Term logs in so: `user@host`.
- SSH with keys: the person's own (`~/.ssh`: id_ed25519, id_ecdsa, id_rsa) tried first, as ssh does, a passphrase asked for through the screen.
- SFTP in the Browser: `sftp://user@host/path` (the home at `/`) listed, read, fetched and sent into as an FTP folder is; the password asked for in the address field, shown as `*`s (HOST_NETDONE's 4, Gemini's 11 too), kept until Nova 68 quits; a host not known yet trusted by typing yes.
- The Apps menu names an app by its title when its file has it: *IRC*, *To Do*, *Deep Field*, *Activity Monitor*.

### The machine

- NovaOS's About box tells which Nova 68 it runs on: its release and the commit it was built from ("Nova 68 0.7.0 (5544f5e)"), from the host (HOST_BUILDINFO, 47); the Docker image is given the commit as it is built. On the web page, a change to the Server folder that is not made says why under the machine: read only until its password is given, read only on that server, or what the server answered.
- The server's drive written from the web page: with `NOVA68_DRIVE_WRITE` (`open` for anyone, or a password of your own) and the folder mounted without `:ro`, what NovaOS saves in the **Server** folder is sent to the server when the file is closed, and folders made, files moved, copied and deleted there are done on the server, for everyone who opens the page. The relay writes it (`/relay/drive`: PUT, POST `?op=mkdir|move|copy`, DELETE), only for the page the server serves, never outside the folder nor to a hidden name, 64 MB a file at most (`NOVA68_DRIVE_MAX_MB`), what it writes made `NOVA68_DRIVE_OWNER`'s; each change in the container's log. A password is asked for once under **Your drive** (*Give its password…*) and kept in that browser. A change the server refuses is the program's error, and the folder is as the server has it the next time it is listed; a file moved keeps what was fetched of it. The relay, published trimmed, writes its answers without System.Text.Json's reflection (which trimming takes away: a folder made or a file written was done, but its answer lost, a 502 on the page), and the build stops at such code now. Each answer is ended gently, what the page still sends (the body of a write refused) read before the connection closes: closed with it unread, the connection was reset and the answer lost now and then (on Windows always).
- Rewinding: hold F8 (on the web page the ⏪ Rewind button, or F8) and the machine goes back in time, twice as fast as it went, up to a minute; let go and it carries on from there exactly as it would have. A point every four frames holds only the RAM's pages that changed since the one before (the CPU core marks the 4 KB pages it writes, as do the blitter, the sound's tap and the host's calls) and the chips' state, so it costs a few tenths of a millisecond a frame. `Rewind` in Nova68.Core, for any host.
- The machine's window keeps 50 ms of sound waiting to be played and runs its frames by the sound card, not the clock: a frame that takes long (a window dragged in NovaOS in a Debug build, the computer busy for a moment) is no longer heard as a gap, and the next ones catch up. (The music in the machine was never late: the ROM's player runs on the timer, and its sound is the same, sample for sample, with a window dragged.)
- Text fields edit as they should: a press puts the cursor where it is pressed (GuiFieldHit, 61, as the field is drawn, its long text scrolled), the arrows move it (Cmd: to the start, the end), Home and End too, letters go in where it is, Backspace and Delete take the letter before it, after it, and Cmd+V pastes, Cmd+C copies and Cmd+X cuts. One routine in the ROM does it, GuiFieldKey (60, ROM 0.13), for To Do, Term's address, the Browser's address, Find, the Calendar, the file sheet's name, the tracker's instrument name, the form designer's properties, the editor's Find and Go to Line, and Basic's forms; GuiField shows the part of a long text the cursor is in. Cmd+V in Term's address and the Browser's, and the Browser's Cmd+L, R and [, never came through before: NovaOS gives Cmd's keys as keys, not letters.
- Copy and paste with the computer: text cut or copied in the machine is on the computer's clipboard, and what is copied elsewhere is pasted in the machine (UTF-8, LF), in the window (SDL's clipboard) and on the web page (Cmd+V gives the page the computer's text; what the machine copies is written there, or at the next key or click where the browser wants one). `IClipboard`, `HostInterface.HostClipboard`.
- NovaOS's tracker follows the song as it plays, Edit on or off: **Follow** beside Edit (on at first, F4, *Follow the Song* in its menu) keeps the row playing in the middle and shows each position's pattern as it comes, as the editor's tracker's Follow does. Its window is a little wider for it.
- NovaOS's tracker opens ProTracker and FastTracker 2 modules (`.mod`, `.xm`): Cmd+O shows them, or drop one on its window. The host reads one as the editor's tracker does (the import that plays it), a new song whose samples are its instruments, played exactly as the player plays the module; saved, it becomes an `.amostrk`, its samples WAV files in `Samples/<module>/` beside it, and the module is never written over.
- A state (rewinding's points, F5's) no longer walks into what the computer does for the machine: a page the Browser is fetching (its task and cancelling, which went round for ever: a stack overflow) and connections are left out. A page being fetched when the machine goes back is answered as not fetched, and rewinding that cannot keep a part turns itself off instead of stopping the machine. States saved before this are refused as another version's.
- Saved states on the web page: **Save state** and **Load state**, one state for what runs (NovaOS, an example, a program opened), kept in the browser. Saving a state is faster on the computer too.

### NovaOS and its apps

- *New → Basic App* and *New → Assembler App* (also with the right button in a folder): an app to start from, in a folder of its own named `untitled app` (then 2, 3 …) with its files named as it, its source opened in the editor. The Basic one is a program with `APP` and its form (a message, a button whose `PROC Hello_Click` counts the presses); the assembler one the header, an event routine that draws with the ROM, answers a press and has a menu, and it assembles with rmac to the same bytes. Each runs as it is: Alt+X builds it into an `.app` and opens its window. The templates are files, `system/templates` (`Basic App.bas`, `Basic App.form`, `Assembler App.s`, `{name}` where the app's name goes), to be changed as you like; the editor on the computer makes the same apps from them, *File → New Basic App* and *New Assembler App*, with a name of your own that is its window's title too, and opens the folder as the project (Run opens it in NovaOS).
- The Map Editor, an app (*Apps → Graphics*, or a double-click on an `.amosmap`): levels drawn in NovaOS with a tileset's tiles, saved as the `.amosmap` that the editor's map editor, AMOS Like Basic's and Basic's `MAP LOAD` share. Pencil, Line, Box (filled, or with Shift its edge), Fill and Pick; the right button empties; the map's width and height, the tiles' size (8–64) and the zoom beside them; a grid, twelve steps of undo, the tiles drawn by the blitter at the zoom's size. The tileset is a PNG chosen with *Map → Tileset*; a map keeps where it is (`Tileset`, from the map's folder, and `TileSize`) and opens with it, in NovaOS and in the editor, which now writes them too; what else the file has is kept. The host reads and writes the file for apps as an image of words (HOST_MAPREAD, 48; HOST_MAPWRITE, 49).
- Constellations, a game (*Apps → Games*): a memory game whose cards lie over the night sky, 20 pictures of space drawn for it; each pair found goes and shows the sky behind it, and when all are found the constellation they hid lights up with its name (Orion, the Big Dipper, Cassiopeia, Cygnus, Leo, Scorpius). 6, 12 or 20 pairs (1, 2, 3), the mouse or the arrows and Space, the fewest turns for each size kept.
- Comet Trail, a game (*Apps → Games*): a comet steered with the arrows through space, gathering stars, its trail longer with each and fading from white through yellow and orange to red; a golden star now and then, for a few seconds. Ten stars open a wormhole that takes it to the next level, faster, among other rocks, and gives another comet; eight levels, the best score kept. It too draws only the cells that changed.
- Pulsar, a game (*Apps → Games*): a pulsing star bounced off a paddle into walls of crystal, the paddle under the pointer (or Left and Right). Each crystal broken charges the pulse; full, Space sends it out from the pulsar and it breaks the crystals around it. White crystals take two hits, steel ones none; eight levels, then again faster, another pulsar every 5000 points, the best score kept. It draws only what changed each frame (the window keeps what an app drew): about 4 % of the CPU while it plays.
- An MP3 that cannot be read (damaged, or no MP3) no longer stays open after it was tried: NLayer kept its file until the collector came, and on Windows it could not be moved or deleted meanwhile.
- The player passes over a song it cannot play (a module it does not know, a file that is damaged) and plays the next, or the one before when ← went back to it, instead of stopping there; it tries each song once, and when none of them can be played it beeps and stops.
- Themes: the Control Panel has two tabs, *Appearance* and *General*, and in Appearance a theme for NovaOS's colours: *Light* (as it was), *Dark*, *Midnight* and *Paper*, changed at once on all the screen, the apps' windows too. A theme is a text file in `system/themes` (a role's name and `#RRGGBB` a line, `accentlight` as a percent), so one of one's own is a copy of `Light.theme` with other colours; the one chosen is kept in `novaos.cfg` (NOSA). Text on the accent is `C_ONACCENT` (255, white in every theme; the ROM's controls' too), icons and the pointer are drawn in white that stays, and the apps with a dark display of their own (IRC, Term, the terminal, the tracker's patterns, the player's display, the activity monitor's graph, Stardust, the mixer's faders) keep it dark on `C_INK` (13) with `C_SILVER` (67) and white. Paint draws pictures only in colours no theme changes (white 255, its greys among the icons' and the cube's), and a PNG's colours become NovaOS's only where they are among them, so that a picture is the same in every theme.
- The Printer looks like a printer: the platen's knob seen from the front as on the real ones, a ribbed cylinder out of the case's right side whose ribs roll past as the paper goes (and that is dragged to pull the paper back); the case narrower than the view, with a NOVA DMP-68 badge and POWER and ON LINE lamps, ON LINE lit while it prints.
- The right button (or Ctrl+click) in more apps, a menu at the pointer: the editor (Undo, Redo, Cut, Copy, Paste, Select All, Find; the cursor put where it is pressed), Paint (Undo, Redo, Take This Colour, a Tool submenu, Zoom In and Out), Archives (Extract, Extract All, Select All; Make Zip and Clear for files gathered), To Do (Mark Done or Not Done, Edit, Move Up and Down, Delete; Clear Done and Print below the rows), the Calendar (New Event and Go to Today on a day, Remove on an event) and the terminal (Paste, Clear, Commands).
- To Do's list and the Calendar's events are kept in `/system` (`/system/To Do.todo`, `/system/Calendar.cal`), out of the way of a file thrown away by mistake; those at the drive's top are moved there when To Do or the Calendar opens.
- Paint as Deluxe Paint has it: a brush taken from the picture (B) and drawn with by the pencil, the lines, the shapes and the spray, shown at the pointer, turned over (X, Y), a quarter round (Z), twice as large (Shift+H) or half (H); the spray (S); the spare page (J swaps, Shift+J copies to it); the picture magnified beside it (M), drawn in as the picture is; polygons (W, filled Shift+W), curves (V), text (T), a grid (G) and drawing mirrored (/). A Brush submenu in its menus. EV_TICK gives an app the pointer in its contents (D2, D3).
- Paint keeps a picture's own colours: a DEGAS, NEOchrome or IFF picture (or a `.n68i` of its own palette) opens with them, each shown as NovaOS's nearest, its colour strip its colours. *Colours* (a submenu): its own colours (those it uses) or NovaOS's again, Change This Colour (E: red, green and blue sliders in the status line), A New Colour, Cycle From the Last Colour (C) and Cycling (Tab), as Deluxe Paint cycles them; DEGAS Elite's, NEOchrome's and IFF's ranges come with the picture. A `.n68i` saves its palette and a CRNG block of its ranges; the spare page has colours of its own. HOST_PICREAD with ARG3 = 1 gives such a `.n68i`.
- NovaOS shows the Atari ST's and the Amiga's pictures, and Paint opens them: DEGAS and DEGAS Elite (`.pi1`–`.pi3`, packed `.pc1`–`.pc3`), NEOchrome (`.neo`), Spectrum 512 (`.spu`, `.spc`) and Deluxe Paint's IFF (ILBM of 1 to 8 planes, Extra Half-Brite, HAM6 and HAM8, 24-bit; PBM; an ANIM's or a DPaint ST animation's first picture). The host makes a PNG of each (HOST_PICREAD); they have the picture's icon, open with a double-click and go on the desktop. Paint saves one beside it as a `.n68i`.
- Archives reads LHA's `-lh1-` (LHarc 1.x, the Atari ST's archives), and level-0 headers with more after the name (the ST's LHarc: a note).
- Archives reads LZX (the Amiga's, every kind of block, merged files) and zoo (stored, LZW and lh5), and the old computers' disks: Amiga ADF (AmigaDOS's OFS and FFS, its folders and files; `.adz` too) and DMS (NOCOMP, SIMPLE, QUICK, MEDIUM, DEEP, HEAVY 1 and 2, as xDMS unpacks them), and the Atari ST's .ST (TOS's FAT12) and .MSA. A packed disk shows its files and the whole disk beside them (`.adf`, `.st`), a DMS its FILE_ID.DIZ. Each one's CRC or sum is checked; a damaged file is left out and the rest unpacked.
- The Apps menu has *Basic Apps* (the app in each folder of `/examples/apps` named as it), *Basic Programs* (those in `/examples/basic`, built if they must be and run) and *Demos*, the programs `/examples/demos.txt` lists (`Name=/its/path.n68`, a line each): Overdrive, the Oldskool Demo, Greenwood, Neon Drive, Spectrum 512, Copper Chunky, the true-colour sunset and Bytebeat to begin with; chosen, a demo runs as a double-click on it would.
- Basic apps: `PROC Press(X%, Y%, B%)` for a press on no control (B% 1, 5 a double-click) and the right button anywhere (2), `PROC Drag(X%, Y%)` each frame the button is held after one, and `POPUP "Open", "-", "Delete"`, a menu at the pointer whose item comes to `PROC Menu(N%)`. A new example, Sketch (`examples/apps/sketch`), is drawn on so, its colours in its right button's menu.
- NovaOS draws with the ROM's calls: its fills, frames, pictures and text are `ROM_GFX…`, its Control Panel's segments and steppers, its buttons (the About box's, the Trash's and a build's questions) and the volume's slider the ROM's controls; its own copy of the drawing code and of the font are gone (NovaOS 1.9 KB smaller). The ROM's stepper looks as the Control Panel's did: each end as wide as it is high, a line inside it, < and > in the text's colour (the Tracker's steppers too). A default button's label is no longer bold in NovaOS's own questions, as in apps'.
- NovaOS: an app's `APP_POPUP|APP_REDRAW` opens its menu: drawing the window again no longer lost the menu's items.
- To Do sees its file changed on the drive while its window is in front (each second, nothing being typed) and reads it again, instead of writing its old list over it later; a task added with no row chosen goes at the end of the first part.

## 0.7.0 (preview)

A printer, watched and heard: a 9-pin dot matrix printer that prints into PDFs on green-bar, white or laser paper, upright or sideways, from the editor, To Do, the terminal, Paint (in colour too), Basic and its apps, its paper coming up out of it in the Printer with its sound after a real one's. A browser for Gemini, Gopher and FTP, archives, a mixer, a tracker in NovaOS, a To Do list and a calendar with events, two games, the YM2149 and SNDH songs, SID songs closer to the chip, and a server drive for the browser version.

### The printer

- A printer: the machine has a 9-pin dot matrix printer (HOST_PRNWRITE, HOST_PRNEND) that takes ESC/P as an Epson FX does — text, bold, italic, underlined, wide, condensed and elite, line spacing, graphics — and prints on green-bar fan-fold paper with its tractor holes and perforations, each dot round, into `/Printouts` as a PDF (and the bytes as `.prn`). Its letters are the ROM's, struck as a 9-pin head strikes them. `src/Nova68.Printer` (the PDF written by itself); the example `HD/examples/asm/printer`.
- Printing from NovaOS and Basic: the editor's *Text → Print* and To Do's *List → Print* (Cmd+P in both), the terminal's `lpr file …`, and Basic's `LPRINT` (as `PRINT`, to the printer) and `LPRINT END ["name"]` (printed now; a program's end does it too). Each printout is a PDF in `/Printouts`, and the apps open it in the Printer to be watched.
- The printer, watched and heard: *Apps → Tools → Printer* prints a printout (`.prn`) again as the dot matrix printer would, the paper coming up out of it, the head printing each line left to right and the carriage brought back, and the printer's sound made from the same moments, after a real one's — the pins' bright clatter (2.5–8 kHz, each pin a tick that rings a few milliseconds), the carriage's stepper motor as a closed hum (280 Hz, its overtones falling off, no ringing peaks), the paper's smaller one lower — through the sound chip's stream, its position the clock (HOST_PRNOPEN, HOST_PRNVIEW; the host draws straight into the app's canvas). Print, Finish, Sound.
- The printer's paper: green-bar fan-fold, white fan-fold or a laser printer's sheets (8.5 × 11 inches, no holes), chosen in the Printer (HOST_PRNPAPER, kept in `/system/printer.cfg`) for the PDFs from then on. Finish shows a printout's last lines, not the paper fed on after them. Its sound: each column of pins one bright tick (2.6–6.5 kHz) struck exactly as the head goes — a bright, even screech, not a rain of single pins; the steppers a closed hum, without the ringing that sounded like a throat or an "ooo".
- The Printer waits with a printout opened in it: its paper chosen first (its PDF written again on it), then Print.
- Paint prints (*Picture → Print*, a submenu; Cmd+P as last): the picture as the printer's dots (ESC * 5, 72 an inch either way), its name above it; black and white (a 4 × 4 ordered dither of its lightness) or colour (ESC r, a colour ribbon: each band in yellow, magenta, cyan and black, the black under the colours taken out), at its own size or the full page.
- The printer takes ESC r (a colour ribbon's ink: 0 black, 1 magenta, 2 cyan, 3 violet, 4 yellow, 5 orange, 6 green), its colours laid over each other as inks are.
- Landscape: printouts laid out turned (10 × 8 inches, 90 columns) and printed sideways, as the program Sideways did, their PDFs shown turned; chosen in the Printer with the paper (`PRN_LANDSCAPE`), and Paint's pictures fill the wider line.
- Basic apps print: `LPRINT END` in an app names the printout as its window (without a name) and opens it in the Printer; the Notes example has a Print button.
- The Printer's paper pulled back to read a printout once it is printed: the wheel, the arrows, Page Up/Down, Home and End (HOST_PRNSCROLL), or the platen's knob at its side, dragged; the knob turns as the paper goes.
- Fixed: a printout that printed to its end by itself was shown at its start (the ROM's call that stopped its sound took the moment in D0).

### NovaOS and its apps

- Calendar events: `/Calendar.cal` (`2026-12-24 Christmas Eve`, or `12-24 …` every year), a dot on each day with any, the day's listed beside the month with To Do's unticked tasks that have a date in them; added (Yearly or not) and removed in the Calendar.
- Calendar (*Apps → Tools*): a month at a time from Monday, the weeks' numbers (ISO 8601), today marked, a day chosen with a click or the arrows, months with < and >, Page Up and Down or the wheel; the date and week of the day chosen at its foot.
- To Do (*Apps → Tools*): a list of things to do as a Markdown file (`- [ ]`, `- [x]`, `# headings`), `/To Do.todo` or any `.todo`; tasks ticked, added, edited, moved and taken away, Clear Done, saved at each change and read again when its window comes to the front.
- Stardust, a game (*Apps → Games*): blocks of star dust falling into a well, rows filled flaring and gone, a comet every twelfth piece that bursts its row, levels, the next piece, where it lands outlined, the best score kept. Deep Field asked the host for the time without clearing its buffer's address first: fixed.
- Deep Field, a game (*Apps → Deep Field*): black holes hidden in a field of stars, found by the numbers of the sectors scanned round them; the right button sets beacons. Three sizes, best times kept, the first scan always safe.
- A browser for **Gemini** and **Gopher**, the small webs of text: *Apps → Browser*. The computer Nova 68 runs on fetches the pages (HOST_NETGET and HOST_NETDONE: the machine goes on while a page comes) and makes them Markdown, which the app lays out as Help does; the Markdown code is now shared by the two (`system/markdown.s`). An address typed, links followed, Back, Reload, Home, searches (Gemini's input, Gopher's type 7), and files that are no page saved in `/Downloads`. FTP too: a folder listed as links with sizes (anonymous, or a name and password in the address; passive, EPSV or PASV, MLSD or LIST), a text shown, another file fetched — Aminet and scene.org from its home page. A file that is no page is asked about first: Download (into `/Downloads`), Download As… (the file sheet) or Cancel, then Open, Unpack (an archive) and Show in Folder (HOST_NETDONE's answer 3, HOST_NETSAVE). In the web version there is no net to reach.
- Archives: the host reads zip, lha/lzh, tar, tgz, gz, 7z, rar, bz2, xz, arc, arj, ace … and makes zip, tar, tar.gz and gz (HOST_ARCLIST, HOST_ARCEXTRACT, HOST_ARCCREATE; SharpCompress, and an LHA reader of its own for every file and folder, -lh0- and -lh4- to -lh7-, headers of level 0 to 2, as Aminet's archives are). *Apps → Archives* (or a double-click on an archive) lists one, extracts all or the rows chosen beside it in a folder of its own, and packs files dropped on it into a zip. The terminal has `unpack` (`unzip`, `unlha`, `gunzip`), `pack` (`zip`), `gzip` and `tar -t|-x|-c`. Nothing is unpacked outside the folder asked for.
- A mixer. The sound chip has one of its own after everything programs set (`AUD_MIX_…` at `AUD + $2100`): a strip for each source, the 32 voices, the YM's A, B and C, the stream, the reverb's and the delay's returns, each with a fader, mute and solo and a meter of what comes through it, and the master's fader and mute with a meter for each side; a reset leaves it as it was. NovaOS has a speaker in the menu bar, left of the clock: its menu has the master's fader as a slider, Mute and Mixer…, and *Apps → Mixer* (`system/apps/mixer.s`) is a mixing desk with faders, M and S buttons and LEDs that light up green, yellow and red as loud as each strip is, the loudest held a moment. NovaOS keeps the mixer in `novaos.cfg` (now `NOS9`; older ones are read as before).
- A tracker: *Apps → Tracker* writes music in the songs of the editor's tracker and AMOS Like Basic (`.amostrk`) in NovaOS, on the web too. The order list, the pattern's notes, instruments, volumes and effects; the editor's tracker's keys (the letters a piano, each note heard as it is typed); blocks cut, copied and pasted, transposed; rows in and out, positions and patterns made; undo; the song played from a position, the cursor or a pattern looped, its row lit. The host reads a song into an image the 68k code edits (HOST_TRACKREAD), writes it back with its instruments as they were and the `.n68s` beside it (HOST_TRACKWRITE), and makes what is to be heard an `.n68s` (HOST_TRACKSONG); the image is in the manual's Songs chapter, its parts `TRK_…` in `nova68.i`.
- NovaOS's source is in parts: `HD/system/novaos.s` keeps its sizes, its start and its main loop, and includes the rest from `HD/system/novaos/`, a file for each part (memory, compose, canvas, desktop, menus, volume, windows, list_view, apps, mouse, keys, actions, file_ops, dock, panel, config …). The program is byte for byte as it was.
- Keys held repeat in NovaOS and its apps: the arrows, Backspace, Delete, Tab, Page Up and Page Down, again after 0.4 s and then 30 times a second, as an OS does it (the keyboard tells each press once, as it did: programs that read it themselves see no repeats). Letters repeated already, as the computer types them.
- Letters typed in a folder's window choose the first file or folder whose name starts with them, as in the Finder: typed within a second they go on ("tr" for tracker), later they start again; capitals and small letters alike.
- Submenus: an item `MENU_SUB` in any menu (NovaOS's, an app's `APP_MENU` or `APP_POPUP`) opens a menu beside it when the pointer is on it. The Apps menu sorts the apps into Development, Graphics, Music, Internet, Games, Tools and System by `APPF_KIND` in their headers; an app of no kind is listed under them. The Apps menu lists 40 apps (it was 20).
- The right button for apps: with `APPF_RIGHT` an app gets the right button (and Ctrl+click) in its contents as `EV_PRESS` with `MOD_RIGHT`, and to any event it may answer `APP_POPUP` with a menu's items, which NovaOS opens at the pointer, the item chosen coming as `EV_MENU`. Apps without the flag keep NovaOS's window menu. The browser's links have Open, Download As… and Copy Address on it, its pages Back, Reload and Copy Page Address.
- The tracker: what is typed while the song or a pattern plays is heard at once (a pattern's notes put into the song playing); channels muted and heard alone (a click on a channel's number, Shift for alone); the instrument's page (F3) to change its wave, volume, pulse width, PWM, pan, vibrato, envelope, filter and second oscillator, the piano's keys trying it; New Instrument; and the Song menu's Take the Instruments From, so that a song made in NovaOS has its sounds. HOST_TRACKINSTS, HOST_TRACKINSTGET and HOST_TRACKINSTSET (`IP_…` in `nova68.i`).
- The tracker: an instrument changed while the song plays is heard from its next note, the song playing on (it started again from the next row, cutting the notes held): HOST_TRACKSONG makes the song again over the one playing when it is laid out the same (`TRK_PLAYFLAGS`).
- The tracker: Speed and Tempo are heard at once while the song plays (MusicSpeed, call 45), the song's channels are set with a stepper (3–32), and an instrument's name is typed in its field on its page. The instrument's page has its LFOs and echo too, on pages of their own (`IP_LFO1`, `IP_LFO2`, `IP_ECHO…`).
- The tracker: an instrument's envelopes and table. *Env* draws its volume envelope with points (made from its ADSR when turned on): a click puts a point in, a drag moves it, Alt+click or Backspace takes it away, its sustain point and loop beside it, and the fade-out; *Pan* the same for the pan; *Table* its steps in a list (wave, semitones, pulse width, osc 2), Insert and Backspace a step in and out, how many, and the step it loops from. Only the steps changed are written again; the rest as they were. The block grew (`IP_ENV`, `IP_PANENV`, `IPE_…`; `IP_TABLE`, `IP_TLOOP`, `IP_STEPS`, `IPS_…`; `IP_FADEOUT`), and the instrument's pages sit in a row beside its name.
- The tracker: an instrument's sample. *Sample* takes a WAV file from the drive (in the file sheet), draws its waves, sets the note it sounds at, and a drag in the waves moves its loop's ends. A song not saved yet finds its samples from the drive's top. The block is 2048 bytes (`IP_SAMPLE`, `IP_SNOTE`, `IP_SLOOP`, `IP_SLOOPEND`, `IP_SFRAMES`, `IP_SRATE`, `IP_SPEAKS`).
- An app's window too wide for where NovaOS would open it is moved left instead of made narrower (the tracker's lost its last controls at 640 × 360).
- ROM 0.7: MusicPlay starts where the song's header says (a position and a row, $2C and $2E); MusicMute (call 44) silences channels while the song plays on; MusicSpeed (call 45) sets its speed and tempo as Fxx does.
- NovaOS draws less and faster: when an app asks to be drawn again, only its contents are, not its window's frame and title bar too (unless its title changed), and they are made white once instead of twice; NovaOS and the ROM fill eight longs a round. A key typed in the editor costs a quarter of a frame instead of more than half, the terminal a third of what it did, and sizing a large window at 1280 × 720 half. `APPF_FILLS` tells NovaOS that an app fills all its contents itself (the terminal does), so they are not made white first.
- The editor's scroll bar shows (it was drawn outside the text's clip, so never), and a click above or below its thumb pages up or down without jumping back to the cursor, and the thumb drags (a click anywhere on it paged down).
- The editor: a line of four-byte letters (emoji), or a binary file's bytes, no longer writes over the text; a text over 1 MB, of which only the first is read, is not saved over its file; what would make more than 32,768 lines is refused, instead of the text being locked for good.
- Paint: Undo and Redo wait while a shape is being dragged.
- A window partly off the screen's left edge can no longer be sized wider than the screen (which wrote over its files' names).
- Folders moved together onto a folder in the same window all go into it (the second went to whatever came next in the window).
- A very tall or wide picture is shown smaller, instead of being drawn over memory, and a damaged PNG is refused instead of hanging NovaOS; Paint reads PNGs the same way.
- An app is told once that its window closes (`EV_CLOSE` came twice).
- The player: a SID song's other tunes. ↑ and ↓, or a click on *◀ Tune 2 of 19 ▶* in the display, play the one before or after (SONG's new fourth argument, `HOST_ARG3`; the register stream says its tune and how many at $20 and $22).
- `HD/examples/apps/notes/notes_asm.s`: the notes app in assembler, its forms in windows of their own as in Basic (ROM_APPWINDOW with a dialog's D4, ROM_APPWINCLOSE, each event's window in D4, APP_REDRAWALL).
- A folder's order turns the other way round: *Reverse Order* in View, or its header clicked again, an arrow beside the header saying which way. The folders are ordered too: by date among themselves (they stayed by name, so a folder of folders did not change).
- NovaOS orders a folder by name, size or date: View's *by Name*, *by Size* (the largest first) and *by Date Modified* (the newest first), or a click on a list's column header (the one it is ordered by drawn dark and bold); folders stay first, each window keeps its order, in `novaos.cfg` too.
- NovaOS's desktop has its logo at the bottom right: the star in its colours and "NOVAOS" in the line letters of Nova 68's icon, pressed into the desktop, light with a shadow, in the desktop's own colours a line at a time (two more of them in the line list), so it suits every theme; not over a picture of one's own.
- An app's menu in the menu bar stands apart from NovaOS's, a line between them.
- The Python scripts that make the examples' and NovaOS's data are out of the drive, in `tools/assets` (in folders as theirs on the drive; they write beside the data there, wherever they are run from).
- Basic apps draw in their windows: `PROC Draw` is called each time NovaOS draws the window, before its form's controls are drawn over it, and PLOT, LINE, BOX, BAR, CIRCLE, ELLIPSE, FILL, TEXT and CLSG there draw on the window's contents (0, 0 their top left, clipped to them; `SCREEN WIDTH` and `SCREEN HEIGHT` their size), in NovaOS's colours. `FORM REDRAW` has the app's windows drawn again when the PROC that asks is done, from a control's PROC or from PROC Tick for something that moves. Outside PROC Draw an app's drawing goes nowhere (it went to address 0). The runtime's drawing knows a bitmap's bytes a line apart from its width (`rt_gstride`). `HD/examples/apps/wave` draws a wave, its shape, grid and number of waves chosen with its controls, moving while Moving is ticked.
- Basic: `SELECT CASE` on a whole number kept its value as a decimal number's 8 bytes in a whole number's 4, over the variable after it (an array's place, a form's values: in an app the first control's value went to 0).
- Forms in windows of their own. An app in NovaOS opens more windows than its first (ROM 0.12: AppWindow, AppWinClose, AppWinHook, calls 57–59), each with its own number, which every event gives in D4; a dialog's (D4 = 1 to AppWindow) keeps the app's other windows waiting, a press on them beeping and bringing it forward. They share the app's room, its first window's close closes them, and NovaOS opens, closes and first draws them after the app's call, so the app is never called inside itself. `APP_REDRAWALL` (4096) draws all of an app's windows again. In Basic, `FORM OPEN "about.form"` and `FORM DIALOG "settings.form"` show a form in a window of its own, `FORM CLOSE` closes it, and END in any window ends the app; each form keeps its field's cursor and open popup of its own. `HD/examples/apps/notes` has a dialog and a window beside its first.
- The activity monitor's Free is what the apps' memory has left (it showed the stack's megabyte above it, drawn now in grey as the system's), and a window closed no longer counts: NovaOS's information kept a closed app's room, so Apps was more than the apps open had.
- More than one form in an app. In Basic, `FORM "settings.form"` shows another of the app's forms in its window, the window its size and its title the form's; each form keeps its controls' values, the names of all its forms' controls can be used whichever is shown, a name more than one form has (a Back on each) is the one shown and shares its PROCs, and `FORM$` is the form shown. `HD/examples/apps/pages` has three. NovaOS sizes an app's window as it answers `APP_RESIZE` (1024, A1 its contents' width and height), to `EV_OPEN` too, so an app in assembler shows its forms in turn as well. The Mac editor finds a form's program by its FORM as well as its APP.
- More controls for forms, ROM 0.11: options (radio buttons, one under another), a list (rows of items, one chosen, a scroll bar when there are more than fit, the wheel scrolls it), a popup (a button whose menu opens over the rest) and a bar (progress, 0–1000). `ROM_FORMHIT` takes the form's values and tells more parts: which side of a stepper, a list's item or place on its scroll bar, an item in an open popup's menu; `ROM_FORMTEXT` (53) gives a control the program's own items; GuiRadio, GuiPopup and GuiProgress (54–56) draw them outside forms. `EV_SCROLL` gives the pointer. Both form designers have the new kinds (NovaOS's toolbox two a row). In Basic a stepper calls `Name_Down` and `Name_Up`, and for segments, options, a list or a popup `Name.Value` is the one chosen, `Name.Text` its text, and `Name.Text = "a|b|c"` its items (`CONTROL$` gave a wrong text for segments before). `HD/examples/apps/gallery` has one of each kind, in Basic and in assembler. The start-up screen shows the ROM's true version (it said 0.3).
- Memory asked for while running. ROM 0.10's MemAlloc and MemFree (calls 50, 51): a block of any size, on 16 bytes, cleared if asked, or the most there is in one; a program's from the top of its free RAM down, under the stack's room, so that the RAM after its BSS stays its own. NovaOS gives its apps theirs from the apps' memory (MemHook, 52), where no app's room is, and frees them when the app's window closes; apps' rooms now keep clear of the blocks.
- The activity monitor counts an app's blocks in its memory, and shows them in the bar among the apps'. NovaOS's information is version 3: `WI_BLOCKS` (each window's blocks' bytes, `WI_SIZE` now 52), and `NI_BLOCKS`, `NI_BLOCKCOUNT` for the blocks themselves (`BI_ADDR`, `BI_LEN`); `NI_LIST` moved to 172.
- Message boxes. ROM 0.9's Alert (call 46): a message, wrapped to its box, a title, an icon (information, warning, question, error) and up to four buttons, `"Save|Don't Save|Cancel"`, the first the default (Return), Esc the last; it waits and answers the button. A program's is drawn on the canvas, what was under it put back. NovaOS shows an app's in a window of its own (AlertHook, AlertDraw, AlertHit: calls 47–49), the app waiting. Basic: `MSGBOX "text"`, and `answer = MSGBOX("text", "Yes|No", "Title", icon)`.

### In the browser

- A drive of the server's own: in Docker, a folder mounted at `/drive` (see `compose.yaml`) is NovaOS's **Server** folder, shared by everyone who opens the page. Caddy lists its folders as JSON (`file_server browse`); the machine lists a folder when it opens it and fetches a file when it is used, so a whole HVSC costs nothing until a song is played. It is read only (writing, a new folder, deleting or moving there say no access; copying out of it fetches all of a folder), it is not kept in the browser, and new files on the server are seen when a folder is listed again. Underneath, the host has `IRemoteFolder` and `ServerFolder`, which any host could use.
- The drive is kept in the browser (IndexedDB): files saved, folders made, moved or deleted, NovaOS's settings and desktop are there the next time. Only what differs from the drive Nova 68 comes with is kept, so a newer NovaOS still comes through. **Your drive** under the machine downloads the drive as a `.zip` or starts over. Nothing is sent anywhere; another browser has a drive of its own.
- At 1280 × 720 the page is as wide as the window, and the picture as large as fits in it (it was at most 1248 pixels wide).
- Full screen works on an iPhone: Safari there gives a web page no way to ask for full screen, so the machine fills the screen by itself, with a corner ✕ to leave it (there is no Esc on a touch screen). A computer and an iPad use the real full screen as before. Added to the Home Screen the page opens with no Safari chrome at all — real full screen on an iPhone.
- Docker: `Dockerfile` and `compose.yaml` serve Nova 68 for the browser with Caddy, on port 8068 (HTTPS by setting `NOVA68_ADDRESS`); GitHub builds the image `ghcr.io/mrskutt/nova68` (`latest` from main, a version's number when it is released).
- The kept drive holds more surely: a file a program still has open is kept as far as it is written, and one closed by a reset counts as a change; what is written when the page is left is committed at once; the drive is kept after the machine stopped on an error too; what IndexedDB could not write is tried again; a file that could not be read keeps its record; a record that is not as it should be is passed over, and the page still starts; a browser whose IndexedDB never answers starts without it after 8 seconds.
- The drive's times: a zip's times are its maker's clock, which west of it lay ahead of now, so a program looked newer than its source changed after it and the old one ran. They are moved back as much, the newest now.
- Renaming only the case of a name ("Readme" to "readme") where both are there, in the browser or on Linux, says the name is taken, instead of leaving the file as "readme.renaming-…".
- The drive and the include files are served as `hd.dat` and `sdk.dat`, zips with every byte XOR `$68`, so a firewall or web filter at work that stops a file served as a zip lets them through; the page turns them back before reading them. (When one still does not come as a zip — a filter answering for the server, or cutting it short — the page says so, instead of `EOCDNotFound` when Start is pressed.)
- Docker: Caddy asks the browser to check each file again (`Cache-Control: no-cache`), so an update never mixes an old `main.js` or `hd.dat` with the new WebAssembly.
- Cmd reaches the machine: Cmd+Z, X, C, V, A, O, D and Cmd+Backspace are NovaOS's (its Edit keys, Open, Duplicate, to the Trash), and a Cmd held changes a click or a drag as on the computer; the browser keeps its other Cmd keys. On a Mac, Ctrl with a letter is the machine's too (the editor's Ctrl+Y).

### Music and sound

- A YM2149 in the sound chip, the Atari ST's: three tones, a noise and the 32-step envelope at its own clock (2 MHz), its levels 1.5 dB apart and never below 0 (a level written fast is a sample), a capacitor taking the DC away, mixed with the voices; its registers at `AUD + AUD_YM` ($FF03 3000), with its clock, volume and each channel's pan. The timer effects of ST music, SID voices, digidrums and sync buzzers, the chip does itself (`AUD_YM_FX`). YM songs now play on it, the chip itself rather than Nova's voices (the register stream's flag at $24; ROM 0.8 silences the YM when such a song stops).
- SNDH: tried on 1450 of the archive's songs (5897 on the drive): of 600 picked at random, all but three play. Init runs with the ST's VBL and TOS's 200 Hz timer C going (a player measured them, and divided by zero); GEMDOS's Malloc gives memory (a player that got 0 built its tables over the vectors); TOS's memory variables, `_sysbase` and its OS header are there, the cookie jar low in memory (players read its pointer as a word); the host's routines are at the top of RAM (players clear from `_membot`, and use the vectors' unused places); the YM answers at odd addresses (Nexus 6's player writes $FF8801); the Microwire's mask turns while it shifts (MaxYMiser's STE players waited for it). Its level is lower (it peaked on a fifth of them).
- Basic: `YM register, value`, `YM(register)`, `YM VOLUME`, `YM CLOCK` and `YM OFF` play the YM2149; the `ym` example (assembler) is ST music on it: a SID voice lead, a buzzer bass and a hi-hat.
- SNDH songs play (`.sndh`, the Atari ST's, ICE-packed or not): the host runs each song's own 68000 code as the ST did, on a 68000 of its own (a second Musashi beside the machine's CPU, `native/st68`) with 4 MB of RAM, the YM2149 (the sound chip's), the MFP's timers and their interrupts (SID voices, digidrums), the STE's DMA sound and Microwire (frames of 8-bit samples, timer A counting their ends) and the TOS calls such music makes; init with the tune, play at its rate. Its YM's and DMA's sound goes into the stream as an MP3's does, for as long as its `TIME` tag says; ↑ and ↓ choose its tunes in the player, and Info shows its tags. NovaOS shows `.sndh` files as songs.
- SID songs run on a C64 that runs on as the real one does: both CIAs' timers (the first's interrupts an IRQ, the second's an NMI), the VIC's raster interrupt, init as the program (an RSID's may never return) and a PSID's play called when the C64 waits (its driver without code in the C64, a play that never returns running on as the program). RSID songs that stopped after a second, or were silent, play (of a few tried: Captain Rock's "A tune 3", Mr Mouse's "Digihack", "Stella 2600 by Starlight"); digitized sound through the volume register is kept write by write and played as a sample on a fourth voice.
- SID songs follow the chip's envelope bug: each voice's envelope is followed cycle by cycle as the chip makes it (`SidEnvelope`, its 15-bit rate counter and exponential counter as reSID has them), and Nova's notes start and are let go where it starts and lets them go: up to 33 ms late when the counter must wrap round first, not at all when let go before, a lowered release held as long, and a gate set and cleared before the attack wraps the level round to full (Goto80's drums). Against a cycle-exact model, compared in the middle of each frame, the envelopes' difference fell from 0.097 to 0.033 and notes missed from 2.9 % to 0.1 %; voice 3's envelope reads as the chip's ($D41C).
- SID songs sound more as they did. Decay and release fall as the SID's do, fast at first and then ever slower: a short note no longer rings on for most of its decay (`AUD_ENV_CURVE`, a voice's new register; against a cycle-exact model of the SID's envelope, the difference fell from 0.128 to 0.062, the rest the SID's own delay bug). The filter's cut-off follows the 6581's curve (slowly, then steeply) unless the song says it was made for the 8580; its outputs are added as the SID's mode bits name them (low and band, a notch …: the filter's new bits 4–6, `FILTER_LOWOUT`, `FILTER_BANDOUT`, `FILTER_HIGHOUT`), and its resonance is the SID's Q. A voice that syncs or rings another runs on while it is silent, as the SID's do (a sync from a voice never keyed on was lost), and noise with another wave is silent.

### The editor on the computer

- The debugger shows a Basic program's variables by their names, as AMOS Like Basic does: whole and decimal numbers, texts, and arrays with their sizes, followed twice a second while the program runs and read again when it stops, those changed marked, filtered by name or value; the pointer resting on a variable in the program shows its value. While paused, a number is changed by a double-click on it; an array's elements open in a window of their own (indices, filter, Refresh), where a number element is changed. The compiler tells the debugger where the variables are (`BasicResult.Variables`), and the machine reads them for it (`variables` and `array` in the debugger's protocol).
- NovaOS's editor's keys (Devpac's) work in the editor on the computer too: Alt+A builds, Alt+X runs, Alt+S saves (Shift: as), Alt+F finds, Alt+N the next (Shift: the one before), Alt+G goes to a line, Alt+T and Alt+B to the top and the end, and on a Mac Ctrl+Y takes the line out. Help → Keyboard Shortcuts lists them.
- Tab is a tab, as in NovaOS's editor, not eight spaces: a file is the same whichever of the two wrote it.

## 0.6.0 (preview)

NovaOS grows up: apps in windows of their own (the editor, the form designer, Paint, the terminal, Find, Help, the activity monitor, the calculator and the music player), the Dock, the Control Panel, a file sheet, files cut, copied and pasted; forms for assembler and Basic; MOD, XM, YM, SID and MP3 songs; a tracker in the editor; and Neon Drive.

### NovaOS and its apps

- The file sheet: Open and Save As in the editor, Paint and the form designer come down from the top of the app's window, a folder browser with NovaOS's icons, Up, where it is, and to save, a name (asked before a file is replaced). It is `HD/system/files.s`, which the apps include. The editor opens other texts with it (Cmd+O, new), and the form designer opens forms and saves as (new; a form without a file asks for its name). Paint's names typed in the status line are gone.
- NovaOS: *Find in Folder* in a folder's menu (the right button on its icon, or in a folder window where there is no icon) opens Find looking in that folder.
- The activity monitor's graph is of seconds: the CPU's share of each of the last 128 seconds, a line filled under it, drawn again once a second (it drew a bar a frame, four times a second). The share is all the CPU did, from `SYS_IDLE_COUNT`: the ROM's music player, which plays in the timer's interrupt mostly while NovaOS waits, did not show before. NovaOS's information is version 2: `NI_HISTORY` is of seconds, $FF before NovaOS started.
- Paint opens PNG files (Open, or one dropped on its window), up to 640 × 512, and saves a picture whose name ends in `.png` as a PNG again. A colour NovaOS has stays that colour, the others are dithered in its cube. NovaOS's PNG reader is now `HD/system/png.s`, which NovaOS and Paint both include; NovaOS's picture windows show NovaOS's own colours exactly too (the greys were dithered), and it gathers a PNG's IDAT chunks in the file itself, 2 MB less of NovaOS's memory.
- NovaOS has Help, an app (`HD/system/apps/help.s`, in Apps): this manual, read in NovaOS. Its chapters are on the drive in `system/manual` (`tools/build_manual.py` copies them there; a test keeps them the same). The app lays out the Markdown itself, as wide as its window: headings, paragraphs with their bold, italic, code and links, lists, tables and code. Links go to their chapters and headings, or open an example's source in the editor; Contents, Back, and the chapter before and after.
- NovaOS has Find, an app (`HD/system/apps/find.s`, in Apps): files found on the drive by their names (or parts of them, `*` and `?`), or by the words in the texts, a row for each line, looked for a little each frame and shown as they are found; a row opened as a double-click would, a line in the editor at that line, or with Alt the folder it is in; a folder dropped on it the one looked in.
- NovaOS has an activity monitor, an app (`HD/system/apps/monitor.s`, in Apps): the CPU's share of each of the last 128 frames as bars, and of the last second, NovaOS's and the apps'; NovaOS and its windows, each with its kind, its app's share of the CPU and its memory, one chosen shown (brought to the front) or closed as its close button closes it; the memory, NovaOS's, the apps' and what is free.
- NovaOS has Paint, an app (`HD/system/apps/paint.s`, in Apps): pictures in NovaOS's colours, a byte a pixel, drawn with a pencil, lines, rectangles and ovals (outlined or filled), filled where they are one colour, their colours picked up again; see-through, NovaOS's greys and its colour cube to choose from; zoomed up to 16 times and scrolled; twelve steps undone and done again. Pictures are saved and opened as `.n68i` (one made elsewhere gets the nearest of NovaOS's colours; frames under each other), and exported as PNG; a `.n68i` dropped on its window opens there. New Picture (320 × 180, 640 × 360) and New Sprite (64, 32, 16).
- NovaOS has a terminal, an app (`HD/system/apps/terminal.s`, in Apps): a shell as on Linux, on the drive's files. `ls` (`-l`), `cd` (`..`, `-`), `pwd`, `mkdir` (`-p`), `rmdir`, `rm` (`-r`, `-f`), `cp` (`-r`), `mv`, `touch`, `cat`, `head` and `tail` (`-n N`), `grep` (`-i`, `-n`, `-v`), `wc`, `echo`, `open`, `edit`, `run`, `date`, `history`, `clear`, `help` and `exit`; `*` and `?` in names, quotes and `\` for spaces, `>` and `>>` into a file; Tab completes a name, Up and Down bring back lines, Ctrl+C, Ctrl+L, Ctrl+U, Ctrl+K, Cmd+V, and the wheel scrolls back through a thousand lines. A program's name runs it (`name.app`, `.n68`, `.bas`, `.s`, or an app in `system/apps`), and the terminal is there again as it was when it ends (its folder kept with its window, what it showed in `system/.terminal`). `rm` never removes the drive's top or `/system`.
- NovaOS lost an app's window as it started again (after a program, a reset or a new screen size) unless it was its first window: the window was loaded and opened, but another took its place among those shown, and the windows after it in `novaos.cfg` were read wrongly.
- The editor saves a text without a file when NovaOS makes way for a program (or the program list, or starts again): into a new file at the drive's top, `untitled.txt` or the first of `untitled 2.txt` … that is free, which its window has when it comes back.
- NovaOS has a New menu after File: Folder, Basic Program, Assembler Source and Form, which File had (File is shorter). The editor without a file (opened from Apps) is typed in, and Alt+S asks for a name in the status line and saves it there; Shift+Alt+S (Save As) saves under another name, Return again when a file has it. An app can answer `APP_RELOAD` (16) when it has made a file, so the folders show it. The editor's Save in the question as it closes now closes it, and Alt+A with changes saves and assembles at once (save_text gave back the caller's D0, not its answer).
- The Apps menu shows each app's icon before its name. The File menu is whole again: it had grown taller than the 256 lines NovaOS drew menus into, and its bottom showed whatever came after them (512 now).
- NovaOS has an Apps menu: the apps in `system/apps`, read as it opens; one chosen opens, or its window comes to the front. A Dock icon dragged over another of its kind (a favourite, or a window put away) takes its place, kept in novaos.cfg.
- The calculator is one of NovaOS's apps, in `HD/system/apps` with an icon of its own (from `HD/examples/apps/calculator`).
- The calculator is one to use: decimal numbers (the FPU's, twelve digits shown, powers of ten for the very large and small), + − × ÷ and = again, %, √, x², 1/x, +/−, a memory (MC, MR, M+, M−), C, CE and <-, what waits shown above the number, typed or pressed, Cmd+C and Cmd+V. NovaOS opens an app's window above the Dock (as high as it goes).
- NovaOS's clock shows the date too: Sun 13 Dec  15:29.
- NovaOS's form designer undoes (Cmd+Z, or the Edit menu) and does again (Shift+Cmd+Z), 32 changes back; a drag is one change.
- NovaOS: a band dragged from where there is no icon chooses those it takes in; files cut (Cmd+X) show faded until they are pasted; Move to Trash takes all those chosen; files dropped on an app are each given to it (the player takes them all).
- The form designer writes `x_form.i` beside `x.form` as it saves it: the controls' ids for assembler (`ID_PRESS equ 1`); the calculator, the controls example and the player take theirs in. The player plays the song chosen while another plays (it played the first).
- The form designer, an app (`HD/system/apps/designer.s`): a toolbox of the kinds, the form as the ROM draws it, controls put, chosen, moved and sized with the mouse or the arrows, their properties typed and their flags ticked, saved as a `.form`. A double-click on a form opens it; File → New Form makes one.
- NovaOS's editor is an app, `HD/system/apps/editor.s`, a window for each text, and NovaOS has lost the Source menu: the editor's own Text menu (Save, Assemble, Run, Find, Find Next, Find Previous, Go to Line) is in the menu bar while it is in front. Finding is new: Alt+F opens a field in the status line, the text is found as it is typed, every place it is shows lit, Return finds the next, Shift+Return the one before. New Basic Program and New Assembler Source are in the File menu. Apps have more for it: their own menu (APP_MENU, EV_MENU), Cmd and Ctrl keys and the keys held (D3 = MOD_…), double-clicks and dragging (EV_DRAG), windows that are sized and zoomed (APPF_SIZE), a window for each file (APPF_DOCS), what NovaOS keeps for them in novaos.cfg (APP_KEEP, NOS8), being asked before closing (APP_STAY), saving before a program runs (EV_LEAVE) and programs run for them (APP_RUN). The clipboard is the host's (HOST_CLIPPUT, HOST_CLIPGET), shared by all windows.
- NovaOS: a click on the menu bar right of the last menu (Source) opens nothing; it opened Source, however far right it was.
- NovaOS: more than one file is chosen with Shift (from one to another) and Cmd (one more or one less) with a click, or Cmd+A; they are dragged, cut, copied and pasted together. A click on one of them keeps them chosen to be dragged; let go without dragging, it alone is.
- NovaOS: files and folders are cut, copied and pasted: Cmd+X, Cmd+C and Cmd+V (the Edit menu, and Cut, Copy and Paste in the menus at the pointer) with a folder window in front. Pasted, a copy keeps its name, or gets "copy" where the name is taken; a cut one is moved and then forgotten; a folder never goes into itself.
- NovaOS: folder windows have back and forward buttons (Cmd+[ and Cmd+], *File → Back* and *Forward*): each window keeps its way, eight folders long, and a new way forgets what was ahead. With nowhere to go back to, back goes up a folder as before.
- NovaOS: in the Control Panel, a click on the picture tube's or the monitor's name opens a list of all of them, the one chosen checked; let go on one, or click it. The arrows still step.
- NovaOS: rounded corners keep their edge, going round them instead of leaving a notch (windows, menus, buttons, the Dock), and a row of segments is rounded as one button, its chosen segment on the accent edge to edge.
- NovaOS: the Dock can hide (*Dock: Auto-hide* in the Control Panel), sliding out when the pointer reaches the bottom of the screen, and while a window goes into it or its menu is open. The Control Panel is tighter and opens above the Dock, so that all of it can be reached on 640 × 360. `novaos.cfg` is NOS7.
- NovaOS has a Dock, as on the Mac, at the bottom of the screen: the drive, favourites (drag a file or folder onto it; *Remove from Dock* in its menu), the windows put away and the Trash, which has moved there from the desktop. A window's new yellow button, Cmd+M or *File → Minimize* puts it away: it glides into the Dock, scaled by the blitter, and is shown there small; a click brings it back the same way. An icon's name shows above it when it is pointed at. Zoomed windows stop above the Dock. The favourites and the windows put away are kept in `novaos.cfg` (now NOS6; NOS5 is still read).
- NovaOS: an icon chosen on the desktop has a soft, rounded square behind it, a shade darker than the desktop there, instead of a near black one.
- NovaOS: the right button (or Ctrl+click) opens a menu at the pointer for what is under it: a file's (Open, Open as Text, Build and Run for a source, Use as Desktop Picture for a picture, Rename, Duplicate, Move to Trash), a folder's empty space (New Folder, new sources, the views), a text's (Cut, Copy, Paste, Select All, Assemble, Run, Save), a title bar's, the desktop's and the Trash's. Pressed, moved and let go on an item, or let go in place and clicked.
- NovaOS's editor chooses text (dragging, a double-click for a word, Shift with a click or the moving keys), cuts, copies and pastes it (Cmd+X, C, V, and Cmd+A for all), and undoes as far back as it goes (Cmd+Z; Shift+Cmd+Z again), what was typed in one go at once; finding chooses what it finds. A new Edit menu has the same, and Source → New Basic Program and New Assembler Source start a program that runs, beside its own program name. Shift with the arrows now chooses, as in other editors, instead of jumping.
- NovaOS's text windows are an editor, with Devpac's keys: Alt+A assembles (saved first, its errors shown and Show Line takes the cursor to the first), Alt+X runs, Alt+S saves, Alt+F and Alt+N find, Alt+G goes to a line, Alt+T and Alt+B to the top and the end, Ctrl+Y takes a line out, Shift with the arrows to a line's ends and by pages. Return keeps the indent. A status line tells the line and column, a star after the name tells of changes, closing asks to save them, and they are saved before a program runs. A new Source menu has the same, and the menus show their keys. Windows are drawn about four times as fast (a long at a time), so typing keeps up with every frame.
- NovaOS's Control Panel sets the screen's size: 640 × 360, 1280 × 720 or 640 × 480. NovaOS starts again in it, with everything made anew for the screen and its windows where they were; in the larger sizes there is more room, the letters and icons as they are.
- NovaOS has a Control Panel: six desktop colours, a desktop picture (a PNG or `.n68i` dragged onto its little desktop, or File → Use as Desktop Picture; large ones cover the screen, small ones are tiled), eight accent colours, the double-click's speed, the picture tube (the host's choice, off, or its five looks) and a monitor round the picture. The tube and the monitor stay for the programs it starts. The settings are kept in novaos.cfg.
- NovaOS builds and runs Basic programs and assembler sources: a double-click on a `.bas` or a `.s` builds it into the program beside it, when that is older, and starts it (with Cmd, Ctrl or Alt it is shown as text). Its errors are shown in a window, and Show Line opens the source at the first one, lit. File → Build and Run does the same, and File → Open as Text shows any file as text.
- NovaOS handles files: New Folder, Rename (F2, or a slower second click on a name, edited where it is), Duplicate, and icons dragged onto another folder are copied there (moved with Cmd or Ctrl). A Trash on the desktop takes what is dragged to it or sent with Move to Trash; Empty Trash erases it for good after asking. Windows go with a folder that is renamed or moved, and nothing is ever replaced.
- NovaOS's scroll bars take the mouse: the thumb is dragged, and a click above or below it moves a page, again and again while held until the thumb reaches the pointer. Before, only the wheel and the keys scrolled.
- NovaOS shows pictures and plays songs. A double-click on a PNG (any bit depth and colour type, unpacked by NovaOS's own inflate in 68040 assembler) or a `.n68i` (any of its four formats) shows it in a window, as large as fits and dithered into a cube of 180 colours, on a checked ground where it is see-through. A `.n68s` plays in a little player that shows its position and a light for each channel that sounds, with Stop and Play. The web version's drive has the examples' pictures and sources as well, for NovaOS to open.
- NovaOS opens a folder in the same window, with a back button in the title bar to go up again; **View → Folders in New Windows** opens each in a window of its own, as before, and Cmd, Ctrl or Alt with the double-click does the other. The setting is kept in novaos.cfg.
- NovaOS shows texts (sources, Basic, notes and other files that are not pictures or music) in windows with their lines numbered, each letter the same width, tabs every eighth column, scrolled with the wheel, the arrows, Page Up and Down, Home and End. The green button or a double-click on the title bar makes a window as large as the screen and back. View shows a folder as icons or as a list with each file's size and time. Its font reads UTF-8 and has å, ä, ö, Å, Ä, Ö, é and ü; dashes, quotes and the like become their nearest. The file interface's DIRINFO gives the local time.
- NovaOS (`examples/system`), a desktop for Nova 68 in 68040 assembler, started by the ROM when the machine starts without a program (Shift: the program list): a menu bar with menus and a clock, the drive on the desktop, and windows onto its folders with icons for each kind of file, dragged by their title bars, sized from their corner, scrolled with the wheel, brought forward with a click and closed with their red button; the arrows, Return and Backspace work in the front window. A double-click opens a folder in a window of its own or starts a program, and NovaOS comes back with its windows as they were when the program ends. Each window keeps its own picture and the blitter puts the screen together; the screen's size comes from the video chip.

### Music and sound

- MP3: the host decodes it (NLayer) and the sound chip plays it through its stream; the CPU does nothing. HOST_SONG gives an `N68P` header with a ring after it, the ROM's MusicPlay (ROM 0.6) asks the host to play it (HOST_SOUNDPLAY, SOUNDPOS, SOUNDSTOP), and the host fills each half of the ring as the chip finishes it. NovaOS's player plays MP3s (their ID3 title and artist in Info, "1:23 of 4:56" on its display), and so does anything that plays songs through the ROM. A program that starts now stops the song first.
- The player has a display (the song, where it is, how long it has played, its channels' lights), Add... (the drive's folders shown in it: a double-click on a song adds it, Add All the folder's songs) and four views: List, Info, Scope (the wave heard, held still where it rises) and Spectrum (32 bands, from a 512-point FFT of what is heard, as a stereo's display shows them). Tab goes to the next view. It asks for 8 MB for its song, not 32: the largest of the songs tried is 1.7 MB as an `.n68s`.
- The sound chip copies what is heard into a ring in RAM for a program that asks (AUD_TAP_ADDR, AUD_TAP_FRAMES, AUD_TAP_POS): 16-bit samples, both sides together, for a scope or a spectrum.
- The player shows what a song's file says about itself (List | Info): its kind, title, author, comment, year, the tracker it was made with, its instruments' or samples' names. The host reads it (HOST_SONGINFO, 21; Nova68.Music.SongFiles.Info).
- NovaOS's music player is an app now (`HD/system/apps/player.s`), no longer a part of NovaOS: a double-click on a song opens it, or brings it to the front, and gives it the song; songs and folders dropped on it are given to it the same way. It plays, lists and shows as before, and Space, ← and → play or stop, go back and go forward. For it, apps have more: `EV_FILE` (a file opened with the app, or dropped on its window), `EV_SCROLL` (the wheel), a title the app may change, and a room as large as the app takes, with `APP_MEMORY` in the header asking for memory after its BSS that is not cleared (the player's 32 MB for its song). The header has grown by that long: the example apps are built again.
- C64 SID songs play too (`.sid`, PSID and most RSID, as HVSC has them): the host runs each song's own player on a 6502 of its own in as much of a C64 as such players use, and puts the SID's three voices on Nova's, made after them (waves and their combinations, ring and sync, ADSR, filter). A song is as long as HVSC's `Songlengths.md5` says, when it is there.
- The sound comes back when its sound card goes away and another is there (a TV on an HDMI switch set to another input): a queue that has not been played for half a second is taken as a lost sound card, and the sound is opened again on the one there is then; without one, it is tried again each second. The tracker no longer hangs waiting for a queue that is never played.
- NovaOS has one music player with a list: a double-click on a song plays it and puts the songs of its folder on the list, the next playing when one ends; << and >> go back and forward, a click on a name plays it, the wheel scrolls the list, and songs or folders dropped on the player are added to it. Every song plays once now, so that the list goes on.
- YM songs from the Atari ST play too (`.ym`: YM2, YM3, YM5 and YM6, packed by LHA or not): the host makes each a register stream, the ROM player's new second kind of song, which writes Nova's voices frame by frame. The YM2149's channels become a square, a noise and a sample voice each; its envelope is followed, a buzzer becomes a saw or a triangle, and YM5/YM6's digidrums, SID voices and sync buzzers are played.
- MOD and XM files play as they are, and tracker songs (`.amostrk`) without converting them first: a double-click in NovaOS, or `TRACK LOAD "song.xm"` in Basic. The host makes each an `.n68s` as it is loaded, through a new host command, SONG (17), which any program can use; the MOD and XM readers are AMOS Like Basic's, with the samples kept in memory.
- NovaOS plays songs larger than 1 MB (samples from an XM, say): the song that plays is read whole into a buffer of its own, up to 32 MB. It read only the first megabyte, and such a song was silent.
- The tracker library's **808 Kick** is one: on C-3 a short, hard start at 156 Hz falling within a tenth of a second to a 49 Hz boom, gone after about a third of a second (it rang at 131 Hz for over half a second, from 523 Hz, and sounded like a cowbell). *Acid Sunrise* plays it on C-3 (it was C-4) and *Neon Drive* a little louder; both songs, their `.n68s` and the Neon Drive game are made again.
- A tracker in the editor (Music → Tracker…, the toolbar, or an `.amostrk` from the project folder): the tracker of AMOS Like Basic, with patterns, the order list and each channel's own order, instruments, undo, scopes and a library of 70 ready-made instruments. Songs go both ways between it and AMOS Like Basic.
- What the tracker plays is what a program plays: a Nova 68 of its own in the editor, without a picture, whose ROM plays the song with its 68k player. Changes while it plays are heard at once; a channel can be muted; notes are tried out exactly as the song would play them.
- Its instrument page is a synth's front panel: wooden cheeks, an LCD with the instrument's name, the scope, sections in the order the sound flows, knobs with a ring of LEDs, buttons with LEDs, faders for the envelope, green screens for the graphs, and a keyboard to play with the mouse.
- Save writes the song and beside it the `.n68s` that Basic's TRACK LOAD and the ROM's MusicPlay play.
- The sound chip keeps each voice's level and latest samples for meters and scopes (it changes nothing in the sound).
- The tracker saves a song as a WAV file (File → Save as WAV…), played once by the ROM as fast as the machine can.
- "Neon Drive" (`examples/asm/music/neon_drive.amostrk`, made by `make_neon.py`): an eighties synth song in A minor at 112 BPM, with a rolling bass in sixteenths, strings over a warm pad, a high arpeggio with a dotted echo, a supersaw chorus and a sync lead solo, all from the tracker's library.

### The machine, the ROM and the SDK

- The machine counts the cycles the CPU waits in `STOP` for an interrupt: `SYS_IDLE_COUNT` ($FF00 0034). What the CPU did in a time is the rest of that time's cycles, interrupt routines included, wherever they came.
- Apps can open a text at a line: `APP_LINE` (512) with `APP_EDIT`, A1 the line.
- The host keeps the folder last listed by HOST_DIRINFO for two seconds, while it does not change and nothing is written: a program asks for a folder's entries one at a time, and each was a new listing of the whole folder. Large folders open faster in NovaOS, and Find looks through some 5000 files a second.
- More apps fit at once: the apps' rooms share all the RAM NovaOS does not take, up to the stack's last megabyte (some 95 MB at 640 × 360, 85 MB at 1280 × 720), not 44 MB; the player's 32 MB for its song left only 12 MB for the rest.
- NovaOS tells apps about itself: `EV_OPEN` gives the address of its information (`NI_…` in `nova68.i`), kept up to date: the CPU's share of each frame and second, measured with the beam and the frame counter as NovaOS waits for a frame and around each app's call, its memory, the apps' pool, and each window's kind, title, room and share. Apps can bring a window to the front (`APP_FRONT`, 256) and close one as its close button does (`APP_QUIT`, 128).
- System ROM 0.5: GfxCanvasGet (43) gives the canvas's address, its bytes a line, its width and height, so that a program or an app draws on it itself, or with the blitter (Paint draws its picture so).
- Apps can ask NovaOS to open a file or folder as a double-click would (`APP_OPEN`, 32) or a file as text in the editor (`APP_EDIT`, 64).
- The quick reference in the manual has the SDK's names as they are now (forms, app menus and events, the host's clipboard calls).
- Basic apps: a control's text and value by its name, `Answer.Text = "Hello"`, `IF Loud.Value THEN …` (as CONTROL TEXT, CONTROL VALUE and CONTROL(id)).
- Basic apps are typed into: a field pressed has the cursor, PROC Name_Change after each change, PROC Name_Enter at Return, CONTROL$(id) its text; the other keys come to PROC Key(C%, K%), and KEYCODE("Esc") names a key. `HD/examples/apps/greeter` is one.
- Apps in Basic: `APP "x.form"` makes a program an app whose window is its form; its controls are constants (`ID_NAME`, read from the form), a press calls `PROC Name_Click`, `CONTROL TEXT`, `CONTROL VALUE` and `CONTROL(id)` change and read them, `PROC Tick` comes every frame, `END` closes the window. Its strings and arrays are in its own room, so several are open at once. `HD/examples/apps/counter` is one.
- An app's source builds into an `.app` (the host names it so when the program starts with "NAPP"), which NovaOS opens; an `.app` newer than its source is up to date. A `.n68` built before that is an app opens as one.
- Forms: a window's controls in a file (`.form`) that the ROM draws and says what was pressed in (ROM 0.4: FormDraw, FormHit, FormFind, calls 40–42), the same for assembler and Basic; the form designer will make them, and `tools/form.py` writes and shows them until then. The calculator, the controls example and the player are laid out by their forms.
- Apps have icons of their own: `APP_ICON` in the header (offset 24) points to 32 × 32 pixels in NovaOS's palette, which NovaOS shows for the app's file in folder windows (a small one made of it in lists), in the Dock and while it is dragged. The player has one, a white note on purple, drawn by `make_assets.py`. The header has grown again: the example apps are built again.
- Apps say which files they open: `APP_TYPES` in the header (offset 20) points to their extensions. A double-click on a file opens the first app in `system/apps/` that lists its extension, and gives it the file; the folder is read each time, so a new app there works at once. The player opens songs so, and NovaOS no longer knows of it. The header has grown again: the example apps are built again.
- Apps: programs (`.app`) that NovaOS runs in a window of their own, beside its other windows. NovaOS loads each into a room of its own (the ROM's new LoadAt moves it there) and calls it with what happens: opened, drawn, pressed, a frame gone, closed; it draws with the ROM's controls. Keys typed with an app's window in front are the app's (those with Cmd or Ctrl stay NovaOS's), and a double-click on an app's source builds it and opens it in its window. `HD/examples/apps` has two: controls, and a calculator to start your own from. The key codes (`KEY_…`) are in `nova68.i` now.
- System ROM 0.3: drawing and NovaOS's controls for programs (calls 23–38): a canvas and its clip, filled rectangles and frames, NovaOS's proportional text and its width, pictures, and its controls (buttons, segments, checkboxes, sliders, text fields, list rows, steppers, and a hit test), in a theme of colours. The first step towards apps that run in NovaOS's windows.
- The host interface has BUILD (15) and BUILT (16): a program asks for a source to be built, and the machine builds it between time slices, the CPU lent out (`Cpu.Lend`), since the Basic compiler may need a machine of its own for its TRACK SFX sounds. The machine carries on exactly as before. The desktop app and the web page give the host their compilers.
- The host interface has MKDIR (11), RENAME (12, which also moves), COPY (13, folders with all in them) and DELETE (14), and the error −9 for a name that is taken. None of them replaces anything, and none reaches outside the drive.
- A program that draws its own pointer sets `INP_HIDEPOINTER` in INP_CTRL (in Basic `POINTER OFF`, and `POINTER ON` again), and the machine's window and the web page hide the computer's pointer over the picture. NovaOS does, so only its pointer shows. The ROM clears it before each program.
- The ROM: Run (function 22) starts a program instead of the caller and starts the caller again when it ends, telling it how the other ended. The ROM boots NovaOS when the drive has it. Between programs it now also turns off sprites, tile layers, the line list and the scroll.
- The file interface: DIRINFO (9) lists every file of a folder with its size and time; TIME (10) gives the computer's clock and date.

### The editor and the machine's window

- The editor's form designer lists a control's events (a field's Change, Enter and Click; the form's Tick and Key), a ✓ by those with code; a double-click on one goes to its PROC, made if it is not there.
- The editor on the computer has a form designer, as Visual Basic's: Graphics → Form Designer (or a `.form` from the project folder); a double-click on a control goes to its code, `PROC Name_Click` made in the Basic program whose window the form is. Forms are read and written by `Nova68.Core.FormFile`.
- Apps in the editor on the computer: Run builds an app's source into an `.app` and starts NovaOS with it opened (the ROM starts NovaOS for an `.app`; NovaOS from a copy of HD's system folder when the app's folder has none); NovaOS tells the host where it loaded the app (HOST_APPLOADED, 20), and the debugger moves the app's lines and breakpoints there.
- The machine's window opens as it was last closed: its size, its place (when that is on a screen still) and its scaling, kept in `window.json` beside `crt.json`.
- The machine's window takes the picture's shape, 16:9 or 4:3, when the picture changes, and keeps it when it is sized by hand; pixel perfect, it becomes whole times the picture's size a moment after, so that no black is left round the picture. With a monitor round the picture, stretched, or in full screen, the window is free.
- F12 resets softly (the memory kept) and Shift+F12 hard, as when the machine is switched on (the memory cleared); the web page's Reset button with Shift too. `SYS_RESET` ($FF00 0030) tells which: 0 switched on or a hard reset, 1 a reset. NovaOS has **Save Desktop**, as on the Atari: the windows kept in `desktop.inf`, opened so when the machine is switched on or reset hard; after F12 or a program they are as they were last, now kept whenever they change.
- The web page has the monitors round the picture: the Monitor button goes through the C64's, the Atari's, the TV and the VGA monitor, a program's `VID_FRAME` (`SCREEN FRAME`) is followed as in the app, and `?frame=TV` chooses one. The browser draws them (monitor.js, from the app's drawing) at the page's size, under and over the picture, so they are as sharp in full screen.
- Saved states: F5 in the machine's window keeps the whole machine (the CPU and its FPU, the memory in use, the chips, the sprites and the line list, the sound's voices, envelopes, filters, echoes and reverb, the timer, the blitter and the open files' places), and F9 goes back to it; the program carries on exactly as it did, picture and sound alike. One state for each program is kept in a file, so it is there after a restart. The debugger's **Save state** and **Load state** do the same, also in the middle of a frame. A state is about 0.5–1 MB, packed, and takes a few hundredths of a second to save or load; one from another version is refused, and a damaged one leaves the machine as it was.
- Screenshots and recordings in the machine's window: Cmd+S saves the picture as shown (tube and monitor included) as a PNG in *Pictures/Nova 68*; Cmd+R records every frame with its sound until pressed again, and the recording becomes an MP4 in *Movies/Nova 68*, sharp pixels at 1280 × 720. It is written as a QuickTime movie (Photo-JPEG and 16-bit sound) on the other cores while the machine runs, then made into H.264 by ffmpeg or a Mac's avconvert; without either the `.mov` stays.
- Cmd+G records an animated GIF: 30 pictures a second of the machine's own pixels, larger by whole times to about 360 rows, looping. Each picture is only the box round what changed, the unchanged pixels see-through, and a picture like the one before only lasts longer; up to 255 colours come out exactly, more are reduced to 255 by median cut, the whole picture at once so that a still one stays still.
- The README shows Greenwood and the Overdrive demo moving, as GIFs recorded in the machine: `tools/readme_gifs.cs` makes them again (a bot plays Greenwood, finding the jumps that bring Pip through unhurt).
- A monitor round the picture, from AMOS Like Basic: a C64 monitor, an Atari monitor, a wooden TV or a VGA monitor, drawn at the window's size with its glass the shape of the picture; the picture tube effect falls on the glass only. Cmd+B in the machine's window goes through them, the CRT Settings choose one (or a PNG of your own with a see-through glass), and a program asks with `SCREEN FRAME "TV"` in Basic or `VID_FRAME` in assembler. Exported apps take Skia along to draw it.

### Examples and the drive

- The machine's drive is the folder `HD`: NovaOS in `HD/system`, the examples in `HD/examples` (`asm`, `basic`), and room beside them for anything of your own. The app looks for `HD` beside it, the editor's Open Example in `HD/examples`, the release packages carry `HD`, and the web page's drive is `hd.zip`; links with `?run=asm/…` still find their program. NovaOS leaves out a kept window whose folder is gone.
- The `planes` example's planes are see-through: its line list works out all eight colours on every line as the planes laid over the sky, each covering only part of what is behind, so the mountains show through the hills and both through the forest as they scroll. The manual's Bitplanes section says how the palette decides what an overlap looks like.
- "Neon Drive" (`examples/asm/neondrive`), a racing game through a synthwave evening: the road drawn line by line by the line list from an atlas of the road at 400 widths, with hills that hide what is behind them, curves that bend the road and pull the car outwards, stripes and a neon grid that fade into the haze, and palms, lamps, signs, pyramids and the traffic as sprites scaled to their distance, cut off by the line list where a hill hides their foot. A countdown, checkpoints that give more time, overtaking, crashes that spin the car, an engine whose note follows the speed, and the song "Neon Drive" from the tracker. All its graphics and the road come from `make_assets.py`; it uses about a fifth of a frame. In the README as a GIF, and on the web page.
- Greenwood has three levels: the morning (as before), the dusk and the night, each in its own light, the dusk and night palettes and skies worked out from the day's (the glows, the lamps, the hearts and the HUD keep theirs; Pip and the creatures change half as much as the forest). A door ends each level, with "ON INTO THE WOOD!" and the level's name shown as the next begins; the score and the hearts go on. In the dusk come big mushrooms that throw Pip about five tiles up, seven and a half with jump held, over thorns and pits and up walls; the night has more bees and harder leaps.

### Fixed

- Fixed: NovaOS's back and forward arrows lost their way. With nothing before (a window opened in a folder, or after NovaOS started again) back went up a folder but put it after, so back again came down again; now it goes before, and back goes on up. A folder renamed or moved is followed on the way too, and one that is gone is taken off it.
- Fixed: a PNG whose data was in several IDAT chunks did not always open: inflate compared a back-reference's length with the upper half of a register it had not cleared.
- Fixed: the web's NovaOS had no apps, icons, forms, manual or tracker songs: its drive took only programs, songs, pictures and sources. It takes all of `HD/system` and `HD/examples` now.

## 0.5.0 (preview)

Colours along the line and Spectrum 512, 24-bit colour and bitplanes, a picture format for assembler, a project folder and a toolbar in the editor, and the manual as a book to print.

### Video

- 24-bit colour: modes 7 (640 × 360) and 8 (640 × 480) in RGB888, three bytes a pixel; the blitter fills, copies, masks and blends in it (`BLT_RGB888`). The palette modes and RGB565 are as before.
- Bitplanes: with `VID_CTRL_PLANES` the bitmap of a palette mode is read as bitplanes one after the other in memory (plane k = bit k of the colour), 1–8 of them (`VID_PLANES`), each with its own scroll and address if wanted (`VID_PLANESCROLL`, `VID_PLANEADDR`), the scroll pixel by pixel within a byte. Without the bit, the bitmap is a byte a pixel as always.
- `VID_SCROLLX` and `VID_MODULO` for every bitmap mode: the screen a window on a larger picture, panned pixel by pixel; the line list can change them line by line.
- Colours that change along a line, as on the Atari ST: a palette or backdrop write lands where the beam is on its line, and `VID_BEAM_X` reads that place. The line list's `COP_HPOS` makes its next entries happen at a place on the line, at no cost to the CPU; any register can change there. Lines with such changes are drawn in pieces; the sprites on a line are found once a line, which makes every frame a little quicker. The line list may have 65,536 entries a frame.

### Examples

- `spectrum`: Spectrum 512, the Atari ST trick. A 16-colour bitplane picture shows over 13,000 colours: the CPU follows the beam and gives every 32 pixels of every line their own 16. Space shows the same picture in 16 colours. `make_picture.py` ray-traces the picture and picks the colours.
- `chunky`: copper chunky, a plasma in 24-bit colour with no bitmap, the backdrop changed every eight pixels along every line.
- `planes` (three silhouettes in bitplanes of their own, each scrolled at its own speed) and `truecolour` (a sunset in 24 bits, panned with the scroll and the modulo).
- Overdrive's fifth part, the raster tube: a lit tube of rasters across the screen and the scroller wrapped round it, rolling and sweeping in a slow, tall wave. Space or the left mouse button goes on to the next part. Its rotozoomer now runs along a loop of calm colours (`calm.i`, made by `make_palette.py`).

### Pictures for assembler

- The `.n68i` picture: a header (format, size, frames, the palette's first colour and count, where the pixels are), the palette, and the frames in the machine's own format: a byte a pixel, bitplanes, RGB565 or RGB888. `nova68.i` names its fields (`IMG_*`, `IMGF_*`), so `incbin` and a few lines show it.
- The sprite editor opens and saves it, the preview shows it, Basic's SPRITE/IMAGE/TILE LOAD read it, the sprite editor finds a program's `incbin "….n68i"`, and `nova68-convert picture.png --format 8|planes|16|24` makes one.

### The editor on the computer

- A toolbar: New, Open, Folder, Save; Run (Continue), Build, Stop; Pause, Step, Over, Frame, Break; the sprite and map editors, the palette and the profiler. The buttons that do nothing right now are greyed out.
- A project folder (File → Open Folder…): its files as a tree on the left, remembered. Source and text open in tabs; the rest in a preview: pictures (with zoom), Markdown drawn, a PDF's first page, a WAV's wave, a program's sizes with Run, a map with Open in the Map Editor, and other files as text or hex.
- A sprite editor (Graphics → Sprite Editor…): pictures drawn pixel by pixel with pencil, line, box, ellipse, fill and picker, mirrored if wanted; frames of a sheet, played as an animation, copied, flipped and moved; undo; up to 2048 pixels each way. It lists the pictures a program loads and opens them with their frame size, and saves PNG or `.n68i`.
- A map editor (Graphics → Map Editor…): levels drawn with a tileset's tiles, resized, saved as the `.amosmap` that MAP LOAD reads.
- Zoom in the preview and in both editors (−, +, Fit, 1:1, the keys, Cmd/Ctrl with the wheel).
- SVG drawings in the previews: the manual's figures in Markdown, and `.svg` files in the project folder, sharp at twice their size (with Svg.Skia, MIT).

### The assembler

- `move16 (Ax)+,(Ay)+`, the 68040's copy of 16 bytes at once, as rmac assembles it.

### The manual

- A book for A4, to print on both sides and bind: a cover and a back, contents with page numbers, part pages, chapters on right-hand pages, the page number with the part or chapter in the outer corner, a wider inner margin, and page references after the links inside it.
- 14 figures: the memory map, the modes to scale, how a pixel becomes a colour, bitplanes, the layers, scrolling, the beam, sprites, tiles, the blitter, the 68040's registers and more.
- More in the video and blitter chapters (the modes and which to choose, each pixel format with code, bitplanes; how the blitter works, waiting for it, clearing a screen as fast as possible, measured, bobs, scrolling, blending) and new chapters: The 68040 in brief, Recipes, a Quick reference made from the SDK, and a Glossary.

## 0.4.0 (preview)

A platform game in assembler, the picture tube effect, and Nova 68 for the web as a package of its own.

### Examples

- Greenwood, a platform game in assembler (`examples/asm/greenwood`): Pip the gnome in a forest of many layers (a sky from the line list, mountains, pines and a far forest blitted at their own speeds, trees behind with shafts of light, the playfield, ferns and leaves in front), beetles and bees to stomp, acorns, lanterns to start again from, and its own tune. Its graphics and level are drawn by `make_assets.py`, its tune by `make_song.py`. On the web: `?run=asm/greenwood/greenwood.n68`.

### The picture tube effect

- As AMOS Like Basic's `SCREEN CRT`: scanlines, a curved glass, the phosphor's stripes, darker corners and soft pixels, in its five looks (Standard, Subtle, Arcade monitor, Old TV, Sharp and flat).
- Cmd+T (Ctrl+T) in the machine's window goes through the looks and off, remembered. It is worked out on the CPU from tables, a couple of milliseconds a frame.
- View → CRT Settings… in the editor: a slider for each part and the looks; an open machine window follows at once. The look as a `SCREEN CRT` line to copy.
- Programs can ask for a look: `SCREEN CRT on [, scanlines, curvature, mask, vignette, brightness, softness]` in Basic, and the `VID_CRT` registers in assembler. The program's wish wins until Cmd+T; a reset gives the choice back.
- On the web page: the same, as a WebGL shader, with the CRT button, the CRT settings and `?crt=Old TV`.

### The web

- `Nova68-<version>-web.zip` in the release: the web version to put on any web server (`SERVING.txt` tells how). Sound needs HTTPS or localhost; the page says so when it has none.

### The rest

- The tests check that the demo, Overdrive and Greenwood are what rmac builds.

## 0.3.0 (preview)

Nova 68 runs in the browser, the editor shows where a program spends its frame, and the old raster trick works.

### In the browser

- Nova 68 at [mrskutt.github.io/Nova68](https://mrskutt.github.io/Nova68/): the machine built to WebAssembly (Musashi with emscripten, the C# ahead of time), with all the examples to choose from in the ROM's list, the picture in a canvas, the sound in an AudioWorklet, and the keys, the mouse and game pads.
- Own programs can be dropped on the page or opened: a `.n68`, or a `.s` or `.bas`, which is built in the browser first, with the files given with it.
- Links straight to an example: `?run=asm/overdrive/overdrive.n68`.
- `tools/serve_web.sh` builds it and serves it locally; a workflow publishes it on GitHub Pages.

### The editor on the computer

- A profiler (Debug → Profiler…, Shift+Cmd+R): the frame split between the program, the ROM and the time left to wait; the cycles per frame of each routine and each source line (Basic lines in Basic), live; and the busy lines tinted in the code. The machine counts the cycles of every instruction.

### The machine

- Raster timing as on the Atari ST: the palette and the backdrop change on the line the beam is on when the CPU writes them, so a routine that changes colour 0 while it runs leaves a band as tall as its time. The other registers are read once a frame, so double buffering does not tear. `VID_BEAM` reads the line.

### Examples

- `raster`: three routines change the background colour while they run, and the bands show how long each takes; the music's interrupt makes the edges move.
- The demo and Overdrive use the classic demo font of the late 1980s again; the font drawn for Nova 68 is kept as `nova_font.png` (`make_data.py nova_font.png` puts it back). Overdrive changes its colours just after the vertical blank.

### Fixes

- macOS: the whole `Nova68.app` is signed (ad hoc), so macOS no longer calls the downloaded app damaged.
- Nova 68 Basic: a `SAM PLAY` or `SAM LOOP` whose WAV file is missing is reported on its line instead of stopping the compiler.

## 0.2.0 (preview)

The editor helps in the code, programs become apps, the ROM lists the drive, and there is a whole game, a demo that pushes the machine, and a manual.

### The editor on the computer

- Completion: after two letters a list shows what fits, with what each does, in assembler and in Basic.
- Hover help: the word under the pointer described: an instruction with its syntax and 68040 cycles (as Nova 68 counts them), a register of the hardware or a ROM call, a Basic command or function, or the program's own name. F1 shows the same for the word at the caret.
- A Help menu: the manual, help on the word, the keyboard shortcuts, links to GitHub, the releases and reporting a problem, and About.
- The debugger changes registers and memory (also the chips' registers) while the program is stopped.
- File → Export as App…: a program as an app of its own for this computer; on macOS a Name.app.
- Build → Start the Machine: the machine with the ROM's program list.

### Nova 68 Basic

- Effects in braces in PLAY melodies, as in AMOS Like Basic: `{WAVE PULSE; VIBRATO 20, 6}`, `{ARP 0 4 7}`, `{SWEEP 4000, 1500}`, `{FADE 0, 2000}` and the rest.
- TRACK SFX: the instruments of a tracker sound bank as sound effects, recorded by the compiler with the ROM's player, so they sound exactly as in the tracker.
- Programs whose code is longer than 32 KB work: the compiler makes them with 32-bit branches by itself.

### The machine and the ROM

- The system ROM (0.2) lists the drive's folders and programs to choose from with the keys, and comes back to the list when a program ends. A program starts in its own folder.
- Started without a program the machine shows the examples; a program dropped on its window starts at once.
- The file interface: DIRENTRY lists a folder, SETDIR sets the current folder.
- The tracker player keeps the program's FPU flags (FPSR) over its interrupt.

### Examples and documentation

- Nova Blaster, a shoot'em up in Nova 68 Basic (`examples/basic/blaster`).
- Overdrive, a demo that pushes the machine: 4096 stars, a plasma computed by the CPU under all 256 sprites, a rotozoomer and a flat-shaded vector object, all at 60 frames a second, with its own tune (`examples/asm/overdrive`).
- The manual: one book about everything, as chapters in `docs/manual` and as `docs/Nova 68 - Manual.pdf`, built by `tools/build_manual.py`.
- The SDK and the manual list more quirks of rmac: `ds.d` reserves 16 bytes, FPU constants need a decimal point, and how `moveq` treats 128–255.

## 0.1.0 (preview)

The first release: the whole machine, its tools and Nova 68 Basic. Things may still change before 1.0.

### The machine

- A 68040 with FPU at 100 MHz (Musashi, with the 68881's transcendental instructions added), 128 MB of RAM and a system ROM with text, files, a program loader and a tracker player.
- Video: modes from 320 × 180 to 1280 × 720 in 16:9 and 320 × 240 and 640 × 480 in 4:3, a bitmap, two tile layers, 256 sprites with zoom, rotation and alpha, a line list ("copper") that changes any register on any line, and a pixel-exact sprite collision test.
- A blitter for fills and copies with scaling, flips, a mask colour and alpha.
- Sound: 32 voices with the synth of AMOS Like Basic (two oscillators, filter, envelopes, LFOs, echo, samples), a reverb, a delay and streamed sound; a timer clocked by the audio.
- Input: keyboard, typed text, the mouse and four game controllers.
- The window: full screen, three kinds of scaling, and F12 to reset.
- An icon, and on macOS a real app, Nova68.app.

### Tools

- A built-in 68k assembler that gives the same bytes as rmac (`nova68-asm`), and a converter for tracker songs from AMOS Like Basic (`nova68-convert`).
- An editor with themes, syntax colouring for assembler and Basic, errors in the code, and a debugger with breakpoints, steps, registers, disassembly, memory, and the sprites and the palette.

### Nova 68 Basic

The language of AMOS Like Basic, compiled to 68k code: procedures and recursion, texts, arrays, DATA, SELECT CASE and assembler inside Basic; drawing, screens and double buffering, sprites, bobs, tile layers and maps from the map editor, collisions and sprite groups; the keyboard, controllers and the mouse; sound effects, samples, synth music and tracker songs; files and ON ERROR.

Not yet: effects in braces in PLAY melodies, and TRACK SFX.

### Examples

Ten in assembler, among them an oldskool demo, and fourteen in Basic.
