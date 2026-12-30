/*
 * What needs Musashi's internals (m68kcpu.h), apart from nova68cpu.c: the FPU registers
 * for the debugger, and the CPU's whole state for a saved state.
 */
#include <stdint.h>
#include <string.h>
#include "m68kcpu.h"

/* 1 if the CPU waits in STOP for an interrupt (nova68cpu.c) */
int n68_cpu_stopped(void) { return (m68ki_cpu.stopped & STOP_LEVEL_STOP) != 0; }

#if defined(_WIN32)
#define N68_API __declspec(dllexport)
#else
#define N68_API __attribute__((visibility("default")))
#endif

/* FP0–FP7 rounded to double. */
N68_API double n68_get_fp(int32_t i)
{
    float64 f = floatx80_to_float64(REG_FP[i & 7]);
    double d;
    memcpy(&d, &f, sizeof d);
    return d;
}

/*
 * A reset's: the control registers, and with them how it rounds. That is softfloat's own variable, one for all of
 * the process: the last machine's would go on (Musashi's reset, which the ST's 68000 has too, leaves it alone).
 */
void n68_fpu_reset(void)
{
    REG_FPCR = REG_FPSR = REG_FPIAR = 0;
    float_rounding_mode = float_round_nearest_even;
}

/* 0 = FPCR, 1 = FPSR, 2 = FPIAR */
N68_API uint32_t n68_get_fp_control(int32_t which)
{
    switch (which) {
    case 0: return REG_FPCR;
    case 1: return REG_FPSR;
    default: return REG_FPIAR;
    }
}

/* ---------- The CPU's state, for a saved state ----------
 * Everything that changes as the CPU runs, as little-endian 32-bit words (an FPU register
 * as three: its exponent and the two halves of its mantissa), so a state saved on one
 * computer loads on another. What the CPU type sets (the cycle tables, the masks) and the
 * callbacks are not in it: they are the same in every Nova 68.
 */
#define STATE_MAGIC 0x4336384Eu        /* "N68C" */
#define STATE_WORDS (2 + 16 + 2 + 7 + 6 + 8 * 3 + 3 + 9 + 5 + 5)

static void put_word(uint8_t **p, uint32_t v)
{
    (*p)[0] = (uint8_t)v; (*p)[1] = (uint8_t)(v >> 8); (*p)[2] = (uint8_t)(v >> 16); (*p)[3] = (uint8_t)(v >> 24);
    *p += 4;
}

static uint32_t get_word(const uint8_t **p)
{
    uint32_t v = (uint32_t)(*p)[0] | ((uint32_t)(*p)[1] << 8) | ((uint32_t)(*p)[2] << 16) | ((uint32_t)(*p)[3] << 24);
    *p += 4;
    return v;
}

/* The flags and the rest that the state is made of, in its order */
#define STATE_FIELDS(X) \
    X(m68ki_cpu.ppc) X(m68ki_cpu.pc) \
    X(m68ki_cpu.sp[0]) X(m68ki_cpu.sp[1]) X(m68ki_cpu.sp[2]) X(m68ki_cpu.sp[3]) X(m68ki_cpu.sp[4]) X(m68ki_cpu.sp[5]) X(m68ki_cpu.sp[6]) \
    X(m68ki_cpu.vbr) X(m68ki_cpu.sfc) X(m68ki_cpu.dfc) X(m68ki_cpu.cacr) X(m68ki_cpu.caar) X(m68ki_cpu.ir) \
    X(m68ki_cpu.fpiar) X(m68ki_cpu.fpsr) X(m68ki_cpu.fpcr) \
    X(m68ki_cpu.t1_flag) X(m68ki_cpu.t0_flag) X(m68ki_cpu.s_flag) X(m68ki_cpu.m_flag) X(m68ki_cpu.x_flag) \
    X(m68ki_cpu.n_flag) X(m68ki_cpu.not_z_flag) X(m68ki_cpu.v_flag) X(m68ki_cpu.c_flag) \
    X(m68ki_cpu.int_mask) X(m68ki_cpu.int_level) X(m68ki_cpu.stopped) X(m68ki_cpu.pref_addr) X(m68ki_cpu.pref_data) \
    X(m68ki_cpu.instr_mode) X(m68ki_cpu.run_mode) X(m68ki_cpu.fpu_just_reset) X(m68ki_cpu.virq_state) X(m68ki_cpu.nmi_pending)

/* Writes the state to out (if it has room for max bytes); returns its size in bytes. */
N68_API int32_t n68_save_state(uint8_t *out, int32_t max)
{
    uint8_t *p = out;
    int i;
    if (out == NULL || max < STATE_WORDS * 4) return STATE_WORDS * 4;
    put_word(&p, STATE_MAGIC);
    put_word(&p, STATE_WORDS);
    for (i = 0; i < 16; i++) put_word(&p, m68ki_cpu.dar[i]);
    for (i = 0; i < 8; i++) {
        put_word(&p, m68ki_cpu.fpr[i].high);
        put_word(&p, (uint32_t)m68ki_cpu.fpr[i].low);
        put_word(&p, (uint32_t)(m68ki_cpu.fpr[i].low >> 32));
    }
#define SAVE_FIELD(f) put_word(&p, (uint32_t)(f));
    STATE_FIELDS(SAVE_FIELD)
#undef SAVE_FIELD
    return (int32_t)(p - out);
}

/* Takes a state that n68_save_state wrote; 0 if it is not one. */
N68_API int32_t n68_load_state(const uint8_t *in, int32_t length)
{
    const uint8_t *p = in;
    int i;
    if (in == NULL || length < STATE_WORDS * 4) return 0;
    if (get_word(&p) != STATE_MAGIC || get_word(&p) != STATE_WORDS) return 0;
    for (i = 0; i < 16; i++) m68ki_cpu.dar[i] = get_word(&p);
    for (i = 0; i < 8; i++) {
        uint32_t lo, hi;
        m68ki_cpu.fpr[i].high = (bits16)get_word(&p);
        lo = get_word(&p);
        hi = get_word(&p);
        m68ki_cpu.fpr[i].low = ((bits64)hi << 32) | lo;
    }
#define LOAD_FIELD(f) f = get_word(&p);
    STATE_FIELDS(LOAD_FIELD)
#undef LOAD_FIELD
    float_rounding_mode = (m68ki_cpu.fpcr >> 4) & 3;    /* (softfloat's own: as this state's FPCR has it) */
    return 1;
}
