/*
 * The debugger's instruction hook, included into every Musashi source file.
 *
 * Musashi calls M68K_INSTRUCTION_CALLBACK(pc) before each instruction, inside the
 * do-while loop of m68k_execute. It is defined here as
 *     if (n68_instr_hook(pc)) break
 * so a breakpoint ends m68k_execute just before the instruction at pc runs.
 * When no breakpoint or step is active the cost is one test of a global, and the count
 * of the instructions run (for stepping back: where the CPU is, as a number, to run to
 * again; Musashi's previous PC is the last one's address).
 */
#ifndef NOVA68_HOOK_H
#define NOVA68_HOOK_H

#include <stdint.h>

extern int g_n68_hook_active;
extern uint64_t g_n68_instructions;
int n68_instr_hook_slow(unsigned int pc);

static inline int n68_instr_hook(unsigned int pc)
{
    if (g_n68_hook_active && n68_instr_hook_slow(pc)) return 1;
    g_n68_instructions++;
    return 0;
}

#define M68K_INSTRUCTION_CALLBACK(pc) if (n68_instr_hook(pc)) break

/*
 * STOP (m68k_in.c) tells how many of the slice's cycles are left when the CPU starts to wait:
 * Musashi ends the slice there and counts them as run, but they are waited (IDLE_COUNT).
 */
extern int g_n68_stop_left;
#define N68_STOP_CALLBACK(left) (g_n68_stop_left = (left))

#endif
