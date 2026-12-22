const std = @import("std");
pub const Id = 23;
const Errno = @import("../errno.zig").Errno;
const vfs = @import("../fs/vfs.zig");
const TNode = @import("../fs/tnode.zig");
const INode = @import("../fs/inode.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const TaskIo = @import("../task/io.zig");

const Mode = @import("open.zig").Mode;

pub fn do(path1: [*:0]const u8, location: TaskIo.Location) Errno!void {
    const tnode = try scheduler.get_current_task().io().create(location, .{}, .{ .Link = std.mem.span(path1) }, true);
    tnode.release();
}
