const std = @import("std");
pub const Id = 57;
const Errno = @import("../errno.zig").Errno;
const vfs = @import("../fs/vfs.zig");
const Inode = @import("../fs/inode.zig");
const Superblock = @import("../fs/superblock.zig");
const Off = @import("../fs/file.zig").Off;
const scheduler = @import("../task/scheduler.zig");
const dev_t = @import("../device//types.zig").dev_t;
const Abi = @import("../abi.zig");
const Task = @import("../task/task.zig").TaskDescriptor;
const TaskIo = @import("../task/io.zig");

pub const TimeSpec = extern struct {
    sec: u64, // todo: time_t
    nsecs: c_long,
    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "timespec",
        .prefix = "tv_",
    } });
};

pub const Stat = extern struct {
    dev: dev_t, // Device ID of device containing file.
    ino: Inode.Ino, // File serial number.
    mode: Inode.Mode, // Mode of file (see below).
    nlink: usize, // nlink_t,         // Number of hard links to the file.
    uid: Task.Uid, // uid_t,             // User ID of file.
    gid: Task.Gid, // gid_t,             // Group ID of file.
    rdev: dev_t,
    size: i64, // off_t,            // For regular files, the file size in bytes.
    atim: TimeSpec, // Last data access timestamp.
    mtim: TimeSpec, // Last data modification timestamp.
    ctim: TimeSpec, // Last file status change timestamp.
    blksize: Superblock.BlockSize,
    blocks: Superblock.BlockCount,

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "stat",
        .prefix = "st_",
    } });
};

pub const Flags = packed struct(u8) {
    symlink_nofollow: bool = false,
    _: u7,

    pub const abi = Abi.Make(@This(), .{ .orable = .{
        .prefix = "AT_",
        .namer = .Upper,
    } });
};

// todo: should be Off
pub fn do(location : TaskIo.Location, dst: *Stat, flags: Flags) !void {
    const inode = if (flags.symlink_nofollow) try scheduler.get_current_task().io().resolve(location) else try scheduler.get_current_task().io().resolve_final(location);
    defer inode.release();

    dst.* = .{
        .dev = if (inode.superblock.partition) |p| p.devt else .{.minor = 0, .major = 0},
        .gid = inode.gid,
        .ino = inode.ino,
        .uid = inode.uid,
        .mode = inode.mode,
        .nlink = inode.hard_links,
        .size = @intCast(inode.size),
        .atim = undefined,
        .mtim = undefined,
        .ctim = undefined,
        .blksize = inode.superblock.block_size,
        .blocks = inode.blocks,
        .rdev = switch (inode.type_specific) {
            .Block => |dev| dev,
            .Character => |dev| dev,
            else => undefined,
        },
    };
}
