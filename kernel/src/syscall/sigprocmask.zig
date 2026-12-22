pub const Id = 68;

const std = @import("std");
const Errno = @import("../errno.zig").Errno;
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const Abi = @import("../abi.zig");
const signal = @import("../task/signal.zig");

pub const How = enum(c_int) {
    Block,
    Setmask,
    Unblock,
    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{
        .prefix = "SIG_",
        .namer = .UpperSnake,
    } });
};

pub fn do(how: How, set: ?*const signal.SigSet, oset: ?*signal.SigSet) !void {
    const current_task = scheduler.get_current_task();
    if (oset) |s| {
        s.* = current_task.ucontext.sigmask;
    }
    if (set) |s| {
        switch (how) {
            .Block => current_task.ucontext.sigmask = current_task.ucontext.sigmask.@"union"(s.*),
            .Setmask => current_task.ucontext.sigmask = s.*,
            .Unblock => current_task.ucontext.sigmask = current_task.ucontext.sigmask.mask(s.*),
        }
    }
}
