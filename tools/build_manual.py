#!/usr/bin/env python3
"""Builds the Nova 68 manual as a book to print (PDF) and as a web page, from the Markdown
files in docs/manual. Based on the manual builder of AMOS Like Basic.

    python3 tools/build_manual.py

Output:
    docs/Nova 68 - Manual.pdf       A4, to print on both sides and bind on the left
    docs/manual/build/manual.html   the same as a web page

The chapters are read in file name order. Every file starts with a heading "# Chapter name";
a file that only holds "# Part: Part N – Name" becomes a part page. Files that start with 0
come before the parts and have no number. 53-quick-reference.md is written from the SDK
(sdk/hardware.i and sdk/nova68.i) before the rest is read.

The book: a cover, a title page, contents with page numbers, part pages, chapters that start
on a right-hand page, page numbers in the outer corners with the part and the chapter beside
them, a wider inner margin for the binding, and a back cover. Chrome prints it; the page
numbers come from the PDF's outline, so the book is printed two or three times until they
stand still.

Supported Markdown:
    # / ## / ### / ####    headings (# = a new chapter on a new page)
    **bold**, *italic*, `code`, [link](url), ![image](path)
    ![caption](figures/x.svg) alone in a paragraph: a numbered figure with that caption
    [text](#heading), [text](22-video.md#heading): a link inside the book, with its page
    ```basic ... ```       code examples with coloured Basic, ```asm for 68k assembler,
                           ```text (or none) for plain text
    - item, 1. item        lists
    | a | b |              tables
    > **Tip:** text        a box (Tip, Note, Try it, Good to know)
    ---                    a line
"""
import datetime
import glob
import html
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SRC = os.path.join(ROOT, "docs", "manual")
BUILD = os.path.join(SRC, "build")
PDF = os.path.join(ROOT, "docs", "Nova 68 - Manual.pdf")
ICON = os.path.join(ROOT, "tools", "icon", "icon256.png")
IMAGES = os.path.join(ROOT, "docs", "images")

# ── Colour highlighting of BASIC ──────────────────────────────────────

KEYWORDS = """
PRINT IF THEN ELSE ELSEIF ENDIF END FOR TO STEP NEXT WHILE WEND REPEAT UNTIL DO LOOP EXIT GOTO GOSUB RETURN ON
PROC ENDPROC FUNCTION ENDFUNCTION LOCAL DIM CONST SELECT CASE IS DEFAULT INC DEC SWAP DATA READ RESTORE INPUT LET
AND OR XOR NOT MOD DIV CLS LOCATE INK PAPER WAIT VBL TRACK LOAD PLAY STOP POKE DOKE LOKE PALETTE BACKDROP
RANDOMIZE ASM AT REM PLOT LINE BOX BAR CIRCLE CIRCLEF ELLIPSE FILL CLSG INKG TEXT SPRITE IMAGE OFF POS MOVE
FRAME ZOOM ROTATE ALPHA HANDLE PRIORITY SCREEN DOUBLE BUFFER WIDTH HEIGHT TILE SCROLL MAP SET DRAW OBJECTS KEEP
GROUP UNGROUP CLEARGROUP BOB PASTE GET OPEN CLOSE APPEND OUT IN ERROR RESUME SAM SFX MUSIC BPM WAVE VOLUME
""".split()

FUNCTIONS = """
ABS INT SGN SQR SIN COS TAN ATN EXP LOG LOG10 LOG2 MIN MAX RND LEN ASC VAL INSTR FIND FINDLAST PEEK DEEK LEEK
MILLIS TICKS TIMER TRACKPLAYING TRACKPOS TRACKROW PI LEFT$ RIGHT$ MID$ CHR$ STR$ HEX$ HEX UPPER$ LOWER$
SPACE$ STRING$ TRIM$ REPEAT$ REPLACE$ WORD$ INKEY$ POINT HITBOX HIT HITCIRCLE HITGROUP HITBOXGROUP
HITCIRCLEGROUP KEYSTATE JOYSTATE JOYAXIS MOUSEX MOUSEY MOUSEKEY MOUSEWHEEL EOF ERR$ ERL PLAYING ANYPLAYING
""".split()

# ── Colour highlighting of 68k assembler ──────────────────────────────

ASM_DIRECTIVES = """
INCLUDE INCBIN EQU SET DC DS DCB EVEN ALIGN TEXT DATA BSS SECTION MACRO ENDM REPT ENDR IF ELSE ENDIF IFD
IFND ORG ROM XDEF XREF OPT
""".split()

ASM_TOKEN = re.compile(r'''
    (?P<str>"[^"\n]*"?|'[^'\n]*'?)
  | (?P<num>\#?(?:\$[0-9A-Fa-f]+|%[01]+|\d+)(?![\w]))
  | (?P<reg>(?<![\w.])(?:[dDaA][0-7]|[fF][pP][0-7]|sp|SP|pc|PC|sr|SR|ccr|CCR|usp|USP|vbr|VBR)(?:\.[wlWL])?(?!\w))
  | (?P<word>[A-Za-z_.][\w.]*)
''', re.X)


def highlight_asm(code):
    out = []
    for line in code.split("\n"):
        # the comment: from ; or a * at the start
        body, comment = line, ""
        m = re.match(r"^(\s*\*.*)$", line)
        if m:
            out.append(f'<span class="com">{html.escape(line)}</span>')
            continue
        quote = None
        for k, ch in enumerate(line):
            if ch in "\"'" and quote is None:
                quote = ch
            elif ch == quote:
                quote = None
            elif ch == ";" and quote is None:
                body, comment = line[:k], line[k:]
                break
        parts = []
        # a label in the first column
        m = re.match(r"^([A-Za-z_.][\w.]*:?)", body)
        pos = 0
        if m:
            parts.append(f'<span class="lbl">{html.escape(m.group(1))}</span>')
            pos = m.end()
        first = True
        for t in ASM_TOKEN.finditer(body, pos):
            parts.append(html.escape(body[pos:t.start()]))
            text = html.escape(t.group(0))
            if t.group("str"):
                parts.append(f'<span class="str">{text}</span>')
            elif t.group("num"):
                parts.append(f'<span class="num">{text}</span>')
            elif t.group("reg"):
                parts.append(f'<span class="fn">{text}</span>')
            elif first:
                cls = "dir" if t.group(0).split(".")[0].upper() in ASM_DIRECTIVES else "kw"
                parts.append(f'<span class="{cls}">{text}</span>')
            else:
                parts.append(text)
            first = False
            pos = t.end()
        parts.append(html.escape(body[pos:]))
        if comment:
            parts.append(f'<span class="com">{html.escape(comment)}</span>')
        out.append("".join(parts))
    return "\n".join(out)


TOKEN = re.compile(r'''
    (?P<str>"[^"\n]*"?)
  | (?P<comment>(?:^|(?<=\s));.*$|(?<![\w$])REM(?![\w$]).*$)
  | (?P<num>(?<![\w$])\d+(?:\.\d+)?)
  | (?P<word>[A-Za-z_][\w]*\$?)
''', re.X | re.M | re.I)


def highlight_basic(code):
    out = []
    for line in code.split("\n"):
        # Label at the start of the line: "Loop:"
        m = re.match(r"^(\s*)([A-Za-z_]\w*):\s*$", line)
        if m:
            out.append(html.escape(m.group(1)) + f'<span class="lbl">{html.escape(m.group(2))}:</span>')
            continue
        pos, parts = 0, []
        for t in TOKEN.finditer(line):
            parts.append(html.escape(line[pos:t.start()]))
            text = html.escape(t.group(0))
            if t.group("str"):
                parts.append(f'<span class="str">{text}</span>')
            elif t.group("comment"):
                parts.append(f'<span class="com">{text}</span>')
            elif t.group("num"):
                parts.append(f'<span class="num">{text}</span>')
            else:
                up = t.group(0).upper()
                if up in KEYWORDS:
                    parts.append(f'<span class="kw">{text}</span>')
                elif up in FUNCTIONS:
                    parts.append(f'<span class="fn">{text}</span>')
                else:
                    parts.append(text)
            pos = t.end()
        parts.append(html.escape(line[pos:]))
        out.append("".join(parts))
    return "\n".join(out)


# ── The quick reference, from the SDK ─────────────────────────────────

def write_quick_reference():
    """53-quick-reference.md: every name in sdk/hardware.i and sdk/nova68.i, by section."""
    out = ["# Quick reference", "",
           "Every name the SDK gives, as `hardware.i` and `nova68.i` have them: the registers with their offset "
           "in their chip, size and access (R read, W write, W1C write 1 to clear), the bits and values that go "
           "in them, and the ROM's calls. The chapters of Part 2 tell what they do. "
           "*This chapter is written from the SDK when the manual is built.*", ""]
    for name, title in (("hardware.i", "The hardware"), ("nova68.i", "The system ROM and the SDK")):
        out += [f"## {title}", ""]
        section, rows = None, []

        def flush():
            if section and rows:
                out.extend([f"### {section}", "", "| Name | Value | |", "|---|---|---|"])
                out.extend(rows)
                out.append("")

        with open(os.path.join(ROOT, "sdk", name), encoding="utf-8") as fh:
            for line in fh:
                m = re.match(r"^;\s*-{3}\s*(.*?)\s*-*\s*$", line)
                if m:
                    flush()
                    section, rows = m.group(1).rstrip(" -"), []
                    continue
                m = re.match(r"^([A-Za-z_]\w*)\s+equ\s+([^;]*?)\s*(?:;\s*(.*))?$", line)
                if m and section:
                    value = m.group(2).strip().replace("|", "\\|")
                    note = (m.group(3) or "").strip().replace("|", "\\|")
                    rows.append(f"| `{m.group(1)}` | `{value}` | {html.escape(note, quote=False)} |")
            flush()
    with open(os.path.join(SRC, "53-quick-reference.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(out).rstrip() + "\n")


# ── Markdown ──────────────────────────────────────────────────────────

def github_slug(title):
    """The anchor GitHub gives a heading: lower case, no punctuation, spaces to hyphens."""
    t = re.sub(r"[`*]", "", title).lower()
    t = re.sub(r"[^\w\- ]", "", t)
    return t.replace(" ", "-")


class Book:
    """What the chapters hold: their headings in order, and where each file's anchors go."""

    def __init__(self):
        self.headings = []      # dict(level, title, id, kind, chapter, part); level 0 = a part
        self.anchors = {}       # (file, github slug) → id, (file, "") → the chapter's id
        self.pages = {}         # id → page, from the last printing
        self.figures = 0
        self.chapter_no = None
        self.broken = set()     # links inside the book that go nowhere

    def page_of(self, hid):
        return self.pages.get(hid)


def scan_anchors(book, name, md):
    """Gives every heading of a file its id, before any file is turned into HTML."""
    stem = re.sub(r"\W", "", os.path.splitext(name)[0])
    used, fence = {}, False
    for line in md.split("\n"):
        if line.startswith("```"):
            fence = not fence
            continue
        m = None if fence else re.match(r"^(#{1,4})\s+(.*)$", line)
        if not m:
            continue
        title = m.group(2).strip()
        if title.lower().startswith("part:"):
            title = title[5:].strip()
        slug = github_slug(title)
        n = used.get(slug, 0)
        used[slug] = n + 1
        if n:
            slug = f"{slug}-{n}"
        hid = f"{stem}-{slug}" if slug else f"{stem}-{len(used)}"
        book.anchors[(name, slug)] = hid
        book.anchors.setdefault((name, ""), hid)


def inline(text, book=None, here=None):
    # Code first, so that * and _ in code are not interpreted
    codes = []

    def keep_code(m):
        cls = ' class="w"' if len(m.group(1)) > 24 else ""        # long ones may break in a table
        codes.append(f"<code{cls}>{html.escape(m.group(1))}</code>")
        return f"\x00{len(codes) - 1}\x00"

    text = re.sub(r"`([^`]+)`", keep_code, text)
    text = html.escape(text, quote=False)
    text = re.sub(r"!\[([^\]]*)\]\(([^)]+)\)",
                  lambda m: f'<img src="{file_url(m.group(2))}" alt="{m.group(1)}">', text)

    def link(m):
        label, target = m.group(1), html.unescape(m.group(2))
        if re.match(r"https?://", target):
            return f'<a href="{html.escape(target)}">{label}</a>'
        hid = resolve(book, here, target)
        if not hid:
            return label                # a file of the repository: plain text
        page = book.page_of(hid) if book else None
        ref = f'<span class="pref"> (p. {page})</span>' if page else '<span class="pref"> (p. 000)</span>'
        return f'<a href="#{hid}">{label}</a>{ref}'

    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", link, text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"(?<!\w)\*(?!\s)(.+?)(?<!\s)\*(?!\w)", r"<em>\1</em>", text)
    return re.sub(r"\x00(\d+)\x00", lambda m: codes[int(m.group(1))], text)


def resolve(book, here, target):
    """A link inside the book → the id of the heading it goes to, or None."""
    if not book:
        return None
    path, _, anchor = target.partition("#")
    name = os.path.basename(path) if path else here
    if not name or not name.endswith(".md"):
        return None
    hid = book.anchors.get((name, anchor.lower()))
    if hid is None:
        book.broken.add(f"{here}: {target}")
    return hid


def file_url(path):
    return "file://" + os.path.normpath(os.path.join(SRC, path))


def markdown_to_html(md, book, name):
    lines = md.replace("\r\n", "\n").split("\n")
    out = []
    i = 0
    para = []
    used = {}

    def flush_para():
        if not para:
            return
        text = " ".join(para)
        para.clear()
        m = re.fullmatch(r"!\[([^\]]*)\]\(([^)]+)\)", text.strip())
        if m:
            caption = inline(m.group(1), book, name)
            if book.chapter_no:
                book.figures += 1
                caption = f'<span class="fig-no">Figure {book.chapter_no}.{book.figures}</span> {caption}'
            wide = " wide" if m.group(2).endswith(".svg") else ""
            out.append(f'<figure class="fig{wide}"><img src="{file_url(m.group(2))}" alt="">'
                       f"<figcaption>{caption}</figcaption></figure>")
            return
        out.append(f"<p>{inline(text, book, name)}</p>")

    while i < len(lines):
        line = lines[i]

        if line.startswith("```"):
            flush_para()
            lang = line[3:].strip().lower()
            code = []
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                code.append(lines[i])
                i += 1
            body = "\n".join(code)
            long = " long" if len(code) > 40 else ""      # a whole program may go on over a page
            if lang.startswith("basic"):
                out.append(f'<pre class="code basic{long}"><code>{highlight_basic(body)}</code></pre>')
            elif lang in ("asm", "s", "68k", "m68k"):
                out.append(f'<pre class="code asm{long}"><code>{highlight_asm(body)}</code></pre>')
            else:
                out.append(f'<pre class="code{long}"><code>{html.escape(body)}</code></pre>')
            i += 1
            continue

        m = re.match(r"^(#{1,4})\s+(.*)$", line)
        if m:
            flush_para()
            level, title = len(m.group(1)), m.group(2).strip()
            is_part = level == 1 and title.lower().startswith("part:")
            if is_part:
                title = title[5:].strip()
            slug = github_slug(title)
            n = used.get(slug, 0)
            used[slug] = n + 1
            hid = book.anchors[(name, f"{slug}-{n}" if n else slug)]
            if is_part:
                pm = re.match(r"Part\s+(\d+)\s*[–-]\s*(.*)", title)
                number, pname = (pm.group(1), pm.group(2)) if pm else ("", title)
                book.headings.append(dict(level=0, title=pname, id=hid, kind="part", number=number))
                out.append(("part", number, pname, hid))
            elif level == 1:
                front = os.path.basename(name).startswith("0")
                if not front:
                    book.chapter_no = (book.chapter_no or 0) + 1
                book.figures = 0
                book.headings.append(dict(level=1, title=title, id=hid, kind="front" if front else "chapter",
                                          number=None if front else book.chapter_no))
                out.append(("chapter", book.chapter_no if not front else None, title, hid))
            else:
                book.headings.append(dict(level=level, title=title, id=hid, kind="section"))
                out.append(f'<h{level} id="{hid}">{inline(title, book, name)}</h{level}>')
            i += 1
            continue

        if re.match(r"^-{3,}\s*$", line):
            flush_para()
            out.append("<hr>")
            i += 1
            continue

        if line.startswith(">"):
            flush_para()
            quote = []
            while i < len(lines) and lines[i].startswith(">"):
                quote.append(lines[i][1:].strip())
                i += 1
            text = " ".join(quote)
            kind = "note"
            m2 = re.match(r"\*\*(Tip|Note|Try it|Good to know)\b", text)
            if m2:
                kind = {"Tip": "tip", "Note": "warn"}.get(m2.group(1), "try")
            out.append(f'<div class="box {kind}">{inline(text, book, name)}</div>')
            continue

        if line.startswith("|"):
            flush_para()
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = re.split(r"(?<!\\)\|", lines[i].strip().strip("|"))
                rows.append([c.strip().replace("\\|", "|") for c in cells])
                i += 1
            head, body = rows[0], [r for r in rows[1:] if not all(re.match(r"^:?-+:?$", c) for c in r)]
            many = ' class="many"' if len(head) >= 6 else ""       # (many columns: code may break in them)
            t = [f"<table{many}><thead><tr>"] + [f"<th>{inline(c, book, name)}</th>" for c in head] + ["</tr></thead><tbody>"]
            for r in body:
                t += ["<tr>"] + [f"<td>{inline(c, book, name)}</td>" for c in r] + ["</tr>"]
            t.append("</tbody></table>")
            out.append("".join(t))
            continue

        m = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)$", line)
        if m:
            flush_para()
            ordered = m.group(2)[0].isdigit()
            tag = "ol" if ordered else "ul"
            items = []
            while i < len(lines):
                m = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)$", lines[i])
                if m:
                    items.append(m.group(3))
                elif lines[i].startswith("  ") and lines[i].strip() and items:
                    items[-1] += " " + lines[i].strip()
                else:
                    break
                i += 1
            out.append(f"<{tag}>" + "".join(f"<li>{inline(x, book, name)}</li>" for x in items) + f"</{tag}>")
            continue

        if not line.strip():
            flush_para()
        else:
            para.append(line.strip())
        i += 1

    flush_para()
    return out


# ── The page ─────────────────────────────────────────────────────────────

CSS = r"""
@page { size: A4; margin: 17mm 16mm 22mm 24mm; }
@page :left { margin-left: 16mm; margin-right: 24mm; }
@page :right { margin-left: 24mm; margin-right: 16mm; }
@page cover { margin: 0; }
* { box-sizing: border-box; }
html { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
body { font: 10.4pt/1.52 "Charter", "Iowan Old Style", Georgia, "DejaVu Serif", serif; color: #1b1f2a; margin: 0;
       text-align: justify; hyphens: auto; -webkit-hyphens: auto; orphans: 3; widows: 3; }
h1, h2, h3, h4, .sans { font-family: "Avenir Next", "Helvetica Neue", Arial, sans-serif; text-align: left; hyphens: manual; }
h2, h3, h4 { color: #0b2a9b; line-height: 1.2; break-after: avoid; }
h2 { font-size: 15pt; font-weight: 700; margin: 8mm 0 2.5mm; padding-bottom: 1mm; border-bottom: 1.5px solid #dfe4f2; }
h3 { font-size: 12pt; font-weight: 600; margin: 5.5mm 0 1.5mm; color: #2a3f8f; }
h4 { font-size: 10.5pt; font-weight: 600; margin: 4mm 0 1mm; color: #2a3f8f; }
p { margin: 0 0 2.6mm; }
p:has(+ table), p:has(+ pre), p:has(+ figure), p:has(+ ul), p:has(+ ol) { break-after: avoid; }
a { color: inherit; text-decoration: none; border-bottom: 0.5px dotted #7f8bb8; }
.pref { font-family: "Avenir Next", "Helvetica Neue", Arial, sans-serif; font-size: 8pt; color: #5a6690; white-space: nowrap; }
strong { font-weight: 700; }
code { font: 8.9pt "Menlo", "Consolas", monospace; background: #eef1f8; padding: 0 0.8mm; border-radius: 2px;
       hyphens: none; }
pre.code { background: #f5f7fc; color: #1b1f2a; padding: 2.6mm 4mm; border-radius: 3px; text-align: left;
           border-left: 3px solid #ffc400; font: 8.4pt/1.42 "Menlo", "Consolas", monospace;
           white-space: pre-wrap; break-inside: avoid; margin: 2mm 0 4mm; hyphens: none; }
pre.code.long { break-inside: auto; }
p:has(+ pre.long) { break-after: auto; }
pre.code code { background: none; padding: 0; font: inherit; color: inherit; }
pre.code .kw { color: #0b2a9b; font-weight: bold; }
pre.code .fn { color: #00708a; }
pre.code .str { color: #1a7f37; }
pre.code .num { color: #b35400; }
pre.code .com { color: #6b7394; font-style: italic; }
pre.code .lbl { color: #b0177a; font-weight: bold; }
pre.code .dir { color: #6f42c1; }
table { border-collapse: collapse; width: 100%; margin: 2mm 0 4.5mm; font: 8.8pt/1.38 "Avenir Next", "Helvetica Neue", Arial, sans-serif;
        text-align: left; hyphens: manual; }
th { background: #0b2a9b; color: white; text-align: left; padding: 1.3mm 2mm; font-weight: 600; }
td { border-bottom: 0.6px solid #d5dbec; padding: 1.2mm 2mm; vertical-align: top; }
tbody tr:nth-child(even) td { background: #f7f8fc; }
tr { break-inside: avoid; }
td code, th code { white-space: nowrap; font-size: 8.2pt; }
td code.w, th code.w { white-space: normal; }
/* Nothing may be wider than the page: Chrome prints the whole book smaller for its sake */
.many td code { white-space: normal; overflow-wrap: anywhere; }
table { max-width: 100%; } body { overflow-wrap: break-word; }
ul, ol { margin: 0 0 3mm; padding-left: 6mm; }
li { margin: 0.6mm 0; }
hr { border: 0; border-top: 1px solid #c5cde6; margin: 5mm 0; }
img { max-width: 100%; }
figure { margin: 3mm 0 5mm; break-inside: avoid; text-align: center; }
figure img { max-width: 100%; max-height: 105mm; border: 0.6px solid #c5cde6; }
figure.wide img { border: 0; max-height: 150mm; }
figure img[src*="/first-"], figure img[src*="/own-"] { max-height: 58mm; }      /* (a small picture after each step of Your First Game) */
figure img[src*="/tool-"] { max-height: 92mm; }                                 /* (the tools' windows in Make It Your Own) */
figcaption { font: 8.6pt/1.35 "Avenir Next", "Helvetica Neue", Arial, sans-serif; color: #4a557a; margin-top: 1.5mm;
             text-align: center; }
.fig-no { font-weight: 700; color: #0b2a9b; margin-right: 1.5mm; }
.box { border-radius: 3px; padding: 2.5mm 4mm; margin: 2mm 0 4mm; break-inside: avoid; text-align: left; }
.box p { margin: 0; }
.box.tip { background: #fff8d6; border-left: 3px solid #ffc400; }
.box.warn { background: #ffece8; border-left: 3px solid #e0533d; }
.box.try { background: #e8f6ec; border-left: 3px solid #2fa84f; }
.box.note { background: #eef1fa; border-left: 3px solid #7f9cff; }

/* The quick reference: many short rows */
.dense table { font-size: 7.8pt; line-height: 1.25; margin-bottom: 3mm; }
.dense td { padding: 0.5mm 1.6mm; }
.dense th { padding: 0.8mm 1.6mm; }
.dense td code { font-size: 7.4pt; }
.dense h3 { margin-top: 3.5mm; }

/* Chapters */
.chapter { break-before: page; }
.opener { margin: 6mm 0 9mm; }
.opener .label { font: 600 9.5pt "Avenir Next", "Helvetica Neue", Arial, sans-serif; letter-spacing: 2.5px;
                 text-transform: uppercase; color: #c48a00; }
.opener h1 { font-size: 27pt; font-weight: 700; color: #0b2a9b; margin: 1mm 0 3.5mm; line-height: 1.1; }
.stripes { display: flex; height: 2.2mm; width: 62mm; }
.stripes i { flex: 1; }
.stripes i:nth-child(1) { background: #e53935; } .stripes i:nth-child(2) { background: #fb8c00; }
.stripes i:nth-child(3) { background: #fdd835; } .stripes i:nth-child(4) { background: #43a047; }
.stripes i:nth-child(5) { background: #1e88e5; } .stripes i:nth-child(6) { background: #8e24aa; }
.blank { break-before: page; break-after: page; height: 1mm; page: blank; }

/* Parts */
.part { break-before: page; page: part; height: 250mm; position: relative; display: flex; flex-direction: column; justify-content: center; }
.part .label { font: 600 12pt "Avenir Next", "Helvetica Neue", Arial, sans-serif; letter-spacing: 4px; color: #c48a00;
               text-transform: uppercase; }
.part h1 { font-size: 34pt; font-weight: 700; color: #0b2a9b; margin: 2mm 0 6mm; line-height: 1.1; }
.part .stripes { width: 100%; height: 3mm; margin-bottom: 10mm; }
.part .big { position: absolute; right: 0; top: 18mm; font: 700 190pt/1 "Avenir Next", sans-serif; color: #eef1fa; z-index: -1; }
.part ol { list-style: none; padding: 0; margin: 0; font-family: "Avenir Next", "Helvetica Neue", Arial, sans-serif; font-size: 11pt; }
.part li { display: flex; margin: 1.6mm 0; }

/* Contents */
.contents { break-before: page; page: contents; }
.contents h1 { font-size: 26pt; color: #0b2a9b; margin: 6mm 0 3mm; }
.contents .stripes { margin-bottom: 7mm; }
.toc { list-style: none; padding: 0; margin: 0; font-family: "Avenir Next", "Helvetica Neue", Arial, sans-serif; text-align: left; }
.toc li { display: flex; align-items: baseline; margin: 0; }
/* a line is one link: its title, its dots and its page number all go to the page */
.toc a.row { flex: 1; display: flex; align-items: baseline; }
.toc li.p { font-weight: 700; color: #0b2a9b; font-size: 11pt; margin: 5mm 0 1.5mm; letter-spacing: 0.3px; break-after: avoid; }
.toc li.c { font-weight: 600; font-size: 10.2pt; margin: 2mm 0 0.6mm; break-after: avoid; }
.toc li.s { font-size: 9pt; color: #3a4466; padding-left: 8mm; margin: 0.25mm 0; }
.toc .n { display: inline-block; width: 8mm; color: #c48a00; font-weight: 700; }
.toc li.s .n { width: 0; }
/* the dots on the text's base line (an empty box's base line is its lower edge), not half way up the letters */
.dots { flex: 1; border-bottom: 0.8px dotted #9aa3c4; margin: 0 2mm; }
.pg { display: inline-block; min-width: 7mm; text-align: right; font-variant-numeric: tabular-nums; }
.toc a, .part a { border: 0; }

/* The cover, the title page and the back */
.cover { page: cover; height: 296.8mm; width: 210mm; overflow: hidden; position: relative; break-after: page;
         background: radial-gradient(ellipse at 50% 38%, #1e2a78 0%, #0c1034 55%, #07091f 100%); color: white;
         font-family: "Avenir Next", "Helvetica Neue", Arial, sans-serif; text-align: center; }
.cover .top { position: absolute; top: 26mm; left: 0; right: 0; }
.cover .kicker { font-size: 11pt; letter-spacing: 6px; color: #9fb4ff; text-transform: uppercase; }
.cover .title { font: 800 74pt/1 "Avenir Next", "Helvetica Neue", Arial, sans-serif; color: #ffd400; letter-spacing: 2px;
                margin-top: 4mm; text-shadow: 0 1.2mm 0 #b36b00, 0 3mm 8mm rgba(0,0,0,0.5); }
.cover .sub { font-size: 15pt; color: #e8eeff; margin-top: 5mm; font-weight: 500; }
.cover .band { position: absolute; left: 0; right: 0; top: 102mm; height: 21mm; display: flex; flex-direction: column; }
.cover .band i { flex: 1; }
.cover .band i:nth-child(1) { background: #e53935; } .cover .band i:nth-child(2) { background: #fb8c00; }
.cover .band i:nth-child(3) { background: #fdd835; } .cover .band i:nth-child(4) { background: #43a047; }
.cover .band i:nth-child(5) { background: #1e88e5; } .cover .band i:nth-child(6) { background: #8e24aa; }
.cover .screen { position: absolute; left: 24mm; right: 24mm; top: 84mm; padding: 4.5mm; border-radius: 6mm;
                 background: linear-gradient(180deg, #d9d4c4, #a9a291); box-shadow: 0 4mm 12mm rgba(0,0,0,0.6); }
.cover .screen img { display: block; width: 100%; border-radius: 3mm; border: 1.2mm solid #1a1a1a; }
.cover .specs { position: absolute; bottom: 36mm; left: 0; right: 0; font-size: 10.5pt; color: #cfdbff; letter-spacing: 0.6px; }
.cover .specs b { color: #ffd400; font-weight: 600; }
.cover .what { position: absolute; bottom: 24mm; left: 0; right: 0; font-size: 12pt; color: white; font-weight: 500; }
.cover .web { position: absolute; bottom: 12mm; left: 0; right: 0; font-size: 9pt; color: #7f93d8; letter-spacing: 1px; }
.cover .icon { position: absolute; bottom: 10mm; right: 12mm; width: 15mm; height: 15mm; }
.back .blurb { position: absolute; top: 30mm; left: 26mm; right: 26mm; text-align: left; font-size: 12pt; line-height: 1.5;
               color: #e8eeff; }
.back .blurb .h2 { color: #ffd400; font-size: 22pt; font-weight: 700; margin: 0 0 5mm; }
.back .shots { position: absolute; top: 128mm; left: 26mm; right: 26mm; display: grid; grid-template-columns: 1fr 1fr; gap: 5mm; }
.back .shots img { width: 100%; border-radius: 2mm; border: 0.8mm solid #2a3570; }
.back .band { top: auto; bottom: 52mm; height: 12mm; }
.titlepage { page: front; height: 250mm; display: flex; flex-direction: column; justify-content: center; text-align: center;
             font-family: "Avenir Next", "Helvetica Neue", Arial, sans-serif; break-before: page; }
.titlepage img { width: 34mm; height: 34mm; margin: 0 auto 8mm; }
.titlepage .title { font: 800 46pt/1 "Avenir Next", "Helvetica Neue", Arial, sans-serif; color: #0b2a9b; }
.titlepage .sub { font-size: 15pt; color: #2a3f8f; margin-top: 4mm; }
.titlepage .stripes { margin: 10mm auto; width: 80mm; }
.titlepage .edition { font-size: 10.5pt; color: #5a6690; }
.colophon { page: front; break-before: page; height: 250mm; display: flex; flex-direction: column; justify-content: flex-end;
            font-size: 9pt; line-height: 1.45; color: #3a4466; text-align: left; }
.colophon .h3 { font: 600 10pt "Avenir Next", "Helvetica Neue", Arial, sans-serif; color: #0b2a9b; margin: 4mm 0 1mm; }

@media screen {
  body { max-width: 180mm; margin: 0 auto; padding: 10mm; background: white; }
  .cover { margin: 0 auto 10mm; } .titlepage, .colophon, .part { height: auto; padding: 20mm 0; }
  .blank { display: none; }
}
"""


def css_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def page_css(book):
    """The page rules: what the foot of each kind of page says, the page number outside."""
    foot = 'font: 8.5pt "Avenir Next", "Helvetica Neue", Arial, sans-serif; color: #5a6690;'
    rules = []
    gap = "\u2003\u2003"
    left = lambda name, text: (f"@page {name}:left {{ @bottom-left {{ content: counter(page) {css_string(gap + text)}; {foot} }} }}")
    right = lambda name, text: (f"@page {name}:right {{ @bottom-right {{ content: {css_string(text + gap)} counter(page); {foot} }} }}")
    rules += [left("contents", "Contents"), right("contents", "Contents")]
    part = ""
    for k, h in enumerate(book.headings):
        if h["kind"] == "part":
            part = f"Part {h['number']} · {h['title']}"
        elif h["kind"] in ("chapter", "front"):
            name = f"ch{k}"
            title = h["title"] if h["kind"] == "front" else f"{h['number']} · {h['title']}"
            rules += [left(name, part or "Nova 68"), right(name, title)]
    return "\n".join(rules)


def toc_entry(cls, number, title, hid, book):
    page = book.page_of(hid) or "000"
    n = f'<span class="n">{number}</span>' if number is not None else '<span class="n"></span>'
    return (f'<li class="{cls}">{n}<a class="row" href="#{hid}"><span>{inline(title)}</span><span class="dots"></span>'
            f'<span class="pg">{page}</span></a></li>')


def contents_html(book):
    items = []
    for h in book.headings:
        if h["kind"] == "part":
            items.append(toc_entry("p", None, f"Part {h['number']} · {h['title']}", h["id"], book))
        elif h["kind"] in ("chapter", "front"):
            items.append(toc_entry("c", h["number"], h["title"], h["id"], book))
        elif h["kind"] == "section" and h["level"] == 2:
            items.append(toc_entry("s", None, h["title"], h["id"], book))
    return ('<section class="contents"><h1 id="contents">Contents</h1><div class="stripes">' + "<i></i>" * 6 +
            '</div><ol class="toc">' + "".join(items) + "</ol></section>")


def edition():
    version = "?"
    with open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8") as fh:
        for line in fh:
            m = re.match(r"^## (\d+\.\d+)\.\d+", line)
            if m:
                version = m.group(1)
                break
    return version, datetime.date.today().strftime("%B %Y")


def front_html():
    version, date = edition()
    pics = [os.path.join(IMAGES, n) for n in ("cover.jpg", "cover.png") if os.path.exists(os.path.join(IMAGES, n))]
    pic = f'<div class="screen"><img src="file://{pics[0]}" alt=""></div>' if pics else ""
    band = '<div class="band">' + "<i></i>" * 6 + "</div>"
    cover = f"""<section class="cover">
<div class="top"><div class="kicker">The Manual</div><div class="title">NOVA 68</div>
<div class="sub">A home computer with a 68040, in the spirit of the Atari ST and the Amiga</div></div>
{band}{pic}
<div class="specs"><b>68040</b> with FPU · <b>100 MHz</b> · <b>128 MB</b> · up to <b>1280 × 720</b> · <b>256</b> sprites · <b>32</b> voices</div>
<div class="what">Assembler · Nova 68 Basic · The hardware, chip by chip</div>
<div class="web">GITHUB.COM/MRSKUTT/NOVA68</div>
<img class="icon" src="file://{ICON}" alt="">
</section>"""
    title = f"""<section class="titlepage">
<img src="file://{ICON}" alt=""><div class="title">NOVA 68</div>
<div class="sub">The Manual</div><div class="stripes">{"<i></i>" * 6}</div>
<div class="edition">Guide and reference for Nova 68 {version}<br>{date}</div>
</section>"""
    colophon = f"""<section class="colophon">
<div class="h3">Nova 68 – The Manual</div>
<p>For Nova 68 {version}, {date}. Made from the Markdown files in <code>docs/manual</code> by
<code>tools/build_manual.py</code>; the newest is always at github.com/MrSkutt/Nova68.</p>
<div class="h3">Printing it</div>
<p>Print on A4, on both sides, turning over on the long edge. The inner margin is wider, for a spiral or a ring
binding. Every part and chapter starts on a right-hand page, so a few pages are empty on purpose. The cover and
the back look best on thicker paper.</p>
<div class="h3">Licence</div>
<p>Copyright © 2026 Mattias Schütt. Nova 68 and this book are under the MIT licence: free to use, print, copy and
share. Atari ST, Amiga and the other machines named are trademarks of their owners; Nova 68 has nothing to do with them,
it only admires them.</p>
</section>"""
    return cover, title, colophon


def back_html():
    shots = "".join(f'<img src="file://{os.path.join(IMAGES, n)}" alt="">' for n in
                    ("demo.png", "greenwood.png", "copper.png", "sprites.png") if os.path.exists(os.path.join(IMAGES, n)))
    return f"""<section class="cover back">
<div class="blurb"><div class="h2">A computer that never was</div>
Nova 68 is built the way the Atari ST and the Amiga were: a Motorola 68000-family CPU, memory-mapped chips for
graphics and sound, a small system ROM, and nothing between you and the hardware. But without their limits:
a 68040 at 100 MHz, 128 MB of flat RAM, 24-bit colour, a blitter, 256 sprites and 32 synth voices.
This book goes through it chip by chip, and through the two ways to program it: 68k assembler and Nova 68 Basic.</div>
<div class="shots">{shots}</div>
<div class="band">{"<i></i>" * 6}</div>
<div class="web">GITHUB.COM/MRSKUTT/NOVA68</div>
<img class="icon" src="file://{ICON}" alt="">
</section>"""


def assemble(book, chapters, blanks):
    """The whole book as HTML. blanks: the ids before which an empty page goes."""
    cover, title, colophon = front_html()
    body = [cover, '<div class="blank"></div>', title, colophon]
    if "contents" in blanks:
        body.append('<div class="blank"></div>')
    body.append(contents_html(book))
    heads = {h["id"]: (k, h) for k, h in enumerate(book.headings)}
    for parts in chapters:
        section = None
        for piece in parts:
            if isinstance(piece, str):
                (section if section is not None else body).append(piece)
                continue
            kind, number, name, hid = piece
            if section is not None:
                section.append("</section>")
            k, h = heads[hid]
            if hid in blanks:
                body.append('<div class="blank"></div>')
            if kind == "part":
                chapters_in = []
                for h2 in book.headings[k + 1:]:
                    if h2["kind"] == "part":
                        break
                    if h2["kind"] == "chapter":
                        chapters_in.append(toc_entry("c", h2["number"], h2["title"], h2["id"], book))
                body.append(f'<section class="part"><div class="big">{number}</div><div class="label">Part {number}</div>'
                            f'<h1 id="{hid}">{inline(name)}</h1><div class="stripes">{"<i></i>" * 6}</div>'
                            f'<ol class="toc">{"".join(chapters_in)}</ol></section>')
                section = None
            else:
                label = f"Chapter {number}" if number else "&nbsp;"
                dense = " dense" if name == "Quick reference" else ""
                section = [f'<section class="chapter{dense}" style="page: ch{k}"><header class="opener">'
                           f'<div class="label">{label}</div><h1 id="{hid}">{inline(name)}</h1>'
                           f'<div class="stripes">{"<i></i>" * 6}</div></header>']
                body.append(section)
        if section is not None:
            section.append("</section>")
    if "back" in blanks:
        body.append('<div class="blank"></div>')
    body.append(back_html())
    text = "\n".join("\n".join(b) if isinstance(b, list) else b for b in body)
    return f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<title>Nova 68 – The Manual</title>
<style>{CSS}
{page_css(book)}</style></head>
<body>
{text}
</body></html>"""


def read_book():
    write_quick_reference()
    files = sorted(glob.glob(os.path.join(SRC, "[0-9]*.md")))   # the chapters, not README.md
    if not files:
        sys.exit(f"No chapters found in {SRC}")
    book = Book()
    texts = []
    for f in files:
        with open(f, encoding="utf-8") as fh:
            texts.append((os.path.basename(f), fh.read()))
        scan_anchors(book, *texts[-1])
    return book, texts


def render(book, texts):
    book.headings, book.chapter_no = [], None
    chapters = [markdown_to_html(md, book, name) for name, md in texts]
    return chapters


# ── Reading the printed PDF: on which page each heading landed ────────────

def pdf_outline_pages(path):
    """The pages (from 1) of the PDF's outline items, depth first (as the headings come), and
    the number of pages. Reads the plain objects Chrome writes, through the xref table."""
    with open(path, "rb") as fh:
        data = fh.read()
    start = int(re.findall(rb"startxref\s+(\d+)", data)[-1])
    offsets, pos = {}, re.compile(rb"xref\s+").match(data, start).end()
    while True:
        m = re.compile(rb"(\d+)\s+(\d+)\s*\r?\n").match(data, pos)
        if not m:
            break
        first, count = int(m.group(1)), int(m.group(2))
        pos = m.end()
        for k in range(count):
            entry = data[pos:pos + 20]
            pos += 20
            if entry[17:18] == b"n":
                offsets[first + k] = int(entry[:10])
    trailer = data[pos:]

    def obj(n):
        at = offsets[n]
        return data[at:data.index(b"endobj", at)]

    def ref(body, key):
        m = re.search(rb"/" + key + rb"\s+(\d+)\s+0\s+R", body)
        return int(m.group(1)) if m else None

    root = obj(ref(trailer, b"Root"))
    order = []

    def walk(n):
        body = obj(n)
        if re.search(rb"/Type\s*/Pages\b", body):
            kids = body[body.index(b"/Kids"):]
            kids = kids[:kids.index(b"]")]
            for k in re.findall(rb"(\d+)\s+0\s+R", kids):
                walk(int(k))
        else:
            order.append(n)

    walk(ref(root, b"Pages"))
    index = {n: k + 1 for k, n in enumerate(order)}
    pages = []
    outlines = ref(root, b"Outlines")
    if outlines is None:
        return pages, len(order)

    def items(n):
        while n is not None:
            body = obj(n)
            m = re.search(rb"/Dest\s*\[\s*(\d+)\s+0\s+R", body)
            pages.append(index.get(int(m.group(1))) if m else None)
            items(ref(body, b"First"))
            n = ref(body, b"Next")

    items(ref(obj(outlines), b"First"))
    return pages, len(order)


def print_pdf(chrome, html_path, pdf_path):
    subprocess.run([chrome, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                    "--generate-pdf-document-outline", f"--print-to-pdf={pdf_path}", "file://" + html_path],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def copy_to_drive():
    """The chapters (the Markdown files) onto the drive, HD/system/manual, for NovaOS's Help."""
    drive = os.path.join(SRC, "..", "..", "HD", "system", "manual")
    os.makedirs(drive, exist_ok=True)
    for name in os.listdir(drive):
        if name.endswith(".md") and not os.path.exists(os.path.join(SRC, name)):
            os.remove(os.path.join(drive, name))
    for name in sorted(os.listdir(SRC)):
        if name.endswith(".md") and name != "README.md":
            shutil.copyfile(os.path.join(SRC, name), os.path.join(drive, name))


def build():
    copy_to_drive()
    book, texts = read_book()
    os.makedirs(BUILD, exist_ok=True)
    html_path = os.path.join(BUILD, "manual.html")
    chrome = find_chrome()
    blanks = set()
    for attempt in range(6):
        chapters = render(book, texts)
        page = assemble(book, chapters, blanks)
        with open(html_path, "w", encoding="utf-8") as fh:
            fh.write(page)
        if not chrome:
            print("wrote", html_path)
            print("!! No Chrome/Chromium/Edge found, so no PDF was made. Open the HTML file and print it to PDF.")
            return
        trial = os.path.join(BUILD, "trial.pdf")
        print_pdf(chrome, html_path, trial)
        pages, count = pdf_outline_pages(trial)
        ids = ["contents"] + [h["id"] for h in book.headings]
        if len(pages) != len(ids) or None in pages:
            print(f"!! The PDF's outline has {len(pages)} items for {len(ids)} headings: no page numbers.")
            break
        # Every part and chapter (and the contents) on a right-hand page, the back cover on a left one:
        # an empty page before those that are not, and every page number after it one on
        starts = {"contents"} | {h["id"] for h in book.headings if h["kind"] in ("part", "chapter", "front")}
        shift, new_blanks, new_pages = 0, set(), {}
        for hid, p in zip(ids, pages):
            if hid in starts:
                had = hid in blanks
                here = p + shift
                wanted = here if here % 2 == 1 else (here - 1 if had else here + 1)
                shift += wanted - here
                if (had and wanted == here) or (not had and wanted != here):
                    new_blanks.add(hid)
            new_pages[hid] = p + shift
        last = count + shift
        if (last % 2 == 1) != ("back" in blanks):
            new_blanks.add("back")
        stable = new_blanks == blanks and new_pages == book.pages
        print(f"printing {attempt + 1}: {count} pages{', the page numbers stand still' if stable else ''}")
        if stable:
            break
        blanks, book.pages = new_blanks, new_pages
    shutil.move(os.path.join(BUILD, "trial.pdf"), PDF) if chrome else None
    for link in sorted(book.broken):
        print("!! a link that goes nowhere:", link)
    print("wrote", html_path)
    print("wrote", PDF)


def find_chrome():
    for c in ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
              "/Applications/Chromium.app/Contents/MacOS/Chromium",
              "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
              r"C:\Program Files\Google\Chrome\Application\chrome.exe",
              r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"]:
        if os.path.exists(c):
            return c
    for name in ["google-chrome", "chromium", "chromium-browser", "chrome", "msedge"]:
        if shutil.which(name):
            return shutil.which(name)
    return None


if __name__ == "__main__":
    build()
