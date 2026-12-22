const tty = @import("../tty/tty.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const FileSet = @import("../task/file_set.zig");
pub const Id = 72;
const TaskIo = @import("../task/io.zig");

pub fn do(location : TaskIo.Location, buf: [*]align(1) u8, len: usize) !usize {
    const inode = try scheduler.get_current_task().io().resolve(location);
    defer inode.release();
    if (inode.type_specific != .Link) {
        return error.EINVAL;
    }
    const link = inode.type_specific.Link;
    const copy_len = @min(link.len, len);
    @memcpy(buf[0..copy_len], link[0..copy_len]);
    return link.len;
}
