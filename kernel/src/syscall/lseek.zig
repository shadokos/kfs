const tty = @import("../tty/tty.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const FileSet = @import("../task/file_set.zig");
const Abi = @import("../abi.zig");
const File = @import("../fs/file.zig");
pub const Id = 71;

pub fn do(fd: FileSet.Fd, off : File.Off, whence : File.Seek) @import("../errno.zig").Errno!i32 {
    const file = try scheduler.get_current_task().files.get(fd);

    return @intCast(try file.seek(off, whence));
}
