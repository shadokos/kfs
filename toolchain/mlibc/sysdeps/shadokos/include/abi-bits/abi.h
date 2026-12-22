#ifndef _SHADOKOS_ABI_H_BLABLA
#define _SHADOKOS_ABI_H_BLABLA
#include <stdint.h>
#include <bits/types.h>
#include <stddef.h>
#include <bits/ansi/time_t.h>
#include <bits/ansi/timespec.h>
#include <bits/off_t.h>

#define NULLABLE

//#include <size_t.h>
//typedef uint32_t size_t;
//typedef int32_t ssize_t;
#define WCONTINUED (1 << 0)
#define WNOHANG (1 << 1)
#define WUNTRACED (1 << 2)

typedef int32_t gid_t;

#define F_DUPFD (0 << 0)
#define F_DUPFDCLOEXEC (1 << 0)
#define F_DUPFDCLOFORK (2 << 0)
#define F_GETFD (3 << 0)
#define F_SETFD (4 << 0)

#define BRKINT (1 << 0)
#define ICRNL (1 << 1)
#define IGNBRK (1 << 2)
#define IGNCR (1 << 3)
#define IGNPAR (1 << 4)
#define INLCR (1 << 5)
#define INPCK (1 << 6)
#define ISTRIP (1 << 7)
#define IXANY (1 << 8)
#define IXOFF (1 << 9)
#define IXON (1 << 10)
#define PARMRK (1 << 11)

#define OPOST (1 << 0)
#define OLCUC (1 << 1)
#define ONLCR (1 << 2)
#define OCRNL (1 << 3)
#define ONOCR (1 << 4)
#define ONLRET (1 << 5)
#define OFILL (1 << 6)
#define OFDEL (1 << 7)
#define _SET_NL(value) (((value) & 0b1) << 8)
#define _GET_NL(value) ((int)(((value) >> 8) & 0b1))
#define _SET_CR(value) (((value) & 0b11) << 9)
#define _GET_CR(value) ((int)(((value) >> 9) & 0b11))
#define _SET_TAB(value) (((value) & 0b11) << 11)
#define _GET_TAB(value) ((int)(((value) >> 11) & 0b11))
#define _SET_BS(value) (((value) & 0b1) << 13)
#define _GET_BS(value) ((int)(((value) >> 13) & 0b1))
#define _SET_FF(value) (((value) & 0b1) << 14)
#define _GET_FF(value) ((int)(((value) >> 14) & 0b1))
#define _SET_VT(value) (((value) & 0b1) << 15)
#define _GET_VT(value) ((int)(((value) >> 15) & 0b1))

#define CSIZE (1 << 0)
#define CSTOPB (1 << 1)
#define CREAD (1 << 2)
#define PARENB (1 << 3)
#define PARODD (1 << 4)
#define HUPCL (1 << 5)
#define CLOCAL (1 << 6)

#define ECHO (1 << 0)
#define ECHOE (1 << 1)
#define ECHOK (1 << 2)
#define ECHONL (1 << 3)
#define ICANON (1 << 4)
#define IEXTEN (1 << 5)
#define ISIG (1 << 6)
#define NOFLSH (1 << 7)
#define TOSTOP (1 << 8)
#define ECHOCTL (1 << 9)

struct termios {
	int c_iflag;
	int c_oflag;
	int c_cflag;
	int c_lflag;
	unsigned char (c_cc)[11];
};

#define PROT_READ (1 << 0)
#define PROT_WRITE (1 << 1)
#define PROT_EXEC (1 << 2)

#define MAP_ANONYMOUS (1 << 0)
#define _SET_MAP_PRIVACY(value) (((value) & 0b11) << 1)
#define _GET_MAP_PRIVACY(value) ((int)(((value) >> 1) & 0b11))
#define MAP_FIXED (1 << 3)
#define MAP_NOREPLACE (1 << 4)

#define MAP_PRIVATE (1 << 1)
#define MAP_SHARED (2 << 1)

typedef uint16_t dev_t;

#define _SET_DEV_MINOR(value) (((value) & 0b11111111) << 0)
#define _GET_DEV_MINOR(value) ((unsigned char)(((value) >> 0) & 0b11111111))
#define _SET_DEV_MAJOR(value) (((value) & 0b11111111) << 8)
#define _GET_DEV_MAJOR(value) ((unsigned char)(((value) >> 8) & 0b11111111))

struct stat {
	dev_t st_dev;
	size_t st_ino;
	uint16_t st_mode;
	size_t st_nlink;
	size_t st_uid;
	size_t st_gid;
	dev_t st_rdev;
	int64_t st_size;
	struct timespec st_atim;
	struct timespec st_mtim;
	struct timespec st_ctim;
	size_t st_blksize;
	size_t st_blocks;
};

#define AT_SYMLINK_NOFOLLOW (1 << 0)

#define SA_NOCLDSTOP (1 << 0)
#define SA_RESETHAND (1 << 1)
#define SA_RESTART (1 << 2)
#define SA_SIGINFO (1 << 3)
#define SA_NODEFER (1 << 4)

typedef struct siginfo_s {
	uint32_t si_signo;
	int32_t si_code;
	uint32_t si_errno;
	int32_t si_pid;
	void *si_addr;
	uint32_t si_status;
} siginfo_t;


typedef struct sigset_s {
	uint32_t (__sig)[1];
} sigset_t;


struct sigaction {
	void (*sa_handler)(int);
	void (*sa_sigaction)(int, struct siginfo_s *, void *);
	struct sigset_s sa_mask;
	int sa_flags;
};

#define DT_UNKNOWN (0 << 0)
#define DT_BLK (1 << 0)
#define DT_CHR (2 << 0)
#define DT_DIR (3 << 0)
#define DT_FIFO (4 << 0)
#define DT_LNK (5 << 0)
#define DT_REG (6 << 0)
#define DT_SOCK (7 << 0)

struct posix_dent {
	size_t d_ino;
	size_t d_off;
	uint16_t d_reclen;
	unsigned char d_type;
	char (d_name)[0];
};

struct dirent {
	size_t d_ino;
	size_t d_off;
	uint16_t d_reclen;
	unsigned char d_type;
	char (d_name)[0];
};

#define VEOF (0 << 0)
#define VEOL (1 << 0)
#define VERASE (2 << 0)
#define VINTR (3 << 0)
#define VKILL (4 << 0)
#define VMIN (5 << 0)
#define VQUIT (6 << 0)
#define VSTART (7 << 0)
#define VSTOP (8 << 0)
#define VSUSP (9 << 0)
#define VTIME (10 << 0)

typedef int32_t uid_t;

#define SIGHUP (1 << 0)
#define SIGINT (2 << 0)
#define SIGQUIT (3 << 0)
#define SIGILL (4 << 0)
#define SIGTRAP (5 << 0)
#define SIGABRT (6 << 0)
#define SIGEMT (7 << 0)
#define SIGFPE (8 << 0)
#define SIGKILL (9 << 0)
#define SIGBUS (10 << 0)
#define SIGSEGV (11 << 0)
#define SIGSYS (12 << 0)
#define SIGPIPE (13 << 0)
#define SIGALRM (14 << 0)
#define SIGTERM (15 << 0)
#define SIGUSR1 (16 << 0)
#define SIGUSR2 (17 << 0)
#define SIGCHLD (18 << 0)
#define SIGPWR (19 << 0)
#define SIGWINCH (20 << 0)
#define SIGURG (21 << 0)
#define SIGPOLL (22 << 0)
#define SIGSTOP (23 << 0)
#define SIGTSTP (24 << 0)
#define SIGCONT (25 << 0)
#define SIGTTIN (26 << 0)
#define SIGTTOU (27 << 0)
#define SIGVTALRM (28 << 0)
#define SIGPROF (29 << 0)
#define SIGXCPU (30 << 0)
#define SIGXFSZ (31 << 0)
#define SIGRTMIN (32 << 0)
#define SIGRTMAX (63 << 0)

#define SIG_BLOCK (0 << 0)
#define SIG_SETMASK (1 << 0)
#define SIG_UNBLOCK (2 << 0)

#define _SET_O_MODE(value) (((value) & 0b111) << 0)
#define _GET_O_MODE(value) ((int)(((value) >> 0) & 0b111))
#define O_APPEND (1 << 3)
#define O_CLOEXEC (1 << 4)
#define O_CLOFORK (1 << 5)
#define O_CREAT (1 << 6)
#define O_DIRECTORY (1 << 7)
#define O_EXCL (1 << 8)
#define O_NOCTTY (1 << 9)
#define O_NOFOLLOW (1 << 10)
#define O_NONBLOCK (1 << 11)
#define O_TRUNC (1 << 12)
#define O_TTY_INIT (1 << 13)

typedef unsigned int mode_t;

#define _SET_S_IOTHER(value) (((value) & 0b111) << 0)
#define _GET_S_IOTHER(value) ((int)(((value) >> 0) & 0b111))
#define _SET_S_IGROUP(value) (((value) & 0b111) << 3)
#define _GET_S_IGROUP(value) ((int)(((value) >> 3) & 0b111))
#define _SET_S_IUSER(value) (((value) & 0b111) << 6)
#define _GET_S_IUSER(value) ((int)(((value) >> 6) & 0b111))
#define S_ISVTX (1 << 9)
#define S_ISGID (1 << 10)
#define S_ISUID (1 << 11)

#define S_I_PERM_EXECUTE (1 << 0)
#define S_I_PERM_WRITE (1 << 1)
#define S_I_PERM_READ (1 << 2)

#define O_EXEC (0 << 0)
#define O_RDONLY (1 << 0)
#define O_RDWR (2 << 0)
#define O_SEARCH (3 << 0)
#define O_WRONLY (4 << 0)

#define BUS_ADRALN (1 << 0)
#define BUS_ADRERR (2 << 0)
#define BUS_OBJERR (3 << 0)

#define SEGV_MAPERR (1 << 0)
#define SEGV_ACCERR (2 << 0)

#define ILL_ILLOPC (1 << 0)
#define ILL_ILLOPN (2 << 0)
#define ILL_ILLADR (3 << 0)
#define ILL_ILLTRP (4 << 0)
#define ILL_PRVOPC (5 << 0)
#define ILL_PRVREG (6 << 0)
#define ILL_COPROC (7 << 0)
#define ILL_BADSTK (8 << 0)

#define _SET_W_TYPE(value) (((value) & 0b11111111) << 0)
#define _GET_W_TYPE(value) ((int)(((value) >> 0) & 0b11111111))
#define _SET_W_VALUE(value) (((value) & 0b11111111) << 8)
#define _GET_W_VALUE(value) ((unsigned char)(((value) >> 8) & 0b11111111))

#define WT_EXITED (1 << 0)
#define WT_STOPPED (2 << 0)
#define WT_CONTINUED (3 << 0)
#define WT_SIGNALED (4 << 0)

#define X_OK 1
#define W_OK 2
#define R_OK 4

typedef struct __mmap_params {
	void *NULLABLE addr;
	size_t len;
	int prot;
	int flags;
	int32_t fildes;
	off_t off;
} __mmap_params_t;

typedef struct shadokos_location_s {
        int fd;
        const char *path;
} shadokos_location_t;



#endif