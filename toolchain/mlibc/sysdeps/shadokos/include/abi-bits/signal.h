#ifndef _ABIBITS_SIGNAL_H
#define _ABIBITS_SIGNAL_H

#include <mlibc-config.h>

#include <abi-bits/abi.h>
#include <abi-bits/pid_t.h>
#include <abi-bits/sigval.h>
#include <abi-bits/sigset_t.h>
#include <abi-bits/uid_t.h>
#include <bits/ansi/clock_t.h>
#include <bits/size_t.h>
#include <bits/types.h>

#if __MLIBC_POSIX_OPTION
#include <abi-bits/sigevent.h>
#endif

// #if defined(_DEFAULT_SOURCE) || (__MLIBC_POSIX1 && !__MLIBC_POSIX2024)
// #define POLL_IN 1
// #define POLL_OUT 2
// #define POLL_MSG 3
// #define POLL_ERR 4
// #define POLL_PRI 5
// #define POLL_HUP 6
// #endif


/* Required for sys_sigaction sysdep. */
// #define SA_NOCLDSTOP 1
// #define SA_NOCLDWAIT 2
// #define SA_SIGINFO 4
// #define SA_ONSTACK 0x08000000
// #define SA_RESTART 0x10000000
// #define SA_NODEFER 0x40000000
// #define SA_RESETHAND 0x80000000
// #define SA_RESTORER 0x04000000

/* SA_NOMASK is an alias for SA_NODEFER */
/* SA_ONESHOT is an alias for SA_RESETHAND */
// #define SA_NOMASK SA_NODEFER
// #define SA_ONESHOT SA_RESETHAND

#ifdef __cplusplus
extern "C" {
#endif

/* Argument for signal() */
typedef void (*__sighandler) (int);

#define SIG_ERR ((__sighandler)(void *)(-1))
#define SIG_DFL ((__sighandler)(void *)(0))
#define SIG_IGN ((__sighandler)(void *)(1))

// todo: remove this
#define SIGCANCEL (SIGRTMIN+1)

#if __MLIBC_XOPEN

#define MINSIGSTKSZ 2048
#define SIGSTKSZ 8192

#define SS_ONSTACK 1
#define SS_DISABLE 2
#endif

typedef struct __stack {
	void *ss_sp;
	int ss_flags;
	size_t ss_size;
} stack_t;

/* constants for sigev_notify of struct sigevent */
#define SIGEV_SIGNAL 0
#define SIGEV_NONE 1
#define SIGEV_THREAD 2
#define SIGEV_THREAD_ID 4


#define _NSIG 65
#if defined(_DEFAULT_SOURCE)
#define NSIG _NSIG
#endif

#define SI_ASYNCNL (-60)
#define SI_TKILL (-6)
#define SI_SIGIO (-5)
#define SI_ASYNCIO (-4)
#define SI_MESGQ (-3)
#define SI_TIMER (-2)
#define SI_QUEUE (-1)
#define SI_USER 0
#define SI_KERNEL 128

#include <bits/threads.h>

// struct sigaction {
// 	struct {
// 		void (*sa_handler)(int);
// 		void (*sa_sigaction)(int, siginfo_t *, void *);
// 	} __sa_handler;
// 	sigset_t sa_mask;
// 	int sa_flags;
// };

// #define sa_handler __sa_handler.sa_handler
// #define sa_sigaction __sa_handler.sa_sigaction

/* Taken from the linux kernel headers */

#define REG_GS 0
#define REG_FS 1
#define REG_ES 2
#define REG_DS 3
#define REG_EDI 4
#define REG_ESI 5
#define REG_EBP 6
#define REG_ESP 7
#define REG_EBX 8
#define REG_EDX 9
#define REG_ECX 10
#define REG_EAX 11
#define REG_TRAPNO 12
#define REG_ERR 13
#define REG_EIP 14
#define REG_CS 15
#define REG_EFL 16
#define REG_UESP 17
#define REG_SS 18
#define NGREG 19

struct _fpreg {
	unsigned short significand[4];
	unsigned short exponent;
};

struct _fpxreg {
	unsigned short significand[4];
	unsigned short exponent;
	unsigned short padding[3];
};

struct _xmmreg {
	__mlibc_uint32 element[4];
};

struct _fpstate {
	__mlibc_uint32 cw;
	__mlibc_uint32 sw;
	__mlibc_uint32 tag;
	__mlibc_uint32 ipoff;
	__mlibc_uint32 cssel;
	__mlibc_uint32 dataoff;
	__mlibc_uint32 datasel;
	struct _fpreg _st[8];
	__mlibc_uint16 status;
	__mlibc_uint16 magic;

	/* FXSR FPU */

	__mlibc_uint32 _fxsr_env[6];
	__mlibc_uint32 mxscr;
	__mlibc_uint32 reserved;
	struct _fpxreg _fxsr_st[8];
	struct _xmmreg _xmm[8];

	__mlibc_uint32 padding2[56];
};

#if defined(_DEFAULT_SOURCE)
struct sigcontext {
	unsigned short gs, __gsh, fs, __fsh, es, __esh, ds, __dsh;
	unsigned long edi, esi, ebp, esp, ebx, edx, ecx, eax;
	unsigned long trapno, err, eip;
	unsigned short cs, __csh;
	unsigned long eflags, esp_at_signal;
	unsigned short ss, __ssh;
	struct _fpstate *fpstate;
	unsigned long oldmask, cr2;
};
#endif

typedef struct {
	int gregs[NGREG];
	struct _fpstate *fpregs;
	unsigned long oldmask;
	unsigned long cr2;
} mcontext_t;

struct _libc_fpstate {
	__mlibc_uint32 cw;
	__mlibc_uint32 sw;
	__mlibc_uint32 tag;
	__mlibc_uint32 ipoff;
	__mlibc_uint32 cssel;
	__mlibc_uint32 dataoff;
	__mlibc_uint32 datasel;
	struct _fpreg _st[8];
	__mlibc_uint32 status;
};

typedef struct __ucontext {
	unsigned long uc_flags;
	struct __ucontext *uc_link;
	stack_t uc_stack;
	mcontext_t uc_mcontext;
	sigset_t uc_sigmask;
	struct _libc_fpstate __fpregs_mem;
	unsigned long __ssp[4];
} ucontext_t;

#ifdef __cplusplus
}
#endif

#endif /* _ABIBITS_SIGNAL_H */
