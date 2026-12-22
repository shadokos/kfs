const std = @import("std");
pub const Id = 67;
const Errno = @import("../errno.zig").Errno;
const vfs = @import("../fs/vfs.zig");
const TNode = @import("../fs/tnode.zig");
const INode = @import("../fs/inode.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const TaskIo = @import("../task/io.zig");

const Mode = @import("open.zig").Mode;

pub fn do(location1 : TaskIo.Location, location2 : TaskIo.Location) Errno!void {
    const create_target = try scheduler.get_current_task().io().resolve_create(location2);
    defer create_target.tnode.release();

    const inode = try scheduler.get_current_task().io().resolve(location1);
    defer inode.release();

    if (create_target.tnode.lookup(create_target.name)) |existing| {
        existing.release();
        return Errno.EEXIST;
    }

    if (inode.superblock != create_target.tnode.inode.superblock) {
        return Errno.EXDEV;
    }

    try create_target.tnode.inode.link(create_target.name, inode);
}
