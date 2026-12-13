/*
 * The debugger's instruction hook, included into every Musashi source file.
 *
 * Musashi calls M68K_INSTRUCTION_CALLBACK(pc) before each instruction, inside the
 * do-while loop of m68k_execute. It is defined here as
 *     if (n68_instr_hook(pc)) break
 * so a breakpoint ends m68k_execute just before the instruction at pc runs.
 * When no breakpoint or step is active the cost is one test of a global.
 */
#ifndef NOVA68_HOOK_H
#define NOVA68_HOOK_H

extern int g_n68_hook_active;
int n68_instr_hook_slow(unsigned int pc);

static inline int n68_instr_hook(unsigned int pc)
{
    return g_n68_hook_active && n68_instr_hook_slow(pc);
}

#define M68K_INSTRUCTION_CALLBACK(pc) if (n68_instr_hook(pc)) break

/*
 * STOP (m68k_in.c) tells how many of the slice's cycles are left when the CPU starts to wait:
 * Musashi ends the slice there and counts them as run, but they are waited (IDLE_COUNT).
 */
extern int g_n68_stop_left;
#define N68_STOP_CALLBACK(left) (g_n68_stop_left = (left))

#endif
