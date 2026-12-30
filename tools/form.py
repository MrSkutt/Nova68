#!/usr/bin/env python3
"""Nova 68 forms (.form): a window's controls, as the form designer lays them out.

The format (big-endian), as sdk/nova68.i and docs/manual/36-apps.md describe it:
  header   "NFRM", version.w (1), width.w, height.w, count.w, title.l (from the form's start, or 0)
  controls count × 20 bytes: kind.b, flags.b, id.w, x.w, y.w, w.w, h.w, text.l, name.l
  texts    UTF-8, each ending with 0 (segments', options', a list's, a popup's items: one after another,
           an empty one after the last)

  python3 tools/form.py x.form          shows a form
  python3 tools/form.py --apps          writes the forms of NovaOS's apps and the examples
                                        (as they were laid out by hand), each with its ids
  python3 tools/form.py --gallery       writes only the gallery example's form, and its ids
  python3 tools/form.py --pages         writes only the pages example's forms
  python3 tools/form.py --notes         writes only the notes example's forms, and their ids
  python3 tools/form.py --wave          writes only the wave example's form (PROC Draw draws above it)
  python3 tools/form.py --sketch        writes only the sketch example's form (drawn on with PROC Press)
  python3 tools/form.py --curves        writes only Curves' form (HD/system/apps), and its ids
  python3 tools/form.py --snapshot      writes only Snapshot's form (HD/system/apps), and its ids

Beside a form x.form, the form designer writes x_form.i: its controls' ids for assembler, a line for
each control with a name and an id ("ID_PRESS        equ     1"); ids_text makes the same.
"""
import os
import struct
import sys

KINDS = {'label': 1, 'button': 2, 'checkbox': 3, 'segments': 4, 'slider': 5, 'field': 6,
         'stepper': 7, 'box': 8, 'radio': 9, 'list': 10, 'popup': 11, 'progress': 12}
ITEMS = {KINDS['segments'], KINDS['radio'], KINDS['list'], KINDS['popup']}   # their text: items
FLAGS = {'bold': 1, 'default': 1, 'dim': 2, 'right': 4, 'centre': 8, 'fixed': 16}
HEAD, CONTROL = 16, 20


def build(title, w, h, controls):
    """controls: dicts of kind, x, y, w, h and, as wanted, id, text (a list for segments), flags, name"""
    texts = bytearray()
    places = {}

    def text(t):
        if not t:
            return 0
        raw = b''.join(s.encode() + b'\0' for s in t) + b'\0' if isinstance(t, list) else t.encode() + b'\0'
        if raw not in places:
            places[raw] = HEAD + CONTROL * len(controls) + len(texts)
            texts.extend(raw)
        return places[raw]

    out = bytearray(b'NFRM' + struct.pack('>HHHHI', 1, w, h, len(controls), 0))
    body = bytearray()
    for c in controls:
        flags = sum(FLAGS[f] for f in c.get('flags', []))
        body += struct.pack('>BBHhhHHII', KINDS[c['kind']], flags, c.get('id', 0), c['x'], c['y'],
                            c['w'], c['h'], text(c.get('text')), text(c.get('name')))
    struct.pack_into('>I', out, 12, text(title))
    return bytes(out + body + texts)


def ids_text(form_name, controls):
    """x_form.i, as the form designer writes it when it saves x.form"""
    out = f"; {form_name}: its controls' ids (the form designer writes this when it saves the form)\n\n"
    for c in controls:
        if not c.get('id') or not c.get('name'):
            continue
        name = 'ID_' + ''.join(ch if ch.isascii() and ch.isalnum() else '_' for ch in c['name'].upper())
        out += f"{name:<16}equ     {c['id']}\n" if len(name) < 16 else f"{name} equ     {c['id']}\n"
    return out


def read(data):
    assert data[:4] == b'NFRM', 'not a form'
    version, w, h, count, title = struct.unpack_from('>HHHHI', data, 4)

    def text(at, many=False):
        if not at:
            return None
        if many:
            parts = []
            while data[at]:
                end = data.index(0, at)
                parts.append(data[at:end].decode())
                at = end + 1
            return parts
        return data[at:data.index(0, at)].decode()

    kinds = {v: k for k, v in KINDS.items()}
    controls = []
    for i in range(count):
        kind, flags, cid, x, y, cw, ch, t, n = struct.unpack_from('>BBHhhHHII', data, HEAD + CONTROL * i)
        controls.append(dict(kind=kinds.get(kind, kind), flags=flags, id=cid, x=x, y=y, w=cw, h=ch,
                             text=text(t, kind in ITEMS), name=text(n)))
    return dict(version=version, w=w, h=h, title=text(title), controls=controls)


def show(path):
    f = read(open(path, 'rb').read())
    print(f"{path}: {f['title']!r}, {f['w']} × {f['h']}, {len(f['controls'])} controls")
    for c in f['controls']:
        print(f"  {c['id']:3} {c['kind']:<9} {c['x']:4},{c['y']:<4} {c['w']:4} × {c['h']:<4} "
              f"flags {c['flags']:2}  {c['name'] or '':<10} {c['text']!r}")


def apps(root):
    """The forms of the apps there are, as they were laid out by hand."""
    def write(path, form):
        open(os.path.join(root, path), 'wb').write(form)
        ids = path[:-len('.form')] + '_form.i'
        open(os.path.join(root, ids), 'w').write(ids_text(os.path.basename(path), read(form)['controls']))
        print('wrote', path, 'and', ids)

    # the calculator: its display (the number, and what waits above it), then its buttons a row at a time
    rows = [[('MC', 'MemClear'), ('MR', 'MemRead'), ('M+', 'MemPlus'), ('M-', 'MemMinus')],
            [('%', 'Percent'), ('sqrt', 'Root'), ('x^2', 'Square'), ('1/x', 'Inverse')],
            [('C', 'Clear'), ('CE', 'ClearEntry'), ('<-', 'Back'), ('/', 'Divide')],
            [('7', 'Key7'), ('8', 'Key8'), ('9', 'Key9'), ('x', 'Times')],
            [('4', 'Key4'), ('5', 'Key5'), ('6', 'Key6'), ('-', 'Minus')],
            [('1', 'Key1'), ('2', 'Key2'), ('3', 'Key3'), ('+', 'Plus')],
            [('+/-', 'Sign'), ('0', 'Key0'), ('.', 'Point'), ('=', 'Equals')]]
    calc = []
    for r, row in enumerate(rows):
        for c, (label, name) in enumerate(row):
            calc.append(dict(kind='button', id=len(calc) + 1, name=name, text=label,
                             flags=['default'] if name == 'Equals' else [],
                             x=12 + c * 48, y=58 if r == 0 else 84 + (r - 1) * 30, w=42, h=20 if r == 0 else 26))
    calc += [dict(kind='field', x=12, y=10, w=186, h=40),
             dict(kind='label', id=len(calc) + 1, name='Pending', text='', flags=['dim'], x=17, y=13, w=176, h=10),
             dict(kind='label', id=len(calc) + 2, name='Shown', text='0', flags=['bold', 'right'], x=12, y=29, w=180, h=18)]
    write('HD/system/apps/calculator.form', build('Calculator', 210, 270, calc))

    write('HD/examples/apps/controls/controls.form', build('Controls', 240, 130, [
        dict(kind='label', id=5, name='Count', text='Pressed 0 times', flags=['bold'], x=16, y=12, w=208, h=10),
        dict(kind='button', id=1, name='Press', text='Press me', flags=['default'], x=16, y=32, w=90, h=22),
        dict(kind='checkbox', id=2, name='Loud', text='Loud', x=124, y=37, w=60, h=12),
        dict(kind='segments', id=3, name='Choice', text=['One', 'Two', 'Three'], x=16, y=66, w=180, h=22),
        dict(kind='slider', id=4, name='Volume', x=16, y=102, w=208, h=14),
    ]))

    write('HD/examples/apps/counter/counter.form', build('Counter', 240, 146, [
        dict(kind='label', id=1, name='Count', text='Count: 0', flags=['bold'], x=16, y=12, w=208, h=12),
        dict(kind='button', id=2, name='Minus', text='-', x=16, y=34, w=40, h=22),
        dict(kind='button', id=3, name='Plus', text='+', flags=['default'], x=64, y=34, w=40, h=22),
        dict(kind='button', id=4, name='Reset', text='Reset', x=112, y=34, w=70, h=22),
        dict(kind='checkbox', id=5, name='Ten', text='Steps of 10', x=16, y=68, w=110, h=12),
        dict(kind='label', id=6, name='SpeedText', text='Speed: 50%', flags=['dim'], x=16, y=92, w=208, h=12),
        dict(kind='slider', id=7, name='Speed', x=16, y=110, w=208, h=14),
    ]))

    write('HD/examples/apps/greeter/greeter.form', build('Greeter', 260, 120, [
        dict(kind='label', text='Your name:', x=16, y=14, w=80, h=12),
        dict(kind='field', id=1, name='Name', x=16, y=30, w=160, h=22),
        dict(kind='button', id=2, name='Hello', text='Hello', flags=['default'], x=184, y=30, w=60, h=22),
        dict(kind='label', id=3, name='Answer', text='Type your name, then Return', flags=['bold'], x=16, y=66, w=228, h=12),
        dict(kind='label', id=4, name='Letters', text='', flags=['dim'], x=16, y=88, w=228, h=12),
    ]))

    # the curve maker: what makes the curve, at the right of it
    write('HD/system/apps/curves.form', curves())

    # every kind of control there is, for HD/examples/apps/gallery (gallery.bas and gallery_asm.s)
    write('HD/examples/apps/gallery/gallery.form', gallery())

    write('HD/system/apps/player.form', build('Player', 448, 277, [
        dict(kind='button', id=1, name='Back', text='<<', x=8, y=66, w=36, h=22),
        dict(kind='button', id=2, name='Play', text='Play', flags=['default'], x=48, y=66, w=64, h=22),
        dict(kind='button', id=3, name='Forward', text='>>', x=116, y=66, w=36, h=22),
        dict(kind='button', id=5, name='Add', text='Add...', x=160, y=66, w=60, h=22),
        dict(kind='segments', id=4, name='View', text=['List', 'Info', 'Scope', 'Spectrum'], x=228, y=66, w=212, h=22),
    ]))

def gallery():
    """The gallery's form: one of each kind of control"""
    return build('Gallery', 400, 262, [
        dict(kind='label', text='One of each kind of control', flags=['bold'], x=16, y=8, w=368, h=12),
        dict(kind='label', text='Name:', x=16, y=35, w=44, h=12),
        dict(kind='field', id=1, name='Name', x=64, y=30, w=128, h=22),
        dict(kind='button', id=2, name='Hello', text='Say Hello', flags=['default'], x=16, y=62, w=88, h=22),
        dict(kind='checkbox', id=3, name='Loud', text='Loud', x=116, y=67, w=70, h=12),
        dict(kind='segments', id=4, name='Size', text=['Small', 'Medium', 'Large'], x=16, y=96, w=176, h=22),
        dict(kind='radio', id=5, name='Colour', text=['Red', 'Green', 'Blue'], x=16, y=126, w=100, h=54),
        dict(kind='stepper', id=6, name='Count', text='Count: 0', x=16, y=188, w=176, h=22),
        dict(kind='label', text='Fruit:', x=208, y=35, w=50, h=12),
        dict(kind='popup', id=7, name='Fruit', text=['Apple', 'Banana', 'Cherry', 'Date', 'Elderberry'],
             x=264, y=30, w=120, h=22),
        dict(kind='list', id=8, name='Planets', text=['(filled by the program)'], x=208, y=62, w=176, h=98),
        dict(kind='slider', id=9, name='Volume', x=208, y=172, w=176, h=14),
        dict(kind='progress', id=10, name='Level', x=208, y=194, w=176, h=12),
        dict(kind='box', x=8, y=222, w=384, h=32),
        dict(kind='label', id=11, name='Status', text='Press, choose or type something', x=16, y=232, w=368, h=12),
    ])


def wave():
    """The wave example's form: its controls under the picture PROC Draw draws (0, 0 to 320, 170)"""
    return build('Wave', 320, 262, [
        dict(kind='segments', id=1, name='Shape', text=['Sine', 'Square', 'Saw'], x=16, y=180, w=168, h=22),
        dict(kind='checkbox', id=2, name='Grid', text='Grid', x=200, y=185, w=50, h=12),
        dict(kind='checkbox', id=3, name='Moving', text='Moving', x=252, y=185, w=60, h=12),
        dict(kind='label', id=4, name='FreqText', text='Waves: 3', flags=['dim'], x=16, y=214, w=288, h=12),
        dict(kind='slider', id=5, name='Freq', x=16, y=232, w=288, h=14),
    ])


def curves():
    """Curves' form: at the right of the curves it draws (10, 10 to 340, 214): which of the three the rest is of, then
    what makes it, a row each; under them Test, Copy and Copy Both"""
    stepper = dict(kind='stepper', h=18)
    rows = [('Curve', dict(kind='segments', id=10, name='Which', text=['X', 'Y', 'Z'], h=18)),
            ('Shape', dict(kind='popup', id=1, name='Shape', h=18,
                           text=['Sine', 'Triangle', 'Saw', 'Square', 'Bounce', 'Drop', 'Ease In', 'Ease Out',
                                 'Ease In and Out', 'Drawn'])),
            ('Entries', dict(stepper, id=2, name='Entries', text='256')),
            ('Waves', dict(stepper, id=3, name='Waves', text='1')),
            ('Height', dict(stepper, id=4, name='Height', text='127')),
            ('Range', dict(kind='segments', id=5, name='Range', text=['Round 0', 'From 0'], h=18)),
            ('Begins', dict(kind='slider', id=6, name='Phase', h=14)),
            ('2nd wave', dict(stepper, id=13, name='Waves2', text='3', w=77)),
            ('Each frame', dict(stepper, id=15, name='Step', text='1 entry')),
            ('Entry', dict(kind='segments', id=7, name='Size', text=['Byte', 'Word', 'Long'], h=18)),
            ('For', dict(kind='segments', id=8, name='As', text=['Assembler', 'Basic'], h=18)),
            ('Example', dict(kind='segments', id=16, name='Example', text=['None', 'A Ball'], h=18))]
    controls = []
    for r, (label, control) in enumerate(rows):
        y = 4 + r * 20
        controls.append(dict(kind='label', text=label, x=352, y=y + 4, w=76, h=10))
        controls.append(dict(dict(w=158), **control, x=432, y=y + (18 - control['h']) // 2))
        if control['id'] == 13:                         # the second wave's height, beside how many of it
            controls.append(dict(stepper, id=14, name='Height2', text='none', x=513, y=y, w=77))
    controls.append(dict(kind='button', id=11, name='Test', text='Test', x=352, y=246, w=72, h=20))
    controls.append(dict(kind='button', id=9, name='Copy', text='Copy', flags=['default'], x=430, y=246, w=72, h=20))
    controls.append(dict(kind='button', id=12, name='Both', text='Copy Both', x=508, y=246, w=82, h=20))
    return build('Curves', 600, 270, controls)


def snapshot():
    """Snapshot's form: at the right of the picture it draws (12, 12 to 316, 192) what to take, and how; under it
    what to do with it"""
    controls = [dict(kind='label', text='Take', flags=['bold'], x=328, y=12, w=140, h=12)]
    for n, (name, text) in enumerate([('Whole', 'Whole Screen'), ('Window', 'A Window'), ('Part', 'A Part')]):
        controls.append(dict(kind='button', id=n + 1, name=name, text=text, x=328, y=28 + n * 26, w=140, h=20,
                             flags=['default'] if n == 0 else []))
    controls += [
        dict(kind='label', text='Wait first', flags=['bold'], x=328, y=114, w=140, h=12),
        dict(kind='segments', id=4, name='Delay', text=['No', '3 s', '5 s', '10 s'], x=328, y=130, w=140, h=18),
        dict(kind='checkbox', id=5, name='Pointer', text='With the pointer', x=328, y=160, w=140, h=14),
        dict(kind='button', id=6, name='Save', text='Save', x=12, y=226, w=64, h=20),
        dict(kind='button', id=7, name='SaveAs', text='Save As...', x=82, y=226, w=80, h=20),
        dict(kind='button', id=8, name='Copy', text='Copy', x=168, y=226, w=64, h=20),
        dict(kind='button', id=9, name='Paint', text='Open in Paint', x=238, y=226, w=100, h=20)]
    return build('Snapshot', 480, 256, controls)


def sketch():
    """The sketch example's form: a line of help under the paper PROC Draw draws (0, 0 to 320, 214)"""
    return build('Sketch', 320, 240, [
        dict(kind='label', id=1, name='Hint', text='Draw with the button held; the right one: colours',
             flags=['dim'], x=12, y=220, w=296, h=12),
    ])


def pages():
    """The pages example's forms: a menu, and a tool in each of the others (FORM shows them in turn)"""
    return {
        'pages.form': build('Tools', 240, 132, [
            dict(kind='label', text='Pick a tool', flags=['bold'], x=16, y=12, w=208, h=12),
            dict(kind='button', id=1, name='Converter', text='Converter', flags=['default'], x=16, y=36, w=100, h=24),
            dict(kind='button', id=2, name='Dice', text='Dice', x=124, y=36, w=100, h=24),
            dict(kind='box', x=8, y=76, w=224, h=44),
            dict(kind='label', id=3, name='Status', text='No tool used yet', flags=['dim'], x=16, y=84, w=208, h=12),
            dict(kind='label', id=4, name='Rolls', text='', flags=['dim'], x=16, y=100, w=208, h=12),
        ]),
        'converter.form': build('Converter', 280, 120, [
            dict(kind='label', text='Celsius:', x=16, y=19, w=60, h=12),
            dict(kind='field', id=1, name='Celsius', x=80, y=14, w=100, h=22),
            dict(kind='label', id=2, name='Result', text='Type a temperature', flags=['bold'], x=16, y=50, w=248, h=12),
            dict(kind='button', id=3, name='Back', text='Back', x=196, y=84, w=72, h=22),
        ]),
        'dice.form': build('Dice', 220, 200, [
            dict(kind='button', id=1, name='Roll', text='Roll', flags=['default'], x=16, y=14, w=88, h=24),
            dict(kind='label', id=2, name='Rolled', text='Roll the dice', flags=['bold'], x=116, y=20, w=96, h=12),
            dict(kind='list', id=3, name='History', text=[], x=16, y=48, w=188, h=98),
            dict(kind='button', id=4, name='Back', text='Back', x=132, y=162, w=72, h=22),
        ]),
    }


def notes():
    """The notes example's forms: its window, a dialog (FORM DIALOG) and a window beside it (FORM OPEN)"""
    return {
        'notes.form': build('Notes', 260, 186, [
            dict(kind='list', id=1, name='Notes', text=[], x=16, y=14, w=228, h=114),
            dict(kind='button', id=2, name='Add', text='New Note...', flags=['default'], x=16, y=140, w=100, h=24),
            dict(kind='button', id=3, name='About', text='About', x=124, y=140, w=64, h=24),
            dict(kind='button', id=5, name='Print', text='Print', x=196, y=140, w=48, h=24),
            dict(kind='label', id=4, name='Count', text='No notes yet', flags=['dim'], x=16, y=170, w=228, h=12),
        ]),
        'note.form': build('New Note', 280, 104, [
            dict(kind='label', text='Note:', x=16, y=19, w=40, h=12),
            dict(kind='field', id=1, name='Text', x=60, y=14, w=204, h=22),
            dict(kind='button', id=2, name='Cancel', text='Cancel', x=112, y=66, w=72, h=24),
            dict(kind='button', id=3, name='Ok', text='Add', flags=['default'], x=192, y=66, w=72, h=24),
        ]),
        'about.form': build('About Notes', 250, 100, [
            dict(kind='label', text='Notes', flags=['bold'], x=16, y=14, w=218, h=12),
            dict(kind='label', text='Three forms: two in windows of their own', flags=['dim'], x=16, y=34, w=218, h=12),
            dict(kind='button', id=1, name='Close', text='Close', x=162, y=62, w=72, h=24),
        ]),
    }


if __name__ == '__main__':
    if sys.argv[1:] in (['--pages'], ['--notes']):
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
        example = sys.argv[1][2:]
        for name, form in (pages() if example == 'pages' else notes()).items():
            path = f'HD/examples/apps/{example}/' + name
            open(os.path.join(root, path), 'wb').write(form)
            if example == 'notes':                        # (its ids, for notes_asm.s)
                open(os.path.join(root, path[:-5] + '_form.i'), 'w').write(ids_text(name, read(form)['controls']))
            print('wrote', path)
    elif sys.argv[1:] == ['--wave']:
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'HD/examples/apps/wave/wave.form')
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, 'wb').write(wave())
        print('wrote', path)
    elif sys.argv[1:] == ['--sketch']:
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'HD/examples/apps/sketch/sketch.form')
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, 'wb').write(sketch())
        print('wrote', path)
    elif sys.argv[1:] == ['--curves']:
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
        path = 'HD/system/apps/curves.form'
        form = curves()
        open(os.path.join(root, path), 'wb').write(form)
        open(os.path.join(root, path[:-5] + '_form.i'), 'w').write(ids_text('curves.form', read(form)['controls']))
        print('wrote', path)
    elif sys.argv[1:] == ['--snapshot']:
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
        path = 'HD/system/apps/snapshot.form'
        form = snapshot()
        open(os.path.join(root, path), 'wb').write(form)
        open(os.path.join(root, path[:-5] + '_form.i'), 'w').write(ids_text('snapshot.form', read(form)['controls']))
        print('wrote', path)
    elif sys.argv[1:] == ['--gallery']:
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
        path = 'HD/examples/apps/gallery/gallery.form'
        form = gallery()
        open(os.path.join(root, path), 'wb').write(form)
        open(os.path.join(root, path[:-5] + '_form.i'), 'w').write(ids_text('gallery.form', read(form)['controls']))
        print('wrote', path)
    elif sys.argv[1:] == ['--apps']:
        apps(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
    elif len(sys.argv) == 2:
        show(sys.argv[1])
    else:
        print(__doc__)
