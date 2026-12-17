/*
 * A thin C layer between Musashi and Nova68.Core.
 *
 * RAM and ROM are read and written directly here in C (fast). Only the I/O area
 * ($FF00 0000 and up) goes through callbacks to C#.
 */
#include <stdint.h>
#include <string.h>
#include "m68k.h"

#if defined(_WIN32)
#define N68_API __declspec(dllexport)
#else
#define N68_API __attribute__((visibility("default")))
#endif

typedef uint32_t (*n68_io_read_fn)(uint32_t address, int32_t size);
typedef void (*n68_io_write_fn)(uint32_t address, uint32_t value, int32_t size);

#define IO_BASE 0xFF000000u

static uint8_t *g_ram;
static uint32_t g_ram_size;
static const uint8_t *g_rom;
static uint32_t g_rom_base;
static uint32_t g_rom_size;
static n68_io_read_fn g_io_read;
static n68_io_write_fn g_io_write;
static uint8_t *g_written;          /* a byte for each 4 KB page of the RAM: set when the CPU writes it */

/* The debugger's watch: the CPU's first write into [g_watch_lo, g_watch_hi) noted (where, what, how
   large, the instruction's address) and the CPU stopped after that instruction (n68_take_watch) */
static uint32_t g_watch_lo, g_watch_hi;
static int g_stop_on;                /* running to a count again (below): the watch does not stop it */
static int g_watch_hit;
static uint32_t g_watch_pc, g_watch_addr, g_watch_value, g_watch_size;

/* ---------- Memory access (big endian) ---------- */

static inline uint32_t load(const uint8_t *p, int size)
{
    switch (size) {
    case 1: return p[0];
    case 2: return ((uint32_t)p[0] << 8) | p[1];
    default: return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
    }
}

static inline void store(uint8_t *p, uint32_t v, int size)
{
    switch (size) {
    case 1: p[0] = (uint8_t)v; break;
    case 2: p[0] = (uint8_t)(v >> 8); p[1] = (uint8_t)v; break;
    default: p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16); p[2] = (uint8_t)(v >> 8); p[3] = (uint8_t)v; break;
    }
}

static inline uint32_t bus_read(uint32_t a, int size)
{
    if (a <= g_ram_size - (uint32_t)size)
        return load(g_ram + a, size);
    if (a >= g_rom_base && a - g_rom_base <= g_rom_size - (uint32_t)size)
        return load(g_rom + (a - g_rom_base), size);
    if (a >= IO_BASE && g_io_read)
        return g_io_read(a, size);
    return 0;
}

static inline void bus_write(uint32_t a, uint32_t v, int size)
{
    if (a <= g_ram_size - (uint32_t)size) {
        store(g_ram + a, v, size);
        if (g_written) {
            g_written[a >> 12] = 1;
            g_written[(a + (uint32_t)size - 1) >> 12] = 1;
        }
        if (g_watch_hi > g_watch_lo && a < g_watch_hi && a + (uint32_t)size > g_watch_lo && !g_watch_hit && !g_stop_on) {
            g_watch_hit = 1;
            g_watch_addr = a;
            g_watch_value = v;
            g_watch_size = (uint32_t)size;
            g_watch_pc = m68k_get_reg(NULL, M68K_REG_PPC);   /* (the instruction writing) */
            m68k_end_timeslice();
        }
        return;
    }
    if (a >= IO_BASE && g_io_write)
        g_io_write(a, v, size);
}

unsigned int m68k_read_memory_8(unsigned int a)  { return bus_read(a, 1); }
unsigned int m68k_read_memory_16(unsigned int a) { return bus_read(a, 2); }
unsigned int m68k_read_memory_32(unsigned int a) { return bus_read(a, 4); }
void m68k_write_memory_8(unsigned int a, unsigned int v)  { bus_write(a, v, 1); }
void m68k_write_memory_16(unsigned int a, unsigned int v) { bus_write(a, v, 2); }
void m68k_write_memory_32(unsigned int a, unsigned int v) { bus_write(a, v, 4); }

/* The disassembler must never cause side effects on I/O registers. */
static inline uint32_t peek(uint32_t a, int size) { return a >= IO_BASE ? 0 : bus_read(a, size); }
unsigned int m68k_read_disassembler_8(unsigned int a)  { return peek(a, 1); }
unsigned int m68k_read_disassembler_16(unsigned int a) { return peek(a, 2); }
unsigned int m68k_read_disassembler_32(unsigned int a) { return peek(a, 4); }

/* ---------- Exporterat API ---------- */

N68_API void n68_attach(uint8_t *ram, uint32_t ram_size,
                        const uint8_t *rom, uint32_t rom_base, uint32_t rom_size,
                        n68_io_read_fn io_read, n68_io_write_fn io_write)
{
    g_ram = ram;
    g_ram_size = ram_size;
    g_rom = rom;
    g_rom_base = rom_base;
    g_rom_size = rom_size;
    g_io_read = io_read;
    g_io_write = io_write;
}

/* The pages written (a byte each, 4 KB a page, as many as the RAM has), for rewinding: what the
   CPU writes there is marked, and the host looks and clears. NULL: none kept. */
N68_API void n68_set_written(uint8_t *pages)
{
    g_written = pages;
}

static void debugger_clear(void);

N68_API void n68_init(uint32_t cpu_type)
{
    debugger_clear();
    m68k_init();
    m68k_set_cpu_type(cpu_type);
}

/* Reset without reading vectors from address 0: SSP and PC come from the ROM header. */
N68_API void n68_reset(uint32_t ssp, uint32_t pc)
{
    m68k_pulse_reset();
    m68k_set_reg(M68K_REG_SR, 0x2700);
    m68k_set_reg(M68K_REG_VBR, 0);
    m68k_set_reg(M68K_REG_SP, ssp);
    m68k_set_reg(M68K_REG_PC, pc);
}

static void profile_end_slice(int32_t run);

int g_n68_stop_left;            /* set by STOP: the slice's cycles left when it started to wait */
static int32_t g_waited;        /* the last slice's cycles waited in STOP */
int n68_cpu_stopped(void);      /* (nova68fpu.c) */

N68_API int32_t n68_execute(int32_t cycles)
{
    g_n68_stop_left = -1;
    int32_t run = m68k_execute(cycles);
    if (g_n68_stop_left >= 0)
        g_waited = g_n68_stop_left < run ? g_n68_stop_left : run;   /* it stopped in the slice: the rest */
    else
        g_waited = n68_cpu_stopped() ? run : 0;                     /* stopped all through, or not at all */
    profile_end_slice(run);
    return run;
}

/* The cycles of the last m68k_execute the CPU waited in STOP for an interrupt. */
N68_API int32_t n68_waited(void) { return g_waited; }
N68_API void n68_end_timeslice(void) { m68k_end_timeslice(); }
N68_API int32_t n68_cycles_run(void) { return m68k_cycles_run(); }
N68_API void n68_set_irq(uint32_t level) { m68k_set_irq(level); }
N68_API uint32_t n68_get_reg(int32_t reg) { return m68k_get_reg(NULL, (m68k_register_t)reg); }
N68_API void n68_set_reg(int32_t reg, uint32_t value) { m68k_set_reg((m68k_register_t)reg, value); }

/* Returns the instruction's length in bytes. buffer should be at least 100 characters. */
N68_API uint32_t n68_disassemble(char *buffer, uint32_t pc, uint32_t cpu_type)
{
    return m68k_disassemble(buffer, pc, cpu_type);
}

/* ---------- The debugger ---------- */

#define N68_MAX_BREAKPOINTS 256

int g_n68_hook_active;
static uint32_t g_breakpoints[N68_MAX_BREAKPOINTS];
static int g_breakpoint_count;
static int g_step;          /* stop before the second instruction */
static int g_step_seen;
static int g_skip;          /* do not stop at g_skip_pc once (we are standing on it) */
static uint32_t g_skip_pc;
static int g_hit;
static uint32_t g_hit_pc;

/* The instructions run since the CPU was made (counted by the hook), and running to a count again:
   it stops when that many have run, breakpoints, steps and the watch passed */
uint64_t g_n68_instructions;
static uint64_t g_stop_count;

static int g_prof_on;
static void update_active(void) { g_n68_hook_active = g_breakpoint_count > 0 || g_step || g_prof_on || g_stop_on; }

static void debugger_clear(void)
{
    g_prof_on = 0;
    g_breakpoint_count = 0;
    g_step = g_step_seen = g_skip = g_hit = 0;
    g_stop_on = 0;
    update_active();
}

static void profile_instruction(uint32_t pc);

int n68_instr_hook_slow(unsigned int pc)
{
    if (g_stop_on) {
        if (g_n68_instructions < g_stop_count) return 0;
        g_hit = 1;
        g_hit_pc = pc;
        return 1;
    }
    if (g_prof_on) {
        profile_instruction(pc);
        if (g_breakpoint_count == 0 && !g_step) return 0;
    }
    if (g_step) {
        if (g_step_seen) {
            g_hit = 1;
            g_hit_pc = pc;
            return 1;
        }
        g_step_seen = 1;
        g_skip = 0;
        return 0;
    }
    if (g_skip) {
        g_skip = 0;
        if (pc == g_skip_pc) return 0;
    }
    for (int i = 0; i < g_breakpoint_count; i++) {
        if (g_breakpoints[i] == pc) {
            g_hit = 1;
            g_hit_pc = pc;
            return 1;
        }
    }
    return 0;
}

/* Replaces the breakpoint list. */
N68_API void n68_set_breakpoints(const uint32_t *list, int32_t count)
{
    if (count > N68_MAX_BREAKPOINTS) count = N68_MAX_BREAKPOINTS;
    if (count < 0) count = 0;
    for (int i = 0; i < count; i++) g_breakpoints[i] = list[i];
    g_breakpoint_count = count;
    update_active();
}

/* On: m68k_execute stops after one instruction. */
N68_API void n68_set_step(int32_t on)
{
    g_step = on != 0;
    g_step_seen = 0;
    update_active();
}

/* The next instruction is not stopped at if it is at pc (continuing from a breakpoint). */
N68_API void n68_skip_once(uint32_t pc)
{
    g_skip = 1;
    g_skip_pc = pc;
}

/* 1 if m68k_execute stopped at a breakpoint or step since the last call; the address in *pc. */
N68_API int32_t n68_take_hit(uint32_t *pc)
{
    int hit = g_hit;
    if (pc) *pc = g_hit_pc;
    g_hit = 0;
    return hit;
}

/* The instructions run (counted since the CPU was made), set again when a state is gone back to. */
N68_API uint64_t n68_instructions(void) { return g_n68_instructions; }
N68_API void n68_set_instructions(uint64_t count) { g_n68_instructions = count; }

/* The address of the last instruction run (Musashi's previous PC, kept so: m68kcpu.c). */
N68_API uint32_t n68_last_pc(void) { return m68k_get_reg(NULL, M68K_REG_PPC); }
N68_API void n68_set_last_pc(uint32_t pc) { m68k_set_reg(M68K_REG_PPC, pc); }

/* On: m68k_execute stops when count instructions have run, before the next (nothing else stops it). */
N68_API void n68_stop_at(uint64_t count, int32_t on)
{
    g_stop_on = on != 0;
    g_stop_count = count;
    update_active();
}

/* Watches [lo, hi) for the CPU's writes (lo = hi: none). */
N68_API void n68_set_watch(uint32_t lo, uint32_t hi)
{
    g_watch_lo = lo;
    g_watch_hi = hi;
    g_watch_hit = 0;
}

/* The write into the watched memory since the last call: 0 none, else its size (1, 2, 4), the
   writing instruction's address, where and what it wrote in out[0], out[1] and out[2]. */
N68_API int32_t n68_take_watch(uint32_t *out)
{
    if (!g_watch_hit) return 0;
    g_watch_hit = 0;
    out[0] = g_watch_pc;
    out[1] = g_watch_addr;
    out[2] = g_watch_value;
    return (int32_t)g_watch_size;
}

/* ---------- The profiler ----------
 *
 * Before each instruction the hook adds the cycles run since the one before to that
 * instruction's address: so every instruction gets what it cost, interrupts entered
 * after it included. The program's code (a range given by the host) is counted per
 * word; the ROM and the rest of memory in one sum each. Cycles in STOP, the CPU waiting
 * for an interrupt, are counted as waiting.
 */

static uint64_t *g_prof_counts;   /* one per word of [g_prof_base, g_prof_base + 2 * g_prof_words) */
static uint32_t g_prof_base, g_prof_words;
static uint64_t g_prof_rom, g_prof_other, g_prof_wait;
static uint32_t g_prof_pc;         /* the instruction the cycles go to */
static int g_prof_have;
static int32_t g_prof_last;        /* m68k_cycles_run() when it started */

static void profile_add(uint32_t pc, int32_t cycles)
{
    if (cycles <= 0) return;
    uint32_t offset = pc - g_prof_base;
    if (offset < g_prof_words * 2u)
        g_prof_counts[offset >> 1] += (uint32_t)cycles;
    else if (peek(pc, 2) == 0x4E72)          /* stop #imm */
        g_prof_wait += (uint32_t)cycles;
    else if (pc >= g_rom_base && pc - g_rom_base < g_rom_size)
        g_prof_rom += (uint32_t)cycles;
    else
        g_prof_other += (uint32_t)cycles;
}

static void profile_instruction(uint32_t pc)
{
    int32_t now = m68k_cycles_run();
    if (g_prof_have) profile_add(g_prof_pc, now - g_prof_last);
    g_prof_pc = pc;
    g_prof_last = now;
    g_prof_have = 1;
}

static void profile_end_slice(int32_t run)
{
    if (!g_prof_on || !g_prof_have) return;
    profile_add(g_prof_pc, run - g_prof_last);
    g_prof_last = 0;                        /* the next m68k_execute counts from 0 */
}

/* Starts counting into counts (words entries for the code from base), cleared; null stops. */
N68_API void n68_profile(uint64_t *counts, uint32_t base, uint32_t words)
{
    g_prof_counts = counts;
    g_prof_base = base;
    g_prof_words = counts ? words : 0;
    g_prof_rom = g_prof_other = g_prof_wait = 0;
    g_prof_have = 0;
    g_prof_on = counts != NULL;
    update_active();
}

/* The sums outside the program: 0 = the ROM, 1 = other memory, 2 = waiting in STOP. */
N68_API uint64_t n68_profile_sum(int32_t which)
{
    return which == 0 ? g_prof_rom : which == 1 ? g_prof_other : g_prof_wait;
}

N68_API void n68_profile_clear_sums(void) { g_prof_rom = g_prof_other = g_prof_wait = 0; }
