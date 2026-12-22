const std = @import("std");
const vfs = @import("../fs/vfs.zig");
const Inode = @import("../fs/inode.zig");
const scheduler = @import("../task/scheduler.zig");
const Task = @import("../task/task.zig").TaskDescriptor;
const Abi = @import("../abi.zig");

pub const Id = 70;

pub const Mode = packed struct(c_int) {
    xOk : bool = false,
    wOk : bool = false,
    rOk : bool = false,
    _ : u29 = undefined,
    pub const abi = Abi.Make(@This(), .{ .orable = .{
        .prefix = "",
    } });
};

fn check(inode : *Inode, task : *Task, comptime access : []const u8) bool {
    const is_privileged = task.euid == .Root;
    return @field(inode.mode.other, access) or
        (@field(inode.mode.owner, access) and (is_privileged or task.euid == inode.uid)) or
        (@field(inode.mode.group, access) and (is_privileged or task.egid == inode.gid));
}

pub fn do(path: [*:0]const u8, mode : Mode) !void {
    const tnode = try vfs.resolve_final(std.mem.span(path));
    defer tnode.release();
    const inode = tnode.inode.get_ref();
    defer inode.release();
    const task = scheduler.get_current_task();
    if (!((!mode.rOk or check(inode, task, "read")) and
        (!mode.wOk or check(inode, task, "write")) and
        (!mode.xOk or check(inode, task, "execute")))) {
        return error.EINVAL;
    }
}
