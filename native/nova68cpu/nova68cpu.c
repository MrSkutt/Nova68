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

N68_API int32_t n68_execute(int32_t cycles) { return m68k_execute(cycles); }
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

static void update_active(void) { g_n68_hook_active = g_breakpoint_count > 0 || g_step; }

static void debugger_clear(void)
{
    g_breakpoint_count = 0;
    g_step = g_step_seen = g_skip = g_hit = 0;
    update_active();
}

int n68_instr_hook_slow(unsigned int pc)
{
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
