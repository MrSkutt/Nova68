using System.Buffers.Binary;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// The file and host interface at $FF05 0000. A folder on the host computer is mounted
/// as a drive, and the program reaches it with simple commands. Paths cannot
/// point out of the folder. See docs/manual/26-system.md.
/// </summary>
/// <remarks>
/// The command runs as soon as it is written to <see cref="Command"/>, and the result
/// is then in <see cref="Result"/>. Strings and buffers are read and written
/// directly in RAM.
/// </remarks>
public sealed class HostInterface : IDevice, IDisposable
{
    public const uint Command = 0x00; // L  W   the command to run
    public const uint Arg0 = 0x04;    // L  RW
    public const uint Arg1 = 0x08;    // L  RW
    public const uint Arg2 = 0x0C;    // L  RW
    public const uint Result = 0x10;  // L  R   result, negative = error
    public const uint Arg3 = 0x14;    // L  RW  a fourth argument, for the commands that take one (0 again after every command)

    public const uint CmdOpen = 1;     // Arg0 = path, Arg1 = mode → handle
    public const uint CmdClose = 2;    // Arg0 = handle
    public const uint CmdRead = 3;     // Arg0 = handle, Arg1 = buffer, Arg2 = length → bytes
    public const uint CmdWrite = 4;    // Arg0 = handle, Arg1 = buffer, Arg2 = length → bytes
    public const uint CmdSeek = 5;     // Arg0 = handle, Arg1 = position, Arg2 = origin → new position
    public const uint CmdBootPath = 6; // Arg0 = buffer, Arg1 = buffer size → length, 0 = none
    public const uint CmdDirEntry = 7; // Arg0 = folder path ("" = the drive), Arg1 = index, Arg2 = buffer (64 bytes) → length, 0 = no more
    public const int DirEntrySize = 64;
    public const uint CmdSetDir = 8;   // Arg0 = a folder ("" = the drive's top): relative paths start there → 0 or an error
    public const uint CmdDirInfo = 9;  // Arg0 = folder path, Arg1 = index, Arg2 = buffer (64 bytes) → the name's length, 0 = no more
    public const uint CmdTime = 10;    // Arg0 = 0 or a buffer for the date (year.w, month.b, day.b, weekday.b) → hours << 16 | minutes << 8 | seconds
    public const uint CmdMakeDir = 11; // Arg0 = path → 0
    public const uint CmdRename = 12;  // Arg0 = path, Arg1 = its new path (in another folder: moved there) → 0
    public const uint CmdCopy = 13;    // Arg0 = path, Arg1 = the copy's path; a folder with all in it → 0
    public const uint CmdDelete = 14;  // Arg0 = path; a folder with all in it → 0
    public const uint CmdBuild = 15;   // Arg0 = a source (.bas, .s), Arg1 = a buffer (BuildBufferSize) → 0 its program (.n68, or .app for an app) is up to date, 1 being built, or an error
    public const uint CmdBuilt = 16;   // → 1 still being built, 0 built, ErrBuild (what went wrong in the buffer)
    public const int BuildBufferSize = 256;
    public const uint CmdSong = 17;    // Arg0 = a song (.n68s, .amostrk, .mod, .xm, .ym, .sid), Arg1 = a buffer, Arg2 = its size, Arg3 = the tune (a SID's, from 1; 0 its own) → the .n68s's length (as much as fits copied), or an error
    public const uint CmdClipPut = 18; // Arg0 = text, Arg1 = its length → 0: the clipboard, shared by all the machine's programs (and the computer's, HostClipboard)
    public const uint CmdClipGet = 19; // Arg0 = a buffer, Arg1 = its size → the clipboard's length (as much as fits copied; the computer's text, if it has one)
    public const uint CmdAppLoaded = 20; // Arg0 = an app's path, Arg1 = where it was loaded → 0 (NovaOS tells it, for the debugger)
    public const uint CmdSongInfo = 21;  // Arg0 = a song, Arg1 = a buffer, Arg2 = its size → the info's length (as much as fits copied), or an error
    public const uint CmdSoundPlay = 22; // Arg0 = a sound's "N68P" header (from SONG), Arg1 = 1 to start again at its end → 0: its ring filled, and kept filled as the chip plays it
    public const uint CmdSoundPos = 23;  // Arg0 = its handle → the frame playing, from its start, or −1 when it has ended
    public const uint CmdSoundStop = 24; // Arg0 = its handle → 0: its ring no longer filled, its decoder closed
    public const uint CmdTrackRead = 25;  // Arg0 = a tracker song (.amostrk), a module (.mod, .xm: a new song), "" a new one, Arg1 = a buffer, Arg2 = its size → the image's length (as much as fits copied), or an error
    public const uint CmdTrackWrite = 26; // Arg0 = a path (.amostrk), Arg1 = an image → 0: its song saved there (a module's samples beside it as WAV files)
    public const uint CmdTrackSong = 27;  // Arg0 = an image, Arg1 = a buffer, Arg2 = its size → what it asks to be played as an .n68s's length (as much as fits copied), or an error
    public const uint CmdTrackInsts = 28; // Arg0 = an image (room for the largest), Arg1 = a tracker song → its instruments the image's: its new length, or an error
    public const uint CmdTrackInstGet = 29; // Arg0 = an image, Arg1 = an instrument (from 1), Arg2 = a block (IP_SIZE, 2048 bytes) → 0: its parameters there
    public const uint CmdTrackInstSet = 30; // Arg0 = an image (room for the largest), Arg1 = an instrument (0: a new one), Arg2 = a block → its number: the parameters given it
    public const uint CmdNetGet = 31;  // Arg0 = an address (gemini://, gopher://; NetUrlSize bytes: the page's own written back), Arg1 = a buffer, Arg2 = its size, Arg3 = a search's text or 0 → 1 being fetched, or an error
    public const uint CmdNetDone = 32; // → 1 still being fetched, 0 a page (its Markdown in the buffer), 2 it asks for a text (what for, in the buffer), 3 a file that is no page, kept (NETSAVE), its page in the buffer, or an error
    public const int NetUrlSize = 512;
    public const uint CmdNetSave = 36;    // Arg0 = a path (a folder's ending in /: the file's own name there; written back) or 0 forgotten, Arg1 = a buffer, Arg2 = its size, Arg3 = 1 replace, 2 a name of its own, 4 the path only → 0, the page after it in the buffer
    public const uint CmdArcList = 33;    // Arg0 = an archive, Arg1 = a buffer, Arg2 = its size → its entries (as many as fit, ArcEntrySize each), or an error
    public const uint CmdArcExtract = 34; // Arg0 = an archive, Arg1 = a folder, Arg2 = the entries (names one after the other, "" after the last) or 0 all, Arg3 = 1 replace, 2 a folder of its own (written back over Arg1's, 256 bytes) unless all is in one at its top → the files written
    public const uint CmdArcCreate = 35;  // Arg0 = a new archive (.zip, .tar, .tar.gz, .tgz, .gz), Arg1 = the files and folders (paths one after the other, "" after the last) → the files in it
    public const uint CmdPrnWrite = 37;   // Arg0 = bytes for the printer (text, ESC/P), Arg1 = how many → how many it took
    public const uint CmdPrnEnd = 38;     // Arg0 = the printout's name or 0, Arg1 = a buffer (256) for its PDF's path → its pages: /Printouts/name.pdf (and .prn)
    public const uint CmdPrnOpen = 39;    // Arg0 = a printout's .prn, Arg1 = a buffer for its sound (N68P header and ring) or 0 → its length in ms: it is watched (PRNVIEW)
    public const uint CmdPrnView = 40;    // Arg0 = pixels, Arg1 = width << 16 | height, Arg2 = the moment (ms), Arg3 = a line's bytes (0: the width) → its sheet (from 1) << 16, 0x4000 if its pictures were made for another kind of printer, 0x8000 when it is all printed
    public const uint CmdPrnPaper = 41;   // Arg0 = the paper: 0 green-bar, 1 white fan-fold, 2 laser sheets, + 16 sideways (landscape), + 32 a 24-pin head, + 64 a laser printer (+ 96: a colour laser printer), or −1 to ask → the paper (kept in /system/printer.cfg)
    public const uint CmdPrnScroll = 42;  // Arg0 = how far the paper is pulled back (1/72 inch, from the view's own), Arg1 = width << 16 | height, Arg2 = the moment (ms) → as far as it went
    public const uint CmdPicRead = 43;    // Arg0 = a picture of the Atari ST's or the Amiga's (DEGAS, NEOchrome, Spectrum 512, IFF), a GIF, a TIFF or a JPEG, Arg1 = a buffer, Arg2 = its size, Arg3 = 1: an .n68i of its own palette if it has one, + 2: and all the frames of an animation in it (a palette chosen for them if they have none), + the most it may be across << 4 and down << 18 (0: as it is; a larger one is made smaller, its shape kept) → it as a PNG (or that .n68i; as much as fits), its whole length
    public const uint CmdDocRead = 61;    // Arg0 = a Calamus document (.cdk), Arg1 = a buffer, Arg2 = its size → it as a .folio (CalamusDocument; as much as fits), its whole length
    public const uint CmdFontRead = 62;   // Arg0 = a Calamus font (.cfn), Arg1 = a buffer, Arg2 = its size, Arg3 = its letters' rows (6 to 32; 0: 16) → it as an .n68f (CalamusFont; as much as fits), its length, + how many letters were narrowed to 16 pixels << 16; Arg3 = FontOutline: as an outline font (an .n68o), its length; FontOutlineBold: the bold font beside it so (ErrNotFound: it has none)
    public const uint FontOutline = 256, FontOutlineBold = 257;
    public const uint CmdMapRead = 48;    // Arg0 = a map (.amosmap), Arg1 = a buffer, Arg2 = its size → its image (MapImage), its length
    public const uint CmdAppReload = 50;  // Arg0 = a buffer, Arg1 = its size → 0, or an app to open again (AppToReload): its path's length
    public const uint CmdMapWrite = 49;   // Arg0 = a path (.amosmap), Arg1 = an image → 0: saved (the file's other fields kept)
    public const uint CmdSfxRead = 51;    // Arg0 = a sound bank (.amostrk), "" a new one, Arg1 = a buffer, Arg2 = its size → its image's length (BNK_…; as much as fits), or an error
    public const uint CmdSfxWrite = 52;   // Arg0 = a path (.amostrk), Arg1 = a bank's image → 0: saved (what else the file had kept)
    public const uint CmdSfxSound = 53;   // Arg0 = a bank's image, Arg1 = an effect (from 0), Arg2 = a buffer, Arg3 = its size → it played once as an .n68s's length
    public const uint CmdSfxCurve = 55;   // Arg0 = an effect's block, Arg1 = a buffer, Arg2 = width | height << 16, Arg3 = colours (background, volume, pitch, C-4, from the lowest byte) → its ms, drawn there a byte a pixel
    public const uint CmdSfxInst = 56;    // Arg0 = a path (.amosinst), Arg1 = a bank's image, Arg2 = an effect (from 0) → 0: saved as an instrument
    public const uint CmdAlignAsm = 57;   // Arg0 = assembler (UTF-8), Arg1 = its length, Arg2 = a buffer, Arg3 = its room → it in Devpac's columns there (AsmColumns, the editor's Align Columns), its whole length
    public const uint CmdTrackMake = 58;  // Arg0 = an image (room for the largest), Arg1 = a 303 line's or a drum groove's block, Arg2 = what to do (TMK_…), Arg3 = its value → what that gives, or an error
    public const uint CmdPack = 60;       // Arg0 = a program on the drive (.n68) → it packed beside it as name-packed.n68 (ProgramPacker): its size; 0 if it would not get smaller (nothing written)
    public const uint CmdSay = 59;        // Arg0 = a speech block (SpeechBlockSize: text, its length, pitch, speed, throat, melody, which voice), Arg1 = a buffer, Arg2 = its size → the speech's frames: [frames.l][rate.l][16-bit samples] there (as many as fit)
    public const int SpeechBlockSize = 32;
    public const uint CmdSfxMake = 54;    // Arg0 = an effect's block (EFX_SIZE), Arg1 = a kind (0 Coin … 7 Random, 8 its own changed a little), Arg2 = a seed → 0: its new numbers there
    public const uint CmdPrnPages = 63;   // Arg0 = the first page (from 1), Arg1 = the last (0: to the end), Arg2 = copies (1–99): what is printed of the printout ended next (PRNEND), and how many times → 0
    public const uint CmdPower = 64;      // Arg0 = 0: was the power button pressed (the machine's window closed)? → 1 once; 1: it stays on; 2: it is switched off; 3: another program is to start in its place
    public const uint CmdPrnPrint = 66;   // Arg0 = a preview's path (PRNEND's, after PRNPAGES with PrnPreview), Arg1 = a buffer (256) → printed: its pages; the path of its .prn in /Printouts
    public const uint CmdDirSize = 65;    // Arg0 = a folder's path (or a file's: itself), Arg1 = a buffer (16 bytes) → how much is in it, in its folders too: files.l, folders.l, bytes.l (2 GB − 1 at most), kilobytes.l; 0, or 1 if there was more than is counted
    public const uint CmdDriveFree = 68;  // Arg0 = a buffer (8 bytes) → the room on the disk the drive is kept on: free kilobytes.l, all of it in kilobytes.l (2 TB − 1 KB at most); 0, or an error where the computer does not tell (a browser)
    public const uint CmdIconRead = 69;   // Arg0 = an Amiga's icon (a .info file; a disk's own is "Disk.info"), Arg1 = a buffer, Arg2 = the most it may be: width << 16 | height (each 1–128) → its picture, made smaller to fit: width.w, height.w, then its pixels row by row, a long each, $AARRGGBB (A 0: see-through); the bytes written, or ErrNotPicture
    public const uint CmdCopyStart = 70;  // Arg0 = path, Arg1 = the copy's path, Arg2 = a buffer (16 bytes) or 0 → a copy as COPY makes, begun and not yet made: what there is to copy as DIRSIZE tells it (files.l, folders.l, bytes.l, kilobytes.l; here every file, those DIRINFO leaves out too); 0, or COPY's errors. One at a time: one begun before and not ended is stopped. Arg1 = 0: nothing is begun, only counted
    public const uint CmdCopyStep = 71;   // Arg0 = the most bytes to copy now, Arg1 = a buffer (16 bytes) or 0, Arg2 = a buffer (64 bytes) or 0 for the name of the file at hand → the copy begun goes on: files done.l, files in all.l, bytes done.l, bytes in all.l (2 GB − 1 at most); 1 there is more, 0 all of it is copied, or an error (and the copy is stopped)
    public const uint CmdCopyStop = 72;   // the copy begun is ended, and what was made of it removed → 0
    public const uint CmdFloppyInfo = 73; // Arg0 = a buffer, Arg1 = its size → what the real disk drive is on ("Greaseweazle F1, firmware 1.6"), its length; ErrNotFound: none is there
    public const uint CmdFloppyRead = 74; // Arg0 = a folder, Arg1 = 0: for the image (made if it is not there); 1: the disk is shown in that folder (made anew), its files only listed, each read from the disk when it is used → 0: the disk in the real drive begins to be read, in the background
    public const uint CmdFloppyStep = 75; // Arg0 = a buffer (the track at hand.l, the tracks in all.l, the sectors not read.l, whose disk.l: 1 Amiga, 2 Atari ST, 3 PC; why not.l), Arg1 = a buffer (256) for the image's path → 1: it is being read (or written: FLOPPYWRITE); 2: the disk shown is being written, now that all of it is read; 0: read, and its image written (its path there), or the disk written (the disk shown: shown as it is now); ErrFloppy: it could not be (why: 1 no device, 2 no drive, 3 no disk, 4 a disk not known, 5 the device gave up, 6 write-protected, 7 a track not as written, and of the disk shown 8 another disk is in the drive, 9 some of it could not be read, 10 more than it holds, 11 not a kind that is laid out again; if the disk shown was left half written it is not shown any more, and what was to be on it is kept as an image whose path is in Arg1's buffer, which is "" otherwise)
    public const uint CmdFloppyStop = 76; // the reading or the writing stopped; Arg0 = a buffer (256) or 0 → 0; or, if the disk shown was being written (FLOPPYWRITE) and is left half written, 1: what was to be on it is kept as an image, its path in the buffer, 2: and no image could be kept
    public const uint CmdFloppyWrite = 80; // Arg0 = a disk's image (of 720 KB, 880 KB or 1.44 MB: a PC's, an Atari ST's, an Amiga's), or 0 and Arg1 = a kind of disk + 1 (BlankDisks): an empty one → 0: it begins to be written to the disk in the real drive, in the background, over all that is on that disk (FLOPPYSTEP tells how far it is, FLOPPYSTOP leaves the disk half written); ErrNotArchive: not an image that is written. Arg0 = 0 and Arg1 = 0: the real disk that is shown (FLOPPYREAD with 1) is written again as its folder is now: the rest of it is read, it is laid out anew as DISKSAVE lays out an image, and only the tracks that differ are written
    public const uint CmdNetPicture = 81; // Arg0 = a web page's picture's address (http://, https://), Arg1 = a buffer, Arg2 = its size, Arg3 = the most it may be: width << 16 | height → 1: it is being fetched, while the program goes on (asked again until it is not); else the bytes written: width.w, height.w, then its pixels row by row, a long each, $AARRGGBB, made smaller to fit and to what the buffer holds, its shape kept; ErrNotPicture: it could not be fetched, or is none that is read (a PNG, a JPEG and a GIF are)
    public const uint CmdNetView = 82;    // Arg0 = a web page's address (as NETGET takes it; http://, https://), Arg3 = how wide it is to be laid out (200–2048) → 1: the computer lays it out as it looks while the program goes on (NETVIEWDONE tells); ErrBadArgument: no address of the web's; ErrBadCommand: web pages cannot be shown as they look on this computer
    public const uint CmdNetViewDone = 83; // Arg1 = a buffer, Arg2 = its size → 1 while the page NETVIEW asked for is still coming; else the bytes written: its width.w, its rows.l, its address (where it ended; empty if it is too long for the buffer) and its title, each ending with 0; ErrNotPicture: it could not be shown as a page (no answer, a file that is no page), or none was asked for
    public const uint CmdNetViewRows = 84; // Arg0 = the first row, Arg1 = where, Arg2 = how many rows, Arg3 = bytes a line << 16 | pixels a row (0: the page's width, its rows one after another) → the pixels written: so many rows of the page there (NETVIEWDONE), a byte a pixel, NovaOS's colours for pictures (the cube's, 76–255), white beyond its end and its right edge; so a window's own pixels can be given (ROM_GFXCANVASGET); ErrNotPicture: there is no page
    public const uint CmdNetViewLink = 85; // Arg0 = x, Arg3 = y in the page there, Arg1 = a buffer, Arg2 = its size → 0: no link there; else the bytes written: the address the link there goes to, ending with 0
    public const uint CmdFloppyWatch = 77; // Arg0 = 1: the real drive is watched (it is looked every few seconds whether a disk is in it), 0: not any more → 1: a disk has been put in since it was asked last, 2: the disk has been taken out, 0: neither
    public const uint CmdDiskNew = 78;    // Arg0 = a file's path, Arg1 = the kind of disk (0 a PC's of 720 KB, 1 of 1.44 MB, 2 an Atari ST's of 720 KB, 3 an Amiga's of 880 KB, 4 the same with the fast file system) → 0: the file is an empty disk of that kind, formatted; ErrExists: the path is taken (nothing is replaced). 256 added to the kind: the file is there, an empty disk, and is made anew (an Amiga's named as its file is now); ErrExists if it is anything else
    public const uint CmdDiskSave = 79;   // Arg0 = the folder a disk's image was unpacked to (ARCEXTRACT with flag 4), Arg1 = 0: told; 1: the image written from the folder if it has been changed, Arg2 = a buffer (8 bytes) or 0 → 0: the folder holds what the image does (or has been written to it, or is no disk's); 1: it has been changed, and can be written; 2: changed, but the image is not of a kind that is written; 3: changed, and more than the disk holds (the buffer: the kilobytes it takes.l, the kilobytes the disk holds.l); 4: the image is not where it was (whether changed is not known). The folder of a real disk that is shown (FLOPPYREAD): told only, 0 or 1 (FLOPPYWRITE writes it)
    public const uint CmdDirStamp = 67;   // Arg0 = a folder's path, Arg1 = 1: looked at anew → a number for what DIRINFO tells of it now (another one when that changes)
    public const uint CmdBuildInfo = 47;  // Arg0 = a buffer, Arg1 = its size → the host's build ("Nova 68 0.7.0 (5544f5e)") in it, its length
    public const uint CmdNetSize = 46;    // Arg0 = a connection's handle, Arg1 = columns, Arg2 = rows → 0: the terminal's size told (an SSH session's)
    public const uint CmdNetPut = 45;     // Arg0 = an FTP folder's address (NetUrlSize bytes: the folder's written back), Arg1 = a buffer, Arg2 = its size, Arg3 = a file on the drive → 1 being sent (NETDONE: the folder's page after it), or an error
    public const uint CmdNetState = 44;   // Arg0 = a connection's handle (OPEN of tcp:// or tls://) → its state << 24 | the bytes that have come and are not read; an error if it failed
    public const int ArcEntrySize = 128;  // size.l (−1 a folder), time.l (as DIRINFO's), packed.l, 0.l, then its path (UTF-8, "/" between its folders, 111 bytes at most)

    public const uint ModeRead = 0;
    public const uint ModeWrite = 1;     // create or empty
    public const uint ModeReadWrite = 2; // existing file
    public const uint ModeAppend = 3;    // create if missing, write at the end
    public const uint ModeAnyCertificate = 1; // OPEN of tls://: any certificate trusted (one signed by itself, as Gemini's are)

    public const int ErrNotFound = -1;
    public const int ErrBadHandle = -2;
    public const int ErrAccess = -3;
    public const int ErrTooManyFiles = -4;
    public const int ErrIo = -5;
    public const int ErrBadArgument = -6;
    public const int ErrNoDrive = -7;
    public const int ErrBadCommand = -8;
    public const int ErrExists = -9;      // MKDIR, RENAME, COPY: something already has that name
    public const int ErrBuild = -10;      // BUILT: the source has errors
    public const int ErrNotSame = -11;    // TRACKSONG in place: the song there is laid out otherwise
    public const int ErrNoNet = -12;      // NETGET, OPEN of tcp://: this computer reaches no net (in a browser)
    public const int ErrClosed = -13;     // READ, WRITE: the connection is closed at the other end (and all it sent read)
    public const int ErrNotSong = -22;
    public const int ErrNotArchive = -23; // ARCLIST, ARCEXTRACT: not an archive that can be read
    public const int ErrNotPicture = -25; // PICREAD: not one of the old computers' pictures (or damaged)
    public const int ErrNotDocument = -26; // DOCREAD: not a Calamus document (or damaged)
    public const int ErrNotFont = -27;     // FONTREAD: not a Calamus font (or damaged)
    public const int ErrFloppy = -29;      // FLOPPYSTEP: the real disk could not be read (why is in its buffer)
    public const int ErrFull = -28;        // ARCEXTRACT: what is in a CD's or a hard disk's image is more than the drive has room for
    public const int ErrDamaged = -24;    // ARCEXTRACT: the archive is damaged, or packed in a way that cannot be read    // SONG: not a song that can be read (as the ROM's ERR_NOT_SONG)

    public const int MaxFiles = 16;
    private const int MaxPath = 1024;

    private readonly byte[] _ram;
    private readonly FileStream?[] _files = new FileStream?[MaxFiles + 1]; // handles 1–16
    private readonly string?[] _replaces = new string?[MaxFiles + 1];      // the file an open one takes the place of when it is closed (OPEN to write)
    private readonly bool[] _failed = new bool[MaxFiles + 1];              // a WRITE to it failed: it takes no place
    private readonly INetLink?[] _links = new INetLink?[MaxFiles + 1];     // the same handles: a connection instead of a file
    private uint _arg0, _arg1, _arg2, _arg3;
    private int _result;
    private string? _root;
    private string _cwd = "";          // the current folder on the drive, "" = the top
    private string? _buildSource, _buildProgram;
    private uint _buildBuffer;
    private int _buildState;           // BUILT's answer: 1 while it waits to be built

    public HostInterface(byte[] ram)
    {
        _ram = ram;
        Sounds = new HostSounds(ram);
    }

    /// <summary>Where the pages it writes into the program's memory are marked (the machine's <see cref="Bus.Written"/>).</summary>
    public RamPages? Written
    {
        get => _written;
        set => _written = Sounds.Written = value;
    }
    private RamPages? _written;

    // The program's memory from there, so many bytes, written by a call (rewinding looks at those pages)
    private void Wrote(long address, long length) => _written?.Touch(address, length);

    /// <summary>The folder mounted as a drive, or null.</summary>
    public string? Root => _root;

    /// <summary>
    /// Builds a source (its full path) into a program (the other path), for BUILD: null when it
    /// is built, or what went wrong. Set by the host, which has the compilers; without it BUILD is
    /// an unknown command.
    /// </summary>
    public Func<string, string, BuildFailure?>? Builder { get; set; }

    /// <summary>
    /// Makes a song file (its full path) into an .n68s for SONG: null if it is not one that can be read.
    /// Set by the host, which has the converters; without it SONG gives an .n68s as it is, and no other.
    /// </summary>
    public Func<string, int, byte[]?>? SongReader { get; set; }

    /// <summary>
    /// Sounds the host decodes itself (an MP3, an SNDH …), for SONG when <see cref="SongReader"/> reads none:
    /// the program gets an "N68P" header and plays it (HOST_SOUNDPLAY) through the sound chip's stream; of a
    /// file with several tunes, the one asked for (from 1; 0 its own).
    /// </summary>
    public Func<string, int, ISoundSource?>? SoundReader { get; set; }

    /// <summary>The sounds playing into the chip's stream (the machine tells them where it is).</summary>
    public HostSounds Sounds { get; }

    /// <summary>
    /// What a song file (its full path) says about itself, a line each, for SONGINFO: null if it is not
    /// one that can be read. Set by the host, which has the readers.
    /// </summary>
    public Func<string, string?>? SongInfoReader { get; set; }

    /// <summary>
    /// A folder of the drive that is another computer's (the web version's server drive): fetched as
    /// it is used, and read only here. Null: none.
    /// </summary>
    public IRemoteFolder? Remote { get; set; }

    private bool InRemote(string full) =>
        Remote is { } remote && (full == remote.Root || full.StartsWith(remote.Root + Path.DirectorySeparatorChar, StringComparison.Ordinal));

    // In the server's drive, and it may not be written now (else what is written there is sent there): it is told
    private bool ReadOnly(string full)
    {
        if (!InRemote(full) || Remote!.Writable) return false;
        Remote.Refused(full);
        return true;
    }

    // What was written into the server's drive, sent there (0 elsewhere): 0, or what went wrong
    private int Sent(string full) => InRemote(full) ? Remote!.Push(full) : 0;

    /// <summary>The printer (PRNWRITE, PRNEND): a 9-pin dot matrix printer's printouts as PDF; null: none.</summary>
    public IPrinter? Printer { get; set; }

    private readonly MemoryStream _printing = new();
    private const int PrintMax = 16 << 20;

    private int PrnWrite(uint buffer, uint length)
    {
        if (Printer is null) return ErrBadCommand;
        if (buffer > _ram.Length || length > _ram.Length - buffer) return ErrBadArgument;
        var room = (int)Math.Min(length, Math.Max(0, PrintMax - _printing.Length));
        _printing.Write(_ram, (int)buffer, room);
        return room;
    }

    /// <summary>What was sent to the printer since the last: printed into /Printouts as a PDF (and the bytes as .prn, to be
    /// printed again), under its name (name 2 … if it is there) → its pages; the PDF's path written back.</summary>
    private int PrnEnd(uint nameAddress, uint pathBuffer)
    {
        if (Printer is null) return ErrBadCommand;
        if (_root is null) return ErrNoDrive;
        var name = nameAddress == 0 ? null : ReadString(nameAddress);
        name = string.Concat((string.IsNullOrWhiteSpace(name) ? "Printout" : Path.GetFileNameWithoutExtension(name.TrimEnd('/')))
            .Select(c => Path.GetInvalidFileNameChars().Contains(c) || c is ':' or '/' or '\\' ? '_' : c));
        var data = _printing.ToArray();
        _printing.SetLength(0);
        ReadPaper();
        var (first, last, copies) = _prnPages;
        var preview = _prnPreview;
        _prnPages = (1, 0, 1);
        _prnPreview = false;
        if (data.Length != 0 && (first, last, copies) != (1, 0, 1)) data = Printer.Select(data, first, last, copies);
        if (data.Length == 0) return 0;
        return preview ? Previewed(name, data, pathBuffer) : Printed(name, data, pathBuffer, ".pdf");
    }

    // To be looked at first (Print's sheet: Preview): nothing in /Printouts, its bytes alone in a hidden folder, one at a time
    private const string PreviewFolder = "/system/.preview";

    private int Previewed(string name, byte[] data, uint pathBuffer)
    {
        if (Resolve(PreviewFolder) is not { } folder || InRemote(folder)) return ErrAccess;
        Directory.CreateDirectory(folder);
        foreach (var old in Directory.GetFiles(folder, "*.prn")) System.IO.File.Delete(old);
        SafeFile.WriteAllBytes(Path.Combine(folder, name + ".prn"), data);
        if (pathBuffer != 0) WriteString($"{PreviewFolder}/{name}.pdf", pathBuffer, 256);
        return Printer!.Pages(data);
    }

    private bool IsPreview(string full) => Resolve(PreviewFolder) is { } folder && Path.GetDirectoryName(full) == folder;

    /// <summary>A preview printed after all (PRNPRINT): a printout as any other, the path of its .prn written back.</summary>
    private int PrnPrint(uint pathAddress, uint pathBuffer)
    {
        if (Printer is null) return ErrBadCommand;
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full || !IsPreview(full)) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        ReadPaper();
        return Printed(Path.GetFileNameWithoutExtension(full), System.IO.File.ReadAllBytes(full), pathBuffer, ".prn");
    }

    // The bytes for the printer printed: /Printouts/name.pdf and .prn; the path of the one asked for written back
    private int Printed(string name, byte[] data, uint pathBuffer, string which)
    {
        var folder = Path.Combine(_root!, "Printouts");
        if (InRemote(folder)) return ErrAccess;
        Directory.CreateDirectory(folder);
        var pdf = Path.Combine(folder, name + ".pdf");
        for (var n = 2; System.IO.File.Exists(pdf); n++) pdf = Path.Combine(folder, $"{name} {n}.pdf");
        var printed = Printer!.Pdf(data);
        SafeFile.WriteAllBytes(pdf, printed);
        SafeFile.WriteAllBytes(Path.ChangeExtension(pdf, ".prn"), data);
        _listed = null;
        Changes++;
        if (pathBuffer != 0) WriteString("/Printouts/" + Path.GetFileName(Path.ChangeExtension(pdf, which)), pathBuffer, 256);
        return Printer.Pages(data);
    }

    // ── The power button ────────────────────────────────────────────────────
    // Closing the machine (its window, Cmd+Q) is its power button. A program that asks for the button
    // (HOST_POWER, each frame: NovaOS) sees to it itself: it gets the press, asks its user, and answers
    // that the machine stays on or switches it off. One that does not ask is closed at once, as ever.

    /// <summary>The machine's frame count, for what goes by its time (given by the machine).</summary>
    public Func<long>? FrameNow { get; set; }

    /// <summary>Switched off by its program (HOST_POWER, POWER_OFF): the host closes it. On again after a reset.</summary>
    public bool PoweredOff { get; private set; }

    private long? _powerAsked;                      // the frame its program last asked for the button
    private bool _powerPressed, _powerAnswering;    // pressed and not yet taken; taken, and not yet answered

    /// <summary>
    /// Whether what the machine runs is a desktop with apps, NovaOS: the program that sees to the power button, until it
    /// leaves for another one (POWER_LEAVE). The keys with Cmd are its apps' then (Cmd+S saves), and the machine's
    /// window has its own with Alt too. So also while an app works for long and nothing is asked.
    /// </summary>
    public bool RunsApps { get; private set; }

    /// <summary>
    /// The power button pressed (the host is asked to close the machine). True if its program sees to it:
    /// one that asked for the button within the last second, with no press of it waiting or being
    /// answered. False: the host closes the machine itself (a program that does not ask, or does not
    /// answer: pressed again, it is closed).
    /// </summary>
    public bool PressPower()
    {
        var now = FrameNow?.Invoke() ?? 0;
        if (_powerAsked is not { } asked || now - asked > 50 || _powerPressed || _powerAnswering) return false;
        _powerPressed = true;
        return true;
    }

    private int Power(uint what)
    {
        switch (what)
        {
            case 0:                                 // POWER_BUTTON: pressed? (asking makes the button the program's)
                _powerAsked = FrameNow?.Invoke() ?? 0;
                RunsApps = true;
                if (!_powerPressed) return 0;
                _powerPressed = false;
                _powerAnswering = true;
                return 1;
            case 1:                                 // POWER_STAY: its answer, the machine stays on
                _powerAnswering = false;
                return 0;
            case 2:                                 // POWER_OFF
                PoweredOff = true;
                return 0;
            case 3:                                 // POWER_LEAVE: another program starts in its place, the button the host's
                _powerAsked = null;
                _powerPressed = _powerAnswering = RunsApps = false;
                return 0;
            default: return ErrBadArgument;
        }
    }

    // The pages and copies asked for of the printout ended next (PRNPAGES: Print's sheet in NovaOS), all of it once after it
    private (int First, int Last, int Copies) _prnPages = (1, 0, 1);
    private bool _prnPreview;                           // … and that it is only to be looked at

    /// <summary>PRNPAGES's copies with this: a preview (PRN_PREVIEW).</summary>
    public const uint PrnPreview = 0x100;

    private int PrnPages(uint first, uint last, uint copies)
    {
        if (Printer is null) return ErrBadCommand;
        var preview = (copies & PrnPreview) != 0;
        copies &= ~PrnPreview;
        if (first is 0 or > 9999 || last > 9999 || copies is 0 or > 99 || (last != 0 && last < first)) return ErrBadArgument;
        _prnPages = ((int)first, (int)last, (int)copies);
        _prnPreview = preview;
        return 0;
    }

    private IPrintout? _printout;
    private string? _paperRead;
    private string? _printoutPath;                      // (its .prn)                         // the drive whose printer.cfg was read

    // The paper the drive's printer is set to (/system/printer.cfg: its number), read once for each drive
    private void ReadPaper()
    {
        if (Printer is null || _root is null || _paperRead == _root) return;
        _paperRead = _root;
        try
        {
            if (Resolve("/system/printer.cfg") is { } cfg && System.IO.File.Exists(cfg)
                && int.TryParse(System.IO.File.ReadAllText(cfg).Trim(), out var kind) && kind >= 0 && (kind & 15) <= 2)
            {
                Printer.Paper = kind & 15;
                Printer.Landscape = (kind & 16) != 0;
                Printer.Pins = PinsOf(kind);
            }
        }
        catch (IOException) { }
    }

    // PRNPAPER's printer: + 32 a 24-pin head, + 64 a laser printer, both a colour laser printer; else 9 pins
    private static int PinsOf(int kind) => (kind & 96) switch { 96 => 301, 64 => 300, 32 => 24, _ => 9 };

    private int PrnPaper(uint kind)
    {
        if (Printer is null) return ErrBadCommand;
        ReadPaper();
        if (kind == 0xFFFF_FFFF) return Printer.Paper | (Printer.Landscape ? 16 : 0) | (Printer.Pins == 24 ? 32 : Printer.Pins == 300 ? 64 : Printer.Pins == 301 ? 96 : 0);
        if ((kind & ~112u) > 2) return ErrBadArgument;
        Printer.Paper = (int)(kind & 15);
        Printer.Landscape = (kind & 16) != 0;
        Printer.Pins = PinsOf((int)kind);
        if (_printout is not null) _printout.Paper = Printer.Paper;
        if (_printoutPath is not null && !IsPreview(_printoutPath))     // the printout opened: its PDF written again on it
            try
            {
                var pdf = Path.ChangeExtension(_printoutPath, ".pdf");
                if (!InRemote(pdf)) SafeFile.WriteAllBytes(pdf, Printer.Pdf(System.IO.File.ReadAllBytes(_printoutPath)));
            }
            catch (IOException) { }
        try
        {
            if (Resolve("/system/printer.cfg") is { } cfg && Directory.Exists(Path.GetDirectoryName(cfg)) && !InRemote(cfg))
                SafeFile.WriteAllText(cfg, kind.ToString());
        }
        catch (IOException) { }
        return (int)kind;
    }

    /// <summary>A printout (its .prn) to be watched as it prints → its length in ms; its sound opened into the buffer
    /// (an "N68P" header and its ring, for MusicPlay; HostSounds.HeaderSize + RingFrames · 4 bytes).</summary>
    private int PrnOpen(uint pathAddress, uint soundBuffer)
    {
        if (Printer is null) return ErrBadCommand;
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        ReadPaper();
        _printout = Printer.Open(System.IO.File.ReadAllBytes(full));
        _printoutPath = full;
        _printout.PaperOnly = IsPreview(full);
        if (soundBuffer != 0)
        {
            const int total = HostSounds.HeaderSize + HostSounds.RingFrames * 4;
            if (soundBuffer > _ram.Length - total) return ErrBadArgument;
            Sounds.Open(_printout.Sound(), _ram.AsSpan((int)soundBuffer, HostSounds.HeaderSize));
            Array.Clear(_ram, (int)soundBuffer + HostSounds.HeaderSize, total - HostSounds.HeaderSize);
            Wrote(soundBuffer, total);
        }
        return (int)Math.Min(_printout.Duration * 1000, int.MaxValue);
    }

    private int PrnView(uint pixels, uint size, uint ms, uint stride)
    {
        if (_printout is not { } printout) return ErrNotFound;
        int w = (int)(size >> 16), h = (int)(size & 0xFFFF);
        var line = stride == 0 ? w : (int)stride;
        if (w < 16 || h < 16 || line < w || pixels > _ram.Length || (long)line * (h - 1) + w > _ram.Length - pixels) return ErrBadArgument;
        var t = ms / 1000.0;
        var view = new byte[w * h];
        printout.View(view, w, h, t);
        for (var y = 0; y < h; y++) view.AsSpan(y * w, w).CopyTo(_ram.AsSpan((int)pixels + y * line));
        Wrote(pixels, (long)line * (h - 1) + w);
        var done = t >= printout.Duration - 0.005;
        var sheet = printout.Scroll > 0 ? printout.SheetInView(w, h, t) : done ? printout.Pages : printout.PageAt(t);
        return sheet << 16 | (done ? 0x8000 : 0) | (printout.OtherHead ? 0x4000 : 0) | (printout.Toners ? 0x2000 : 0);
    }

    private int PrnScroll(int back, uint size, uint ms)
    {
        if (_printout is not { } printout) return ErrNotFound;
        int w = (int)(size >> 16), h = (int)(size & 0xFFFF);
        if (w < 16 || h < 16) return ErrBadArgument;
        var limit = printout.ScrollLimit(w, h, ms / 1000.0);
        printout.Scroll = Math.Clamp(back / 72.0, 0, limit);
        return (int)Math.Round(printout.Scroll * 72);
    }

    /// <summary>Archives (ARCLIST, ARCEXTRACT, ARCCREATE): zip, LHA, tar and the rest; null: none can be read.</summary>
    public IArchives? Archives { get; set; }

    private int ArcList(uint pathAddress, uint buffer, uint size)
    {
        if (_root is null) return ErrNoDrive;
        if (Archives is null) return ErrBadCommand;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        IReadOnlyList<ArchiveEntry>? entries;
        try { entries = Archives.List(full); }
        catch (Exception e) when (e is InvalidDataException or FormatException or NotSupportedException or IndexOutOfRangeException or ArgumentException) { return ErrDamaged; }
        if (entries is null) return ErrNotArchive;
        for (var i = 0; i < entries.Count && (i + 1) * ArcEntrySize <= size; i++)
        {
            var e = entries[i];
            var at = (int)buffer + i * ArcEntrySize;
            _ram.AsSpan(at, ArcEntrySize).Clear();
            Wrote(at, ArcEntrySize);
            BinaryPrimitives.WriteInt32BigEndian(_ram.AsSpan(at), e.IsFolder ? -1 : (int)Math.Clamp(e.Size, -1, int.MaxValue));
            var local = e.Time > DateTime.UnixEpoch ? (long)(e.Time.ToLocalTime() - DateTime.UnixEpoch).TotalSeconds : 0;
            BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan(at + 4), (uint)Math.Clamp(local, 0, uint.MaxValue));
            BinaryPrimitives.WriteInt32BigEndian(_ram.AsSpan(at + 8), (int)Math.Clamp(e.Packed, 0, int.MaxValue));
            var name = e.Path;
            while (Encoding.UTF8.GetByteCount(name) > ArcEntrySize - 17) name = name[..^1];
            WriteString(name, (uint)at + 16, ArcEntrySize - 16);
        }
        return entries.Count;
    }

    private int ArcExtract(uint pathAddress, uint folderAddress, uint namesAddress, uint flags)
    {
        if (_root is null) return ErrNoDrive;
        if (Archives is null) return ErrBadCommand;
        if (ReadString(pathAddress) is not { } path || ReadString(folderAddress) is not { } folderPath) return ErrBadArgument;
        var folder = folderPath.Trim('/', '\\').Length == 0 ? _root : Resolve(folderPath);     // ("/": the drive's top)
        if (Resolve(path) is not { } full || folder is null) return ErrAccess;
        if (ReadOnly(folder)) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        if (System.IO.File.Exists(folder)) return ErrExists;
        Func<string, bool>? wanted = null;
        if (namesAddress != 0)
        {
            if (ReadList(namesAddress) is not { } names) return ErrBadArgument;
            wanted = n => names.Any(w => n == w.TrimEnd('/') || n.StartsWith(w.TrimEnd('/') + "/", StringComparison.Ordinal));
        }
        try
        {
            if ((flags & 2) != 0)
            {
                // Its own folder, named as it is, unless all in it is in one folder (or it is one file)
                var entries = Archives.List(full);
                if (entries is null) return ErrNotArchive;
                var tops = entries.Select(e => e.Path.Split('/')[0]).Distinct(StringComparer.Ordinal).ToList();
                if (tops.Count != 1)
                {
                    var stem = Path.GetFileName(full);
                    foreach (var ext in new[] { ".tar.gz", ".tar.bz2", ".tar.xz" })
                        if (stem.EndsWith(ext, StringComparison.OrdinalIgnoreCase)) stem = stem[..^ext.Length] + ".x";
                    stem = Path.GetFileNameWithoutExtension(stem);
                    if (stem.Length == 0) stem = "Unpacked";
                    var own = Path.Combine(folder, stem);
                    for (var n = 2; System.IO.File.Exists(own) || Directory.Exists(own); n++) own = Path.Combine(folder, $"{stem} {n}");
                    folder = own;
                }
                var drivePath = "/" + Path.GetRelativePath(_root, folder).Replace(Path.DirectorySeparatorChar, '/');
                if (drivePath == "/.") drivePath = "/";
                if (WriteString(drivePath, folderAddress, 256) < 0) return ErrBadArgument;
            }
            var extracted = Archives.Extract(full, folder, wanted, (flags & 1) != 0);
            if ((flags & 4) != 0 && extracted >= 0)
            {
                // A disk going in a drive: one with no files goes in if it is an empty disk, formatted (not one
                // that loads its own way); and the folder is told whose image it holds, for DISKSAVE
                if (extracted == 0 && !BlankDisk(full)) return ErrNotArchive;
                System.IO.File.WriteAllText(Path.Combine(folder, DiskNote), path);
            }
            return extracted >= 0 && Sent(folder) is var sent && sent != 0 ? sent : extracted;
        }
        catch (DriveFullException) { return ErrFull; }
        catch (Exception e) when (e is InvalidDataException or FormatException or NotSupportedException or IndexOutOfRangeException or ArgumentException)
        {
            return e.Message.StartsWith("not an archive") ? ErrNotArchive : ErrDamaged;
        }
    }

    private int ArcCreate(uint pathAddress, uint itemsAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (Archives is null) return ErrBadCommand;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (ReadList(itemsAddress) is not { Count: > 0 } items) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (System.IO.File.Exists(full) || Directory.Exists(full)) return ErrExists;
        if (!Directory.Exists(Path.GetDirectoryName(full))) return ErrNotFound;
        var fulls = new List<string>();
        foreach (var item in items)
        {
            if (Resolve(item) is not { } f) return ErrAccess;
            if (!System.IO.File.Exists(f) && !Directory.Exists(f)) return ErrNotFound;
            if (f == full) return ErrBadArgument;
            if (InRemote(f)) Remote!.Fetch(f, all: true);
            fulls.Add(f);
        }
        try
        {
            var made = Archives.Create(full, fulls);
            return made >= 0 && Sent(full) is var sent && sent != 0 ? sent : made;
        }
        catch (ArgumentException)
        {
            System.IO.File.Delete(full);
            return ErrBadArgument;
        }
    }

    // Texts one after the other, each ending in 0, "" after the last (64 KB at most)
    private List<string>? ReadList(uint address)
    {
        var list = new List<string>();
        var end = (uint)Math.Min(_ram.Length, (long)address + 65536);
        while (address < end)
        {
            if (ReadString(address) is not { } item) return null;
            if (item.Length == 0) return list;
            list.Add(item);
            address += (uint)Encoding.UTF8.GetByteCount(item) + 1;
        }
        return null;
    }

    /// <summary>Pages from the net for NovaOS's browser (NETGET, NETDONE); null where there is no net to reach.</summary>
    public INetPages? Net { get; set; }

    private Task<NetPage>? _netTask;
    private CancellationTokenSource? _netCancel;
    private uint _netUrl, _netBuffer, _netSize;

    private int NetGet(uint urlAddress, uint buffer, uint size, uint queryAddress)
    {
        if (Net is null) return ErrNoNet;
        if (ReadString(urlAddress) is not { } url || url.Length == 0) return ErrBadArgument;
        string? query = null;
        if (queryAddress != 0 && (query = ReadString(queryAddress)) is null) return ErrBadArgument;
        if (size < 64 || buffer > _ram.Length || size > _ram.Length - buffer || urlAddress > _ram.Length - NetUrlSize) return ErrBadArgument;
        _netCancel?.Cancel();
        _netCancel = new CancellationTokenSource();
        (_netUrl, _netBuffer, _netSize) = (urlAddress, buffer, size);
        var net = Net;
        var cancel = _netCancel.Token;
        _netTask = Task.Run(() => net.FetchAsync(url, query, cancel), cancel);
        // (another page: the pictures still being fetched were the page's before it)
        _netPictures.Cancel.Cancel();
        _netPictures.Cancel = new CancellationTokenSource();
        // (and those let go just now: one of them asked for again is fetched again)
        foreach (var unfetched in _netPictures.All.Where(p => !p.Value.Fetched.IsCompletedSuccessfully).Select(p => p.Key).ToList()) _netPictures.All.Remove(unfetched);
        return 1;
    }

    // A page's pictures, fetched by the computer and kept a while: one asked for again (the window another width, the
    // page gone back to) is not fetched again. They are the computer's, not the machine's: not in a saved state
    // (see FetchedPictures)
    private readonly FetchedPictures _netPictures = new();
    private const int NetPicturesAtOnce = 6, NetPicturesKept = 64;
    private const long NetPicturePixels = 20_000_000;

    /// <summary>
    /// A web page's picture: fetched in the background when it is first asked for (1), then its pixels, made
    /// smaller to fit what is asked and what the buffer holds. No more than a few are fetched at once: the
    /// others wait their turn (1 too).
    /// </summary>
    private int NetPicture(uint urlAddress, uint buffer, uint size, uint most)
    {
        if (Net is null) return ErrNoNet;
        if (ReadString(urlAddress) is not { } url || url.Length == 0) return ErrBadArgument;
        int mostWidth = (int)(most >> 16), mostHeight = (int)(most & 0xFFFF);
        if (mostWidth is < 1 or > 4096 || mostHeight is < 1 or > 4096 || size < 8 || buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (_netPictures.All.TryGetValue(url, out var kept) && kept.Fetched.IsCanceled)
        {
            _netPictures.All.Remove(url);                       // (let go when another page was asked for: fetched again)
            kept = null;
        }
        if (kept is null)
        {
            if (_netPictures.All.Values.Count(p => !p.Fetched.IsCompleted) >= NetPicturesAtOnce) return 1;
            // (room for it: the ones not asked for for longest are let go)
            long Pixels() => _netPictures.All.Values.Sum(p => p.Fetched.IsCompletedSuccessfully && p.Fetched.Result is { } had ? (long)had.Width * had.Height : 0);
            while (_netPictures.All.Count >= NetPicturesKept || Pixels() > NetPicturePixels)
            {
                var oldest = _netPictures.All.Where(p => p.Value.Fetched.IsCompleted).OrderBy(p => p.Value.Used).Select(p => p.Key).FirstOrDefault();
                if (oldest is null) break;
                _netPictures.All.Remove(oldest);
            }
            var net = Net;
            var cancel = _netPictures.Cancel.Token;
            _netPictures.All[url] = kept = new FetchedPictures.Kept(Task.Run(() => net.PictureAsync(url, cancel), cancel));
        }
        kept.Used = ++_netPictures.Clock;
        if (!kept.Fetched.IsCompleted) return 1;
        if (!kept.Fetched.IsCompletedSuccessfully || kept.Fetched.Result is not { } picture) return ErrNotPicture;
        var fit = OldPictures.Fit(picture, mostWidth, mostHeight);
        var room = (long)(size - 4) / 4;
        for (var side = Math.Max(fit.Width, fit.Height); (long)fit.Width * fit.Height > room && side > 1;)
        {
            side = Math.Max(1, Math.Min(side - 1, (int)(side * Math.Sqrt((double)room / ((long)fit.Width * fit.Height)))));
            fit = OldPictures.Fit(picture, Math.Min(mostWidth, side), Math.Min(mostHeight, side));
        }
        if ((long)fit.Width * fit.Height > room) return ErrBadArgument;
        var at = _ram.AsSpan((int)buffer);
        BinaryPrimitives.WriteUInt16BigEndian(at, (ushort)fit.Width);
        BinaryPrimitives.WriteUInt16BigEndian(at[2..], (ushort)fit.Height);
        var count = fit.Width * fit.Height;
        for (var i = 0; i < count; i++) BinaryPrimitives.WriteUInt32BigEndian(at[(4 + i * 4)..], fit.Pixels[i]);
        Wrote(buffer, 4 + count * 4);
        return 4 + count * 4;
    }

    /// <summary>Web pages as they look, for the Browser's page view (NETVIEW …); null where the computer cannot lay one out.</summary>
    public IPageViews? PageViews { get; set; }

    // The page being laid out, or laid out, for the page view: the computer's, not the machine's (see ShownPage)
    private readonly ShownPage _page = new();

    /// <summary>A web page asked for as it looks: laid out in the background, anew each time it is asked for.</summary>
    private int NetView(uint urlAddress, uint width)
    {
        if (PageViews is not { } views) return ErrBadCommand;
        if (urlAddress == 0 || ReadString(urlAddress) is not { } typed || typed.Trim().Length == 0 || width is < 200 or > 2048) return ErrBadArgument;
        var url = NetPages.Normalise(typed);
        if (!(url.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || url.StartsWith("https://", StringComparison.OrdinalIgnoreCase))) return ErrBadArgument;
        _page.Cancel?.Cancel();                                     // (one still coming is let go; the one there stays until this one is)
        var stop = _page.Cancel = new CancellationTokenSource();
        _page.Coming = Task.Run(async () =>
        {
            var view = await views.ViewAsync(url, (int)width, stop.Token);
            if (view is not { Width: >= 1 and <= 2048, Rows: >= 1 and <= 65535 } || view.Pixels.Length < view.Width * view.Rows) return ((PageView, byte[])?)null;
            return (view with { Pixels = [] }, view.ToCube());
        }, stop.Token);
        return 1;
    }

    /// <summary>The page NETVIEW asked for, when it is there: what it is; from then on it is the one NETVIEWROWS and NETVIEWLINK give.</summary>
    private int NetViewDone(uint buffer, uint size)
    {
        if (_page.Coming is not { } coming) return ErrNotPicture;
        if (!coming.IsCompleted) return 1;
        if (size < 16 || buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (!ReferenceEquals(_page.Taken, coming))
        {
            if (!coming.IsCompletedSuccessfully || coming.Result is not { } come)
            {
                _page.Coming = null;
                return ErrNotPicture;
            }
            (_page.View, _page.Cube, _page.Taken) = (come.View, come.Cube, coming);
        }
        var page = _page.View!;
        static byte[] Fitted(string text, int most)                 // (cut between letters, not in one)
        {
            var bytes = Encoding.UTF8.GetBytes(text.ReplaceLineEndings(" "));
            if (bytes.Length <= most) return bytes;
            var end = most;
            while (end > 0 && (bytes[end] & 0xC0) == 0x80) end--;
            return bytes[..end];
        }
        var address = Encoding.UTF8.GetBytes(page.Address);
        if (address.Length > NetUrlSize - 1 || 6 + address.Length + 2 > size) address = [];
        var title = Fitted(page.Title, (int)Math.Min(200, size - 6 - address.Length - 2));
        var at = _ram.AsSpan((int)buffer);
        BinaryPrimitives.WriteUInt16BigEndian(at, (ushort)page.Width);
        BinaryPrimitives.WriteUInt32BigEndian(at[2..], (uint)page.Rows);
        address.CopyTo(at[6..]);
        at[6 + address.Length] = 0;
        title.CopyTo(at[(7 + address.Length)..]);
        at[7 + address.Length + title.Length] = 0;
        var wrote = 8 + address.Length + title.Length;
        Wrote(buffer, wrote);
        return wrote;
    }

    /// <summary>
    /// Rows of the page there, a byte a pixel (NovaOS's colours for pictures), white beyond its end and its right
    /// edge: so many pixels of each, each row so many bytes after the one before (a window's own pixels, say).
    /// </summary>
    private int NetViewRows(uint first, uint buffer, uint rows, uint shape)
    {
        if (_page.View is not { } page || _page.Cube is not { } cube) return ErrNotPicture;
        int width = (int)(shape & 0xFFFF), line = (int)(shape >> 16);
        if (shape == 0) width = line = page.Width;
        if (rows is < 1 or > 4096 || width < 1 || line < width) return ErrBadArgument;
        var need = (long)line * (rows - 1) + width;
        if (buffer > _ram.Length || need > _ram.Length - buffer) return ErrBadArgument;
        var have = Math.Min(width, page.Width);
        for (var i = 0; i < rows; i++)
        {
            var row = _ram.AsSpan((int)(buffer + (long)i * line), width);
            if ((long)first + i < page.Rows)
            {
                cube.AsSpan(((int)first + i) * page.Width, have).CopyTo(row);
                row[have..].Fill(PageView.White);
            }
            else row.Fill(PageView.White);
        }
        Wrote(buffer, need);
        return width * (int)rows;
    }

    /// <summary>The link at a place in the page there: the smallest of those around it (a link in a box that is one too).</summary>
    private int NetViewLink(uint x, uint y, uint buffer, uint size)
    {
        if (_page.View is not { } page) return ErrNotPicture;
        if (size < 2 || buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        PageLink? found = null;
        foreach (var link in page.Links)
            if (x >= link.X && x < (long)link.X + link.Width && y >= link.Y && y < (long)link.Y + link.Height
                && (found is not { } had || (long)link.Width * link.Height < (long)had.Width * had.Height))
                found = link;
        if (found is not { } there) return 0;
        var address = Encoding.UTF8.GetBytes(there.Address);
        if (address.Length + 1 > size) return 0;
        address.CopyTo(_ram.AsSpan((int)buffer));
        _ram[buffer + address.Length] = 0;
        Wrote(buffer, address.Length + 1);
        return address.Length + 1;
    }

    /// <summary>A file of the drive sent into an FTP folder while the program goes on: NETDONE gives the folder's page after it.</summary>
    private int NetPut(uint urlAddress, uint buffer, uint size, uint pathAddress)
    {
        if (Net is null) return ErrNoNet;
        if (ReadString(urlAddress) is not { } url || url.Length == 0) return ErrBadArgument;
        if (size < 64 || buffer > _ram.Length || size > _ram.Length - buffer || urlAddress > _ram.Length - NetUrlSize) return ErrBadArgument;
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path || Resolve(path) is not { } full) return ErrBadArgument;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        if (new FileInfo(full).Length > NetPages.PutMax) return ErrBadArgument;
        var bytes = System.IO.File.ReadAllBytes(full);
        _netCancel?.Cancel();
        _netCancel = new CancellationTokenSource();
        (_netUrl, _netBuffer, _netSize) = (urlAddress, buffer, size);
        var net = Net;
        var cancel = _netCancel.Token;
        var name = Path.GetFileName(full);
        _netTask = Task.Run(() => net.PutAsync(url, name, bytes, cancel), cancel);
        return 1;
    }

    /// <summary>The page fetched, once it is there: its Markdown into the buffer (cut to fit), its address
    /// into the program's; a file is saved in the drive's Downloads folder, and the page says where.</summary>
    private int NetDone()
    {
        if (_netTask is null) return ErrBadArgument;
        if (!_netTask.IsCompleted) return 1;
        var task = _netTask;
        _netTask = null;
        NetPage page;
        try { page = task.GetAwaiter().GetResult(); }
        catch (Exception e) { page = new NetPage(ReadString(_netUrl) ?? "", NetPageKind.Page, "# Could not fetch it\n\n" + e.Message + "\n"); }
        var markdown = page.Markdown;
        _netFile = null;
        if (page.Kind == NetPageKind.File)
        {
            _netFile = page;
            markdown = FilePage(page);
        }
        var url = page.Url;
        while (Encoding.UTF8.GetByteCount(url) > NetUrlSize - 1) url = url[..^1];
        WriteString(url, _netUrl, NetUrlSize);
        var bytes = Encoding.UTF8.GetBytes(markdown);
        var room = (int)_netSize - 1;
        if (bytes.Length > room)
        {
            var note = Encoding.UTF8.GetBytes("\n\n*(The rest is left out: the page is too long.)*\n");
            var cut = Array.LastIndexOf(bytes, (byte)'\n', room - note.Length - 1);
            if (cut < 0) cut = room - note.Length;
            bytes = [.. bytes.AsSpan(0, cut), .. note];
        }
        bytes.CopyTo(_ram.AsSpan((int)_netBuffer));
        _ram[_netBuffer + bytes.Length] = 0;
        Wrote(_netBuffer, bytes.Length + 1);
        return page.Kind switch { NetPageKind.Input => 2, NetPageKind.File => 3, NetPageKind.Secret => 4, _ => 0 };
    }

    private NetPage? _netFile;          // a file fetched that is no page: kept until NETSAVE says where

    // The page for a file that is no page: what it is, and what to do with it (the browser's own links)
    private static string FilePage(NetPage page) =>
        $"# {NetPages.Escape(page.FileName ?? "A file")}\n\nA file, not a page: {NetPages.SizeText(page.Bytes?.Length ?? 0)}. Save it on the drive?\n\n"
        + "- [Download](nova:download) into /Downloads\n- [Download As...](nova:saveas)\n- [Cancel](nova:cancel)\n";

    /// <summary>
    /// The file NETDONE kept saved at a path from the drive's top (a folder's, ending in /: under its own
    /// name there), flags 1 over a file there, 2 under a name of its own (name 2 …), 4 only the path it
    /// would have written back; or (no path) forgotten. The page after it into the buffer.
    /// </summary>
    private int NetSave(uint pathAddress, uint buffer, uint size, uint flags)
    {
        if (_netFile is not { } file) return ErrNotFound;
        if (pathAddress == 0)
        {
            _netFile = null;
            return 0;
        }
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path || path.Length == 0) return ErrBadArgument;
        var name = file.FileName ?? "download";
        if (path.EndsWith('/')) path += name;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (Directory.Exists(full)) return ErrExists;
        if ((flags & 2) != 0)
        {
            var (folder, stem, ext) = (Path.GetDirectoryName(full)!, Path.GetFileNameWithoutExtension(full), Path.GetExtension(full));
            for (var n = 2; System.IO.File.Exists(full); n++) full = Path.Combine(folder, $"{stem} {n}{ext}");
        }
        var drivePath = "/" + Path.GetRelativePath(_root, full).Replace(Path.DirectorySeparatorChar, '/');
        if (WriteString(drivePath, pathAddress, 256) < 0) return ErrBadArgument;
        if ((flags & 4) != 0) return 0;
        if (System.IO.File.Exists(full) && (flags & 1) == 0) return ErrExists;
        Directory.CreateDirectory(Path.GetDirectoryName(full)!);
        SafeFile.WriteAllBytes(full, file.Bytes ?? []);
        if (Sent(full) is var sent && sent != 0) return sent;
        _netFile = null;
        _listed = null;
        Changes++;
        var folderPath = drivePath[..(drivePath.LastIndexOf('/') + 1)];
        var link = drivePath.Replace(" ", "%20");
        var isArchive = false;
        try { isArchive = Archives?.List(full) is { Count: > 0 }; } catch (Exception) { }
        var md = $"# Saved\n\n{NetPages.Escape(Path.GetFileName(full))}, {NetPages.SizeText(file.Bytes?.Length ?? 0)}, is on the drive as {NetPages.Escape(drivePath)}.\n\n"
            + $"- [Open]({link})\n" + (isArchive ? "- [Unpack](nova:unpack) beside it, in a folder of its own\n" : "")
            + $"- [Show in Folder]({folderPath.Replace(" ", "%20")})\n";
        var bytes = Encoding.UTF8.GetBytes(md);
        if (buffer > _ram.Length || size < bytes.Length + 1 || size > _ram.Length - buffer) return 0;
        bytes.CopyTo(_ram.AsSpan((int)buffer));
        _ram[buffer + bytes.Length] = 0;
        Wrote(buffer, bytes.Length + 1);
        return 0;
    }

    /// <summary>Tracker songs as NovaOS's tracker edits them (TRACKREAD, TRACKWRITE, TRACKSONG).</summary>
    public ITrackFiles? Tracks { get; set; }

    // The image's path on the drive (at TrackPath in it): where its samples are looked for
    private const int TrackPathAt = 0x100, TrackPathSize = 256;

    // ── Maps: the map editors' .amosmap (JSON) as an image a program edits ──

    /// <summary>A map's image: "N68M", width.w, height.w, tile size.w, 0.w, the tileset's path (MapTileset
    /// bytes), then a word a cell (−1 empty), all big-endian.</summary>
    public const int MapHeader = 140, MapTileset = 128, MapMaxSide = 1024;

    private int MapRead(uint pathAddress, uint buffer, uint size)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        byte[] image;
        if (TiledMap.IsTiled(full)) image = TiledImage(full) ?? [];
        else try
        {
            using var doc = System.Text.Json.JsonDocument.Parse(System.IO.File.ReadAllBytes(full));
            var root = doc.RootElement;
            var w = root.GetProperty("Width").GetInt32();
            var h = root.GetProperty("Height").GetInt32();
            if (w is < 1 or > MapMaxSide || h is < 1 or > MapMaxSide) return ErrDamaged;
            var cells = root.GetProperty("Data").EnumerateArray().Select(e => e.GetInt32()).ToArray();
            if (cells.Length < w * h) return ErrDamaged;
            var tile = root.TryGetProperty("TileSize", out var t) && t.TryGetInt32(out var ts) ? ts : 0;
            var tileset = root.TryGetProperty("Tileset", out var p) && p.ValueKind == System.Text.Json.JsonValueKind.String ? p.GetString() ?? "" : "";
            image = new byte[MapHeader + w * h * 2];
            "N68M"u8.CopyTo(image);
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(4), (ushort)w);
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(6), (ushort)h);
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(8), (ushort)Math.Clamp(tile, 0, 256));
            var name = Encoding.UTF8.GetBytes(tileset);
            if (name.Length < MapTileset) name.CopyTo(image, 12);
            for (var i = 0; i < w * h; i++)
                BinaryPrimitives.WriteInt16BigEndian(image.AsSpan(MapHeader + i * 2), (short)Math.Clamp(cells[i], -1, 32767));
        }
        catch (Exception e) when (e is System.Text.Json.JsonException or KeyNotFoundException or InvalidOperationException or FormatException)
        {
            return ErrDamaged;
        }
        if (image.Length == 0) return ErrDamaged;
        Array.Copy(image, 0, _ram, buffer, Math.Min(image.Length, (int)size));
        Wrote(buffer, Math.Min(image.Length, (int)size));
        return image.Length;
    }

    // A Tiled map's first tile layer as HOST_MAPREAD's image (its tiles turned over taken as they are; its
    // tileset's picture from the map's folder, or from the drive's top), null if it cannot be
    private byte[]? TiledImage(string full)
    {
        TiledMap map;
        try { map = TiledMap.Read(full); }
        catch (Exception e) when (e is InvalidDataException or IOException or FormatException or System.Xml.XmlException
                                     or System.Text.Json.JsonException or KeyNotFoundException or InvalidOperationException) { return null; }
        if (map.Find(null) is not { } layer) return null;
        int w = map.Width, h = map.Height;
        if (w is < 1 or > MapMaxSide || h is < 1 or > MapMaxSide) return null;
        TiledMap.LayerCells cells;
        try { cells = map.Cells(layer); }
        catch (InvalidDataException) { return null; }
        var image = new byte[MapHeader + w * h * 2];
        "N68M"u8.CopyTo(image);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(4), (ushort)w);
        BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(6), (ushort)h);
        if (cells.Tileset is { Image: { } picture } set && set.TileWidth == set.TileHeight && set.TileWidth is > 0 and <= 256)
        {
            BinaryPrimitives.WriteUInt16BigEndian(image.AsSpan(8), (ushort)set.TileWidth);
            var folder = Path.GetDirectoryName(full)!;
            var name = Path.GetRelativePath(folder, picture).Replace('\\', '/');
            if (name.StartsWith("..") && _root is not null)
            {
                var top = Path.GetRelativePath(Path.GetFullPath(_root), picture).Replace('\\', '/');
                name = top.StartsWith("..") ? "" : "/" + top;
            }
            var bytes = Encoding.UTF8.GetBytes(name);
            if (bytes.Length < MapTileset) bytes.CopyTo(image, 12);
        }
        for (var i = 0; i < w * h; i++)
        {
            var c = cells.Cells[i];
            BinaryPrimitives.WriteInt16BigEndian(image.AsSpan(MapHeader + i * 2), (short)(c < 0 ? -1 : c & 0xFFF));
        }
        return image;
    }

    private int MapWrite(uint pathAddress, uint imageAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (imageAddress > _ram.Length - MapHeader) return ErrBadArgument;
        var head = _ram.AsSpan((int)imageAddress, MapHeader);
        if (!head[..4].SequenceEqual("N68M"u8)) return ErrBadArgument;
        int w = BinaryPrimitives.ReadUInt16BigEndian(head[4..]), h = BinaryPrimitives.ReadUInt16BigEndian(head[6..]);
        int tile = BinaryPrimitives.ReadUInt16BigEndian(head[8..]);
        if (w is < 1 or > MapMaxSide || h is < 1 or > MapMaxSide) return ErrBadArgument;
        if (imageAddress + MapHeader + (long)w * h * 2 > _ram.Length) return ErrBadArgument;
        var nameBytes = head.Slice(12, MapTileset);
        var tileset = Encoding.UTF8.GetString(nameBytes[..(nameBytes.IndexOf((byte)0) is var z && z >= 0 ? z : MapTileset)]);
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (Directory.Exists(full)) return ErrExists;
        if (!Directory.Exists(Path.GetDirectoryName(full))) return ErrNotFound;
        System.Text.Json.Nodes.JsonObject root;                         // (what else the file had: kept)
        try
        {
            root = System.IO.File.Exists(full) && System.Text.Json.Nodes.JsonNode.Parse(System.IO.File.ReadAllBytes(full)) is System.Text.Json.Nodes.JsonObject o ? o : [];
        }
        catch (System.Text.Json.JsonException) { root = []; }
        var cells = new System.Text.Json.Nodes.JsonArray();
        for (var i = 0; i < w * h; i++)
            cells.Add(BinaryPrimitives.ReadInt16BigEndian(_ram.AsSpan((int)imageAddress + MapHeader + i * 2)) is var c && c < 0 ? -1 : (int)c);
        root["Width"] = w;
        root["Height"] = h;
        root["Data"] = cells;
        if (tileset.Length > 0)
        {
            root["Tileset"] = tileset;
            root["TileSize"] = tile;
        }
        SafeFile.WriteAllText(full, root.ToJsonString());
        return Sent(full);
    }

    // ── Sound banks: the sound effect workshop's (SoundBanks), as an image NovaOS's workshop edits ──

    private const int SfxBlock = 128;

    // A bank's image at an address: its length (0: not one, or not all in RAM)
    private int SfxLength(uint address)
    {
        if (Tracks is null || address > _ram.Length - 64u) return 0;
        var length = Tracks.BankLength(_ram.AsSpan((int)address, 64));
        return length > 0 && length <= _ram.Length - address ? length : 0;
    }

    private int SfxRead(uint pathAddress, uint buffer, uint size)
    {
        if (Tracks is null) return ErrNotSong;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        string? full = null;
        if (path.Length > 0)
        {
            if (_root is null) return ErrNoDrive;
            if (Resolve(path) is not { } f) return ErrAccess;
            if (!System.IO.File.Exists(f)) return ErrNotFound;
            full = f;
        }
        byte[] image;
        try { image = Tracks.ReadBank(full); }
        catch (Exception e) when (e is FormatException or InvalidDataException or System.Text.Json.JsonException or IOException) { return ErrNotSong; }
        Array.Copy(image, 0, _ram, buffer, Math.Min(image.Length, (int)size));
        Wrote(buffer, Math.Min(image.Length, (int)size));
        return image.Length;
    }

    private int SfxWrite(uint pathAddress, uint imageAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (Directory.Exists(full)) return ErrExists;
        if (!Directory.Exists(Path.GetDirectoryName(full))) return ErrNotFound;
        if (SfxLength(imageAddress) is var length && length == 0) return ErrBadArgument;
        try { Tracks!.WriteBank(_ram.AsSpan((int)imageAddress, length), full); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        catch (Exception e) when (e is FormatException or System.Text.Json.JsonException) { return ErrBadArgument; }
        return Sent(full);
    }

    private int SfxSound(uint imageAddress, uint effect, uint buffer, uint size)
    {
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (SfxLength(imageAddress) is var length && length == 0) return ErrBadArgument;
        byte[] song;
        try { song = Tracks!.BankSound(_ram.AsSpan((int)imageAddress, length), (int)effect); }
        catch (Exception e) when (e is FormatException or ArgumentException or InvalidDataException or NotSupportedException or System.Text.Json.JsonException) { return ErrNotSong; }
        Array.Copy(song, 0, _ram, buffer, Math.Min(song.Length, (int)size));
        Wrote(buffer, Math.Min(song.Length, (int)size));
        return song.Length;
    }

    private int SfxMake(uint block, uint kind, uint seed)
    {
        if (Tracks is null) return ErrNotSong;
        if (block > _ram.Length - (uint)SfxBlock) return ErrBadArgument;
        Tracks.MakeEffect(_ram.AsSpan((int)block, SfxBlock), (int)kind, (int)seed);
        Wrote(block, SfxBlock);
        return 0;
    }

    private int SfxCurve(uint block, uint buffer, uint size, uint colours)
    {
        if (Tracks is null) return ErrNotSong;
        int w = (int)(size & 0xFFFF), h = (int)(size >> 16);
        if (w is < 8 or > 2048 || h is < 8 or > 2048) return ErrBadArgument;
        if (block > _ram.Length - (uint)SfxBlock || buffer > _ram.Length || w * h > _ram.Length - buffer) return ErrBadArgument;
        var ms = Tracks.EffectCurve(_ram.AsSpan((int)block, SfxBlock), _ram.AsSpan((int)buffer, w * h), w, h, colours);
        Wrote(buffer, w * h);
        return ms;
    }

    private int SfxInst(uint pathAddress, uint imageAddress, uint effect)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (Directory.Exists(full)) return ErrExists;
        if (!Directory.Exists(Path.GetDirectoryName(full))) return ErrNotFound;
        if (SfxLength(imageAddress) is var length && length == 0) return ErrBadArgument;
        string text;
        try { text = Tracks!.EffectInstrument(_ram.AsSpan((int)imageAddress, length), (int)effect); }
        catch (Exception e) when (e is ArgumentException or FormatException or System.Text.Json.JsonException) { return ErrBadArgument; }
        try { SafeFile.WriteAllText(full, text); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        return Sent(full);
    }

    // Assembler put in Devpac's columns, as the editor's Align Columns puts it (UTF-8; a text that is not, byte
    // for byte as Latin-1: what is not space stays as it was)
    /// <summary>
    /// SAY: the words of a speech block spoken into a buffer, as a sound Basic's SAY plays:
    /// [frames.l][rate.l][16-bit samples, big endian]. Its pitch (Hz), speed, throat and melody
    /// are 16.16, 0 for the default voice's (a melody below 0: none, a robot's). → the speech's whole length in frames (as many as fit written).
    /// </summary>
    /// <summary>
    /// PACK: a program on the drive packed beside it, as name-packed.n68 (<see cref="Nova68.Assembler.ProgramPacker"/>:
    /// an unpacker in front of it squeezed) → its size; 0 if it would not get smaller, and then nothing is written.
    /// </summary>
    private int Pack(uint pathAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        var to = Path.Combine(Path.GetDirectoryName(full)!, Path.GetFileNameWithoutExtension(full) + "-packed.n68");
        if (ReadOnly(to)) return ErrAccess;
        byte[] program, packed;
        try
        {
            program = System.IO.File.ReadAllBytes(full);
            packed = Nova68.Assembler.ProgramPacker.Pack(program);
        }
        catch (InvalidDataException) { return ErrBadArgument; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        if (packed.Length >= program.Length) return 0;
        try { SafeFile.WriteAllBytes(to, packed); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        return Sent(to) is var sent and < 0 ? sent : packed.Length;
    }

    /// <summary>SPK_VOICE 1, a modern voice; null (a browser has none): the old one says its words.</summary>
    public IVoice? Voice { get; set; }

    private int Say(uint block, uint buffer, uint size)
    {
        if (block > _ram.Length - SpeechBlockSize) return ErrBadArgument;
        uint R32(uint at) => BinaryPrimitives.ReadUInt32BigEndian(_ram.AsSpan((int)at));
        var text = R32(block);
        var length = R32(block + 4);
        var modern = R32(block + 24) == 1 ? Voice : null;
        if (length == 0 && modern is not null)
        {
            modern.Prepare();                               // nothing to say yet: it is fetched meanwhile
            return 0;
        }
        if (buffer > _ram.Length || size > _ram.Length - buffer || size < 8) return ErrBadArgument;
        if (text > _ram.Length || length > _ram.Length - text || length > 64 * 1024) return ErrBadArgument;
        double Fixed(uint at, double otherwise) => R32(at) is var v and > 0 ? v / 65536.0 : otherwise;
        var d = Speech.Voice.Default;
        var voice = new Speech.Voice(Fixed(block + 8, d.Pitch), Fixed(block + 12, d.Speed), Fixed(block + 16, d.Throat),
            (int)R32(block + 20) < 0 ? 0 : Fixed(block + 20, d.Melody));
        var words = System.Text.Encoding.UTF8.GetString(_ram, (int)text, (int)length);
        var rate = Speech.Rate;
        var samples = modern?.Say(words, voice.Speed);
        if (samples is null) samples = Speech.Say(words, voice);
        else rate = modern!.Rate;
        var frames = (int)Math.Min(samples.Length, (size - 8) / 2);
        BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan((int)buffer), (uint)frames);
        BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan((int)buffer + 4), (uint)rate);
        for (var i = 0; i < frames; i++)
        {
            _ram[buffer + 8 + i * 2] = (byte)(samples[i] >> 8);
            _ram[buffer + 9 + i * 2] = (byte)samples[i];
        }
        Wrote(buffer, 8 + frames * 2);
        return samples.Length;
    }

    private int AlignAsm(uint text, uint length, uint buffer, uint room)
    {
        if (text > _ram.Length || length > _ram.Length - text || buffer > _ram.Length || room > _ram.Length - buffer) return ErrBadArgument;
        System.Text.Encoding encoding = new System.Text.UTF8Encoding(false, throwOnInvalidBytes: true);
        string source;
        try { source = encoding.GetString(_ram, (int)text, (int)length); }
        catch (System.Text.DecoderFallbackException)
        {
            encoding = System.Text.Encoding.Latin1;
            source = encoding.GetString(_ram, (int)text, (int)length);
        }
        var aligned = encoding.GetBytes(Nova68.Assembler.AsmColumns.AlignText(source));
        var n = Math.Min(aligned.Length, (int)room);
        Array.Copy(aligned, 0, _ram, buffer, n);
        Wrote(buffer, n);
        return aligned.Length;
    }

    private int TrackRead(uint pathAddress, uint buffer, uint size)
    {
        if (Tracks is null) return ErrNotSong;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        string? full = null;
        if (path.Length > 0)
        {
            if (_root is null) return ErrNoDrive;
            if (Resolve(path) is not { } f) return ErrAccess;
            if (!System.IO.File.Exists(f)) return ErrNotFound;
            full = f;
        }
        byte[]? image;
        try { image = Tracks.Read(full, path); }
        catch (Exception e) when (e is FormatException or InvalidDataException or System.Text.Json.JsonException) { image = null; }
        if (image is null) return ErrNotSong;
        Array.Copy(image, 0, _ram, buffer, Math.Min(image.Length, (int)size));
        Wrote(buffer, Math.Min(image.Length, (int)size));
        return image.Length;
    }

    /// <summary>The most rows all the frames of an animation have, as HOST_PICREAD gives them (as Paint keeps them).</summary>
    public const int MostRows = 8192;

    // An old picture (OldPictures) as a PNG into the buffer: as much as fits, its whole length; made smaller first
    // if the flags give the most it may be across and down
    private int PicRead(uint pathAddress, uint buffer, uint size, uint flags)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (!OldPictures.Known(path)) return ErrNotPicture;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        byte[] png;
        try
        {
            var file = System.IO.File.ReadAllBytes(full);
            // (bits 0 and 1 both: an animation's frames, all of them, in a palette of their own: chosen for them if they have none)
            var picture = (flags & 3) == 3 ? OldPictures.Animation(file, full) : OldPictures.Read(file, full);
            if (picture.Frames > 1) picture = OldPictures.Reduced(picture);     // (255 colours at most: an .n68i's)
            int mostWidth = (int)(flags >> 4 & 0x3FFF), mostHeight = (int)(flags >> 18 & 0x3FFF);
            var fitted = OldPictures.Fit(picture, mostWidth, mostHeight);
            byte[] Made() => ((flags & 1) != 0 ? OldPictures.N68i(fitted) : null) ?? OldPictures.Png(fitted);
            png = Made();
            // (one that may be made smaller, and is still more than the buffer holds, or whose frames are more rows than
            // an .n68i's are: smaller yet, until it is not)
            for (var n = 0; n < 12 && (png.Length > size || fitted.Frames * fitted.Height > MostRows) && size >= 4096 && mostWidth > 0 && mostHeight > 0
                && fitted.Width > 32 && fitted.Height > 32; n++)
            {
                fitted = OldPictures.Fit(picture, fitted.Width * 4 / 5, fitted.Height * 4 / 5);
                png = Made();
            }
        }
        catch (Exception e) when (e is InvalidDataException or IndexOutOfRangeException or ArgumentException) { return ErrNotPicture; }
        Array.Copy(png, 0, _ram, buffer, Math.Min(png.Length, (int)size));
        Wrote(buffer, Math.Min(png.Length, (int)size));
        return png.Length;
    }

    // A Calamus document (CalamusDocument) as a .folio into the buffer: as much as fits, its whole length
    private int DocRead(uint pathAddress, uint buffer, uint size)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        byte[] folio;
        try
        {
            var file = System.IO.File.ReadAllBytes(full);
            if (!CalamusDocument.IsCdk(file)) return ErrNotDocument;
            folio = CalamusDocument.ToFolio(file);
        }
        catch (Exception e) when (e is InvalidDataException or IndexOutOfRangeException or ArgumentException) { return ErrNotDocument; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        Array.Copy(folio, 0, _ram, buffer, Math.Min(folio.Length, (int)size));
        Wrote(buffer, Math.Min(folio.Length, (int)size));
        return folio.Length;
    }

    // A Calamus font (CalamusFont) as an .n68f of so many rows into the buffer: as much as fits; its length, and
    // above it how many of its letters were wider than a bitmap font's 16 pixels and were narrowed to them. Or
    // (rows FontOutline) as an outline font, an .n68o, for Folio: its length; FontOutlineBold, the bold font
    // that Calamus's names say goes with it (TIME__50: TIME_100), if it is beside it
    private int FontRead(uint pathAddress, uint buffer, uint size, uint rows)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        byte[] font;
        int narrowed;
        try
        {
            var file = System.IO.File.ReadAllBytes(full);
            if (!CalamusFont.IsCfn(file)) return ErrNotFont;
            if (rows is FontOutline or FontOutlineBold)
            {
                if (rows == FontOutlineBold)                    // the bold one of its name, beside it
                {
                    var folder = Path.GetDirectoryName(full);
                    if (CalamusFont.BoldName(Path.GetFileNameWithoutExtension(full)) is not { } bold || folder is null || !Directory.Exists(folder))
                        return ErrNotFound;
                    var beside = Directory.EnumerateFiles(folder).FirstOrDefault(f =>
                        string.Equals(Path.GetFileName(f), bold + Path.GetExtension(full), StringComparison.OrdinalIgnoreCase));
                    if (beside is null) return ErrNotFound;
                    file = System.IO.File.ReadAllBytes(beside);
                    if (!CalamusFont.IsCfn(file)) return ErrNotFound;
                }
                font = CalamusFont.ToOutline(file).Font;
                narrowed = 0;
            }
            else
            {
                (var made, _, narrowed) = CalamusFont.ToBitmap(file, rows == 0 ? 16 : (int)Math.Min(rows, 255));
                font = made.Write();
            }
        }
        catch (Exception e) when (e is InvalidDataException or IndexOutOfRangeException or ArgumentException) { return ErrNotFont; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        Array.Copy(font, 0, _ram, buffer, Math.Min(font.Length, (int)size));
        Wrote(buffer, Math.Min(font.Length, (int)size));
        return narrowed << 16 | font.Length;
    }

    // The image at an address: its length, as its header says (0: not one, or not all in RAM)
    private int TrackLength(uint address)
    {
        if (Tracks is null || address > _ram.Length - 64u) return 0;
        var length = Tracks.Length(_ram.AsSpan((int)address, 64));
        return length > 0 && length <= _ram.Length - address ? length : 0;
    }

    private int TrackWrite(uint pathAddress, uint imageAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (Directory.Exists(full)) return ErrExists;
        if (TrackLength(imageAddress) is var length && length == 0) return ErrBadArgument;
        try { Tracks!.Write(_ram.AsSpan((int)imageAddress, length), full); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        catch (Exception e) when (e is FormatException or System.Text.Json.JsonException) { return ErrBadArgument; }
        return Sent(Path.GetDirectoryName(full)!);          // (its samples beside it too)
    }

    private int TrackSong(uint imageAddress, uint buffer, uint size)
    {
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        if (TrackLength(imageAddress) is var length && length == 0) return ErrBadArgument;
        var image = _ram.AsSpan((int)imageAddress, length);
        var folder = TrackFolder(image);
        byte[]? song;
        try { song = Tracks!.Compile(image, folder, Tried(image, TrackTryLineAt), Tried(image, TrackTryDrumsAt)); }
        catch (Exception e) when (e is FormatException or InvalidDataException or NotSupportedException or System.Text.Json.JsonException) { song = null; }
        if (song is null) return ErrNotSong;
        // In place (TRK_PLAYFLAGS bit 0): over the song playing there, only if it is laid out the same
        // (its header the same up to where it starts), so that the player reads on as it was: an
        // instrument changed is heard from its next note
        if ((BinaryPrimitives.ReadUInt16BigEndian(image[TrackPlayFlagsAt..]) & 1) != 0
            && (song.Length > size || !song.AsSpan(0, TrackSameHeader).SequenceEqual(_ram.AsSpan((int)buffer, TrackSameHeader))))
            return ErrNotSame;
        Array.Copy(song, 0, _ram, buffer, Math.Min(song.Length, (int)size));
        Wrote(buffer, Math.Min(song.Length, (int)size));
        return song.Length;
    }

    private const int TrackPlayFlagsAt = 0x1E, TrackSameHeader = 0x2C;

    // What is tried in the song (TRK_TRYLINE, TRK_TRYDRUMS: a block's address, 0 none)
    private const int TrackTryLineAt = 0x60, TrackTryDrumsAt = 0x64, TrackBlock = 640;
    private ReadOnlySpan<byte> Tried(ReadOnlySpan<byte> image, int at)
    {
        var block = BinaryPrimitives.ReadUInt32BigEndian(image[at..]);
        return block == 0 || block > _ram.Length - (uint)TrackBlock ? default : _ram.AsSpan((int)block, TrackBlock);
    }

    // The 303's lines and the drum grooves of NovaOS's tracker: made, changed, put in the image, kept (TMK_…)
    private const uint TrackNames = 0, TrackKeep = 11, TrackForget = 12, TrackWrites = 10, TrackSound = 8;
    private const int TrackNamesRoom = 128 * 32;
    private int TrackMake(uint imageAddress, uint block, uint op, uint value)
    {
        if (!TrackRoomAt(imageAddress) || block > _ram.Length - (uint)TrackBlock) return ErrBadArgument;
        var names = op == TrackNames ? value : 0;
        if (names > _ram.Length - (uint)TrackNamesRoom) return ErrBadArgument;
        var kept = _root is null ? null : Resolve("/system");
        if (op is TrackKeep or TrackForget && (kept is null || ReadOnly(kept))) return ErrAccess;
        if (op is TrackWrites or TrackSound) Wrote(imageAddress, TrackRoom);
        if (op == TrackNames) Wrote(names, TrackNamesRoom);
        else Wrote(block, TrackBlock);
        try
        {
            if (op is TrackKeep) Directory.CreateDirectory(kept!);
            var given = _ram.AsSpan((int)block, TrackBlock).ToArray();         // (the block may lie in the image's room)
            var result = Tracks!.Make(_ram.AsSpan((int)imageAddress, TrackRoom), given, (int)op, value,
                op == TrackNames ? _ram.AsSpan((int)names, TrackNamesRoom) : default, kept);
            if (op != TrackNames) given.CopyTo(_ram.AsSpan((int)block, TrackBlock));
            if (op is TrackKeep or TrackForget && result >= 0 && Sent(kept!) is < 0 and var error) return error;
            return result;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        catch (Exception e) when (e is FormatException or ArgumentException or System.Text.Json.JsonException) { return ErrBadArgument; }
    }

    // An image's room, as much as the largest takes (TrackRoom): not all in RAM, or not an image → 0
    private const int TrackRoom = 0x1002800 + 0x100000, InstBlock = 2048;
    private bool TrackRoomAt(uint address) =>
        TrackLength(address) > 0 && address <= _ram.Length - (uint)TrackRoom;

    private int TrackInsts(uint imageAddress, uint pathAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        if (!TrackRoomAt(imageAddress)) return ErrBadArgument;
        Wrote(imageAddress, TrackRoom);
        try { return Tracks!.TakeInstruments(_ram.AsSpan((int)imageAddress, TrackRoom), full); }
        catch (Exception e) when (e is FormatException or IOException or System.Text.Json.JsonException) { return ErrNotSong; }
    }

    // Where an image's samples are looked for from: its song's folder, or the drive's top for a song
    // not saved yet (a sample's path from the drive's top is found from either)
    private string? TrackFolder(ReadOnlySpan<byte> image)
    {
        var pathBytes = image.Slice(TrackPathAt, TrackPathSize);
        var end = pathBytes.IndexOf((byte)0);
        var path = Encoding.UTF8.GetString(end < 0 ? pathBytes : pathBytes[..end]);
        if (_root is null) return null;
        return path.Length > 0 && Resolve(path) is { } full ? Path.GetDirectoryName(full) : _root;
    }

    private int TrackInstGet(uint imageAddress, uint number, uint block)
    {
        if (TrackLength(imageAddress) is var length && length == 0) return ErrBadArgument;
        if (block > _ram.Length - (uint)InstBlock) return ErrBadArgument;
        var image = _ram.AsSpan((int)imageAddress, length);
        Wrote(block, InstBlock);
        try { Tracks!.GetInstrument(image, (int)number, _ram.AsSpan((int)block, InstBlock), TrackFolder(image), _root); }
        catch (Exception e) when (e is FormatException or ArgumentException or System.Text.Json.JsonException) { return ErrBadArgument; }
        return 0;
    }

    private int TrackInstSet(uint imageAddress, uint number, uint block)
    {
        if (!TrackRoomAt(imageAddress)) return ErrBadArgument;
        if (block > _ram.Length - (uint)InstBlock) return ErrBadArgument;
        try
        {
            var settings = _ram.AsSpan((int)block, InstBlock).ToArray();      // (the block may lie in the image's room)
            var room = _ram.AsSpan((int)imageAddress, TrackRoom);
            Wrote(imageAddress, TrackRoom);
            return Tracks!.SetInstrument(room, (int)number, settings, TrackFolder(room), _root);
        }
        catch (Exception e) when (e is FormatException or ArgumentException or System.Text.Json.JsonException) { return ErrBadArgument; }
    }

    private int SongInfo(uint pathAddress, uint buffer, uint size)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        if (buffer > _ram.Length || size > _ram.Length - buffer || size == 0) return ErrBadArgument;
        string? info;
        try
        {
            info = SongInfoReader?.Invoke(full);
        }
        catch (Exception e) when (e is FormatException or InvalidDataException) { info = null; }
        if (info is null) return ErrNotSong;
        var bytes = Encoding.UTF8.GetBytes(info);
        var n = (int)Math.Min(bytes.Length, size - 1);
        while (n > 0 && n < bytes.Length && (bytes[n] & 0xC0) == 0x80) n--;      // (not inside a letter)
        bytes.AsSpan(0, n).CopyTo(_ram.AsSpan((int)buffer));
        _ram[buffer + n] = 0;
        Wrote(buffer, n + 1);
        return bytes.Length;
    }

    private (string Path, DateTime Time, int Tune, byte[] Song)? _lastSong;

    /// <summary>A build waits: the machine runs it between time slices, with <see cref="RunPendingBuild"/>.</summary>
    public bool BuildPending => _buildState == 1 && _buildSource is not null;

    /// <summary>Raised by BUILD, for the machine to end the time slice.</summary>
    public event Action? BuildRequested;

    /// <summary>The program the ROM starts at start-up, relative to <see cref="Root"/>.</summary>
    public string? BootPath { get; set; }

    /// <summary>
    /// The host's build, as NovaOS's About box shows it (HOST_BUILD): Nova 68's release and the commit it
    /// was built from, as the build put them in this assembly ("0.7.0+5544f5e…": "Nova 68 0.7.0 (5544f5e)").
    /// </summary>
    public string BuildText { get; set; } = BuildOf(typeof(HostInterface).Assembly);

    /// <summary>An app NovaOS is asked to open again, rebuilt (its path from the drive's top, "/apps/x.app"):
    /// it asks each frame (HOST_APPRELOAD), and once given the ask is gone.</summary>
    public string? AppToReload { get; set; }

    /// <summary>
    /// A value from outside the machine as the host reads it (the clock, as ticks): given what was read, it
    /// gives what the machine gets. The rewinding notes each, and gives the one read then when it runs the
    /// machine again (<see cref="Rewind"/>), so that it runs as it did. Null: as read.
    /// </summary>
    public Func<long, long>? FromOutside { get; set; }

    private int AppReload(uint buffer, uint size)
    {
        if (AppToReload is not { } path) return 0;
        AppToReload = null;
        return WriteString(path, buffer, size);
    }

    public static string BuildOf(System.Reflection.Assembly assembly)
    {
        var version = assembly.GetCustomAttributes(typeof(System.Reflection.AssemblyInformationalVersionAttribute), false)
            .OfType<System.Reflection.AssemblyInformationalVersionAttribute>().FirstOrDefault()?.InformationalVersion ?? "";
        var plus = version.IndexOf('+');
        if (plus < 0) return version.Length > 0 ? $"Nova 68 {version}" : "Nova 68";
        var commit = version[(plus + 1)..];
        return $"Nova 68 {version[..plus]} ({commit[..Math.Min(7, commit.Length)]})";
    }

    /// <summary>
    /// Counts what changed the drive's files: written (and closed), folders made, renamed, copied,
    /// deleted, built. The web page keeps the drive in the browser when it has gone up.
    /// </summary>
    public int Changes { get; private set; }

    public void Mount(string? folder)
    {
        CloseAll();
        _root = folder is null ? null : Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        LiveEnd();
        try
        {
            // (a real disk shown when the machine was last on: its files were only listed, so it is gone)
            if (_root is not null && Directory.Exists(_root))
                foreach (var left in Directory.GetDirectories(_root, ".*"))
                    if (System.IO.File.Exists(Path.Combine(left, LiveMark))) Directory.Delete(left, recursive: true);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        _cwd = "";
        _listed = null;
        _stamps.Clear();
    }

    public void Reset()
    {
        CloseAll();
        Sounds.Reset();
        _cwd = "";
        _arg0 = _arg1 = _arg2 = _arg3 = 0;
        _result = 0;
        _powerAsked = null;                         // (the power button: the host's again, and the machine on)
        _powerPressed = _powerAnswering = PoweredOff = RunsApps = false;
    }

    public uint Read(uint offset, int size)
    {
        uint reg = offset & ~3u;
        uint value = reg switch
        {
            Arg0 => _arg0,
            Arg1 => _arg1,
            Arg2 => _arg2,
            Arg3 => _arg3,
            Result => (uint)_result,
            _ => 0,
        };
        return SubRegister(value, offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        uint reg = offset & ~3u;
        switch (reg)
        {
            case Arg0: _arg0 = Merge(_arg0, offset, value, size); break;
            case Arg1: _arg1 = Merge(_arg1, offset, value, size); break;
            case Arg2: _arg2 = Merge(_arg2, offset, value, size); break;
            case Arg3: _arg3 = Merge(_arg3, offset, value, size); break;
            case Command:
                _result = Execute(Merge(0, offset, value, size));
                _arg3 = 0;                                          // (most commands take three: the ROM sets those)
                break;
        }
    }

    private int Execute(uint command)
    {
        // what changes files: the folders listed are listed again
        if (command is CmdMakeDir or CmdRename or CmdCopy or CmdCopyStart or CmdCopyStep or CmdCopyStop or CmdFloppyStep or CmdDelete or CmdBuild or CmdTrackWrite or CmdArcExtract or CmdArcCreate or CmdNetSave or CmdPrnEnd or CmdPrnPrint or CmdMapWrite or CmdSfxWrite or CmdSfxInst
            || command == CmdTrackMake && (_arg2 is TrackKeep or TrackForget)
            || command == CmdWrite && Link(_arg0) is null
            || command == CmdOpen && _arg1 != 0 && !IsLinkAddress(_arg0))
        {
            _listed = null;
            Changes++;
        }
        try
        {
            return command switch
            {
                CmdOpen => Open(_arg0, _arg1),
                CmdClose => Close(_arg0),
                CmdRead => Transfer(_arg0, _arg1, _arg2, write: false),
                CmdWrite => Transfer(_arg0, _arg1, _arg2, write: true),
                CmdSeek => Seek(_arg0, (int)_arg1, _arg2),
                CmdBootPath => WriteString(BootPath ?? "", _arg0, _arg1),
                CmdBuildInfo => WriteString(BuildText, _arg0, _arg1),
                CmdAppReload => AppReload(_arg0, _arg1),
                CmdMapRead => MapRead(_arg0, _arg1, _arg2),
                CmdMapWrite => MapWrite(_arg0, _arg1),
                CmdSfxRead => SfxRead(_arg0, _arg1, _arg2),
                CmdSfxWrite => SfxWrite(_arg0, _arg1),
                CmdSfxSound => SfxSound(_arg0, _arg1, _arg2, _arg3),
                CmdSfxMake => SfxMake(_arg0, _arg1, _arg2),
                CmdSfxCurve => SfxCurve(_arg0, _arg1, _arg2, _arg3),
                CmdSfxInst => SfxInst(_arg0, _arg1, _arg2),
                CmdAlignAsm => AlignAsm(_arg0, _arg1, _arg2, _arg3),
                CmdSay => Say(_arg0, _arg1, _arg2),
                CmdPack => Pack(_arg0),
                CmdTrackMake => TrackMake(_arg0, _arg1, _arg2, _arg3),
                CmdDirEntry => DirEntry(_arg0, (int)_arg1, _arg2),
                CmdSetDir => SetDir(_arg0),
                CmdDirInfo => DirInfo(_arg0, (int)_arg1, _arg2),
                CmdTime => Time(_arg0),
                CmdMakeDir => MakeDir(_arg0),
                CmdRename => MoveOrCopy(_arg0, _arg1, copy: false),
                CmdCopy => MoveOrCopy(_arg0, _arg1, copy: true),
                CmdDelete => Delete(_arg0),
                CmdBuild => Build(_arg0, _arg1),
                CmdBuilt => _buildState,
                CmdSong => Song(_arg0, _arg1, _arg2),
                CmdClipPut => ClipPut(_arg0, _arg1),
                CmdClipGet => ClipGet(_arg0, _arg1),
                CmdAppLoaded => AppWasLoaded(_arg0, _arg1),
                CmdSongInfo => SongInfo(_arg0, _arg1, _arg2),
                CmdSoundPlay => Sounds.Play(_arg0, _arg1 != 0),
                CmdSoundPos => Sounds.Position((int)_arg0),
                CmdSoundStop => Sounds.Stop((int)_arg0),
                CmdTrackRead => TrackRead(_arg0, _arg1, _arg2),
                CmdPicRead => PicRead(_arg0, _arg1, _arg2, _arg3),
                CmdDocRead => DocRead(_arg0, _arg1, _arg2),
                CmdFontRead => FontRead(_arg0, _arg1, _arg2, _arg3),
                CmdNetState => NetState(_arg0),
                CmdNetSize => NetSize(_arg0, _arg1, _arg2),
                CmdTrackWrite => TrackWrite(_arg0, _arg1),
                CmdTrackSong => TrackSong(_arg0, _arg1, _arg2),
                CmdTrackInsts => TrackInsts(_arg0, _arg1),
                CmdTrackInstGet => TrackInstGet(_arg0, _arg1, _arg2),
                CmdTrackInstSet => TrackInstSet(_arg0, _arg1, _arg2),
                CmdNetGet => NetGet(_arg0, _arg1, _arg2, _arg3),
                CmdNetDone => NetDone(),
                CmdNetPut => NetPut(_arg0, _arg1, _arg2, _arg3),
                CmdNetSave => NetSave(_arg0, _arg1, _arg2, _arg3),
                CmdPrnWrite => PrnWrite(_arg0, _arg1),
                CmdPrnEnd => PrnEnd(_arg0, _arg1),
                CmdPrnOpen => PrnOpen(_arg0, _arg1),
                CmdPrnView => PrnView(_arg0, _arg1, _arg2, _arg3),
                CmdPrnPaper => PrnPaper(_arg0),
                CmdPrnPages => PrnPages(_arg0, _arg1, _arg2),
                CmdPrnPrint => PrnPrint(_arg0, _arg1),
                CmdPower => Power(_arg0),
                CmdDirSize => DirSize(_arg0, _arg1),
                CmdDriveFree => DriveFree(_arg0),
                CmdIconRead => IconRead(_arg0, _arg1, _arg2),
                CmdCopyStart => CopyStart(_arg0, _arg1, _arg2),
                CmdCopyStep => CopyStep(_arg0, _arg1, _arg2),
                CmdCopyStop => CopyStop(),
                CmdFloppyInfo => FloppyInfo(_arg0, _arg1),
                CmdFloppyRead => FloppyRead(_arg0, _arg1 != 0),
                CmdFloppyStep => FloppyStep(_arg0, _arg1),
                CmdFloppyStop => FloppyStop(_arg0),
                CmdFloppyWrite => FloppyWrite(_arg0, _arg1),
                CmdNetPicture => NetPicture(_arg0, _arg1, _arg2, _arg3),
                CmdNetView => NetView(_arg0, _arg3),
                CmdNetViewDone => NetViewDone(_arg1, _arg2),
                CmdNetViewRows => NetViewRows(_arg0, _arg1, _arg2, _arg3),
                CmdNetViewLink => NetViewLink(_arg0, _arg3, _arg1, _arg2),
                CmdFloppyWatch => RealDrive is null ? ErrBadCommand : RealDrive.Watch(_arg0 != 0),
                CmdDiskNew => DiskNew(_arg0, _arg1),
                CmdDiskSave => DiskSave(_arg0, _arg1 != 0, _arg2),
                CmdDirStamp => DirStamp(_arg0, _arg1 != 0),
                CmdPrnScroll => PrnScroll((int)_arg0, _arg1, _arg2),
                CmdArcList => ArcList(_arg0, _arg1, _arg2),
                CmdArcExtract => ArcExtract(_arg0, _arg1, _arg2, _arg3),
                CmdArcCreate => ArcCreate(_arg0, _arg1),
                _ => ErrBadCommand,
            };
        }
        catch (FileNotFoundException) { return ErrNotFound; }
        catch (DirectoryNotFoundException) { return ErrNotFound; }
        catch (UnauthorizedAccessException) { return ErrAccess; }
        catch (IOException) { return ErrIo; }
        // Anything else (a damaged file that its reader did not see through): told as such, and the machine
        // runs on. It is called from the CPU core, where an exception would end the whole process
        catch (Exception e)
        {
            Console.Error.WriteLine($"Host command {command:X}: {e}");
            return command switch
            {
                CmdSong or CmdSongInfo or CmdTrackRead or CmdTrackSong or CmdTrackInsts => ErrNotSong,
                CmdArcList or CmdArcExtract => ErrDamaged,
                CmdPicRead => ErrNotPicture,
                CmdDocRead => ErrNotDocument,
                CmdFontRead => ErrNotFont,
                _ => ErrIo,
            };
        }
    }

    /// <summary>
    /// Entry n of a folder on the drive, as the ROM's program list shows it: the folders first
    /// (with a / after the name), then the programs (.n68), each in alphabetical order.
    /// Hidden entries and build folders (bin, obj) are left out.
    /// </summary>
    private int DirEntry(uint pathAddress, int index, uint buffer)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        var folder = path.Trim('/', '\\').Length == 0 ? _root : Resolve("/" + path);
        if (folder is null) return ErrAccess;
        if (!Directory.Exists(folder)) return ErrNotFound;
        var entries = Directory.GetDirectories(folder).Select(Path.GetFileName).Where(n => n is not null && Shown(n))
            .Order(StringComparer.OrdinalIgnoreCase).Select(n => n + "/")
            .Concat(Directory.GetFiles(folder, "*.n68").Select(Path.GetFileName).Where(n => n is not null && Shown(n))
                .Order(StringComparer.OrdinalIgnoreCase)!)
            .ToList();
        if (index < 0 || index >= entries.Count) return 0;
        var name = entries[index]!;
        if (Encoding.UTF8.GetByteCount(name) > DirEntrySize - 1) name = ShortName(name);
        return WriteString(name, buffer, DirEntrySize);
    }

    /// <summary>
    /// Entry n of a folder, every file in it, for a file manager: the folders first (with a / after the
    /// name), then the files, each in alphabetical order, hidden ones and build folders left out. The
    /// 64 bytes: the size (−1 for a folder) and the time it was last changed (local time, as seconds since 1970),
    /// longs, big endian, then the name, UTF-8 and zero-terminated, at most 55 bytes (a longer one as <see cref="ShortName"/>).
    /// </summary>
    private int DirInfo(uint pathAddress, int index, uint buffer)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        var folder = path.Trim('/', '\\').Length == 0 ? _root : Resolve("/" + path);
        if (folder is null) return ErrAccess;
        if (!Directory.Exists(folder)) return ErrNotFound;
        if (buffer > _ram.Length - DirEntrySize) return ErrBadArgument;
        var entries = Listed(folder);
        if (index < 0 || index >= entries.Count) return 0;
        var (name, size, time) = entries[index];
        name = ShortName(name);
        var at = (int)buffer;
        BinaryPrimitives.WriteInt32BigEndian(_ram.AsSpan(at), (int)Math.Clamp(size, -1, int.MaxValue));
        Wrote(at, 8);
        var local = (long)(time.ToLocalTime() - DateTime.UnixEpoch).TotalSeconds;   // the clock on the wall, as TIME gives it
        BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan(at + 4), (uint)Math.Clamp(local, 0, uint.MaxValue));
        return WriteString(name, buffer + 8, DirEntrySize - 8);
    }

    /// <summary>The most files and folders DIRSIZE counts: a drive with more is not gone through to its end.</summary>
    public const int DirSizeMost = 200_000;

    /// <summary>
    /// How much is in a folder and in the folders in it, of what DIRINFO tells of (hidden files and build folders left
    /// out; a link to another folder is not followed). Sixteen bytes, longs, big endian: the files, the folders, their
    /// bytes (2 GB − 1 if there are more) and the same in kilobytes. 1 if it stopped at <see cref="DirSizeMost"/>.
    /// </summary>
    private int DirSize(uint pathAddress, uint buffer)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        var folder = path.Trim('/', '\\').Length == 0 ? _root : Resolve("/" + path);
        if (folder is null) return ErrAccess;
        if (buffer > _ram.Length - 16) return ErrBadArgument;
        int files = 0, folders = 0;
        long bytes = 0;
        if (System.IO.File.Exists(folder))                      // (a file: itself)
        {
            files = 1;
            bytes = Remote?.SizeOf(folder) ?? new FileInfo(folder).Length;
        }
        else if (!Directory.Exists(folder)) return ErrNotFound;
        var left = new Stack<DirectoryInfo>();
        if (files == 0) left.Push(new DirectoryInfo(folder));
        while (left.Count > 0 && files + folders < DirSizeMost)
        {
            try
            {
                foreach (var entry in left.Pop().EnumerateFileSystemInfos())
                {
                    if (!Shown(entry.Name)) continue;
                    if (entry is FileInfo file)
                    {
                        files++;
                        bytes += Remote?.SizeOf(file.FullName) ?? file.Length;
                    }
                    else if (entry is DirectoryInfo inner)
                    {
                        folders++;
                        if (inner.LinkTarget is null) left.Push(inner);
                    }
                    if (files + folders >= DirSizeMost) break;
                }
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }     // (one that cannot be read counts as empty)
        }
        var at = _ram.AsSpan((int)buffer);
        BinaryPrimitives.WriteInt32BigEndian(at, files);
        BinaryPrimitives.WriteInt32BigEndian(at[4..], folders);
        BinaryPrimitives.WriteInt32BigEndian(at[8..], (int)Math.Min(bytes, int.MaxValue));
        BinaryPrimitives.WriteInt32BigEndian(at[12..], (int)Math.Min((bytes + 1023) / 1024, int.MaxValue));
        Wrote(buffer, 16);
        return files + folders >= DirSizeMost ? 1 : 0;
    }

    /// <summary>
    /// The room on the disk the drive's folder is kept on: eight bytes, two longs, big endian: what is free of it
    /// for this user and all of it, in kilobytes (2 TB − 1 KB if there is more). An error where it is not told.
    /// </summary>
    private int DriveFree(uint buffer)
    {
        if (_root is null) return ErrNoDrive;
        if (buffer > _ram.Length - 8) return ErrBadArgument;
        long free, all;
        try
        {
            var full = Path.GetFullPath(_root);
            var disk = new DriveInfo(OperatingSystem.IsWindows() ? Path.GetPathRoot(full)! : full);
            (free, all) = (disk.AvailableFreeSpace, disk.TotalSize);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException or PlatformNotSupportedException)
        {
            return ErrIo;
        }
        if (all <= 0) return ErrIo;
        var at = _ram.AsSpan((int)buffer);
        BinaryPrimitives.WriteInt32BigEndian(at, (int)Math.Clamp(free / 1024, 0, int.MaxValue));
        BinaryPrimitives.WriteInt32BigEndian(at[4..], (int)Math.Min(all / 1024, int.MaxValue));
        Wrote(buffer, 8);
        return 0;
    }

    /// <summary>
    /// A name as DIRINFO gives it: itself, or if it is longer than there is room for, its start, a mark made of
    /// all of it (~ and four hexadecimal digits) and its extension: "A_very_long_na~3f0c.sid". The file is found
    /// by that name too (<see cref="Resolve"/>), so that a program can open what it was told is there.
    /// </summary>
    public static string ShortName(string name)
    {
        const int room = DirEntrySize - 9;
        name = Composed(name);
        if (Encoding.UTF8.GetByteCount(name) <= room) return name;
        var folder = name.EndsWith('/');
        if (folder) name = name[..^1];
        var mark = 2166136261u;                             // (FNV-1a, folded: the same each time)
        foreach (var b in Encoding.UTF8.GetBytes(name)) mark = (mark ^ b) * 16777619;
        var ext = folder ? "" : Path.GetExtension(name);
        if (Encoding.UTF8.GetByteCount(ext) > 12) ext = "";
        var end = $"~{(mark >> 16 ^ mark) & 0xFFFF:x4}{ext}{(folder ? "/" : "")}";
        var stem = new StringBuilder();
        var left = room - Encoding.UTF8.GetByteCount(end);
        foreach (var rune in name.EnumerateRunes())
        {
            if ((left -= rune.Utf8SequenceLength) < 0) break;
            stem.Append(rune);
        }
        return stem + end;
    }

    /// <summary>
    /// A text with its accents in their letters, as the machine's fonts have them. A Mac's Finder names a file with å as
    /// an a and a ring by itself (Unicode's other way of writing it), which a program would draw as two.
    /// </summary>
    private static string Composed(string text)
    {
        try { return text.IsNormalized() ? text : text.Normalize(); }
        catch (ArgumentException) { return text; }          // (not all of it Unicode: as it is)
    }

    // A part of a path as it is on the computer: one with ShortName's mark that is not there is the long name it stands
    // for, and one with an å that is not there may be there with its ring by itself (a Mac finds it either way)
    private static string LongName(string folder, string part)
    {
        if (!Ascii.IsValid(part) && !Path.Exists(Path.Combine(folder, part)) && Directory.Exists(folder)
            && Directory.EnumerateFileSystemEntries(folder).Select(e => Path.GetFileName(e)).FirstOrDefault(n => Composed(n) == Composed(part)) is { } same)
            return same;
        var at = part.LastIndexOf('~');
        if (at < 0 || part.Length < at + 5 || part.AsSpan(at + 1, 4).ContainsAnyExcept("0123456789abcdef") || !Directory.Exists(folder)
            || Path.Exists(Path.Combine(folder, part))) return part;
        foreach (var entry in Directory.EnumerateFileSystemEntries(folder))
        {
            var name = Path.GetFileName(entry);
            if (Encoding.UTF8.GetByteCount(name) >= DirEntrySize - 9 && (ShortName(name) == part || ShortName(name + "/") == part + "/")) return name;
        }
        return part;
    }

    private (string Folder, DateTime Changed, long At, List<(string Name, long Size, DateTime Time)> Entries)? _listed;

    /// <summary>
    /// A folder's entries for DIRINFO, folders first, hidden ones and build folders left out. A program
    /// asks for them one at a time, so the last folder listed is kept: for two seconds, while the
    /// folder has not changed and nothing was written through this interface.
    /// </summary>
    private List<(string Name, long Size, DateTime Time)> Listed(string folder)
    {
        var changed = Directory.GetLastWriteTimeUtc(folder);
        var now = Environment.TickCount64;
        if (_listed is { } kept && kept.Folder == folder && kept.Changed == changed && now - kept.At < 2000)
            return kept.Entries;
        var entries = new DirectoryInfo(folder).GetDirectories().Where(d => Shown(d.Name)).OrderBy(d => Composed(d.Name), StringComparer.OrdinalIgnoreCase)
            .Select(d => (Name: Composed(d.Name) + "/", Size: -1L, Time: d.LastWriteTimeUtc))
            .Concat(new DirectoryInfo(folder).GetFiles().Where(f => Shown(f.Name)).OrderBy(f => Composed(f.Name), StringComparer.OrdinalIgnoreCase)
                .Select(f => (Name: Composed(f.Name), Size: Remote?.SizeOf(f.FullName) ?? f.Length, Time: f.LastWriteTimeUtc)))
            .ToList();
        _listed = (folder, changed, now, entries);
        return entries;
    }

    // (an interface: not the machine's, so it is not in its state)
    private readonly IDictionary<string, (string Folder, DateTime Changed, long At, int Changes, int Stamp)> _stamps =
        new Dictionary<string, (string Folder, DateTime Changed, long At, int Changes, int Stamp)>(StringComparer.Ordinal);

    /// <summary>How long, in milliseconds, DIRSTAMP trusts a folder whose own time is as it was (nothing new or gone in
    /// it) before it looks at its files' sizes and times again.</summary>
    public int DirStampKept { get; set; } = 3000;

    /// <summary>
    /// A number (0 or more) for what DIRINFO tells of a folder: another one when something in it is new, gone, or has
    /// another name, size or time. Asked again and again by a program that shows the folder, so it is quick: while the
    /// folder's own time is the same its files are looked at only every <see cref="DirStampKept"/>, and a server's
    /// folder is taken as it was listed last. <paramref name="anew"/>: all of it looked at now (the server asked, too).
    /// </summary>
    private int DirStamp(uint pathAddress, bool anew)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        path = path.Trim('/', '\\');
        var seen = _stamps.TryGetValue(path, out var kept) && !anew;
        var folder = seen ? kept.Folder : path.Length == 0 ? _root : Resolve("/" + path);
        if (folder is null) return ErrAccess;
        if (!Directory.Exists(folder)) { _stamps.Remove(path); return ErrNotFound; }
        var (changed, now) = (Directory.GetLastWriteTimeUtc(folder), Environment.TickCount64);
        if (seen && kept.Changed == changed && kept.Changes == Changes && now - kept.At < DirStampKept) return kept.Stamp;
        _listed = null;
        var sum = 2166136261u;
        void Add(uint v) => sum = (sum ^ v) * 16777619u;
        foreach (var (name, size, time) in Listed(folder))
        {
            foreach (var c in name) Add(c);
            Add((uint)size); Add((uint)(size >> 32)); Add((uint)time.Ticks); Add((uint)(time.Ticks >> 32));
        }
        var stamp = (int)((sum ^ sum >> 31) & int.MaxValue);
        if (_stamps.Count > 100) _stamps.Clear();
        _stamps[path] = (folder, changed, now, Changes, stamp);
        return stamp;
    }

    // What a program is told is in a folder: hidden files and build folders are not
    private static bool Shown(string name) => !name.StartsWith('.') && name is not ("bin" or "obj");

    /// <summary>The computer's clock, local time; the date in Arg0's buffer if it is given.</summary>
    private int Time(uint buffer)
    {
        var now = DateTime.Now;
        if (FromOutside is { } outside) now = new DateTime(outside(now.Ticks), DateTimeKind.Local);
        if (buffer != 0 && buffer <= _ram.Length - 5)
        {
            BinaryPrimitives.WriteUInt16BigEndian(_ram.AsSpan((int)buffer), (ushort)now.Year);
            _ram[buffer + 2] = (byte)now.Month;
            _ram[buffer + 3] = (byte)now.Day;
            _ram[buffer + 4] = (byte)now.DayOfWeek;
            Wrote(buffer, 5);
        }
        return now.Hour << 16 | now.Minute << 8 | now.Second;
    }

    private const string DiskNote = ".image";       // in a disk's folder: the path of the image it was unpacked from

    // An empty disk as Format leaves one: a disk's size, a boot sector that tells of FAT's layout (or an Amiga's
    // "DOS" and a root block in the middle), and nearly all its sectors one byte over and over: the boot sector,
    // the tables and the root are not. (A disk that loads its own way is full of other things; one never
    // formatted has no boot sector)
    private static bool BlankDisk(string full)
    {
        var length = new FileInfo(full).Length;
        if (length is < 160 * 1024 or > 2880 * 1024 || length % 512 != 0) return false;
        var disk = System.IO.File.ReadAllBytes(full);
        int reserved = disk[14] | disk[15] << 8, middle = disk.Length / 1024 * 512;
        var fat = disk[11] == 0 && disk[12] == 2 && disk[13] is 1 or 2 && disk[16] is 1 or 2 && reserved is >= 1 and <= 8
            && disk[reserved * 512] == disk[21] && disk[21] >= 0xF0;
        var amiga = disk[0] == 'D' && disk[1] == 'O' && disk[2] == 'S' && disk[3] <= 7
            && BinaryPrimitives.ReadUInt32BigEndian(disk.AsSpan(middle)) == 2 && BinaryPrimitives.ReadUInt32BigEndian(disk.AsSpan(middle + 508)) == 1;
        if (!fat && !amiga) return false;
        var other = 0;
        for (var at = 0; at < disk.Length; at += 512)
            if (disk.AsSpan(at, 512).IndexOfAnyExcept(disk[at]) >= 0 && ++other > 8) return false;
        return true;
    }

    /// <summary>A disk's folder and the image it was unpacked from (ARCEXTRACT's flag 4 noted which): told how they
    /// differ, or the image written from the folder (<see cref="IArchives.SaveDisk"/>).</summary>
    private int DiskSave(uint folderAddress, bool write, uint buffer)
    {
        if (_root is null) return ErrNoDrive;
        if (Archives is null) return ErrBadCommand;
        if (buffer != 0 && buffer > _ram.Length - 8) return ErrBadArgument;
        if (ReadString(folderAddress) is not { } folderPath) return ErrBadArgument;
        if (Resolve(folderPath) is not { } folder) return ErrAccess;
        string? real;
        lock (_shown.Lock) real = _shown.Root;
        if (real == folder) return write ? ErrBadCommand : LiveChanged(folder) ? 1 : 0;     // (a real disk's: written by FLOPPYWRITE)
        var note = Path.Combine(folder, DiskNote);
        if (!System.IO.File.Exists(note)) return 0;             // (no disk's image: nothing to write)
        if (Resolve(System.IO.File.ReadAllText(note).Trim()) is not { } image || !System.IO.File.Exists(image)) return 4;   // (moved, renamed or deleted since)
        try
        {
            var answer = Archives.SaveDisk(image, folder, write, out var needed, out var room);
            if (buffer != 0)
            {
                BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan((int)buffer), (uint)((needed + 1023) / 1024));
                BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan((int)buffer + 4), (uint)(room / 1024));
                Wrote(buffer, 8);
            }
            return answer == 0 && write && Sent(image) is var sent && sent != 0 ? sent : answer;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException or FormatException or NotSupportedException or IndexOutOfRangeException or ArgumentException)
        {
            return ErrDamaged;
        }
    }

    /// <summary>A new file that is an empty disk, formatted (<see cref="BlankDisks"/>): an Amiga's is named as the file
    /// is. Nothing is replaced: a path that is taken gives ErrExists. With 256 added to the kind the file is there
    /// already, an empty disk itself (one just made, and renamed: an Amiga's is then named as its file is now); a
    /// file that is anything else is not touched.</summary>
    private int DiskNew(uint pathAddress, uint kind)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        var again = (kind & 256) != 0;
        kind &= ~256u;
        if (again)
        {
            if (!System.IO.File.Exists(full)) return ErrNotFound;
            if (!BlankDisk(full)) return ErrExists;
        }
        else if (System.IO.File.Exists(full) || Directory.Exists(full)) return ErrExists;
        if (!Directory.Exists(Path.GetDirectoryName(full))) return ErrNotFound;
        var now = DateTime.Now;
        if (FromOutside is { } outside) now = new DateTime(outside(now.Ticks), DateTimeKind.Local);
        if (kind >= BlankDisks.Kinds || BlankDisks.Make((int)kind, now, Path.GetFileNameWithoutExtension(full)) is not { } disk) return ErrBadArgument;
        SafeFile.WriteAllBytes(full, disk);
        return Sent(full);
    }

    /// <summary>A new folder; its parent must be there.</summary>
    private int MakeDir(uint pathAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (System.IO.File.Exists(full) || Directory.Exists(full)) return ErrExists;
        if (!Directory.Exists(Path.GetDirectoryName(full))) return ErrNotFound;
        if (InRemote(full)) return Remote!.MakeFolder(full);
        Directory.CreateDirectory(full);
        return 0;
    }

    /// <summary>
    /// A file or a folder renamed or moved (another folder in the new path), or copied, a folder
    /// with everything in it. Nothing is replaced: a new path that is taken gives ErrExists, and a
    /// folder cannot go into itself. A new name that differs only in case renames, on any computer.
    /// </summary>
    private int MoveOrCopy(uint fromAddress, uint toAddress, bool copy)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(fromAddress) is not { } fromPath || ReadString(toAddress) is not { } toPath) return ErrBadArgument;
        if (Resolve(fromPath) is not { } from || Resolve(toPath) is not { } to) return ErrAccess;
        // (a long name is known by its short one here: it goes on being the long one there)
        var own = Path.GetFileName(from);
        if (Path.GetFileName(to) is var given && given != own && (ShortName(own) == given || ShortName(own + "/") == given + "/"))
            to = Path.Combine(Path.GetDirectoryName(to)!, own);
        if (ReadOnly(to) || !copy && ReadOnly(from)) return ErrAccess;
        var (fromThere, toThere) = (InRemote(from), InRemote(to));
        if (fromThere && !toThere) Remote!.Fetch(from, all: true);          // (a folder of the server's: all in it)
        if (_shown.Files is not null && !LiveFetch(from, all: true)) return ErrIo; // (a real disk's: read from it first)
        var isFolder = Directory.Exists(from);
        if (!isFolder && !System.IO.File.Exists(from)) return ErrNotFound;
        if (!Directory.Exists(Path.GetDirectoryName(to))) return ErrNotFound;
        if (string.Equals(from, to, StringComparison.Ordinal)) return copy ? ErrExists : 0;
        var caseOnly = !copy && string.Equals(from, to, StringComparison.OrdinalIgnoreCase);
        if (!caseOnly && (System.IO.File.Exists(to) || Directory.Exists(to))) return ErrExists;
        // Where case counts (Linux, the browser), "readme" may be there beside "Readme"
        if (caseOnly && Directory.EnumerateFileSystemEntries(Path.GetDirectoryName(to)!)
                .Any(e => string.Equals(Path.GetFileName(e), Path.GetFileName(to), StringComparison.Ordinal)))
            return ErrExists;
        if (isFolder && to.StartsWith(from + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) return ErrBadArgument;
        if (fromThere && toThere) return Remote!.Move(from, to, copy);      // (the server's own: done there)
        if (toThere || fromThere && !copy)
        {
            // Into the server's drive: copied here, then sent; out of it, moved: copied here, then removed there
            if (isFolder) CopyFolder(from, to);
            else System.IO.File.Copy(from, to);
            var done = toThere ? Remote!.Push(to) : Remote!.Remove(from);
            if (done != 0)
            {
                if (Directory.Exists(to)) Directory.Delete(to, recursive: true);
                else System.IO.File.Delete(to);
                return done;
            }
            if (!copy && !fromThere)
            {
                if (isFolder) Directory.Delete(from, recursive: true);
                else System.IO.File.Delete(from);
            }
            return 0;
        }
        if (copy)
        {
            if (isFolder) CopyFolder(from, to);
            else System.IO.File.Copy(from, to);
            return 0;
        }
        if (caseOnly)                       // through another name, for computers that ignore case
        {
            var step = to + ".renaming-" + Guid.NewGuid().ToString("N")[..8];
            Move(from, step, isFolder);
            from = step;
        }
        Move(from, to, isFolder);
        return 0;

        static void Move(string from, string to, bool isFolder)
        {
            if (isFolder) Directory.Move(from, to);
            else System.IO.File.Move(from, to);
        }
    }

    // ── A copy made a step at a time (COPYSTART, COPYSTEP, COPYSTOP): for a program that shows how far it is ──

    private sealed class Copying
    {
        public required string To;                              // what is made: a file, or a folder
        public readonly List<string> Folders = [];              // the folders to make, each after the one it is in
        public readonly List<(string From, string To, long Length)> Files = [];
        public bool Made;                                       // (the folders)
        public int File;                                        // the file at hand
        public long Done, All;                                  // bytes
        public FileStream? In, Out;
    }

    private Copying? _copying;

    private void CopyEnd(bool remove)
    {
        if (_copying is not { } c) return;
        _copying = null;
        _shown.Stop?.Cancel();                                  // (a file of a real disk being read for it)
        (_shown.Stop, _shown.Fetch, _shown.Fetched) = (null, null, 0);
        c.In?.Dispose();
        c.Out?.Dispose();
        if (!remove) return;
        try
        {
            if (Directory.Exists(c.To)) Directory.Delete(c.To, recursive: true);
            else if (System.IO.File.Exists(c.To)) System.IO.File.Delete(c.To);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }     // (what could be removed is)
    }

    private int CopyStart(uint fromAddress, uint toAddress, uint buffer)
    {
        var only = toAddress == 0;                              // (only counted: what is begun goes on)
        if (!only) CopyEnd(remove: true);
        if (_root is null) return ErrNoDrive;
        if (buffer != 0 && buffer > _ram.Length - 16) return ErrBadArgument;
        if (ReadString(fromAddress) is not { } fromPath) return ErrBadArgument;
        _shown.NoFetch = true;                                        // (a real disk's file: read step by step, by COPYSTEP)
        var from = Resolve(fromPath);
        _shown.NoFetch = false;
        if (from is null) return ErrAccess;
        var to = from;
        if (!only)
        {
            if (ReadString(toAddress) is not { } toPath) return ErrBadArgument;
            if (Resolve(toPath) is not { } there) return ErrAccess;
            to = there;
        }
        void Tell(int files, int folders, long bytes)
        {
            if (buffer == 0) return;
            var at = _ram.AsSpan((int)buffer);
            BinaryPrimitives.WriteInt32BigEndian(at, files);
            BinaryPrimitives.WriteInt32BigEndian(at[4..], folders);
            BinaryPrimitives.WriteInt32BigEndian(at[8..], (int)Math.Min(bytes, int.MaxValue));
            BinaryPrimitives.WriteInt32BigEndian(at[12..], (int)Math.Min((bytes + 1023) / 1024, int.MaxValue));
            Wrote(buffer, 16);
        }
        if (InRemote(from) || InRemote(to))                     // a server's drive: all of it at once, as COPY
        {
            var whole = only ? 0 : MoveOrCopy(fromAddress, toAddress, copy: true);
            if (whole == 0) Tell(0, 0, 0);
            if (whole == 0 && !only) _copying = new Copying { To = to, Made = true };      // (made: a step finds nothing left)
            return whole;
        }
        var isFolder = Directory.Exists(from);
        if (!isFolder && !System.IO.File.Exists(from)) return ErrNotFound;
        if (!only)
        {
            var own = Path.GetFileName(from);                   // (a long name known by its short one: as COPY)
            if (Path.GetFileName(to) is var given && given != own && (ShortName(own) == given || ShortName(own + "/") == given + "/"))
                to = Path.Combine(Path.GetDirectoryName(to)!, own);
            if (ReadOnly(to)) return ErrAccess;
            if (!Directory.Exists(Path.GetDirectoryName(to))) return ErrNotFound;
            if (System.IO.File.Exists(to) || Directory.Exists(to)) return ErrExists;
            if (isFolder && to.StartsWith(from + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) return ErrBadArgument;
        }
        var c = new Copying { To = to };
        try
        {
            if (!isFolder) c.Files.Add((from, to, new FileInfo(from).Length));
            else
            {
                var left = new Stack<(string From, string To)>();
                left.Push((from, to));
                while (left.Count > 0)
                {
                    var (f, t) = left.Pop();
                    c.Folders.Add(t);
                    foreach (var file in Directory.GetFiles(f)) c.Files.Add((file, Path.Combine(t, Path.GetFileName(file)), new FileInfo(file).Length));
                    foreach (var folder in Directory.GetDirectories(f))
                        if (new DirectoryInfo(folder).LinkTarget is null)                   // (a link, perhaps back: not gone into)
                            left.Push((folder, Path.Combine(t, Path.GetFileName(folder))));
                }
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        c.All = c.Files.Sum(f => f.Length);
        Tell(c.Files.Count, Math.Max(0, c.Folders.Count - 1), c.All);
        if (!only) _copying = c;
        return 0;
    }

    private int CopyStep(uint most, uint buffer, uint nameBuffer)
    {
        if (_copying is not { } c) return ErrBadArgument;
        if (buffer != 0 && buffer > _ram.Length - 16 || nameBuffer != 0 && nameBuffer > _ram.Length - 64) return ErrBadArgument;
        long left = Math.Max(1, most);
        try
        {
            if (!c.Made)
            {
                foreach (var folder in c.Folders) Directory.CreateDirectory(folder);
                c.Made = true;
            }
            var chunk = new byte[65536];
            while (c.File < c.Files.Count)
            {
                var (from, to, _) = c.Files[c.File];
                if (c.In is null && (_shown.Fetch is not null || LivePending(from)))    // a real disk's file, only listed yet: read from the disk first
                {
                    if (_shown.Fetch is null)
                    {
                        var stop = _shown.Stop = new CancellationTokenSource();
                        _shown.Fetch = Task.Run(() => LiveFetch(from, false, n => _shown.Fetched = n, stop.Token));
                    }
                    if (!_shown.Fetch.IsCompleted) break;
                    var fetched = _shown.Fetch.Result;
                    (_shown.Fetch, _shown.Fetched, _shown.Stop) = (null, 0, null);
                    if (!fetched)
                    {
                        CopyEnd(remove: true);
                        return ErrIo;
                    }
                }
                c.In ??= new FileStream(from, FileMode.Open, FileAccess.Read, FileShare.Read);
                c.Out ??= new FileStream(to, FileMode.CreateNew, FileAccess.Write);
                var read = left > 0 ? c.In.Read(chunk, 0, (int)Math.Min(chunk.Length, left)) : -1;
                if (read > 0)
                {
                    c.Out.Write(chunk, 0, read);
                    c.Done += read;
                    left -= read;
                    continue;
                }
                if (read < 0 && c.In.Position < c.In.Length) break;         // (no more now, and more of it)
                c.In.Dispose(); c.In = null;
                c.Out.Dispose(); c.Out = null;
                System.IO.File.SetLastWriteTimeUtc(to, System.IO.File.GetLastWriteTimeUtc(from));
                c.File++;
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            CopyEnd(remove: true);
            return ErrIo;
        }
        if (buffer != 0)
        {
            var at = _ram.AsSpan((int)buffer);
            BinaryPrimitives.WriteInt32BigEndian(at, c.File);
            BinaryPrimitives.WriteInt32BigEndian(at[4..], c.Files.Count);
            BinaryPrimitives.WriteInt32BigEndian(at[8..], (int)Math.Min(c.Done + _shown.Fetched, int.MaxValue));
            BinaryPrimitives.WriteInt32BigEndian(at[12..], (int)Math.Min(c.All, int.MaxValue));
            Wrote(buffer, 16);
        }
        if (nameBuffer != 0)                                    // the file at hand (the last one, when all is copied)
        {
            var name = c.Files.Count == 0 ? "" : Path.GetFileName(c.Files[Math.Min(c.File, c.Files.Count - 1)].To);
            var bytes = Encoding.UTF8.GetBytes(name);
            var length = Math.Min(bytes.Length, 63);
            while (length > 0 && length < bytes.Length && (bytes[length] & 0xC0) == 0x80) length--;    // (whole letters)
            bytes.AsSpan(0, length).CopyTo(_ram.AsSpan((int)nameBuffer));
            _ram[nameBuffer + length] = 0;
            Wrote(nameBuffer, length + 1);
        }
        if (c.File < c.Files.Count) return 1;
        CopyEnd(remove: false);
        return 0;
    }

    private int CopyStop()
    {
        CopyEnd(remove: true);
        return 0;
    }

    /// <summary>A real disk drive (FLOPPYINFO, FLOPPYREAD, FLOPPYSTEP, FLOPPYSTOP): a Greaseweazle on a USB port; null: none (a web page).</summary>
    public IRealDrive? RealDrive { get; set; }

    // A real disk shown as it is in the drive (FLOPPYREAD, Arg1 = 1): its files are made in a folder, each
    // with its size and time but without its bytes, which are read from the disk when the file is first used.
    // What the host keeps of that is the computer's doing, not the machine's state (see ShownDisk)
    private readonly ShownDisk _shown = new();
    private const string LiveMark = ".real-disk";

    // What is at a path, or (all) all under it, read from the real disk if it is only listed yet → false: it could not be
    private bool LiveFetch(string full, bool all = false, Action<long>? progress = null, CancellationToken stop = default)
    {
        List<string> wanted;
        lock (_shown.Lock)
        {
            if (_shown.Files is null) return true;
            wanted = !all ? _shown.Files.ContainsKey(full) ? [full] : []
                : [.. _shown.Files.Keys.Where(k => k.Length > full.Length && k.StartsWith(full + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) || k.Equals(full, StringComparison.OrdinalIgnoreCase))];
        }
        long before = 0;
        foreach (var file in wanted)
        {
            string? diskPath;
            lock (_shown.Lock)
            {
                if (_shown.Files is null || !_shown.Files.TryGetValue(file, out diskPath)) continue;
                if (!LiveAsListed(file))                        // (gone, or made anew: not the disk's file any more)
                {
                    _shown.Files.Remove(file);
                    continue;
                }
            }
            var start = before;
            var bytes = RealDrive?.File(diskPath, progress is null ? null : n => progress(start + n), stop);
            if (bytes is null) return false;
            lock (_shown.Lock)
            {
                if (_shown.Files is null || !_shown.Files.Remove(file)) continue;
                try
                {
                    var time = System.IO.File.GetLastWriteTimeUtc(file);
                    System.IO.File.WriteAllBytes(file, bytes);
                    System.IO.File.SetLastWriteTimeUtc(file, time);
                }
                catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return false; }
            }
            before += bytes.Length;
        }
        return true;
    }

    // Is the file at a path still the one made when the disk was shown (there, of that size and time)?
    private bool LiveAsListed(string full)
    {
        if (_shown.Listed is null || !_shown.Listed.TryGetValue(full, out var was)) return System.IO.File.Exists(full);
        try
        {
            var now = new FileInfo(full);
            return now.Exists && !was.IsFolder && now.Length == was.Size && Math.Abs((now.LastWriteTimeUtc - was.Time).TotalSeconds) <= 2;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return false; }
    }

    private bool LivePending(string full)
    {
        lock (_shown.Lock) return _shown.Files is not null && _shown.Files.ContainsKey(full);
    }

    private void LiveEnd()
    {
        lock (_shown.Lock) (_shown.Files, _shown.Root) = (null, null);
        RealDrive?.Close();
    }

    // The disk's files made in the folder, without their bytes
    private int LiveShow(string folder)
    {
        if (RealDrive!.Files() is not { } files) return ErrFloppy;
        try
        {
            lock (_shown.Lock) (_shown.Files, _shown.Root) = (null, null);     // (the drive keeps the disk it has just listed)
            if (Directory.Exists(folder)) Directory.Delete(folder, recursive: true);
            Directory.CreateDirectory(folder);
            var live = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            var listed = new Dictionary<string, (long Size, DateTime Time, bool IsFolder)>(StringComparer.OrdinalIgnoreCase);
            void Folders(string? up)                            // (a folder and those it is in, as listed)
            {
                for (; up is not null && up.Length > folder.Length; up = Path.GetDirectoryName(up)) listed.TryAdd(up, (0, default, true));
            }
            foreach (var f in files)
            {
                var parts = f.Path.Split('/', '\\', StringSplitOptions.RemoveEmptyEntries).Select(LiveName).ToArray();
                if (parts.Length == 0 || parts.Any(p => p.Length == 0)) continue;
                var full = Path.GetFullPath(Path.Combine([folder, .. parts]));
                if (!full.StartsWith(folder + Path.DirectorySeparatorChar, StringComparison.Ordinal)) continue;
                if (f.IsFolder)
                {
                    if (System.IO.File.Exists(full)) continue;
                    Directory.CreateDirectory(full);
                    Folders(full);
                    continue;
                }
                Directory.CreateDirectory(Path.GetDirectoryName(full)!);
                if (System.IO.File.Exists(full) || Directory.Exists(full)) continue;            // (two names that are one here)
                using (var made = System.IO.File.Create(full)) made.SetLength(Math.Max(0, f.Size));
                if (f.Time.Year is >= 1980 and <= 2107) System.IO.File.SetLastWriteTime(full, f.Time);
                if (f.Size > 0) live[full] = f.Path;
                Folders(Path.GetDirectoryName(full));
                listed[full] = (Math.Max(0, f.Size), System.IO.File.GetLastWriteTimeUtc(full), false);
            }
            System.IO.File.WriteAllBytes(Path.Combine(folder, LiveMark), []);
            lock (_shown.Lock) (_shown.Files, _shown.Root, _shown.Listed) = (live, folder, listed);
            return 0;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
    }

    // A name on the disk as one a file may have here
    private static string LiveName(string name)
    {
        var clean = new string([.. name.Select(c => c < ' ' || c is ':' or '/' or '\\' or '\0' ? '_' : c)]).Trim();
        return clean is "." or ".." || clean.StartsWith('.') ? "_" + clean.TrimStart('.') : clean;
    }

    private int FloppyInfo(uint buffer, uint size)
    {
        if (RealDrive is null) return ErrBadCommand;
        return RealDrive.Device() is { } name ? WriteString(name, buffer, size) : ErrNotFound;
    }

    private int FloppyRead(uint folderAddress, bool shown)
    {
        if (_root is null) return ErrNoDrive;
        if (RealDrive is null) return ErrBadCommand;
        if (ReadString(folderAddress) is not { } folder) return ErrBadArgument;
        if (Resolve(folder) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (System.IO.File.Exists(full)) return ErrExists;
        _shown.Folder = full;
        _shown.Shown = shown;
        _shown.Writing = false;
        RealDrive.Start(shown);
        return 0;
    }

    /// <summary>A disk's image written to the disk in the real drive, in the background (<see cref="IRealDrive.Write"/>).</summary>
    private int FloppyWrite(uint pathAddress, uint blank)
    {
        if (_root is null) return ErrNoDrive;
        if (RealDrive is null) return ErrBadCommand;
        byte[] image;
        if (pathAddress == 0 && blank == 0)                     // the disk that is shown, as its folder is now
        {
            string? root;
            lock (_shown.Lock) root = _shown.Root;
            if (root is null || Archives is null) return ErrBadCommand;
            _shown.Kept = null;
            if (!RealDrive.Keep((was, ending) => Layout(root, was, ending))) return ErrFloppy;      // (the drive has not that disk any more)
            (_shown.Writing, _shown.Keeping) = (true, true);
            return 0;
        }
        if (pathAddress == 0)                                   // an empty disk of a kind: the disk formatted
        {
            var now = DateTime.Now;
            if (FromOutside is { } outside) now = new DateTime(outside(now.Ticks), DateTimeKind.Local);
            if (blank < 1 || blank > BlankDisks.Kinds || BlankDisks.Make((int)blank - 1, now) is not { } empty) return ErrBadArgument;
            image = empty;
        }
        else
        {
            if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
            if (Resolve(path) is not { } full) return ErrAccess;
            if (!System.IO.File.Exists(full)) return ErrNotFound;
            try
            {
                if (new FileInfo(full).Length > 2880 * 1024) return ErrNotArchive;
                image = System.IO.File.ReadAllBytes(full);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
        }
        if (!RealDrive.Write(image)) return ErrNotArchive;
        (_shown.Writing, _shown.Keeping) = (true, false);
        return 0;
    }

    // The real disk that is shown, as it is to be: all its files read into its folder (the disk is all read by
    // now), and the disk laid out again from the folder as an image's is (IArchives.SaveDisk). On the drive's
    // own thread: nothing of the machine is touched
    private (byte[]? Image, int Reason) Layout(string root, byte[] was, string ending)
    {
        if (!LiveFetch(root, all: true)) return (null, 9);
        string? temp = null;
        try
        {
            temp = Directory.CreateTempSubdirectory("nova68-real").FullName;
            var image = Path.Combine(temp, "disk" + ending);
            System.IO.File.WriteAllBytes(image, was);
            switch (Archives!.SaveDisk(image, root, false, out _, out _))
            {
                case 0: return (null, 0);                       // (as it is)
                case 2: return (null, 11);
                case 3: return (null, 10);
            }
            if (Archives.SaveDisk(image, root, true, out _, out _) != 0) return (null, 11);
            var now = System.IO.File.ReadAllBytes(image);
            (_shown.Kept, _shown.KeptEnding) = (now, ending);
            return (now, 0);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException or FormatException or NotSupportedException or IndexOutOfRangeException or ArgumentException)
        {
            return (null, 11);
        }
        finally
        {
            try { if (temp is not null) Directory.Delete(temp, true); }
            catch (IOException) { }
        }
    }

    // Has what is in a real disk's folder been changed from what the disk's list tells? A file or a folder more
    // or less, or a file of another size or time (one that is written to is read from the disk first, so its
    // time is what tells)
    private bool LiveChanged(string folder)
    {
        Dictionary<string, (long Size, DateTime Time, bool IsFolder)>? listed;
        lock (_shown.Lock) listed = _shown.Listed;
        if (listed is null) return false;
        var seen = 0;
        bool Differs(string dir)
        {
            foreach (var entry in new DirectoryInfo(dir).EnumerateFileSystemInfos())
            {
                if (entry.Name.StartsWith('.') || entry.LinkTarget is not null) continue;
                if (!listed.TryGetValue(entry.FullName, out var was)) return true;
                seen++;
                if (entry is DirectoryInfo)
                {
                    if (!was.IsFolder || Differs(entry.FullName)) return true;
                }
                else if (was.IsFolder || ((FileInfo)entry).Length != was.Size
                         || Math.Abs((entry.LastWriteTimeUtc - was.Time).TotalSeconds) > 2) return true;
            }
            return false;
        }
        try { return Differs(folder) || seen != listed.Count; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return false; }
    }

    // A disk that was left half written: what was to be on it kept as an image on the drive, which Write to Real
    // Disk writes to a disk; its path told. The disk is not shown any more
    private int KeepLost(uint pathBuffer)
    {
        lock (_shown.Lock) (_shown.Files, _shown.Root) = (null, null);
        RealDrive?.Close();
        if (_shown.Kept is not { } image || _root is null) return 0;
        _shown.Kept = null;
        try
        {
            var folder = Path.Combine(_root, "Disks");
            Directory.CreateDirectory(folder);
            var path = Path.Combine(folder, "Disk not written" + _shown.KeptEnding);
            for (var n = 2; System.IO.File.Exists(path) || Directory.Exists(path); n++) path = Path.Combine(folder, $"Disk not written {n}{_shown.KeptEnding}");
            SafeFile.WriteAllBytes(path, image);
            Sent(path);
            var drivePath = "/" + Path.GetRelativePath(_root, path).Replace(Path.DirectorySeparatorChar, '/');
            return pathBuffer != 0 && WriteString(drivePath, pathBuffer, 256) >= 0 ? 1 : 0;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return 0; }
    }

    private int FloppyStep(uint buffer, uint pathBuffer)
    {
        if (_root is null) return ErrNoDrive;
        if (RealDrive is null || _shown.Folder is null && !_shown.Writing) return ErrBadCommand;
        if (buffer > _ram.Length - 20) return ErrBadArgument;
        var state = RealDrive.State();
        var at = _ram.AsSpan((int)buffer);
        BinaryPrimitives.WriteInt32BigEndian(at, state.Track);
        BinaryPrimitives.WriteInt32BigEndian(at[4..], state.Tracks);
        BinaryPrimitives.WriteInt32BigEndian(at[8..], state.Bad);
        BinaryPrimitives.WriteInt32BigEndian(at[12..], state.Kind);
        BinaryPrimitives.WriteInt32BigEndian(at[16..], state.Reason);
        Wrote(buffer, 20);
        var keeping = _shown.Keeping;
        if (keeping && state.State is 3 or 4 && pathBuffer != 0 && pathBuffer < _ram.Length)
        {
            _ram[pathBuffer] = 0;                               // (no image kept, unless told below)
            Wrote(pathBuffer, 1);
        }
        switch (state.State)
        {
            case 1: return 1;
            case 5: return 2;                                   // (read, and now written: FLOPPYWRITE of the disk shown)
            case 3:
                var spoiled = keeping && RealDrive.Spoiled;
                RealDrive.Stop();
                (_shown.Writing, _shown.Keeping) = (false, false);
                if (spoiled) KeepLost(pathBuffer);
                return ErrFloppy;
            case 4:                                             // written: nothing to keep of it
                RealDrive.Stop();
                (_shown.Writing, _shown.Keeping, _shown.Kept) = (false, false, null);
                if (keeping)                                    // (the disk shown: shown as it is now)
                {
                    string? root;
                    lock (_shown.Lock) root = _shown.Root;
                    return root is null ? ErrFloppy : LiveShow(root);
                }
                return 0;
            case 2: break;
            default: return ErrBadCommand;                      // (none was begun, or it was stopped)
        }
        if (_shown.Shown)
        {
            RealDrive.Stop();                                   // (its state: none underway)
            return LiveShow(_shown.Folder);
        }
        if (RealDrive.Take() is not var (image, name, ending)) return ErrBadCommand;
        try
        {
            Directory.CreateDirectory(_shown.Folder);
            var path = Path.Combine(_shown.Folder, name + ending);
            for (var n = 2; System.IO.File.Exists(path) || Directory.Exists(path); n++) path = Path.Combine(_shown.Folder, $"{name} {n}{ending}");
            SafeFile.WriteAllBytes(path, image);
            var drivePath = "/" + Path.GetRelativePath(_root, path).Replace(Path.DirectorySeparatorChar, '/');
            if (WriteString(drivePath, pathBuffer, 256) < 0) return ErrBadArgument;
            return Sent(path) is var sent && sent != 0 ? sent : 0;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
    }

    private int FloppyStop(uint pathBuffer)
    {
        var keeping = _shown.Keeping;
        RealDrive?.Stop();
        (_shown.Writing, _shown.Keeping) = (false, false);
        if (keeping && RealDrive is { Spoiled: true }) return KeepLost(pathBuffer) == 1 ? 1 : 2;       // (left half written)
        return 0;
    }

    /// <summary>
    /// An Amiga's icon (<see cref="AmigaIcon"/>) as pixels into the buffer: its width and height, a word each,
    /// then a long a pixel. A name is found whatever its capitals (a disk's is "Disk.info", or "disk.info").
    /// </summary>
    private int IconRead(uint pathAddress, uint buffer, uint most)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        int mostWidth = (int)(most >> 16), mostHeight = (int)(most & 0xFFFF);
        if (mostWidth is < 1 or > 128 || mostHeight is < 1 or > 128) return ErrBadArgument;
        if (buffer > _ram.Length || 4 + mostWidth * mostHeight * 4 > _ram.Length - buffer) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        try
        {
            if (!System.IO.File.Exists(full))
            {
                var folder = Path.GetDirectoryName(full);
                if (folder is null || !Directory.Exists(folder)) return ErrNotFound;
                var same = Directory.EnumerateFiles(folder).FirstOrDefault(f => string.Equals(Path.GetFileName(f), Path.GetFileName(full), StringComparison.OrdinalIgnoreCase));
                if (same is null) return ErrNotFound;
                full = same;
                if (!LiveFetch(full)) return ErrIo;             // (a real disk's, under another spelling: read from it first)
            }
            if (new FileInfo(full).Length > 1 << 20) return ErrNotPicture;
            if (AmigaIcon.Read(System.IO.File.ReadAllBytes(full), mostWidth, mostHeight) is not var (width, height, pixels)) return ErrNotPicture;
            var at = _ram.AsSpan((int)buffer);
            BinaryPrimitives.WriteUInt16BigEndian(at, (ushort)width);
            BinaryPrimitives.WriteUInt16BigEndian(at[2..], (ushort)height);
            for (var i = 0; i < pixels.Length; i++) BinaryPrimitives.WriteUInt32BigEndian(at[(4 + i * 4)..], pixels[i]);
            Wrote(buffer, 4 + pixels.Length * 4);
            return 4 + pixels.Length * 4;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return ErrIo; }
    }

    private static void CopyFolder(string from, string to)
    {
        Directory.CreateDirectory(to);
        foreach (var file in Directory.GetFiles(from)) System.IO.File.Copy(file, Path.Combine(to, Path.GetFileName(file)));
        foreach (var folder in Directory.GetDirectories(from)) CopyFolder(folder, Path.Combine(to, Path.GetFileName(folder)));
    }

    /// <summary>A file, or a folder with everything in it, gone for good.</summary>
    private int Delete(uint pathAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (ReadOnly(full)) return ErrAccess;
        if (InRemote(full)) return Directory.Exists(full) || System.IO.File.Exists(full) ? Remote!.Remove(full) : ErrNotFound;
        if (_shown.Root is { } shown && (shown == full || shown.StartsWith(full + Path.DirectorySeparatorChar, StringComparison.Ordinal))) LiveEnd();
        if (Directory.Exists(full)) Directory.Delete(full, recursive: true);
        else if (System.IO.File.Exists(full)) System.IO.File.Delete(full);
        else return ErrNotFound;
        return 0;
    }

    /// <summary>
    /// A song, any kind <see cref="SongReader"/> reads, as an .n68s into the buffer: as much of it as fits,
    /// and its whole length as the answer, so that a program can tell whether it all did. The last one
    /// made is kept, while its file stays the same: NovaOS asks for the start of a song, then all of it.
    /// </summary>
    /// <summary>
    /// NovaOS has loaded an app (its path from the drive's top) to an address of its own: the editor's
    /// debugger moves its lines and breakpoints there. With <see cref="StopOnAppLoad"/> the machine
    /// stops just after it (<see cref="TakeStop"/>), before the app runs.
    /// </summary>
    public event Action<string, uint>? AppLoaded;

    /// <summary>Stop the machine when an app is loaded (a debugger is there).</summary>
    public bool StopOnAppLoad { get; set; }

    private bool _stopRequested;

    /// <summary>True once after an app was loaded with <see cref="StopOnAppLoad"/>.</summary>
    public bool TakeStop()
    {
        var stop = _stopRequested;
        _stopRequested = false;
        return stop;
    }

    private int AppWasLoaded(uint path, uint address)
    {
        if (ReadString(path) is not { } p) return ErrBadArgument;
        AppLoaded?.Invoke(p, address);
        if (StopOnAppLoad)
        {
            _stopRequested = true;
            BuildRequested?.Invoke();       // (the time slice ends: the machine stops after this)
        }
        return 0;
    }

    /// <summary>
    /// Where the drive's system folder is when the drive has none: an app run from the editor gets
    /// NovaOS from it (reading and writing), the drive itself the program's folder.
    /// </summary>
    public string? SystemFolder { get; set; }

    /// <summary>The clipboard: what was last cut or copied, kept by the host (it outlives a reset).</summary>
    public byte[] Clipboard { get; set; } = [];

    /// <summary>
    /// The computer's own clipboard, where the host has one: what a program copies (CLIPPUT) is put
    /// there as text (UTF-8), and what one pastes (CLIPGET) is the text there, its lines ending with
    /// LF; null, the machine's clipboard is its own.
    /// </summary>
    public IClipboard? HostClipboard { get; set; }

    private string? _clipSent;          // the text last put on the computer's clipboard, or last taken from it

    private int ClipPut(uint text, uint length)
    {
        if (text > _ram.Length || length > _ram.Length - text) return ErrBadArgument;
        Clipboard = _ram.AsSpan((int)text, (int)length).ToArray();
        if (HostClipboard is { } host)
        {
            _clipSent = Encoding.UTF8.GetString(Clipboard);
            host.SetText(_clipSent);
        }
        return 0;
    }

    private int ClipGet(uint buffer, uint size)
    {
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        // The computer's text, unless it is what the machine put there (its bytes kept as they were)
        if (HostClipboard?.GetText() is { } text && (text = Composed(text.ReplaceLineEndings("\n"))) != _clipSent)
        {
            Clipboard = Encoding.UTF8.GetBytes(text);
            _clipSent = text;
        }
        Array.Copy(Clipboard, 0, _ram, buffer, Math.Min(Clipboard.Length, (int)size));
        Wrote(buffer, Math.Min(Clipboard.Length, (int)size));
        return Clipboard.Length;
    }

    private int Song(uint pathAddress, uint buffer, uint size)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        if (buffer > _ram.Length || size > _ram.Length - buffer) return ErrBadArgument;
        var time = System.IO.File.GetLastWriteTimeUtc(full);
        var tune = (int)Math.Min(_arg3, 65535);
        byte[]? song;
        if (_lastSong is { } last && last.Path == full && last.Time == time && last.Tune == tune)
            song = last.Song;
        else
        {
            try
            {
                song = SongReader is not null ? SongReader(full, tune)
                    : System.IO.File.ReadAllBytes(full) is var b && b.Length >= 4 && b[0] == 'N' && b[1] == '6' && b[2] == '8' && b[3] == 'S' ? b : null;
            }
            catch (Exception e) when (e is FormatException or InvalidDataException or NotSupportedException) { song = null; }
            if (song is null) return Sound(full, buffer, size, tune);
            _lastSong = (full, time, tune, song);
        }
        Array.Copy(song, 0, _ram, buffer, Math.Min(song.Length, (int)size));
        Wrote(buffer, Math.Min(song.Length, (int)size));
        return song.Length;
    }

    /// <summary>
    /// A sound the host decodes (<see cref="SoundReader"/>) for SONG: its "N68P" header and room for its
    /// ring (zeros), opened only when it all fits, so that asking for its length opens nothing.
    /// </summary>
    private int Sound(string full, uint buffer, uint size, int tune)
    {
        if (SoundReader is null) return ErrNotSong;
        const int total = HostSounds.HeaderSize + HostSounds.RingFrames * 4;
        ISoundSource? source;
        try { source = SoundReader(full, tune); }
        catch (Exception e) when (e is FormatException or InvalidDataException or NotSupportedException or EndOfStreamException) { return ErrNotSong; }
        if (source is null) return ErrNotSong;
        if (size < total)
        {
            source.Dispose();
            return total;
        }
        Sounds.Open(source, _ram.AsSpan((int)buffer, HostSounds.HeaderSize));
        Array.Clear(_ram, (int)buffer + HostSounds.HeaderSize, total - HostSounds.HeaderSize);
        Wrote(buffer, total);
        return total;
    }

    /// <summary>
    /// A source (.bas or .s) to be built into the program beside it (.n68), unless that is newer.
    /// The build itself waits for the machine (<see cref="RunPendingBuild"/>): the CPU is in the
    /// middle of an instruction here, and the Basic compiler may need a machine of its own.
    /// </summary>
    private int Build(uint pathAddress, uint buffer)
    {
        if (_root is null) return ErrNoDrive;
        if (Builder is null) return ErrBadCommand;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (buffer > _ram.Length - BuildBufferSize) return ErrBadArgument;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (!System.IO.File.Exists(full)) return ErrNotFound;
        if (Path.GetExtension(full).ToLowerInvariant() is not (".bas" or ".s")) return ErrBadArgument;
        var program = Path.ChangeExtension(full, ".n68");
        var changed = System.IO.File.GetLastWriteTimeUtc(full);
        foreach (var built in new[] { program, Path.ChangeExtension(full, ".app") })    // a program, or an app
            if (System.IO.File.Exists(built) && System.IO.File.GetLastWriteTimeUtc(built) >= changed)
                return _buildState = 0;
        if (ReadOnly(full)) return ErrAccess;                               // (it would be written there)
        (_buildSource, _buildProgram, _buildBuffer, _buildState) = (full, program, buffer, 1);
        BuildRequested?.Invoke();
        return 1;
    }

    /// <summary>
    /// The waiting build, run by the machine between time slices (with the CPU lent out). What
    /// went wrong goes into the program's buffer: the first error's line (long, 0 if it is not
    /// in the source itself), then the errors as text, a line each, UTF-8 and zero-terminated.
    /// </summary>
    public void RunPendingBuild()
    {
        if (!BuildPending || Builder is not { } builder) return;
        var (source, program) = (_buildSource!, _buildProgram!);
        _buildSource = _buildProgram = null;
        BuildFailure? failure;
        try
        {
            failure = builder(source, program);
        }
        catch (Exception e)
        {
            failure = new BuildFailure(0, e.Message);
        }
        Changes++;
        if (failure is null)
        {
            AppBeside(program);
            _buildState = Sent(Path.GetDirectoryName(program)!);           // (the server's drive: the program sent there)
            return;
        }
        _buildState = ErrBuild;
        var at = (int)_buildBuffer;
        BinaryPrimitives.WriteInt32BigEndian(_ram.AsSpan(at), failure.Line);
        Wrote(at, 4);
        var text = failure.Text;
        while (Encoding.UTF8.GetByteCount(text) > BuildBufferSize - 5) text = text[..^1];
        WriteString(text.Length > 0 ? text : "?", _buildBuffer + 4, BuildBufferSize - 4);
    }

    /// <summary>
    /// A program just built that is an app ("NAPP" first in its text) is named .app instead, as
    /// NovaOS opens apps: the .n68 would not run.
    /// </summary>
    private static void AppBeside(string program)
    {
        if (!System.IO.File.Exists(program)) return;
        var head = new byte[32];
        using (var f = System.IO.File.OpenRead(program))
            if (f.Read(head, 0, head.Length) < head.Length) return;
        if (head[0] != 0x60 || head[1] != 0x1A || head[28] != 'N' || head[29] != 'A' || head[30] != 'P' || head[31] != 'P')
            return;
        System.IO.File.Move(program, Path.ChangeExtension(program, ".app"), overwrite: true);
    }

    /// <summary>The current folder: the ROM sets it to a program's folder before starting it.</summary>
    private int SetDir(uint pathAddress)
    {
        if (_root is null) return ErrNoDrive;
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        var parts = path.Split('/', '\\', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length > 0)
        {
            if (Resolve("/" + string.Join('/', parts)) is not { } full) return ErrAccess;
            if (!Directory.Exists(full)) return ErrNotFound;
        }
        _cwd = string.Join('/', parts);
        return 0;
    }

    private int Open(uint pathAddress, uint mode)
    {
        if (ReadString(pathAddress) is not { } path) return ErrBadArgument;
        if (LinkAddress(path) is { } link) return OpenLink(link, mode);
        if (_root is null) return ErrNoDrive;
        if (Resolve(path) is not { } full) return ErrAccess;
        if (mode != ModeRead && ReadOnly(full)) return ErrAccess;

        var handle = FreeHandle();
        if (handle < 0) return ErrTooManyFiles;
        if (mode != ModeRead && InRemote(full)) Remote!.Writing(full, true);   // (sent when it is closed)

        // One written over: beside it, in its place first when it is closed, so that a full disk (or a
        // machine stopped half way) leaves the old one as it was
        if (mode == ModeWrite && !InRemote(full) && System.IO.File.Exists(full))
        {
            var target = SafeFile.Target(full);
            SafeFile.CheckWritable(target);
            using (new FileStream(target, FileMode.Open, FileAccess.Write, FileShare.Read)) { }    // (it may be written, and no one else is)
            try
            {
                _files[handle] = new FileStream(SafeFile.Beside(target), FileMode.CreateNew, FileAccess.Write, FileShare.Read);
                _replaces[handle] = target;
                return handle;
            }
            catch (UnauthorizedAccessException) { }     // (a folder that may not be written: the file itself, then)
        }

        _files[handle] = mode switch
        {
            ModeRead => new FileStream(full, FileMode.Open, FileAccess.Read, FileShare.ReadWrite),
            ModeWrite => new FileStream(full, FileMode.Create, FileAccess.Write, FileShare.Read),
            ModeReadWrite => new FileStream(full, FileMode.Open, FileAccess.ReadWrite, FileShare.Read),
            ModeAppend => new FileStream(full, FileMode.Append, FileAccess.Write, FileShare.Read),
            _ => null,
        };
        return _files[handle] is null ? ErrBadArgument : handle;
    }

    private int Close(uint handle)
    {
        if (Link(handle) is { } link)
        {
            link.Dispose();
            _links[handle] = null;
            return 0;
        }
        if (File(handle) is not { } f) return ErrBadHandle;
        return CloseFile((int)handle, f);
    }

    // A file closed, what was written to it in it, or an error; its handle is free either way
    private int CloseFile(int handle, FileStream f)
    {
        var written = f.CanWrite;                   // (as it was: closed, it says no)
        var (target, failed) = (_replaces[handle], _failed[handle]);
        (_files[handle], _replaces[handle], _failed[handle]) = (null, null, false);
        if (written) Changes++;                     // (what was written is in the file now)
        try
        {
            f.Dispose();
        }
        catch (IOException)                         // (the disk is full)
        {
            if (target is not null) SafeFile.Forget(f.Name);
            return ErrIo;
        }
        if (target is not null)
        {
            if (failed) SafeFile.Forget(f.Name);
            else SafeFile.Replace(f.Name, target);
        }
        if (failed) return ErrIo;
        return written ? ClosedThere(f.Name) : 0;
    }

    // A file written, closed: into the server's drive, sent there
    private int ClosedThere(string full)
    {
        if (!InRemote(full)) return 0;
        Remote!.Writing(full, false);
        return Remote.Push(full);
    }

    private int Transfer(uint handle, uint address, uint length, bool write)
    {
        if (length > int.MaxValue || address > _ram.Length || length > _ram.Length - address) return ErrBadArgument;
        if (Link(handle) is { } link)
        {
            var moved = LinkTransfer(link, _ram.AsSpan((int)address, (int)length), write);
            if (!write && moved > 0) Wrote(address, moved);
            return moved;
        }
        if (File(handle) is not { } f) return ErrBadHandle;
        if (write ? !f.CanWrite : !f.CanRead) return ErrAccess;

        var span = _ram.AsSpan((int)address, (int)length);
        if (write)
        {
            try
            {
                f.Write(span);
            }
            catch (IOException)
            {
                _failed[handle] = true;
                throw;
            }
            return span.Length;
        }

        var total = 0;
        while (total < span.Length && f.Read(span[total..]) is var n and > 0)
            total += n;
        Wrote(address, total);
        return total;
    }

    private int Seek(uint handle, int offset, uint origin)
    {
        if (Link(handle) is not null) return ErrBadArgument;   // (a connection has no places)
        if (File(handle) is not { } f) return ErrBadHandle;
        if (origin > 2) return ErrBadArgument;
        var position = f.Seek(offset, (SeekOrigin)origin);
        return position > int.MaxValue ? ErrIo : (int)position;
    }

    private FileStream? File(uint handle) => handle is >= 1 and <= MaxFiles ? _files[handle] : null;

    private INetLink? Link(uint handle) => handle is >= 1 and <= MaxFiles ? _links[handle] : null;

    private int FreeHandle()
    {
        for (var i = 1; i <= MaxFiles; i++)
            if (_files[i] is null && _links[i] is null) return i;
        return -1;
    }

    /// <summary>Connections over the net for programs (OPEN of tcp:// and tls://); null where there is no net to reach.</summary>
    public INetLinks? Links { get; set; }

    private sealed record LinkAddressParts(string Host, int Port, bool Tls, string? SshUser = null, LinkCable? Cable = null);

    // tcp://host:port, tls://host:port (a name, an IPv4 address, or an IPv6 one in [ ]), ssh://user@host[:port] or
    // link://[server/]name[?places] → its parts, null if it is none
    private static LinkAddressParts? LinkAddress(string path)
    {
        if (LinkCable.Is(path))
            return LinkCable.Parse(path) is { } cable ? new LinkAddressParts("", -1, false, Cable: cable) : new LinkAddressParts("", 0, false);
        var tls = path.StartsWith("tls://", StringComparison.OrdinalIgnoreCase);
        var ssh = path.StartsWith("ssh://", StringComparison.OrdinalIgnoreCase);
        if (!tls && !ssh && !path.StartsWith("tcp://", StringComparison.OrdinalIgnoreCase)) return null;
        if (!Uri.TryCreate(path, UriKind.Absolute, out var uri) || uri.DnsSafeHost.Length == 0
            || uri.AbsolutePath is not ("" or "/") || uri.Query.Length > 0)
            return new LinkAddressParts("", 0, tls);                // (one, but not right: a bad argument)
        if (ssh)
        {
            var user = Uri.UnescapeDataString(uri.UserInfo);
            if (user.Length == 0 || user.Contains(':')) return new LinkAddressParts("", 0, true);
            return new LinkAddressParts(uri.DnsSafeHost, uri.IsDefaultPort || uri.Port < 1 ? 22 : uri.Port, true, user);
        }
        if (uri.Port is < 1 or > 65535 || uri.UserInfo.Length > 0) return new LinkAddressParts("", 0, tls);
        return new LinkAddressParts(uri.DnsSafeHost, uri.Port, tls);
    }

    private bool IsLinkAddress(uint address) => ReadString(address) is { } path && LinkAddress(path) is not null;

    private int OpenLink(LinkAddressParts address, uint mode)
    {
        if (address.Port == 0 || mode > ModeAnyCertificate) return ErrBadArgument;
        if (Links is null || !Links.Reaches && address.Cable?.Host is null) return ErrNoNet;
        var handle = FreeHandle();
        if (handle < 0) return ErrTooManyFiles;
        if (address.Cable is { } cable) _links[handle] = Links.Pair(cable);
        else if (address.SshUser is { } user)
        {
            // ARG2 the terminal's size, columns << 16 | rows (anything else: 80 × 24)
            var (cols, rows) = ((int)(_arg2 >> 16), (int)(_arg2 & 0xFFFF));
            if (cols is < 20 or > 500 || rows is < 4 or > 200) (cols, rows) = (80, 24);
            _links[handle] = Links.ConnectSsh(user, address.Host, address.Port, cols, rows);
        }
        else _links[handle] = Links.Connect(address.Host, address.Port, address.Tls, mode == ModeAnyCertificate);
        return handle;
    }

    // READ: what has come (0: nothing yet), ErrClosed when it has ended and all is read; WRITE: how much it took
    private static int LinkTransfer(INetLink link, Span<byte> span, bool write)
    {
        if (link.State == NetLinkState.Failed) return link.Error;
        if (write)
            return link.State == NetLinkState.Closed ? ErrClosed : link.Write(span);
        var n = link.Read(span);
        return n == 0 && link.State == NetLinkState.Closed ? ErrClosed : n;
    }

    private int NetSize(uint handle, uint cols, uint rows)
    {
        if (Link(handle) is not { } link) return ErrBadHandle;
        if (cols is < 1 or > 500 || rows is < 1 or > 200) return ErrBadArgument;
        link.Resize((int)cols, (int)rows);
        return 0;
    }

    private int NetState(uint handle)
    {
        if (Link(handle) is not { } link) return ErrBadHandle;
        var state = link.State;
        if (state == NetLinkState.Failed) return link.Error;
        return (int)state << 24 | Math.Min(link.Waiting, 0xFF_FFFF);
    }

    /// <summary>
    /// Turns a path on the machine into a path on the host. Both / and \ work as
    /// separators. Null if it ends up outside the mounted folder.
    /// </summary>
    public string? Resolve(string path)
    {
        if (_root is null || path.Length == 0 || path.Contains(':') || path.Contains('\0')) return null;
        // From the current folder, or from the top when it starts with /
        var fromTop = path[0] is '/' or '\\';
        var parts = (fromTop || _cwd.Length == 0 ? path : _cwd + "/" + path).Split('/', '\\', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0) return null;
        if (SystemFolder is { } system && parts[0].Equals("system", StringComparison.OrdinalIgnoreCase)
            && !Directory.Exists(Path.Combine(_root, parts[0])))
        {
            var root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(system));
            var inSystem = Path.GetFullPath(Parts(root, parts[1..]));
            return inSystem == root || inSystem.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.Ordinal) ? inSystem : null;
        }
        var full = Path.GetFullPath(Parts(_root, parts));
        if (!full.StartsWith(_root + Path.DirectorySeparatorChar, StringComparison.Ordinal)) return null;
        if (InRemote(full)) Remote!.Fetch(full);           // (the server's: there before it is used)
        if (_shown.Files is not null && !_shown.NoFetch && !LiveFetch(full)) return null;       // (a real disk's: read from it first)
        return full;

        static string Parts(string top, string[] parts) =>
            parts.Any(p => p.Contains('~') || !Ascii.IsValid(p)) ? parts.Aggregate(top, (at, p) => Path.Combine(at, LongName(at, p))) : Path.Combine([top, .. parts]);
    }

    private string? ReadString(uint address)
    {
        if (address >= _ram.Length) return null;
        var span = _ram.AsSpan((int)address, (int)Math.Min(MaxPath, _ram.Length - address));
        var end = span.IndexOf((byte)0);
        return end < 0 ? null : Encoding.UTF8.GetString(span[..end]);
    }

    private int WriteString(string text, uint address, uint size)
    {
        var bytes = Encoding.UTF8.GetBytes(Composed(text));
        if (bytes.Length == 0) return 0;
        if (size < bytes.Length + 1 || address > _ram.Length || size > _ram.Length - address) return ErrBadArgument;
        bytes.CopyTo(_ram.AsSpan((int)address));
        _ram[address + bytes.Length] = 0;
        Wrote(address, bytes.Length + 1);
        return bytes.Length;
    }

    private static uint SubRegister(uint value, uint offset, int size)
    {
        var shift = (4 - (int)(offset & 3) - size) * 8;
        return shift < 0 ? 0 : (value >> shift) & (size == 4 ? 0xFFFF_FFFF : (1u << (size * 8)) - 1);
    }

    private static uint Merge(uint current, uint offset, uint value, int size)
    {
        var shift = (4 - (int)(offset & 3) - size) * 8;
        if (shift < 0) return current;
        var mask = (size == 4 ? 0xFFFF_FFFF : (1u << (size * 8)) - 1) << shift;
        return (current & ~mask) | ((value << shift) & mask);
    }

    /// <summary>For a saved state: each open file's name, how it was opened and where in it; and whether a page is being fetched.</summary>
    public void SaveFiles(BinaryWriter w)
    {
        w.Write(_netTask is not null);
        for (var i = 1; i < _files.Length; i++)
        {
            var f = _files[i];
            w.Write(f is not null);
            if (f is null) continue;
            w.Write(_replaces[i] ?? f.Name);
            w.Write(f.CanRead);
            w.Write(f.CanWrite);
            w.Write(f.Position);
        }
    }

    /// <summary>
    /// The files of a saved state opened again, each where it was (what was written since stays
    /// written: the files are on the computer, not in the machine). One that is gone stays closed.
    /// </summary>
    public void LoadFiles(BinaryReader r)
    {
        // A page is fetched by the computer, not the machine: one being fetched in the state, and no
        // longer, is answered as not fetched (the program waits for it); one fetched since is let go
        var fetching = r.ReadBoolean();
        if (!fetching)
        {
            _netCancel?.Cancel();
            _netTask = null;
        }
        else _netTask ??= Task.FromException<NetPage>(new IOException("The machine went back to while it was being fetched: fetch it again."));
        CloseAll();
        for (var i = 1; i < _files.Length; i++)
        {
            if (!r.ReadBoolean()) continue;
            var (name, read, write, position) = (r.ReadString(), r.ReadBoolean(), r.ReadBoolean(), r.ReadInt64());
            if (!OnDrive(name)) continue;               // (a state from elsewhere opens nothing outside the drive)
            try
            {
                var access = read && write ? FileAccess.ReadWrite : write ? FileAccess.Write : FileAccess.Read;
                var f = new FileStream(name, write ? FileMode.OpenOrCreate : FileMode.Open, access, read && !write ? FileShare.ReadWrite : FileShare.Read);
                f.Position = Math.Min(position, f.Length);
                _files[i] = f;
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        }
    }

    // A file on the drive (or in the system folder kept elsewhere), as a program could have opened it
    private bool OnDrive(string file)
    {
        var full = Path.GetFullPath(file);
        return Within(_root) || Within(SystemFolder);
        bool Within(string? folder) => folder is not null
            && full.StartsWith(Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder)) + Path.DirectorySeparatorChar, StringComparison.Ordinal);
    }

    private void CloseAll()
    {
        CopyEnd(remove: false);
        for (var i = 0; i < _links.Length; i++)
        {
            _links[i]?.Dispose();
            _links[i] = null;
        }
        for (var i = 0; i < _files.Length; i++)
        {
            if (_files[i] is not { } f) continue;
            try { CloseFile(i, f); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }     // (there is no one to tell)
        }
    }

    /// <summary>What programs have written to the files they still have open, into the files.</summary>
    public void Flush()
    {
        foreach (var f in _files)
        {
            if (f is not { CanWrite: true }) continue;
            try
            {
                f.Flush();
            }
            catch (IOException) { }
        }
    }

    public void Dispose()
    {
        CloseAll();
        Sounds.Reset();
    }
}

/// <summary>Why a source could not be built: the first error's line in it (0 if elsewhere), and the errors, a line each.</summary>
public sealed record BuildFailure(int Line, string Text);
