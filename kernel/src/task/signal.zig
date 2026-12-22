const std = @import("std");
const task = @import("task.zig");
const TaskDescriptor = task.TaskDescriptor;
const scheduler = @import("scheduler.zig");
const task_set = @import("task_set.zig");
const paging = @import("../memory/paging.zig");
const Monostate = @import("../misc/monostate.zig").Monostate;
const Cache = @import("../memory/object_allocators/slab/cache.zig").Cache;
const globalCache = &@import("../memory.zig").globalCache;
const Errno = @import("../errno.zig").Errno;
const Mutex = @import("semaphore.zig").Mutex;
const logger = std.log.scoped(.signal);
const Abi = @import("../abi.zig");

pub const DefaultAction = enum {
    Ignore,
    Terminate,
    Stop,
    Continue,
};

pub const Handler = *allowzero const fn (c_int) callconv(.c) void;
pub const SigactionHandler = *allowzero const fn (c_int, *Siginfo, *void) callconv(.c) void;
pub const SIG_DFL: Handler = @ptrFromInt(0);
pub const SIG_IGN: Handler = @ptrFromInt(1);

// ids according to the system V i386 ABI
pub const Id = enum(u32) {
    SIGHUP = 1,
    SIGINT = 2,
    SIGQUIT = 3,
    SIGILL = 4,
    SIGTRAP = 5,
    SIGABRT = 6,
    SIGEMT = 7,
    SIGFPE = 8,
    SIGKILL = 9,
    SIGBUS = 10,
    SIGSEGV = 11,
    SIGSYS = 12,
    SIGPIPE = 13,
    SIGALRM = 14,
    SIGTERM = 15,
    SIGUSR1 = 16,
    SIGUSR2 = 17,
    SIGCHLD = 18,
    SIGPWR = 19,
    SIGWINCH = 20,
    SIGURG = 21,
    SIGPOLL = 22,
    SIGSTOP = 23,
    SIGTSTP = 24,
    SIGCONT = 25,
    SIGTTIN = 26,
    SIGTTOU = 27,
    SIGVTALRM = 28,
    SIGPROF = 29,
    SIGXCPU = 30,
    SIGXFSZ = 31,
    SIGRT0 = 32,
    SIGRT1 = 33,
    SIGRT2 = 34,
    SIGRT3 = 35,
    SIGRT4 = 36,
    SIGRT5 = 37,
    SIGRT6 = 38,
    SIGRT7 = 39,
    SIGRT8 = 40,
    SIGRT9 = 41,
    SIGRT10 = 42,
    SIGRT11 = 43,
    SIGRT12 = 44,
    SIGRT13 = 45,
    SIGRT14 = 46,
    SIGRT15 = 47,
    SIGRT16 = 48,
    SIGRT17 = 49,
    SIGRT18 = 50,
    SIGRT19 = 51,
    SIGRT20 = 52,
    SIGRT21 = 53,
    SIGRT22 = 54,
    SIGRT23 = 55,
    SIGRT24 = 56,
    SIGRT25 = 57,
    SIGRT26 = 58,
    SIGRT27 = 59,
    SIGRT28 = 60,
    SIGRT29 = 61,
    SIGRT30 = 62,
    SIGRT31 = 63,
    pub const SIGRTMIN = @This().SIGRT0;
    pub const SIGRTMAX = @This().SIGRT31;
    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{ .namer = .Raw } });
};

pub const Ill = enum(i32) {
    ILLOPC = 1,
    ILLOPN = 2,
    ILLADR = 3,
    ILLTRP = 4,
    PRVOPC = 5,
    PRVREG = 6,
    COPROC = 7,
    BADSTK = 8,
    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{ .prefix = "ILL_", .namer = .Raw } });
};

pub const Fpe = enum(i32) {
    INTDIV = 1,
    INTOVF = 2,
    FLTDIV = 3,
    FLTOVF = 4,
    FLTUND = 5,
    FLTRES = 6,
    FLTINV = 7,
    FLTSUB = 8,
};

pub const Segv = enum(i32) {
    MAPERR = 1,
    ACCERR = 2,

    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{ .prefix = "SEGV_", .namer = .Raw } });
};
pub const Bus = enum(i32) {
    ADRALN = 1,
    ADRERR = 2,
    OBJERR = 3,

    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{ .prefix = "BUS_", .namer = .Raw } });
};
pub const Trap = enum(i32) { BRKPT = 1, TRACE = 2 };

pub const Cause = union(enum) {
    user: Id,
    kernel: Id,
    ill: Ill,
    fpe: Fpe,
    segv: Segv,
    bus: Bus,
    trap: Trap,

    pub fn signo(self: Cause) Id {
        return switch (self) {
            .user, .kernel => |id| id,
            .ill => .SIGILL,
            .fpe => .SIGFPE,
            .segv => .SIGSEGV,
            .bus => .SIGBUS,
            .trap => .SIGTRAP,
        };
    }

    pub fn code(self: Cause) i32 {
        return switch (self) {
            .user => 0,
            .kernel => 0x80,
            inline .ill, .fpe, .segv, .bus, .trap => |c| @intFromEnum(c),
        };
    }
};

pub const Siginfo = extern struct {
    signo: Signo = Signo.invalid,
    code: i32 = undefined,
    errno: u32 = undefined,
    pid: TaskDescriptor.Pid = undefined, // todo pid type
    // si_ui
    addr: paging.VirtualPtr = undefined,
    status: u32 = undefined,
    // si_value : sigval

    pub fn init(cause: Cause) Siginfo {
        return .{
            .signo = Signo.make(cause.signo()),
            .code = cause.code(),
        };
    }

    pub const Signo = packed union {
        valid: Id,
        null: Monostate(u32, 0),
        pub const invalid = @This(){ .null = .{} };
        pub fn make(id: Id) @This() {
            return .{ .valid = id };
        }
        pub fn unwrap(self: @This()) Id {
            return if (@as(u32, @bitCast(self)) == 0) @panic("invalid signo") else self.valid;
        }
        pub fn safeUnwrap(self: @This()) ?Id {
            return if (@as(u32, @bitCast(self)) == 0) null else self.valid;
        }
    };

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "siginfo_s",
        .typedef = "siginfo_t",
        .prefix = "si_",
    } });
};

pub const SigSet = extern struct {
    // gnagnagna la mlibc est generique mais tu dois quand meme definir bitset avec un membre sig qui est un tableau
    sig: [1]u32,

    const Self = @This();

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "sigset_s",
        .typedef = "sigset_t",
        .prefix = "__",
    } });

    pub const Empty: @This() = .{ .sig = [1]u32{0} };

    pub fn init(list: []const Id) Self {
        var ret: Self = .Empty;
        for (list) |id| {
            ret.set(id);
        }
        return ret;
    }

    pub fn set(self: *Self, sig: Id) void {
        self.sig[0] |= @as(u32, 1) << @as(u5, @truncate(@intFromEnum(sig)));
    }
    pub fn clear(self: *Self, sig: Id) void {
        self.sig[0] &= ~(@as(u32, 1) << @as(u5, @truncate(@intFromEnum(sig))));
    }
    pub fn @"union"(l: Self, r: Self) Self {
        return .{ .sig = [1]u32{l.sig[0] | r.sig[0]} };
    }
    pub fn mask(original: Self, m: Self) Self {
        return .{ .sig = [1]u32{original.sig[0] & ~m.sig[0]} };
    }
    pub fn is_empty(self: Self) bool {
        return self.sig[0] == 0;
    }
    pub fn is_set(self: Self, sig: Id) bool {
        return self.sig[0] & (@as(u32, 1) << @as(u5, @truncate(@intFromEnum(sig)))) != 0;
    }
    pub fn first_set(self: Self) ?Id {
        return if (self.is_empty()) null else @enumFromInt(@ctz(self.sig[0]));
    }
};

pub const Sigaction = extern struct {
    handler: Handler = SIG_DFL,
    sigaction: SigactionHandler = undefined,
    mask: SigSet = .Empty,
    flags: packed struct(u32) {
        NoCldStop: bool = false, // todo: implement this option
        // SA_ONSTACK, : bool = false,
        ResetHand: bool = false, // todo: implement this option
        Restart: bool = false, // todo: implement this option
        Siginfo: bool = false,
        // SA_NOCLDWAIT : bool = false,
        NoDefer: bool = false, // todo
        // SS_ONSTACK : bool = false,
        // SS_DISABLE : bool = false,
        // MINSIGSTKSZ : bool = false,
        // SIGSTKSZ : bool = false,
        _unused: u27 = 0,
        pub const abi = Abi.Make(@This(), .{ .orable = .{ .prefix = "SA_", .namer = .Upper } });
    } = .{},

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "sigaction",
        .prefix = "sa_",
    } });
};

pub const SignalQueue = struct {
    default_handler: DefaultAction,
    action: Sigaction,
    queue: QueueType = .{},
    ignorable: bool = true,

    const SignalNode = struct {
        node: std.DoublyLinkedList.Node,
        data: Siginfo,
    };
    const QueueType = std.DoublyLinkedList;
    pub var cache: *Cache = undefined;
    const Self = @This();

    pub fn init(default_handler: DefaultAction, ignorable: bool) Self {
        return Self{
            .default_handler = default_handler,
            .action = .{ .handler = SIG_DFL },
            .ignorable = ignorable,
        };
    }

    pub fn init_cache() !void {
        cache = try globalCache.create(
            "signal node",
            @import("../memory.zig").virtually_contiguous_page_allocator.page_allocator(),
            @sizeOf(SignalNode),
            @alignOf(SignalNode),
            3,
        );
    }

    fn is_ignored(self: Self) bool {
        return !self.action.flags.Siginfo and
            (self.action.handler == SIG_IGN or
                (self.action.handler == SIG_DFL and self.default_handler == .Ignore));
    }

    pub fn queue_signal(self: *Self, signal: Siginfo) void {
        if (self.is_ignored()) {
            return;
        }
        const signal_node = cache.allocator().create(SignalNode) catch @panic("out of space");
        signal_node.data = signal;
        self.queue.append(&signal_node.node);
    }

    pub fn pop(self: *Self) ?Siginfo {
        if (self.queue.popFirst()) |node| {
            const signal_node: *SignalNode = @fieldParentPtr("node", node);
            const ret = signal_node.data;
            cache.allocator().destroy(signal_node);
            return ret;
        } else return null;
    }

    pub fn set_action(self: *Self, action: Sigaction) !void {
        if (!self.ignorable)
            return Errno.EINVAL;
        self.action = action;
        if (self.is_ignored()) {
            while (self.queue.len() != 0) {
                _ = self.queue.popFirst();
            }
        }
    }
};

pub const SignalManager = struct {
    queues: [@intFromEnum(Id.SIGRTMAX) + 1]SignalQueue = undefined,
    pending: SigSet = .Empty,
    mutex: Mutex = .{},
    const Self = @This();

    const non_maskable: SigSet = .init(&.{ Id.SIGKILL, Id.SIGSTOP });

    fn init_queue(self: *Self, id: Id, default_action: DefaultAction, ignorable: bool) void {
        self.queues[@intFromEnum(id)] = SignalQueue.init(default_action, ignorable);
    }

    pub fn init() Self {
        var self = Self{};
        self.init_queue(.SIGABRT, .Terminate, true);
        self.init_queue(.SIGALRM, .Terminate, true);
        self.init_queue(.SIGBUS, .Terminate, true);
        self.init_queue(.SIGCHLD, .Ignore, true);
        self.init_queue(.SIGCONT, .Continue, true);
        self.init_queue(.SIGFPE, .Terminate, true);
        self.init_queue(.SIGHUP, .Terminate, true);
        self.init_queue(.SIGILL, .Terminate, false);
        self.init_queue(.SIGINT, .Terminate, true);
        self.init_queue(.SIGKILL, .Terminate, false);
        self.init_queue(.SIGPIPE, .Terminate, true);
        self.init_queue(.SIGQUIT, .Terminate, true);
        self.init_queue(.SIGSEGV, .Terminate, true);
        self.init_queue(.SIGSTOP, .Stop, false);
        self.init_queue(.SIGTERM, .Terminate, true);
        self.init_queue(.SIGTSTP, .Stop, true);
        self.init_queue(.SIGTTIN, .Stop, true);
        self.init_queue(.SIGTTOU, .Stop, true);
        self.init_queue(.SIGUSR1, .Terminate, true);
        self.init_queue(.SIGUSR2, .Terminate, true);
        self.init_queue(.SIGPOLL, .Terminate, true);
        self.init_queue(.SIGPROF, .Terminate, true);
        self.init_queue(.SIGSYS, .Terminate, true);
        self.init_queue(.SIGTRAP, .Terminate, true);
        self.init_queue(.SIGURG, .Ignore, true);
        self.init_queue(.SIGVTALRM, .Terminate, true);
        self.init_queue(.SIGXCPU, .Terminate, true);
        self.init_queue(.SIGXFSZ, .Terminate, true);
        for (@intFromEnum(Id.SIGRTMIN)..@intFromEnum(Id.SIGRTMAX)) |id| {
            self.init_queue(@enumFromInt(id), .Ignore, true);
        }
        return self;
    }

    pub fn change_action(self: *Self, id: Id, action: Sigaction) !void {
        self.mutex.acquire();
        defer self.mutex.release();

        return self.queues[@intFromEnum(id)].set_action(action);
    }

    pub fn get_action(self: Self, id: Id) Sigaction {
        return self.queues[@intFromEnum(id)].action;
    }

    pub fn get_defaultAction(self: Self, id: Id) DefaultAction {
        return self.queues[@intFromEnum(id)].default_handler;
    }

    pub fn queue_signal(self: *Self, signal: Siginfo) void {
        self.mutex.acquire();
        defer self.mutex.release();

        const index: u32 = @intFromEnum(signal.signo.unwrap());
        if (index > self.queues.len) {
            @panic("todo");
        }
        self.queues[index].queue_signal(signal);
        if (self.queues[index].queue.len() != 0) { // todo: there may be a better way to do this
            self.pending.set(@enumFromInt(index));
        }
    }

    /// Throw away everything queued for a signal, POSIX 2.4.3.
    pub fn discard(self: *Self, id: Id) void {
        self.mutex.acquire();
        defer self.mutex.release();

        const index: u32 = @intFromEnum(id);
        while (self.queues[index].pop()) |_| {}
        self.pending.clear(id);
    }

    /// The signal a blocking call would be interrupted by, without consuming it.
    pub fn peek_pending(self: *Self, mask: SigSet) ?Id {
        self.mutex.acquire();
        defer self.mutex.release();

        const real_mask: SigSet = mask.mask(non_maskable);
        const masked = self.pending.mask(real_mask);
        return masked.first_set();
    }

    pub fn get_pending_signal(self: *Self, mask: SigSet) ?Siginfo {
        self.mutex.acquire();
        defer self.mutex.release();

        const real_mask: SigSet = mask.mask(non_maskable);
        const masked = self.pending.mask(real_mask);
        if (masked.first_set()) |sig| {
            const q = &self.queues[@intFromEnum(sig)];
            if (q.pop()) |s| {
                if (q.queue.len() == 0) {
                    self.pending.clear(sig);
                }
                return s;
            } else unreachable;
        }
        return null;
    }

    pub fn has_pending(self: Self) bool {
        return self.pending != 0;
    }
};
