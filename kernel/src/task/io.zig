const std = @import("std");
const Task = @import("task.zig").TaskDescriptor;
const FileSet = @import("file_set.zig");
const Abi = @import("../abi.zig");
const vfs = @import("../fs/vfs.zig");
const Tnode = @import("../fs/tnode.zig");
const INode = @import("../fs/inode.zig");

task : *Task,

const Self = @This();

pub const Location = extern struct {
    fd : FileSet.Fd,
    path : [*:0]const u8,

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "shadokos_location_s",
        .typedef = "shadokos_location_t",
        .prefix = "",
    } });
};

pub const CreateTarget = struct {
    tnode : *Tnode,
    name : []const u8,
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
        pub fn to_vfs(self: @This()) INode.Mode.Perm {
            return .{
                .execute = self.Execute,
                .read = self.Read,
                .write = self.Write,
            };
        }
        pub const abi = Abi.Make(Perm, .{ .orable = .{
            .prefix = "S_I_PERM_",
        } });
    };

    pub fn to_vfs(self: @This(), ty: INode.Mode.Type) INode.Mode {
        return .{
            .group = self.group.to_vfs(),
            .other = self.other.to_vfs(),
            .owner = self.user.to_vfs(),
            .suid = self.suid,
            .sgid = self.sgid,
            .restricted_deletion = self.svtx,
            .type = ty,
        };
    }

    pub const abi = Abi.Make(Mode, .{ .orable = .{
        .typedef = "mode_t",
        .prefix = "S_I",
        .sub = &[_]Abi.Options{
            Abi.Options{
                .orable = .{ .prefix = "a" },
            },
        },
        .subtype = c_uint,
    } });
};

fn get_base(self : Self, fd : FileSet.Fd, path : []const u8) !*Tnode {
    if (std.fs.path.isAbsolutePosix(path)) {
        return self.task.cwd;
    }

    if (fd.type == .Cwd) {
        return self.task.cwd;
    } else {
        return (try self.task.files.get(fd)).options.tnode orelse return error.ENOTDIR;
    }
}

pub fn create(self : Self, location : Location, mode : Mode, type_specific : @import("../fs/superblock.zig").TypeSpecificParams, exclusive : bool) !*Tnode {
    const target = try self.resolve_create(location);
    defer target.tnode.release();

    // todo: lock dir_tnode.inode to ensure atomicity

    if (target.tnode.lookup(target.name)) |existing| {
        errdefer existing.release();
        return if (exclusive) error.EEXIST else existing;
    }

    const inode = try target.tnode.inode.superblock.create_inode(.Root, @enumFromInt(0), mode.to_vfs(.Regular), type_specific);
    defer inode.release();

    try target.tnode.inode.link(target.name, inode);
    return target.tnode.lookup(target.name) orelse unreachable;
}

pub fn resolve_create(self : Self, location : Location) !CreateTarget {
    const path_slice = std.mem.span(location.path);
    const dir_path = std.fs.path.dirnamePosix(path_slice) orelse if (std.fs.path.isAbsolutePosix(path_slice)) "/" else ".";
    const name = std.fs.path.basenamePosix(path_slice);

    const base = try self.get_base(location.fd, dir_path);

    const dir_tnode = try vfs.resolve_final_at(base, dir_path);
    return .{.name = name, .tnode = dir_tnode};
}

pub fn resolve(self : Self, location : Location) !*INode {
    if (location.fd.type == .Empty) {
        var subfd = location.fd;
        subfd.type = .Valid;
        return (try self.task.files.get(subfd)).inode.get_ref();
    }
    const base = try self.get_base(location.fd, std.mem.span(location.path));
    const tnode = try vfs.resolve_at(base, std.mem.span(location.path));
    defer tnode.release();
    return tnode.inode.get_ref();
}

pub fn resolve_final(self : Self, location : Location) !*INode {
    if (location.fd.type == .Empty) {
        var subfd = location.fd;
        subfd.type = .Valid;
        return (try self.task.files.get(subfd)).inode.get_ref();
    }
    const base = try self.get_base(location.fd, std.mem.span(location.path));
    const tnode = try vfs.resolve_final_at(base, std.mem.span(location.path));
    defer tnode.release();
    return tnode.inode.get_ref();
}