const Abi = @import("src/abi.zig");
const std = @import("std");

pub const Cmd = enum(usize) {
    DupFd,
    DupFdCloexec,
    DupFdCloFork,
    GetFd,
    SetFd,
    // GetFl,
    // SetFl,
    pub const abi = Abi.Make(@This(), .{ .@"enum" = .{
        .prefix = "F_",
        .namer = .MakeExplicit(.{
            .{ "DupFd", "DUPFD" },
            .{ "DupFdCloexec", "DUPFDCLOEXEC" },
            .{ "DupFdCloFork", "DUPFDCLOFORK" },
            .{ "GetFd", "GETFD" },
            .{ "SetFd", "SETFD" },
        }),
    } });
};

pub const Prot = packed struct(u32) {
    read: bool = false,
    write: bool = false,
    exec: bool = false,
    _unused: u29 = 0,

    pub const abi = Abi.Make(Prot, .{
        .orable = .{
            .prefix = "PROT_",
        }
    });
};

const Privacy = enum(u2) {
    Private = 0b01,
    Shared = 0b10,

    pub const abi = Abi.Make(Privacy, .{
        .@"enum" = .{
            .prefix = "MAP_",
            .shift = @bitOffsetOf(Flags, "privacy"),
        }
    });
};

pub const Flags = packed struct(u32) {
    anonymous: bool = false,
    privacy: Privacy = .Private,
    fixed: bool = false, // todo: implement this flag
    noreplace: bool = false,
    _unused: u27 = 0,

    pub const abi = Abi.Make(Flags, .{
        .orable = .{
            .prefix = "MAP_",
        }
    });
};


pub const OpenFlags = packed struct(u32) {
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

    pub const OpenMode = enum(u3) {
        exec,
        read_only,
        read_write,
        search,
        write_only,

        pub const abi = Abi.Make(OpenMode, .{
            .@"enum" = .{
                .prefix = "O_",
                .shift = @bitOffsetOf(OpenFlags, "openMode"),
            }
        });
    };

    pub const abi = Abi.Make(OpenFlags, .{
        .orable = .{
            .prefix = "O_",
        }
    });
};

pub const Mode = packed struct(u32) {
    other: Perm = .{},
    group: Perm = .{},
    user: Perm = .{},
    svtx: bool = false,
    sgid: bool = false,
    suid: bool = false,
    _: u20 = 0,

    pub const Perm = packed struct {
        Execute: bool = false,
        Write: bool = false,
        Read: bool = false,
    };

    pub const abi = Abi.Make(Mode, .{
        .orable = .{
            .typedef = "mode_t",
            .prefix = "S_I",
            .sub = &[_]Abi.Options{
                Abi.Options{
                    .orable = .{.prefix = "a"},
                },
            },
        }
    });
};

//todo: time_t
pub const Time = u64;

pub const TimeSpec = extern struct {
    sec: Time,
    nsec: c_long,
    pub const abi = Abi.Make(@This(), .{
        .@"struct" = .{
            .name = "timespec",
            .prefix = "tv_",
        }
    });
};

pub fn UType(comptime t : type, s : []const u8) type {
    return packed struct {
        v : Type,
        pub const Type = t;
        pub const abi = Abi.Make(@This(), .{
            .typedef = .{
                .name = s,
                .target = Type,
            },
        });
    };
}

pub const Dev = UType(u32, "dev_t");
pub const Ino = u32;

pub const Stat = extern struct {
    dev: Dev, // Device ID of device containing file.
    // ino: Inode.Ino, // File serial number.
    mode: Mode, // Mode of file (see below).
    nlink: usize, // nlink_t,         // Number of hard links to the file.
    uid: usize, // uid_t,             // User ID of file.
    gid: usize, // gid_t,             // Group ID of file.
    rdev: Dev,
    size: u64, // off_t,            // For regular files, the file size in bytes.
    atim: TimeSpec, // Last data access timestamp.
    mtim: TimeSpec, // Last data modification timestamp.
    ctim: TimeSpec, // Last file status change timestamp.
    // blksize: Superblock.BlockSize,
    // blocks: Superblock.BlockCount,


    pub const abi = Abi.Make(@This(), .{
        .@"struct" = .{
            .name = "stat",
            .prefix = "st_",
        }
    });
};

pub const Node = extern struct {
    v : c_int,
    next : ?*Node,

    pub const abi = Abi.Make(@This(), .{
        .@"struct" = .{
            .name = "node",
            .prefix = "n_",
        }
    });
};

const TypeMap = struct {
    flat_map : []Pair = &[_]Pair{},
    len : usize = 0,

    const Pair = struct {
        t : type,
        s : []const u8,
    };

    const Self = @This();

    pub fn add(self : *Self, pair : Pair) void {
        if (self.get(pair.t) != null) {
            @compileLog("ignoring repeated type");
            return;
        }
        if (self.len == self.flat_map.len) {
            const new_len = if (self.len == 0) 1 else 2 * self.len;
            var new_buf : [new_len]Pair = undefined;
            @memcpy(new_buf[0..self.len], self.flat_map[0..]);
            self.flat_map = new_buf[0..];
        }
        self.flat_map[self.len] = pair;
        self.len += 1;
    }

    pub fn get(comptime self : Self, comptime t : type) ?[]const u8 {
        for (self.flat_map[0..self.len]) |p| {
            if (p.t == t) {
                return p.s;
            }
        }
        return null;
    }
};

pub const A = struct {
    s : AS,
    pub const AS = S;
    pub const name = "salut";

    pub const S = struct {

        pub const name = "bonjour";
    };
};

pub const B = struct {
    s : BS,
    pub const BS = A.S;
    pub const name = "coucou";
};

pub fn main() !void {

    const map = std.StaticStringMap([]const u8).initComptime(.{
        .{"bonjour", "coucou"},
    });


    std.debug.print("{?s}", .{map.get("bonjour")});
    // comptime var map : TypeMap = .{};
    // comptime {
    //     map.add(.{.t = A, .s = "A"});
    //     map.add(.{.t = B, .s = "B"});
    //     map.add(.{.t = A.AS, .s = "AS"});
    //     // map.add(.{.t = B.BS, .s = "BS"});
    // }
    //
    // std.debug.print("A : {?s}\n", .{comptime map.get(A)});
    // std.debug.print("B : {?s}\n", .{comptime map.get(B)});

    @setEvalBranchQuota(100000000);
    std.debug.print("{s}", .{Abi.generate(&.{Node})});

    // std.debug.print("{s}", .{Node.abi.C});
    // std.debug.print("{s}", .{Dev.abi.C});
    // std.debug.print("{s}", .{Stat.abi.C});
    // std.debug.print("{s}", .{Flags.abi.C});
    // std.debug.print("{s}", .{Privacy.abi.C});
    // std.debug.print("{s}", .{Prot.abi.C});
    // std.debug.print("{s}", .{OpenFlags.abi.C});
    // std.debug.print("{s}", .{OpenFlags.OpenMode.abi.C});
    // std.debug.print("{s}", .{Mode.abi.C});
}
