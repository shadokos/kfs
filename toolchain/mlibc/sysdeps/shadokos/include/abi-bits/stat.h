#ifndef _ABIBITS_STAT_H
#define _ABIBITS_STAT_H

#include "abi-bits/abi.h"
#include <abi-bits/uid_t.h>
#include <abi-bits/gid_t.h>
#include <bits/off_t.h>
#include <abi-bits/mode_t.h>
#include <abi-bits/dev_t.h>
#include <abi-bits/ino_t.h>
#include <abi-bits/blksize_t.h>
#include <abi-bits/blkcnt_t.h>
#include <abi-bits/nlink_t.h>
#include <bits/ansi/time_t.h>
#include <bits/ansi/timespec.h>
#include <stdint.h>

#define S_IFMT 0x0F000
#define S_IFBLK 0x06000
#define S_IFCHR 0x02000
#define S_IFIFO 0x01000
#define S_IFREG 0x08000
#define S_IFDIR 0x04000
#define S_IFLNK 0x0A000
#define S_IFSOCK 0x0C000

#define S_IRWXU _SET_S_IUSER(S_I_PERM_EXECUTE | S_I_PERM_READ | S_I_PERM_WRITE)
#define S_IRUSR _SET_S_IUSER(S_I_PERM_READ)
#define S_IWUSR _SET_S_IUSER(S_I_PERM_WRITE)
#define S_IXUSR _SET_S_IUSER(S_I_PERM_EXECUTE)
#define S_IRWXG _SET_S_IGROUP(S_I_PERM_EXECUTE | S_I_PERM_READ | S_I_PERM_WRITE)
#define S_IRGRP _SET_S_IGROUP(S_I_PERM_READ)
#define S_IWGRP _SET_S_IGROUP(S_I_PERM_WRITE)
#define S_IXGRP _SET_S_IGROUP(S_I_PERM_EXECUTE)
#define S_IRWXO _SET_S_IOTHER(S_I_PERM_EXECUTE | S_I_PERM_READ | S_I_PERM_WRITE)
#define S_IROTH _SET_S_IOTHER(S_I_PERM_READ)
#define S_IWOTH _SET_S_IOTHER(S_I_PERM_WRITE)
#define S_IXOTH _SET_S_IOTHER(S_I_PERM_EXECUTE)


#define S_IREAD  S_IRUSR
#define S_IWRITE S_IWUSR
#define S_IEXEC  S_IXUSR

#ifdef __cplusplus
extern "C" {
#endif



#if defined(_DEFAULT_SOURCE) || defined(_LARGEFILE64_SOURCE)
#define stat64 stat
#endif

#ifdef __cplusplus
}
#endif

#endif /* _ABIBITS_STAT_H */
