#pragma once

#include <mlibc/sysdep-signatures.hpp>

namespace mlibc {

struct ShadokosSysdepTags :
	LibcPanic,
	LibcLog,
	Isatty,
	Write,
	TcbSet,
	AnonAllocate,
	AnonFree,
	Seek,
	Exit,
	Close,
	FutexWake,
	FutexWait,
	Read,
	Open,
	Openat,
	VmMap,
	VmUnmap,
	VmProtect,
	ClockGet,
	GetPid,
	GetPpid,
	GetUid,
	GetEuid,
	GetGid,
	GetEgid,
	GetCwd,
	Chdir,
	Sigaction,
	Pipe,
	Fcntl,
	Ioctl,
	Stat,
	Dup2,
	Dup,
	Execve,
	Fork,
	Waitpid,
	Tcgetattr,
	Tcsetattr,
    SetSid,
	GetResgid,
	GetResuid,
	SetRegid,
	SetReuid,
	SetResgid,
	SetResuid,
	SetEgid,
	SetEuid,
	SetGid,
	SetUid,
	Link,
	Linkat,
	Symlink,
	Symlinkat,
	Sigprocmask,
	OpenDir,
	ReadEntries,
	Access,
	Readlink,
	Readlinkat,
	Rmdir,
	Unlinkat,
	Kill,
	Chmod,
	Fchmodat,
	Fchmod,
	Fchownat,
	SetPgid,
GetPgid,
	// todo:
	// SigProcMask,
	// Utimensat,
	// Sleep,
	// Unlinkat,
	// Mkfifoat,
	// Mkdir,
	// Rename,
	// Poll,
    // Tcdrain,
    // Tcflush,
    // Tcflow,
    // Tcsendbreak,
	// Not implemented (ENOSYS), but the posix/bsd sources dispatch to
	// them at compile time so the tags have to exist.
	Recvfrom
{};

template<typename Tag>
using Sysdeps = SysdepOf<ShadokosSysdepTags, Tag>;

struct SysdepTraits {
	static constexpr bool usesRtNetlink = false;
};

} // namespace mlibc
