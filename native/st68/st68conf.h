/*
 * A second Musashi, a 68000 as the Atari ST has, for the host's SNDH player (Nova68.Music's
 * SndhSound): the same core under other names (st68prefix.h), built beside Nova 68's own. Each of its
 * files starts with this.
 */
#ifndef ST68CONF_H
#define ST68CONF_H
#include "st68prefix.h"

/* Nova 68's debugger and STOP hook are its own CPU's (nova68hook.h), not this one's */
#undef M68K_INSTRUCTION_CALLBACK
#define M68K_INSTRUCTION_CALLBACK(pc)
#undef N68_STOP_CALLBACK
#define N68_STOP_CALLBACK(left) ((void)(left))

/* The MFP gives its own vectors: each interrupt is acknowledged through st68_int_ack */
#define M68K_EMULATE_INT_ACK        M68K_OPT_SPECIFY_HANDLER
#define M68K_INT_ACK_CALLBACK(A)    st68_int_ack(A)
int st68_int_ack(int level);
#endif
