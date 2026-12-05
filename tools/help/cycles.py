# The 68040's cycles as Nova 68 counts them: read from Musashi's tables.
import re

def integer_cycles(path='native/musashi/m68k_in.c'):
    """name → sorted set of the 040 column's base cycles (all sizes and addressing variants)."""
    out = {}
    row = re.compile(r'^(\w+)\s+(\d+)\s+\S+\s+\S+\s+[01.]{16}\s+\S+\s+(?:[US.]\s+){5}(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)')
    for line in open(path, encoding='latin-1'):
        m = row.match(line)
        if not m or m.group(7) == '.':
            continue
        out.setdefault(m.group(1), set()).add(int(m.group(7)))
    return out

def fpu_cycles(path='native/musashi/m68kfpu.c'):
    """FNAME → cycles, from the FPU's arithmetic ops (0 = no more than the instruction's base)."""
    lines = open(path, encoding='latin-1').read().split('\n')
    start = next(i for i, l in enumerate(lines) if re.search(r'case 0x00:\s*//\s*FMOVE', l))
    out = {}
    for i in range(start, len(lines)):
        line = lines[i]
        if 'fmove_reg_mem' in line or 'static void fmove' in line:
            break
        m = re.search(r'case 0x[0-9a-fA-F]+:\s*//\s*F?([A-Z][A-Z0-9]+)', line)
        if m:
            name = 'F' + m.group(1) if not m.group(1).startswith('F') or m.group(1) in ('FACOS',) else m.group(1)
            cycles = 0
            for nxt in lines[i + 1:i + 40]:
                c = re.search(r'USE_CYCLES\((\d+)\)', nxt)
                if c:
                    cycles = int(c.group(1))
                    break
                if re.search(r'\bbreak;|^\s*case 0x', nxt):
                    break
            out.setdefault(name, cycles)
        m = re.search(r'NOVA68_MONADIC\(0x[0-9a-fA-F]+,\s*(F[A-Z0-9]+),', line)
        if m:
            out[m.group(1)] = 400
    return out

if __name__ == '__main__':
    print(sorted((k, sorted(v)) for k, v in integer_cycles().items())[:12])
    print(fpu_cycles())
