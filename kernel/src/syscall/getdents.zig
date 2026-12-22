const tty = @import("../tty/tty.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const FileSet = @import("../task/file_set.zig");
const Inode = @import("../fs/inode.zig");
const std = @import("std");
const Abi = @import("../abi.zig");

pub const Id = 69;

pub const DirEnt = extern struct {
    ino: Inode.Ino,
    off: usize,
    reclen: u16,
    type: Type,
    name: [0:0]i8,

    pub const Type = enum(u8) {
        Unknown,
        Blk,
        Chr,
        Dir,
        Fifo,
        Lnk,
        Reg,
        Sock,
        pub const abi = Abi.Make(@This(), .{ .@"enum" = .{
            .prefix = "DT_",
            .subtype = u8,
        } });
    };

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "posix_dent",
        .prefix = "d_",
    } });
};

pub fn do(fd: FileSet.Fd, buf: [*]align(@alignOf(DirEnt)) u8, nbytes: usize) !usize {
    const file = try scheduler.get_current_task().files.get(fd);
    var vfs_dirent: @import("../fs/file.zig").DirEnt = undefined;
    var slice = buf[0..nbytes];
    while (slice.len >= (@sizeOf(DirEnt) + 256) and try file.readdir(&vfs_dirent)) {
        const current: *DirEnt = @ptrCast(slice.ptr);
        current.ino = vfs_dirent.inode;
        current.type = switch (vfs_dirent.type) {
            .Block => .Blk,
            .Character => .Chr,
            .Directory => .Dir,
            .Fifo => .Fifo,
            .Link => .Lnk,
            .Regular => .Reg,
            .Socket => .Sock,
        };
        const name_slice: []u8 = @as([*]u8, @ptrCast(&current.name))[0 .. vfs_dirent.name_len + 1];
        @memcpy(name_slice[0..vfs_dirent.name_len], vfs_dirent.name[0..vfs_dirent.name_len]);
        name_slice[vfs_dirent.name_len] = 0;
        current.reclen = std.mem.alignForward(u16, @intCast(@sizeOf(DirEnt) + name_slice.len), @alignOf(DirEnt));
        slice = @alignCast(slice[current.reclen..]);
    }
    return nbytes - slice.len;
}
