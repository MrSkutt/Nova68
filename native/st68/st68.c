/*
 * The Atari ST's 68000 for the host's SNDH player: its 24 address lines (an address is what its low
 * 24 bits say), its RAM read and written here, its I/O ($FF8000 and up: the YM, the MFP) through
 * callbacks to C#, and its interrupts acknowledged by C# (the MFP's vectors). A second Musashi
 * (st68conf.h), so that Nova 68's own CPU is never touched; one ST at a time, each player keeping its
 * CPU's context between turns.
 */
#include "st68conf.h"
#include <stdint.h>
#include "m68k.h"

#if defined(_WIN32)
#define ST68_API __declspec(dllexport)
#else
#define ST68_API __attribute__((visibility("default")))
#endif

typedef uint32_t (*st68_io_read_fn)(uint32_t address, int32_t size);
typedef void (*st68_io_write_fn)(uint32_t address, uint32_t value, int32_t size);
typedef int32_t (*st68_ack_fn)(int32_t level);

#define ST_IO 0xFF8000u

static uint8_t *g_ram;
static uint32_t g_ram_size;
static st68_io_read_fn g_io_read;
static st68_io_write_fn g_io_write;
static st68_ack_fn g_ack;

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
    a &= 0xFFFFFFu;
    if (a + (uint32_t)size <= g_ram_size)
        return load(g_ram + a, size);
    if (a >= ST_IO && g_io_read)
        return g_io_read(a, size);
    return 0;
}

static inline void bus_write(uint32_t a, uint32_t v, int size)
{
    a &= 0xFFFFFFu;
    if (a + (uint32_t)size <= g_ram_size) {
        store(g_ram + a, v, size);
        return;
    }
    if (a >= ST_IO && g_io_write)
        g_io_write(a, v, size);
}

/* (named st68_m68k_… by st68prefix.h: this Musashi's) */
unsigned int m68k_read_memory_8(unsigned int a)  { return bus_read(a, 1); }
unsigned int m68k_read_memory_16(unsigned int a) { return bus_read(a, 2); }
unsigned int m68k_read_memory_32(unsigned int a) { return bus_read(a, 4); }
void m68k_write_memory_8(unsigned int a, unsigned int v)  { bus_write(a, v, 1); }
void m68k_write_memory_16(unsigned int a, unsigned int v) { bus_write(a, v, 2); }
void m68k_write_memory_32(unsigned int a, unsigned int v) { bus_write(a, v, 4); }

int st68_int_ack(int level) { return g_ack ? g_ack(level) : (int)M68K_INT_ACK_AUTOVECTOR; }

ST68_API void st68_attach(uint8_t *ram, uint32_t ram_size, st68_io_read_fn io_read, st68_io_write_fn io_write, st68_ack_fn ack)
{
    g_ram = ram;
    g_ram_size = ram_size;
    g_io_read = io_read;
    g_io_write = io_write;
    g_ack = ack;
}

ST68_API void st68_init(void)
{
    m68k_init();
    m68k_set_cpu_type(M68K_CPU_TYPE_68000);
}

ST68_API void st68_reset(uint32_t ssp, uint32_t pc)
{
    m68k_pulse_reset();
    m68k_set_reg(M68K_REG_SR, 0x2700);
    m68k_set_reg(M68K_REG_SP, ssp);
    m68k_set_reg(M68K_REG_PC, pc);
}

ST68_API int32_t st68_run(int32_t cycles) { return m68k_execute(cycles); }
ST68_API int32_t st68_cycles_run(void) { return m68k_cycles_run(); }
ST68_API void st68_set_irq(uint32_t level) { m68k_set_irq(level); }
ST68_API uint32_t st68_get_reg(int32_t reg) { return m68k_get_reg(0, (m68k_register_t)reg); }
ST68_API void st68_set_reg(int32_t reg, uint32_t value) { m68k_set_reg((m68k_register_t)reg, value); }
ST68_API uint32_t st68_context_size(void) { return m68k_context_size(); }
ST68_API void st68_get_context(void *dst) { m68k_get_context(dst); }
ST68_API void st68_set_context(void *src) { m68k_set_context(src); }
