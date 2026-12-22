#include <abi-bits/errno.h>
#include <abi-bits/vm-flags.h>
#include <bits/ensure.h>
#include <bits/syscall.h>
#include <mlibc/all-sysdeps.hpp>
#include <stdint.h>
#include <string.h>
#include <array>
#include <tuple>

#include "include/abi-bits/fcntl.h"

namespace {

typedef size_t reg;

template <size_t n, typename Indx = std::make_index_sequence<n>>
long sc_internal(std::array<reg, n> converted) {
    return [&]<std::size_t... I>(std::index_sequence<I...>) -> long {
		std::array<size_t, 7> params{converted[I]...};
    	return [&]<std::size_t... J>(std::index_sequence<J...>) -> long {
			return __shadokos_syscall(params[J]...);
    	}(std::make_index_sequence<7>{});
    }(std::make_index_sequence<n>{});
}

template <size_t n, typename Indx = std::make_index_sequence<n>, typename Current, typename SizeIndx = std::make_index_sequence<sizeof(Current) / sizeof(reg) + !!(sizeof(Current) % sizeof(reg))>, typename... Args>
long sc_internal(std::array<reg, n> converted, Current current, Args... args) {
    return [&]<std::size_t... I>(std::index_sequence<I...>) -> long {
    return [&]<std::size_t... B>(std::index_sequence<B...>) -> long {
        return sc_internal(std::array<reg, n + sizeof...(B)>{converted[I]..., ((reg*)(&current))[sizeof...(B) - B - 1]...}, args...);
    }(SizeIndx{});
    }(Indx{});
}

template <typename... Args>
long sc(size_t sys_id, Args... args) {
	return sc_internal(std::array<reg, 1>{sys_id}, args...);
}

/* Only [-4095, -1] is an error: user addresses stay below 0xc0000000, so a
 * negative-looking mmap result is a valid pointer, not an errno. */
inline int sc_error(long r) {
	if (static_cast<unsigned long>(r) > static_cast<unsigned long>(-4096L))
		return static_cast<int>(-r);
	return 0;
}

constexpr long kMapAnonymous = 1 << 0;
constexpr long kMapPrivate = 0b01 << 1;
constexpr long kMapShared = 0b10 << 1;
constexpr long kMapFixed = 1 << 3;
constexpr long kMapNoreplace = 1 << 4;

long translate_map_flags(int flags) {
	long out = (flags & MAP_SHARED) ? kMapShared : kMapPrivate;
	if (flags & MAP_ANONYMOUS)
		out |= kMapAnonymous;
	if (flags & MAP_FIXED)
		out |= kMapFixed;
	return out;
}

} // namespace

namespace mlibc {
	void Sysdeps<Exit>::operator()(int status) {
		sc(SYS_EXIT, status);
		__builtin_unreachable();
	}

	void Sysdeps<LibcLog>::operator()(const char *msg) {
		sc(SYS_WRITE, 2, msg, strlen(msg));
		sc(SYS_WRITE, 2, "\n", 1);
	}

	void Sysdeps<LibcPanic>::operator()() {
		sysdep<LibcLog>("!!! mlibc panic !!!");
		sysdep<Exit>(-1);
		__builtin_trap();
	}

	int Sysdeps<Isatty>::operator()(int fd) {
		auto ret = sc(SYS_IOCTL, fd, 1, NULL);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Write>::operator()(int fd, void const *buf, size_t size, ssize_t *bytes_written) {
		long r = sc(SYS_WRITE, fd, buf, size);
		if (int e = sc_error(r))
			return e;
		*bytes_written = r;
		return 0;
	}

	int Sysdeps<TcbSet>::operator()(void *pointer) {
		long r = sc(SYS_SET_THREAD_AREA, pointer);
		if (int e = sc_error(r))
			return e;
		return 0;
	}

	int Sysdeps<AnonAllocate>::operator()(size_t size, void **pointer) {
		const __mmap_params_t params = {nullptr, size, PROT_READ | PROT_WRITE, kMapAnonymous | kMapPrivate, -1, 0};
		long r = sc(SYS_MMAP, &params);
		if (int e = sc_error(r))
			return e;
		*pointer = reinterpret_cast<void *>(r);
		return 0;
	}

	int Sysdeps<AnonFree>::operator()(void *pointer, size_t size) {
		return sc_error(sc(SYS_MUNMAP, pointer, size));
	}

	int Sysdeps<VmMap>::operator()(void *hint, size_t size, int prot, int flags, int fd, off_t offset, void **window) {
		const __mmap_params_t params = {hint, size, prot, translate_map_flags(flags), fd, offset};
		long r = sc(SYS_MMAP, &params);
		if (int e = sc_error(r))
			return e;
		*window = reinterpret_cast<void *>(r);
		return 0;
	}

	int Sysdeps<VmUnmap>::operator()(void *pointer, size_t size) {
		return sc_error(sc(SYS_MUNMAP, pointer, size));
	}

	int Sysdeps<VmProtect>::operator()(void *pointer, size_t size, int prot) {
		return sc_error(sc(SYS_MPROTECT, pointer, size, prot));
	}

	int Sysdeps<Seek>::operator()(int fd, off_t off, int whence, off_t *dst) {
		auto ret = sc(SYS_LSEEK, fd, off, whence);
		if (int e = sc_error(ret); e)
			return e;
		*dst = ret;
		return 0;
	}

	int Sysdeps<Close>::operator()(int fd) {
		auto ret = sc(SYS_CLOSE, fd);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Openat>::operator()(int dirfd, const char *path, int flags, mode_t mode, int *result)
	{
		const shadokos_location_t location = {dirfd, path};

		auto ret = sc(SYS_OPEN, location, flags, mode);
		if (int e = sc_error(ret); e)
			return e;
		*result = ret;
		return 0;
	}

	int Sysdeps<Open>::operator()(const char *path, int flags, unsigned int mode, int *result)
	{
		const shadokos_location_t location = {AT_FDCWD, path};

		auto ret = sc(SYS_OPEN, location, flags, mode);
		if (int e = sc_error(ret); e)
			return e;
		*result = ret;
		return 0;
	}

	int Sysdeps<OpenDir>::operator()(const char *path, int *fd) {

		return sysdep<Open>(path, O_DIRECTORY, 0, fd);
	}

	int
	Sysdeps<ReadEntries>::operator()(int handle, void *buffer, size_t max_size, size_t *bytes_read) {
		auto ret = sc(SYS_GETDENTS, handle, (size_t)buffer, (size_t)max_size);
		if (int e = sc_error(ret); e)
			return e;
		*bytes_read = ret;
		return 0;
	}

	int Sysdeps<Read>::operator()(int fd, void *buffer, size_t size, ssize_t *result)
	{
		auto ret = sc(SYS_READ, fd, buffer, size);
		if (int e = sc_error(ret); e)
			return e;
		*result  = ret;
		return 0;
	}

	int Sysdeps<Recvfrom>::operator()(int, void *, size_t, int, struct sockaddr *, socklen_t *, ssize_t *) {
		return ENOSYS;
	}

	int Sysdeps<ClockGet>::operator()(int, time_t *secs, long *nanos) {
		// No clock syscall yet
		*secs = 0;
		*nanos = 0;
		return 0;
	}

	// Single-threaded for now: report a spurious wake-up instead of blocking
	int Sysdeps<FutexWait>::operator()(int *, int, timespec const *) {
		return 0;
	}

	int Sysdeps<FutexWake>::operator()(int *, bool) { return 0; }

	pid_t Sysdeps<GetPid>::operator()() { return sc(SYS_GETPID); }
	pid_t Sysdeps<GetPpid>::operator()() { return sc(SYS_GETPPID); }


    int Sysdeps<GetPgid>::operator()(pid_t pid, pid_t *out) {
    	auto ret = sc(SYS_GETPGID, pid);
    	if (int e = sc_error(ret); e)
    		return e;
    	*out = ret;
    	return 0;
    }

    int Sysdeps<SetPgid>::operator()(pid_t pid, pid_t pgid) {
    	auto ret = sc(SYS_SETPGID, pid, pgid);
    	if (int e = sc_error(ret); e)
    		return e;
    	return 0;
    }

    int Sysdeps<Kill>::operator()(pid_t pid, int sig) {
    	auto ret = sc(SYS_KILL, pid, sig);
    	if (int e = sc_error(ret); e)
    		return e;
    	return 0;
    }

	int Sysdeps<GetCwd>::operator()(char *buf, size_t size) {
		auto ret = sc(SYS_GETCWD, buf, size);
		if (int e = sc_error(ret); e) {
			return e;
		}
		return 0;
	}

	int Sysdeps<Chdir>::operator()(const char *path) {
		auto ret = sc(SYS_CHDIR, path);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Sigaction>::operator()(int signum, const struct sigaction *act,
	struct sigaction *oldact) {
		auto ret = sc(SYS_SIGACTION, signum, act, oldact);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Pipe>::operator()(int *fds, int) {
		auto ret = sc(SYS_PIPE, fds);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Fcntl>::operator()(int fd, int request, va_list args , int *result) {
		size_t arg = 0;
		if (request == F_DUPFD) {
			arg = va_arg(args, size_t);
		}
		auto ret = sc(SYS_FCNTL, fd, request, arg);
		if (int e = sc_error(ret); e)
			return e;
		*result = ret;
		return 0;
	}

	int Sysdeps<Dup>::operator()(int fd, int flags, int *newfd) {
		__ensure(!flags);
		auto ret = sc(SYS_DUP, fd);
		if (int e = sc_error(ret); e)
			return e;
		*newfd = ret;
		return 0;
	}

	int Sysdeps<Dup2>::operator()(int fd, int, int newfd) {
		auto ret = sc(SYS_DUP2, fd, newfd);
		if(int e = sc_error(ret); e)
			return e;
		return 0;
	}


	int Sysdeps<Fork>::operator()(pid_t *child) {
		auto ret = sc(SYS_FORK);
		if (int e = sc_error(ret); e)
			return e;
		*child = ret;
		return 0;
	}

	int Sysdeps<Execve>::operator()(const char *path, char *const argv[], char *const envp[]) {
		shadokos_location_t location = {AT_FDCWD, path};
		auto ret = sc(SYS_EXECVE, location, argv, envp);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Ioctl>::operator()(int fd, unsigned long request, void *arg, int *result) {
		auto ret = sc(SYS_IOCTL, fd, request, arg);
		if (int e = sc_error(ret); e)
			return e;
		if (result)
			*result = ret;
		return 0;
	}

	int Sysdeps<Stat>::operator()(fsfd_target fsfdt, int fd, const char *path, int flags, struct stat *statbuf) {
		shadokos_location_t location = {AT_FDCWD, path};
		switch (fsfdt) {
			case fsfd_target::path:
				location = {AT_FDCWD, path};
				break;
			case fsfd_target::fd:
				location = {AT_EMPTY_PATH | fd, path};;
				break;
			case fsfd_target::fd_path:
				location = {fd, path};
				break;
			default:
				return ENOSYS;
		}
		auto ret = sc(SYS_STAT, location, statbuf, flags);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Waitpid>::operator()(pid_t pid, int *status, int flags, struct rusage *ru, pid_t *ret_pid) {
		__ensure(!ru);
		auto ret = sc(SYS_WAITPID, pid, status, flags);
		if (int e = sc_error(ret); e)
			return e;
		*ret_pid = ret;
		return 0;
	}

	int Sysdeps<Tcgetattr>::operator()(int fd, struct termios *attr) {
		auto ret = sc(SYS_TCGETATTR, fd, attr);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

int Sysdeps<Tcsetattr>::operator()(int fd, int optional_action, const struct termios *attr) {
	auto ret = sc(SYS_TCSETATTR, fd, optional_action, attr);
	if (int e = sc_error(ret); e)
		return e;
	return 0;
}


	// int Sysdeps<Tcsendbreak>::operator()(int fd, int) {
	// 	auto ret = sc(SYS_IOCTL, fd, TCSBRK, 0);
	// 	if (int e = sc_error(ret); e)
	// 		return e;
	// 	return 0;
	// }
	//
	// int Sysdeps<Tcflow>::operator()(int fd, int action) {
	// 	auto ret = sc(SYS_IOCTL, fd, TCXONC, action);
	// 	if (int e = sc_error(ret); e)
	// 		return e;
	// 	return 0;
	// }
	//
	// int Sysdeps<Tcflush>::operator()(int fd, int queue) {
	// 	auto ret = sc(SYS_IOCTL, fd, TCFLSH, queue);
	// 	if (int e = sc_error(ret); e)
	// 		return e;
	// 	return 0;
	// }
	//
	// int Sysdeps<Tcdrain>::operator()(int fd) {
	// 	auto ret = sc(SYS_IOCTL, fd, TCSBRK, 1);
	// 	if (int e = sc_error(ret); e)
	// 		return e;
	// 	return 0;
	// }


	int Sysdeps<SetSid>::operator()(pid_t *sid) {
		auto ret = sc(SYS_SETSID);
		if (int e = sc_error(ret); e)
			return e;
		*sid = ret;
		return 0;
	}

	int Sysdeps<SetUid>::operator()(uid_t id) {
		auto ret = sc(SYS_SETUID, id);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<SetEuid>::operator()(uid_t id) {
		auto ret = sc(SYS_SETEUID, id);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<SetReuid>::operator()(uid_t ruid, uid_t euid) {
		auto ret = sc(SYS_SETREUID, ruid, euid);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<SetResuid>::operator()(uid_t ruid, uid_t euid, uid_t suid) {
		auto ret = sc(SYS_SETRESUID, ruid, euid, suid);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}


	int Sysdeps<SetGid>::operator()(gid_t id) {
		auto ret = sc(SYS_SETGID, id);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<SetEgid>::operator()(gid_t id) {
		auto ret = sc(SYS_SETEGID, id);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<SetRegid>::operator()(gid_t rgid, gid_t egid) {
		auto ret = sc(SYS_SETREGID, rgid, egid);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<SetResgid>::operator()(gid_t rgid, gid_t egid, gid_t sgid) {
		auto ret = sc(SYS_SETRESGID, rgid, egid, sgid);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	uid_t Sysdeps<GetUid>::operator()() {
		uid_t ruid, euid, suid;
		auto ret = sc(SYS_GETRESUID, &ruid, &euid, &suid);
		__ensure(!sc_error(ret));
		return ruid;
	}

	uid_t Sysdeps<GetEuid>::operator()() {
		uid_t ruid, euid, suid;
		auto ret = sc(SYS_GETRESUID, &ruid, &euid, &suid);
		__ensure(!sc_error(ret));
		return euid;
	}

	int Sysdeps<GetResuid>::operator()(uid_t *ruid, uid_t *euid, uid_t *suid) {
		auto ret = sc(SYS_GETRESUID, ruid, euid, suid);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}


	gid_t Sysdeps<GetGid>::operator()() {
		gid_t rgid, egid, sgid;
		auto ret = sc(SYS_GETRESGID, &rgid, &egid, &sgid);
		__ensure(!sc_error(ret));
		return rgid;
	}

	gid_t Sysdeps<GetEgid>::operator()() {
		gid_t rgid, egid, sgid;
		auto ret = sc(SYS_GETRESGID, &rgid, &egid, &sgid);
		__ensure(!sc_error(ret));
		return egid;
	}

	int Sysdeps<GetResgid>::operator()(gid_t *rgid, gid_t *egid, gid_t *sgid) {
		auto ret = sc(SYS_GETRESGID, rgid, egid, sgid);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Link>::operator()(const char *old_path, const char *new_path) {
		shadokos_location_t old_location = {AT_FDCWD, old_path};
		shadokos_location_t new_location = {AT_FDCWD, new_path};
		auto ret = sc(SYS_LINK, old_location, new_location);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Linkat>::operator()(int olddirfd, const char *old_path, int newdirfd, const char *new_path, int flags) {
		shadokos_location_t old_location = {olddirfd, old_path};
		shadokos_location_t new_location = {newdirfd, new_path};
		auto ret = sc(SYS_LINK, old_location, new_location);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

    int Sysdeps<Rmdir>::operator()(const char *path) {
		shadokos_location_t location = {AT_FDCWD, path};
    	auto ret = sc(SYS_UNLINK, location, true);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
    }

    int Sysdeps<Unlinkat>::operator()(int dfd, const char *path, int flags) {
		shadokos_location_t location = {dfd, path};
    	auto ret = sc(SYS_UNLINK, location, flags == AT_REMOVEDIR);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
    }

	int Sysdeps<Symlink>::operator()(const char *target_path, const char *link_path) {
		shadokos_location_t location = {AT_FDCWD, link_path};
		auto ret = sc(SYS_SYMLINK, target_path, location);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Symlinkat>::operator()(const char *target_path, int dirfd, const char *link_path) {
		shadokos_location_t location = {dirfd, link_path};
		auto ret = sc(SYS_SYMLINK, target_path, location);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

	int Sysdeps<Sigprocmask>::operator()(int how, const sigset_t *set, sigset_t *old) {
		auto ret = sc(SYS_SIGPROCMASK, how, set, old);
		if (int e = sc_error(ret); e)
			return e;
		return 0;
	}

    int Sysdeps<Access>::operator()(const char *path, int mode) {
    	auto ret = sc(SYS_ACCESS, path, mode);
    	if (int e = sc_error(ret); e)
    		return e;
    	return 0;
    }

    int Sysdeps<Readlink>::operator()(const char *path, void *buf, size_t bufsiz, ssize_t *len) {
    	shadokos_location_t location = {AT_FDCWD, path};
    	auto ret = sc(SYS_READLINK, location, buf, bufsiz);
    	if (int e = sc_error(ret); e)
    		return e;
    	*len = ret;
		return 0;
    }

    int Sysdeps<Readlinkat>::operator()(int dirfd, const char *path, void *buffer, size_t max_size, ssize_t *length) {
    	shadokos_location_t location = {dirfd, path};
    	auto ret = sc(SYS_READLINK, location, buffer, max_size);
    	if (int e = sc_error(ret); e)
    		return e;
    	*length = ret;
		return 0;
    }

    int Sysdeps<Chmod>::operator()(const char *pathname, mode_t mode) {
    	shadokos_location_t location = {AT_FDCWD, pathname};
    	auto ret = sc(SYS_CHMOD, location, mode);
    	if(int e = sc_error(ret); e)
    		return e;
    	return 0;
    }

    int Sysdeps<Fchmod>::operator()(int fd, mode_t mode) {
    	shadokos_location_t location = {fd | AT_EMPTY_PATH, NULL};
    	auto ret = sc(SYS_CHMOD, location, mode);
    	if(int e = sc_error(ret); e)
    		return e;
    	return 0;
    }

    int Sysdeps<Fchmodat>::operator()(int fd, const char *pathname, mode_t mode, int flags) {
    	shadokos_location_t location = {fd, pathname};
		if (flags & AT_EMPTY_PATH) {
			location.fd |= AT_EMPTY_PATH;
		}
		__ensure(!(flags & ~AT_EMPTY_PATH));

    	auto ret = sc(SYS_CHMOD, location, mode);
    	if(int e = sc_error(ret); e)
    		return e;
    	return 0;
    }

    int Sysdeps<Fchownat>::operator()(int dirfd, const char *pathname, uid_t owner, gid_t group, int flags) {
    	shadokos_location_t location = {dirfd, pathname};
		if (flags & AT_EMPTY_PATH) {
			location.fd |= AT_EMPTY_PATH;
		}
		__ensure(!(flags & ~AT_EMPTY_PATH));
    	auto ret = sc(SYS_CHOWN, location, owner, group);
    	if(int e = sc_error(ret); e)
    		return e;
    	return 0;
    }
}