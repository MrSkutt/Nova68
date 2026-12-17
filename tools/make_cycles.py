#!/usr/bin/env python3
"""The 68040's cycles for each opcode, as Nova 68's CPU (Musashi) counts them, for the editor's count
of the cycles of the lines chosen: src/Nova68.Editor/Assets/cycles_68040.bin, 65536 bytes, a byte an
opcode. Made from the table Musashi's m68kmake writes (m68kops.c, in native/build/generated when the
native library has been built), in its order, as m68ki_build_opcode_table() fills m68ki_cycles: each
rule's cycles to every opcode where (opcode & mask) == match, a later rule over an earlier one.

    python3 tools/make_cycles.py [path/to/m68kops.c]
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "native", "build", "generated", "m68kops.c")
OUT = os.path.join(ROOT, "src", "Nova68.Editor", "Assets", "cycles_68040.bin")
CPU = 4                      # m68ki_cycles[4]: the 68040 (and EC040), m68kcpu.c's m68k_set_cpu_type

text = open(SRC, encoding="latin-1").read()
start = text.index("m68k_opcode_handler_table[] =")
rule = re.compile(r"\{\s*m68k_op_\w+\s*,\s*(0x[0-9a-fA-F]+)\s*,\s*(0x[0-9a-fA-F]+)\s*,\s*\{([^}]*)\}\s*\}")
table = bytearray(0x10000)
rules = 0
for m in rule.finditer(text, start):
    mask, match = int(m.group(1), 16), int(m.group(2), 16)
    cycles = [int(c) for c in m.group(3).split(",")]
    for op in range(0x10000):
        if op & mask == match:
            table[op] = cycles[CPU]
    rules += 1
open(OUT, "wb").write(table)
print(f"{rules} rules: {OUT}")
