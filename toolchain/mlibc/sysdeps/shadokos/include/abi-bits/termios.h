#ifndef _ABIBITS_TERMIOS_H
#define _ABIBITS_TERMIOS_H

#include "abi-bits/abi.h"

typedef unsigned char cc_t;
typedef unsigned int speed_t;
typedef unsigned int tcflag_t;

/* indices for the c_cc array in struct termios */
#define NCCS   11

/* The output delays a teletype needed. A screen has none, so they are all the
 * one value POSIX lets them be. */
#define NLDLY  0
#define NL0    0
#define NL1    0
#define CRDLY  0
#define CR0    0
#define CR1    0
#define CR2    0
#define CR3    0
#define TABDLY 0
#define TAB0   0
#define TAB1   0
#define TAB2   0
#define TAB3   0
#define BSDLY  0
#define BS0    0
#define BS1    0
#define FFDLY  0
#define FF0    0
#define FF1    0
#define VTDLY  0
#define VT0    0
#define VT1    0

/* Character size is a single bit here: a console moves whole bytes, so the
 * only width the ABI can name is eight. */
#define CS5 0
#define CS6 0
#define CS7 0
#define CS8 CSIZE

/* The speed of the line, which a console does not have. No bit of c_cflag
 * carries one, so cfgetospeed reads back B0 and cfsetospeed takes nothing
 * else -- the same answer the kernel gives, which writes zero into c_ibaud
 * and c_obaud and reads neither back. Those two fields are the room the ABI
 * keeps for the day a real line needs a speed; the speed will be the speed
 * itself and not an index, and the B* names in <termios.h> are then the ones
 * to stop believing. */
#define CBAUD 0


#endif
