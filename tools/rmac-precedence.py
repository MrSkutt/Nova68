#!/usr/bin/env python3
# Finds expressions that rmac evaluates differently from normal operator precedence.
# rmac evaluates expressions with symbols from left to right: A+B*4 becomes (A+B)*4.
# The script looks for an operator with lower precedence before one with higher, at the same
# parenthesis level, and says where parentheses are needed.
#
#   python3 tools/rmac-precedence.py rom/*.s sdk/*.i HD/examples/asm/*/*.s
import re, sys

PREC = {'|': 1, '^': 1, '&': 2, '+': 3, '-': 3, '*': 4, '/': 4, '<<': 5, '>>': 5}
REGLIST = re.compile(r'^(?:[ad][0-7](?:-[ad][0-7])?)(?:/[ad][0-7](?:-[ad][0-7])?)*$', re.I)

def code(line):
    out, quote = '', None
    for ch in line:
        if quote:
            if ch == quote: quote = None
            continue
        if ch in '"\'': quote = ch; continue
        if ch == ';': break
        out += ch
    return out

def risky(expr):
    if REGLIST.match(expr.strip()): return False        # a movem list, e.g. d0-d7/a0-a6
    tokens = re.findall(r'<<|>>|[|^&+\-*/()]|[^\s|^&+\-*/(),<>#]+', expr)
    levels, after_operand = [[]], False
    for t in tokens:
        if t == '(':
            levels.append([]); after_operand = False
        elif t == ')':
            if len(levels) > 1: levels.pop()
            after_operand = True
        elif t in PREC:
            if not after_operand: continue               # unary minus
            if any(PREC[o] < PREC[t] for o in levels[-1]): return True
            levels[-1].append(t); after_operand = False
        else:
            after_operand = True
    return False

found = 0
for path in sys.argv[1:]:
    for n, raw in enumerate(open(path, encoding='utf-8'), 1):
        fields = re.split(r'\s+', code(raw).strip(), maxsplit=2)
        if len(fields) < 2: continue
        if any(risky(e) for e in fields[-1].split(',')):
            print(f'{path}:{n}: {raw.strip()}')
            found += 1
print(f'{found} expressions need parentheses' if found else 'No expressions that rmac evaluates differently.')
sys.exit(1 if found else 0)
