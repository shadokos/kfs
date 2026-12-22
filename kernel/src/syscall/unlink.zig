const std = @import("std");
pub const Id = 73;
const Errno = @import("../errno.zig").Errno;
const vfs = @import("../fs/vfs.zig");
const TNode = @import("../fs/tnode.zig");
const INode = @import("../fs/inode.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const TaskIo = @import("../task/io.zig");

const Mode = @import("open.zig").Mode;

pub fn do(location : TaskIo.Location, dir : bool) Errno!void {
    const create_target = try scheduler.get_current_task().io().resolve_create(location);
    defer create_target.tnode.release();

    if (dir) @panic("remove dir not implemented");

    try create_target.tnode.inode.unlink(create_target.name);
}
