# Writes src/Nova68.Editor/Assets/asm_help.json: for each 68k instruction its syntax, what it
# does, and its cycles on the 68040 as Nova 68 counts them (read from Musashi's tables).
#
#   python3 tools/help/make_asm_help.py
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from cycles import integer_cycles, fpu_cycles

# mnemonic: (syntax, what it does, Musashi's name(s) for the cycles)
INSTR = {
    'abcd': ('abcd Dy,Dx / abcd -(Ay),-(Ax)', 'Adds two BCD bytes with the X flag.', 'abcd'),
    'add': ('add.s <ea>,Dn / add.s Dn,<ea>', 'Adds.', 'add'),
    'adda': ('adda.s <ea>,An', 'Adds to an address register; the flags stay.', 'adda'),
    'addi': ('addi.s #data,<ea>', 'Adds a constant.', 'addi'),
    'addq': ('addq.s #1–8,<ea>', 'Adds 1 to 8, quickly. To an address register the flags stay.', 'addq'),
    'addx': ('addx.s Dy,Dx / addx.s -(Ay),-(Ax)', 'Adds with the X flag, for numbers longer than 32 bits.', 'addx'),
    'and': ('and.s <ea>,Dn / and.s Dn,<ea>', 'Bitwise AND.', 'and'),
    'andi': ('andi.s #data,<ea> / andi #data,ccr / andi #data,sr', 'Bitwise AND with a constant; to SR it is privileged.', 'andi'),
    'asl': ('asl.s #1–8,Dn / asl.s Dx,Dy / asl <ea>', 'Arithmetic shift left: multiplies by 2 per step; V is set if the sign changes.', 'asl'),
    'asr': ('asr.s #1–8,Dn / asr.s Dx,Dy / asr <ea>', 'Arithmetic shift right: divides by 2 per step, keeping the sign.', 'asr'),
    'bchg': ('bchg Dn,<ea> / bchg #bit,<ea>', 'Tests a bit (Z = it was 0) and flips it.', 'bchg'),
    'bclr': ('bclr Dn,<ea> / bclr #bit,<ea>', 'Tests a bit (Z = it was 0) and clears it.', 'bclr'),
    'bset': ('bset Dn,<ea> / bset #bit,<ea>', 'Tests a bit (Z = it was 0) and sets it.', 'bset'),
    'btst': ('btst Dn,<ea> / btst #bit,<ea>', 'Tests a bit: Z is set if it is 0. In a data register bits 0–31, in memory 0–7.', 'btst'),
    'bkpt': ('bkpt #0–7', 'A breakpoint for a debugger: an illegal instruction on Nova 68.', 'bkpt'),
    'bra': ('bra.s label / bra label', 'Branches always. .s reaches ±128 bytes, without a size ±32 KB.', 'bra'),
    'bsr': ('bsr.s label / bsr label', 'Calls a subroutine: pushes the return address and branches.', 'bsr'),
    'cas': ('cas.s Dc,Du,<ea>', 'Compares <ea> with Dc; if equal writes Du, else loads <ea> into Dc. Atomic.', 'cas'),
    'chk': ('chk.s <ea>,Dn', 'Raises the CHK exception if Dn is below 0 or above <ea>.', 'chk'),
    'clr': ('clr.s <ea>', 'Sets to 0.', 'clr'),
    'cmp': ('cmp.s <ea>,Dn', 'Compares: Dn − <ea> sets the flags only.', 'cmp'),
    'cmpa': ('cmpa.s <ea>,An', 'Compares with an address register (a word is sign-extended).', 'cmpa'),
    'cmpi': ('cmpi.s #data,<ea>', 'Compares with a constant.', 'cmpi'),
    'cmpm': ('cmpm.s (Ay)+,(Ax)+', 'Compares memory with memory, both moving on.', 'cmpm'),
    'divs': ('divs.w <ea>,Dn / divs.l <ea>,Dq / divs.l <ea>,Dr:Dq', 'Signed division. .w: Dn = remainder << 16 | quotient. Division by 0 raises an exception.', ['divs', 'divl']),
    'divu': ('divu.w <ea>,Dn / divu.l <ea>,Dq / divu.l <ea>,Dr:Dq', 'Unsigned division. .w: Dn = remainder << 16 | quotient.', ['divu', 'divl']),
    'divsl': ('divsl.l <ea>,Dr:Dq', 'Signed 32-bit division with the remainder in Dr.', 'divl'),
    'divul': ('divul.l <ea>,Dr:Dq', 'Unsigned 32-bit division with the remainder in Dr.', 'divl'),
    'eor': ('eor.s Dn,<ea>', 'Bitwise exclusive OR.', 'eor'),
    'eori': ('eori.s #data,<ea> / eori #data,ccr / eori #data,sr', 'Exclusive OR with a constant.', 'eori'),
    'exg': ('exg Rx,Ry', 'Swaps two registers.', 'exg'),
    'ext': ('ext.w Dn / ext.l Dn', 'Sign-extends: byte → word, or word → long.', 'ext'),
    'extb': ('extb.l Dn', 'Sign-extends a byte to a long.', 'extb'),
    'illegal': ('illegal', 'Raises the illegal instruction exception.', 'illegal'),
    'jmp': ('jmp <ea>', 'Jumps.', 'jmp'),
    'jsr': ('jsr <ea>', 'Calls a subroutine anywhere.', 'jsr'),
    'lea': ('lea <ea>,An', 'Loads an address (not what is there): lea 8(a0),a1, lea label,a0.', 'lea'),
    'link': ('link An,#displacement', 'Makes a stack frame: pushes An, An = SP, SP += displacement (negative for local space).', 'link'),
    'lsl': ('lsl.s #1–8,Dn / lsl.s Dx,Dy / lsl <ea>', 'Logical shift left: multiplies an unsigned number by 2 per step.', 'lsl'),
    'lsr': ('lsr.s #1–8,Dn / lsr.s Dx,Dy / lsr <ea>', 'Logical shift right: divides an unsigned number by 2 per step.', 'lsr'),
    'move': ('move.s <ea>,<ea> / move <ea>,ccr / move sr,<ea> / move usp,An', 'Copies a value, setting N and Z. To SR it is privileged.', 'move'),
    'movea': ('movea.s <ea>,An', 'Copies to an address register (a word is sign-extended); the flags stay.', 'movea'),
    'movem': ('movem.s d0-d3/a0,-(sp) / movem.s (sp)+,d0-d3/a0', 'Saves or loads several registers at once.', 'movem'),
    'movep': ('movep.s Dx,d(Ay) / movep.s d(Ay),Dx', 'Moves to or from every other byte in memory (for old 8-bit chips).', 'movep'),
    'moveq': ('moveq #−128–127,Dn', 'Loads a small constant, sign-extended to a long, quickly.', 'moveq'),
    'movec': ('movec Rc,Rn / movec Rn,Rc', 'Moves to or from a control register (VBR, CACR …). Privileged.', 'movec'),
    'move16': ('move16 (Ax)+,(Ay)+', 'Copies 16 bytes, aligned, from memory to memory.', 'move16'),
    'muls': ('muls.w <ea>,Dn / muls.l <ea>,Dn / muls.l <ea>,Dh:Dl', 'Signed multiplication. .w gives a 32-bit result.', ['muls', 'mull']),
    'mulu': ('mulu.w <ea>,Dn / mulu.l <ea>,Dn / mulu.l <ea>,Dh:Dl', 'Unsigned multiplication. .w gives a 32-bit result.', ['mulu', 'mull']),
    'nbcd': ('nbcd <ea>', 'Negates a BCD byte with the X flag.', 'nbcd'),
    'neg': ('neg.s <ea>', 'Negates: 0 − value.', 'neg'),
    'negx': ('negx.s <ea>', 'Negates with the X flag, for numbers longer than 32 bits.', 'negx'),
    'nop': ('nop', 'Does nothing.', 'nop'),
    'not': ('not.s <ea>', 'Flips every bit.', 'not'),
    'or': ('or.s <ea>,Dn / or.s Dn,<ea>', 'Bitwise OR.', 'or'),
    'ori': ('ori.s #data,<ea> / ori #data,ccr / ori #data,sr', 'Bitwise OR with a constant; to SR it is privileged.', 'ori'),
    'pack': ('pack -(Ax),-(Ay),#adj / pack Dx,Dy,#adj', 'Packs two unpacked BCD digits into one byte.', 'pack'),
    'pea': ('pea <ea>', 'Pushes an address on the stack.', 'pea'),
    'reset': ('reset', 'Resets the outside hardware. Privileged; does nothing on Nova 68.', 'reset'),
    'rol': ('rol.s #1–8,Dn / rol.s Dx,Dy / rol <ea>', 'Rotates left: the bits that go out come in at the right.', 'rol'),
    'ror': ('ror.s #1–8,Dn / ror.s Dx,Dy / ror <ea>', 'Rotates right.', 'ror'),
    'roxl': ('roxl.s #1–8,Dn / roxl.s Dx,Dy / roxl <ea>', 'Rotates left through the X flag.', 'roxl'),
    'roxr': ('roxr.s #1–8,Dn / roxr.s Dx,Dy / roxr <ea>', 'Rotates right through the X flag.', 'roxr'),
    'rtd': ('rtd #displacement', 'Returns and removes the arguments from the stack.', 'rtd'),
    'rte': ('rte', 'Returns from an exception or an interrupt. Privileged.', 'rte'),
    'rtr': ('rtr', 'Returns, loading the flags (CCR) from the stack first.', 'rtr'),
    'rts': ('rts', 'Returns from a subroutine.', 'rts'),
    'sbcd': ('sbcd Dy,Dx / sbcd -(Ay),-(Ax)', 'Subtracts two BCD bytes with the X flag.', 'sbcd'),
    'stop': ('stop #sr', 'Loads SR and waits for an interrupt. Privileged.', 'stop'),
    'sub': ('sub.s <ea>,Dn / sub.s Dn,<ea>', 'Subtracts.', 'sub'),
    'suba': ('suba.s <ea>,An', 'Subtracts from an address register; the flags stay.', 'suba'),
    'subi': ('subi.s #data,<ea>', 'Subtracts a constant.', 'subi'),
    'subq': ('subq.s #1–8,<ea>', 'Subtracts 1 to 8, quickly.', 'subq'),
    'subx': ('subx.s Dy,Dx / subx.s -(Ay),-(Ax)', 'Subtracts with the X flag, for numbers longer than 32 bits.', 'subx'),
    'swap': ('swap Dn', 'Swaps the two halves (words) of a data register.', 'swap'),
    'tas': ('tas <ea>', 'Tests a byte and sets its top bit, atomically.', 'tas'),
    'trap': ('trap #0–15', 'Raises a trap: a call to the system. TRAP #1 is the Nova 68 ROM (the rom macro).', 'trap'),
    'trapv': ('trapv', 'Raises a trap if V is set.', 'trapv'),
    'tst': ('tst.s <ea>', 'Tests a value: sets N and Z, clears V and C.', 'tst'),
    'unlk': ('unlk An', 'Removes a stack frame made by link: SP = An, pops An.', 'unlk'),
    'unpk': ('unpk -(Ax),-(Ay),#adj / unpk Dx,Dy,#adj', 'Unpacks a BCD byte into two digits.', 'unpk'),
}

CONDS = {
    'hi': 'higher (unsigned >)', 'ls': 'lower or same (unsigned ≤)', 'cc': 'carry clear (unsigned ≥)', 'hs': 'higher or same (unsigned ≥)',
    'cs': 'carry set (unsigned <)', 'lo': 'lower (unsigned <)', 'ne': 'not equal', 'eq': 'equal', 'vc': 'no overflow', 'vs': 'overflow',
    'pl': 'plus (≥ 0)', 'mi': 'minus (< 0)', 'ge': 'greater or equal (signed)', 'lt': 'less than (signed)', 'gt': 'greater than (signed)',
    'le': 'less or equal (signed)',
}
for cc, what in CONDS.items():
    INSTR['b' + cc] = (f'b{cc}.s label / b{cc} label', f'Branches if {what}, after a cmp, tst or arithmetic.', 'bcc')
    INSTR['db' + cc] = (f'db{cc} Dn,label', f'Loops: unless {what}, counts Dn.w down and branches while it has not passed −1.', 'dbcc')
    INSTR['s' + cc] = (f's{cc} <ea>', f'Sets a byte to $FF if {what}, else to 0.', 'scc')
    INSTR['trap' + cc] = (f'trap{cc}', f'Raises a trap if {what}.', 'trapcc')
INSTR['dbf'] = ('dbf Dn,label', 'Loops: counts Dn.w down and branches while it has not passed −1. The usual loop: n − 1 in Dn.', 'dbf')
INSTR['dbra'] = ('dbra Dn,label', 'The same as dbf: counts Dn.w down and branches while it has not passed −1.', 'dbf')
INSTR['dbt'] = ('dbt Dn,label', 'Never loops (the condition is always true).', 'dbt')
INSTR['st'] = ('st <ea>', 'Sets a byte to $FF.', 'st')
INSTR['sf'] = ('sf <ea>', 'Sets a byte to 0.', 'sf')

FPU = {
    'fmove': ('fmove.p <ea>,FPn / fmove.p FPn,<ea> / fmove.l <ea>,fpcr', 'Copies a floating-point value, converting between sizes (.b .w .l .s .d .x .p).'),
    'fmovem': ('fmovem.x fp0-fp3,-(sp) / fmovem.x (sp)+,fp0-fp3', 'Saves or loads several FPU registers.'),
    'fadd': ('fadd.p <ea>,FPn', 'Floating-point add.'), 'fsub': ('fsub.p <ea>,FPn', 'Floating-point subtract.'),
    'fmul': ('fmul.p <ea>,FPn', 'Floating-point multiply.'), 'fdiv': ('fdiv.p <ea>,FPn', 'Floating-point divide.'),
    'fsgldiv': ('fsgldiv.p <ea>,FPn', 'Divides in single precision.'), 'fsglmul': ('fsglmul.p <ea>,FPn', 'Multiplies in single precision.'),
    'fmod': ('fmod.p <ea>,FPn', 'The remainder, with the quotient rounded towards zero (like C\'s fmod).'),
    'frem': ('frem.p <ea>,FPn', 'The IEEE remainder: the quotient rounded to the nearest.'),
    'fscale': ('fscale.p <ea>,FPn', 'Multiplies by 2 to the power of the whole part of <ea>.'),
    'fcmp': ('fcmp.p <ea>,FPn', 'Compares FPn with <ea>, for fbcc.'), 'ftst': ('ftst.p <ea>', 'Tests a value, for fbcc.'),
    'fabs': ('fabs.p <ea>,FPn', 'The absolute value.'), 'fneg': ('fneg.p <ea>,FPn', 'Negates.'),
    'fsqrt': ('fsqrt.p <ea>,FPn', 'The square root.'), 'fint': ('fint.p <ea>,FPn', 'The whole part, rounded as FPCR says (to the nearest).'),
    'fintrz': ('fintrz.p <ea>,FPn', 'The whole part, rounded towards zero.'),
    'fgetexp': ('fgetexp.p <ea>,FPn', 'The exponent, as a value.'), 'fgetman': ('fgetman.p <ea>,FPn', 'The mantissa, 1 ≤ |m| < 2.'),
    'fsin': ('fsin.p <ea>,FPn', 'The sine (radians).'), 'fcos': ('fcos.p <ea>,FPn', 'The cosine (radians).'),
    'ftan': ('ftan.p <ea>,FPn', 'The tangent.'), 'fasin': ('fasin.p <ea>,FPn', 'Arc sine.'), 'facos': ('facos.p <ea>,FPn', 'Arc cosine.'),
    'fatan': ('fatan.p <ea>,FPn', 'Arc tangent.'), 'fsinh': ('fsinh.p <ea>,FPn', 'Hyperbolic sine.'),
    'fcosh': ('fcosh.p <ea>,FPn', 'Hyperbolic cosine.'), 'ftanh': ('ftanh.p <ea>,FPn', 'Hyperbolic tangent.'),
    'fatanh': ('fatanh.p <ea>,FPn', 'Hyperbolic arc tangent.'), 'fetox': ('fetox.p <ea>,FPn', 'e to the power of x.'),
    'fetoxm1': ('fetoxm1.p <ea>,FPn', 'e to the power of x, minus 1 (exact for small x).'),
    'ftwotox': ('ftwotox.p <ea>,FPn', '2 to the power of x.'), 'ftentox': ('ftentox.p <ea>,FPn', '10 to the power of x.'),
    'flogn': ('flogn.p <ea>,FPn', 'The natural logarithm.'), 'flognp1': ('flognp1.p <ea>,FPn', 'ln(1 + x), exact for small x.'),
    'flog10': ('flog10.p <ea>,FPn', 'The logarithm with base 10.'), 'flog2': ('flog2.p <ea>,FPn', 'The logarithm with base 2.'),
    'fnop': ('fnop', 'Does nothing in the FPU.'),
}
FCONDS = {'eq': 'equal', 'ne': 'not equal', 'gt': 'greater', 'ge': 'greater or equal', 'lt': 'less', 'le': 'less or equal',
          'ogt': 'ordered greater', 'oge': 'ordered greater or equal', 'olt': 'ordered less', 'ole': 'ordered less or equal',
          'un': 'unordered (a NaN)', 'or': 'ordered (no NaN)', 't': 'always', 'f': 'never'}
for cc, what in FCONDS.items():
    FPU['fb' + cc] = (f'fb{cc} label', f'Branches if the last FPU result or compare was {what}.')
    FPU['fs' + cc] = (f'fs{cc} <ea>', f'Sets a byte to $FF if {what}, else to 0.')

def cycle_text(values):
    values = sorted(values)
    if not values: return ''
    lo, hi = values[0], values[-1]
    return f'{lo}' if lo == hi else f'{lo}–{hi}'

ints = integer_cycles()
fpus = fpu_cycles()
fpu_base = sorted(ints.get('040fpu0', {0}) | ints.get('040fpu1', {0}))
out = {}
for name, (syntax, text, musashi) in INSTR.items():
    names = musashi if isinstance(musashi, list) else [musashi]
    vals = set()
    for n in names: vals |= ints.get(n, set())
    out[name] = {'syntax': syntax, 'text': text, 'cycles': cycle_text(vals)}
for name, (syntax, text) in FPU.items():
    c = fpus.get(name.upper())
    out[name] = {'syntax': syntax, 'text': text, 'cycles': '' if c is None else str(c) if c else ''}

dest = os.path.join(os.path.dirname(__file__), '..', '..', 'src', 'Nova68.Editor', 'Assets', 'asm_help.json')
json.dump(out, open(dest, 'w'), indent=1, ensure_ascii=False)
missing = [n for n, v in out.items() if not v['cycles'] and not n.startswith(('fb', 'fs', 'fnop', 'fmove'))]
print(f'{len(out)} instructions written; no cycles for: {missing}')
