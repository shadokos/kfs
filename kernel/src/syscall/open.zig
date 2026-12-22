const std = @import("std");
pub const Id = 18;
const Errno = @import("../errno.zig").Errno;
const vfs = @import("../fs/vfs.zig");
const TNode = @import("../fs/tnode.zig");
const INode = @import("../fs/inode.zig");
const scheduler = @import("../task/scheduler.zig");
const TaskDescriptor = @import("../task/task.zig").TaskDescriptor;
const TaskIo = @import("../task/io.zig");
const FileSet = @import("../task/file_set.zig");
const Abi = @import("../abi.zig");

pub const Flags = packed struct(u32) {
    openMode: OpenMode,
    append: bool = false,
    close_on_exec: bool = false,
    close_on_fork: bool = false,
    create: bool = false,
    directory: bool = false,
    exclusive: bool = false,
    no_controlling_tty: bool = false,
    no_follow: bool = false,
    non_blocking: bool = false,
    truncate: bool = false,
    tty_init: bool = false,
    _: u18 = 0,

    pub const abi = Abi.Make(@This(), .{ .orable = .{
        .prefix = "O_",
        .namer = .MakeExplicit(.{
            .{ "openMode", "MODE" },
            .{ "append", "APPEND" },
            .{ "close_on_exec", "CLOEXEC" },
            .{ "close_on_fork", "CLOFORK" },
            .{ "create", "CREAT" },
            .{ "directory", "DIRECTORY" },
            .{ "exclusive", "EXCL" },
            .{ "no_controlling_tty", "NOCTTY" },
            .{ "no_follow", "NOFOLLOW" },
            .{ "non_blocking", "NONBLOCK" },
            .{ "truncate", "TRUNC" },
            .{ "tty_init", "TTY_INIT" },
        }),
    } });

    pub const OpenMode = enum(u3) {
        exec,
        read_only,
        read_write,
        search,
        write_only,

        pub const abi = Abi.Make(@This(), .{ .@"enum" = .{
            .prefix = "O_",
            .shift = @bitOffsetOf(Flags, "openMode"),
            .namer = .MakeExplicit(.{
                .{ "exec", "EXEC" },
                .{ "read_only", "RDONLY" },
                .{ "read_write", "RDWR" },
                .{ "search", "SEARCH" },
                .{ "write_only", "WRONLY" },
            }),
        } });
    };
};

fn create_file(path_slice: []const u8, flags: Flags, mode: TaskIo.Mode) Errno!*TNode {
    const dir_path = std.fs.path.dirnamePosix(path_slice) orelse if (std.fs.path.isAbsolutePosix(path_slice)) "/" else ".";
    const name = std.fs.path.basenamePosix(path_slice);
    const dir_tnode = try vfs.resolve(dir_path);
    defer dir_tnode.release();

    // todo: lock dir_tnode.inode to ensure atomicity

    if (dir_tnode.lookup(name)) |existing| {
        errdefer existing.release();
        return if (flags.exclusive) Errno.EEXIST else existing;
    }

    const inode = try dir_tnode.inode.superblock.create_inode(.Root, @enumFromInt(0), mode.to_vfs(.Regular), .{ .Regular = {} });
    defer inode.release();

    try dir_tnode.inode.link(name, inode);
    return dir_tnode.lookup(name) orelse unreachable;
}

pub fn do(location: TaskIo.Location, flags: Flags, mode: TaskIo.Mode) Errno!FileSet.Fd {
    var tnode : ?*TNode = null;

    const inode = if (flags.create) b: {
            tnode = try scheduler.get_current_task().io().create(location, mode, .{ .Regular = {} }, flags.exclusive);
            break :b tnode.?.inode.get_ref();
    }
    else try scheduler.get_current_task().io().resolve_final(location);
    defer inode.release();

    if (flags.no_follow or
        flags.non_blocking or
        flags.tty_init)
    {
        std.log.warn("Open: Some flags are not implemented: {}", .{flags});
    }
    const file = try inode.open(.{
        .read = flags.openMode == .read_only or flags.openMode == .read_write,
        .write = flags.openMode == .write_only or flags.openMode == .read_write,
        .append = flags.append,
        .tnode = tnode,
    });
    errdefer file.close() catch {};
    if (flags.truncate and inode.mode.type == .Regular) {
        try inode.truncate(0);
    }
    @import("../tty/tty.zig").acquire_controlling(file, flags.no_controlling_tty);
    const fd =  try scheduler.get_current_task().files.add(file, .First, .{
        .close_on_exec = flags.close_on_exec,
        .close_on_fork = flags.close_on_fork,
    });
    std.log.debug("openned fd: {d}", .{fd.unwrap() catch unreachable});
    return fd;
}
