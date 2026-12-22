const scheduler = @import("../task/scheduler.zig");
const FileSet = @import("../task/file_set.zig");
const termios = @import("../tty/termios.zig");
const control = @import("../tty/ioctl.zig");

pub const Id = 37;

/// `actions` says when the change takes effect, POSIX 11.2. A plain integer,
/// since a value outside the set has to be answered with EINVAL.
pub fn do(fd: FileSet.Fd, actions: control.SetAction, new: *const termios.termios) !void {
    const request: control.Request = switch (actions) {
        .NOW => .TCSETS,
        .DRAIN => .TCSETSW,
        .FLUSH => .TCSETSF,
    };

    const file = try scheduler.get_current_task().files.get(fd);
    _ = try file.ioctl(@intFromEnum(request), @intFromPtr(new));
}
