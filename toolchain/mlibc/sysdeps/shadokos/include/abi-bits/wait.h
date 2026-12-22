#ifndef _ABIBITS_WAIT_H
#define _ABIBITS_WAIT_H

#include <mlibc-config.h>

#include <abi-bits/abi.h>

//#define WSTOPPED 2
//#define WEXITED 4
//#define WNOWAIT 0x01000000

#define WEXITSTATUS(x) _GET_W_VALUE(x)
#define WTERMSIG(x) _GET_W_VALUE(x)
#define WSTOPSIG(x) _GET_W_VALUE(x)
#define WIFEXITED(x) (_GET_W_TYPE(x) == WT_EXITED)
#define WIFSTOPPED(x) (_GET_W_TYPE(x) == WT_STOPPED)
#define WIFCONTINUED(x) (_GET_W_TYPE(x) == WT_CONTINUED)
#define WIFSIGNALED(x) (_GET_W_TYPE(x) == WT_SIGNALED)

#endif /*_ABIBITS_WAIT_H */
