#!/usr/bin/env python3
"""Makes the list NovaOS's Keyboard Shortcuts shows, HD/system/shortcuts.txt:

    python3 tools/shortcuts.py

What is in the menus is read from the apps' sources (HD/system/apps/*.s: the text of a menu's item has its keys after
a tab), so that the list says what the menus say; what is on no menu (the tools' letters, the arrows, the machine's
window) is in tools/shortcuts_extra.txt, written by hand in the same way.

A program begins with its name in brackets and, after "=", its file in the system (so the list can begin at the one in
front). A line without a tab is a heading; one with a tab is the keys, and what they do:

    [Paint]=system/apps/paint.app
    Picture
    Cmd+S	Save
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SYSTEM = os.path.join(ROOT, 'HD', 'system')
APPS = os.path.join(SYSTEM, 'apps')


def source(path):
    """A source's lines, with those of what it includes from the system's own folders."""
    lines = []
    for line in open(path, encoding='utf-8'):
        m = re.match(r'\s+include\s+"([^"]+)"', line)
        inner = os.path.join(os.path.dirname(path), m.group(1)) if m else None
        if inner and os.path.exists(inner):
            lines += source(inner)
        else:
            lines.append(line.rstrip('\n'))
    return lines


def parse(lines):
    """→ each label's place, and all the data in order: ('w' | 'l' | 'b', operands, line)"""
    labels, data = {}, []
    for line in lines:
        m = re.match(r'(\w+):?(?=\s|$)', line)
        if m and not line.startswith((';', '*')):
            labels[m.group(1)] = len(data)
            line = line[m.end():].lstrip(':')
        m = re.match(r'\s+dc\.([wlb])\s+(.*)', line)
        if m:
            text = m.group(2)
            parts = re.findall(r'"(?:[^"])*"|[^,;"]+|;.*', text)
            got = []
            for p in parts:
                if p.startswith(';'):
                    break
                p = p.strip()
                if p:
                    got.append(p)
            data.append((m.group(1), got))
        elif re.match(r'\s+\w', line):
            data.append(('x', []))
    return labels, data


def text(labels, data, name):
    kind, parts = data[labels[name]]
    out = ''
    for p in parts:
        if p.startswith('"'):
            out += p[1:-1]
        elif p == '9':
            out += '\t'
        elif p == '0':
            break
    return out


def menus(labels, data, name):
    """The menus from the label on: (its name, [(what, keys)]) each, a submenu's name after its menu's"""
    out, at, stream = [], labels[name], []
    while at < len(data) and data[at][0] in 'wl':
        stream += [(data[at][0], p) for p in data[at][1]]
        at += 1
    if not stream:                                      # (one made while the app runs: the tracker's instruments)
        return []
    title = text(labels, data, stream[0][1])
    items, more = [], []
    i = 1
    while i < len(stream):
        kind, what = stream[i]
        if what in ('-1', 'MENU_MORE'):
            out.append((title, items))
            out += more
            if what == '-1':
                break
            title = text(labels, data, stream[i + 1][1])
            items, more = [], []
            i += 2
            continue
        ref = stream[i + 1][1]
        if what == 'MENU_SUB':
            more += menus(labels, data, ref)
        elif ref != '0':
            t = text(labels, data, ref)
            if '\t' in t:
                items.append(tuple(t.split('\t')))
        i += 2
    return out


def app(path):
    labels, data = parse(source(path))
    head = next(i for i, d in enumerate(data) if d[1][:1] == ['"NAPP"'])
    longs = []
    for kind, parts in data[head:head + 14]:
        longs += [(kind, p) for p in parts]
    # NAPP, event, W, H (words), title, memory, kinds, icon, menu
    menu = longs[8][1]
    return [] if menu == '0' else menus(labels, data, menu)


def extras():
    """tools/shortcuts_extra.txt → the programs in its order: (name, file, [lines])"""
    out = []
    for line in open(os.path.join(ROOT, 'tools', 'shortcuts_extra.txt'), encoding='utf-8'):
        line = line.rstrip('\n')
        if not line or line.startswith('#'):
            continue
        m = re.match(r'\[(.+)\](?:=(.*))?$', line)
        if m:
            out.append((m.group(1), m.group(2) or '', []))
        else:
            out[-1][2].append(line)
    return out


def listing():
    lines = []
    for name, file, more in extras():
        lines.append(f'[{name}]={file}')
        for line in more:
            if line != '@menus':
                lines.append(line)
                continue
            for title, items in app(os.path.join(ROOT, 'HD', file[:-4] + '.s')):
                if items:
                    lines.append(title)
                    lines += [f'{keys}\t{what}' for what, keys in items]
    return '\n'.join(lines) + '\n'


if __name__ == '__main__':
    if sys.argv[1:] == ['--menus']:                     # (what the menus have, to look at)
        for f in sorted(os.listdir(APPS)):
            if f.endswith('.s'):
                try:
                    got = app(os.path.join(APPS, f))
                except StopIteration:
                    continue
                if any(items for _, items in got):
                    print(f'== {f}')
                    for title, items in got:
                        if items:
                            print('  ', title, '|', '; '.join(f'{k} {w}' for w, k in items))
    else:
        path = os.path.join(SYSTEM, 'shortcuts.txt')
        open(path, 'w', encoding='utf-8', newline='\n').write(listing())
        print('wrote', os.path.relpath(path, ROOT))
