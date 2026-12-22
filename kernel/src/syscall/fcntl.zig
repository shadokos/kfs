const std = @import("std");
pub const Id = 54;
const Errno = @import("../errno.zig").Errno;
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const FileSet = @import("../task/file_set.zig");
const vfs = @import("../fs/vfs.zig");
const Abi = @import("../abi.zig");

pub const Cmd = enum(usize) {
    DupFd,
    DupFdCloexec,
    DupFdCloFork,
    GetFd,
    SetFd,
    // GetFl,
    // SetFl,
    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{
        .prefix = "F_",
        .namer = .Upper,
    } });
};

// pub const Arg = extern union {
//     DupFd : FileSet.Fd,
//     DupFdCloexec : FileSet.Fd,
//     GetFd : void,
//     SetFd : FileSet.FileDescriptorFlag,
// };

pub fn do(fd: FileSet.Fd, cmd: Cmd, arg: usize) !usize {
    const task = scheduler.get_current_task();
    switch (cmd) {
        .DupFd, .DupFdCloexec, .DupFdCloFork => {
            const file = try task.files.get(fd);
            const ret: usize = @intCast(@as(c_int, @bitCast(try task.files.add(
                file.get_ref(),
                .wrap(arg),
                .{
                    .close_on_exec = cmd == .DupFdCloexec,
                    .close_on_fork = cmd == .DupFdCloFork,
                },
            ))));
            return ret;
        },
        .GetFd => {
            const flags = try task.files.get_flags(fd);
            return @intCast(@as(u2, @bitCast(flags)));
        },
        .SetFd => {
            try task.files.set_flags(fd, @bitCast(@as(u2, @truncate(arg))));
            return 0;
        },
    }
}
