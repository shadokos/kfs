pub const Id = 69;

const std = @import("std");
const Errno = @import("../errno.zig").Errno;
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const Abi = @import("../abi.zig");
const signal = @import("../task/signal.zig");

pub const Event = enum(c_short) {
    In,
    Rdnorm,
    Rdband,
    Pri,
    Out,
    Wrnorm,
    Wrband,
    Err,
    Hup,
    Nval,
    pub const abi = Abi.Make(@This(), .{ .orable = .{
        .prefix = "POLL",
        .namer = .UpperSnake,
    } });
};

pub const PollFd = extern struct {
    fd : c_int,
    events : Event,
    revents : Event,
    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "pollfd",
        .namer = .UpperSnake,
        .prefix = "",
    } });
};

pub const Nfds = Abi.MakeTypedef(usize, "nfds_t");

pub fn do(fds : [*]PollFd, nfds : Nfds, timeout : c_int) !void {
    const current_task = scheduler.get_current_task();
    const slice = fds[0..nfds];

}

