const std = @import("std");
pub const Id = 75;
const Errno = @import("../errno.zig").Errno;
const vfs = @import("../fs/vfs.zig");
const TNode = @import("../fs/tnode.zig");
const INode = @import("../fs/inode.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const TaskIo = @import("../task/io.zig");

pub fn do(location: TaskIo.Location, uid : TaskDescriptor.Uid, gid : TaskDescriptor.Gid) Errno!void {
    const task : *TaskDescriptor = scheduler.get_current_task();
    const inode = try task.io().resolve_final(location);
    defer inode.release();


    // todo: not posix.

    if (uid != .Invalid) {
        if (task.euid != .Root) {
            return error.EPERM;
        }
        inode.uid = uid;
    }
    if (gid != .Invalid) {
        if (task.euid != inode.uid and task.euid != .Root and inode.gid != task.gid) {
            return error.EPERM;
        }
        inode.gid = gid;
    }
}
