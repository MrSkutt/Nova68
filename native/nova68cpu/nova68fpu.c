/*
 * The FPU registers for the debugger. Separate from nova68cpu.c because it needs
 * Musashi's internals (m68kcpu.h).
 */
#include <stdint.h>
#include <string.h>
#include "m68kcpu.h"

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

/* 0 = FPCR, 1 = FPSR, 2 = FPIAR */
N68_API uint32_t n68_get_fp_control(int32_t which)
{
    switch (which) {
    case 0: return REG_FPCR;
    case 1: return REG_FPSR;
    default: return REG_FPIAR;
    }
}
