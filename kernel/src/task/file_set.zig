const File = @import("../fs/file.zig");
const Errno = @import("../errno.zig").Errno;

pub const Size = 1024;

files: [Size]?*File = [1]?*File{null} ** Size,
attributes: [Size]FileDescriptorFlag = [1]FileDescriptorFlag{.{}} ** Size,

pub const FileDescriptorFlag = packed struct {
    close_on_fork: bool = false,
    close_on_exec: bool = false,
};

pub const Fd = packed struct(c_int) {
    idx : u24,
    type : Type,

    pub const Type = enum(u8) {
        Valid = 0,
        Cwd = 1,
        Empty = 2,
    };

    pub const First : @This() = .{.idx = 0, .type = .Valid};
    pub const Cwd : @This() = .{.idx = 0, .type = .Cwd};

    pub fn wrap(i : usize) @This() {
        return .{.idx = @intCast(i), .type = .Valid};
    }
    pub fn unwrap(self : @This()) !usize {
        const as_int : c_int = @bitCast(self);
        if (as_int < 0 or as_int >= Size) {
            return error.EBADF;
        }
        return @intCast(as_int);
    }
};

const Self = @This();

pub fn reset(self: *Self) !void {
    for (self.files[0..]) |*opt_file| {
        if (opt_file.*) |file| {
            try file.close();
            opt_file.* = null;
        }
    }
}

pub fn clone(self: Self) Self {
    var ret = Self{};

    for (self.files[0..], self.attributes[0..], ret.files[0..], ret.attributes[0..]) |old, attributes, *new, *new_attributes| {
        if (old) |f| {
            if (!attributes.close_on_fork) {
                new.* = f.get_ref();
                new_attributes.* = attributes;
            }
        }
    }
    return ret;
}

pub fn exec(self: *Self) void {
    for (self.files[0..], self.attributes[0..]) |*e, *attributes| {
        if (e.*) |f| {
            if (attributes.close_on_exec) {
                f.close() catch {}; // todo
                e.* = null;
                attributes.* = .{};
            }
        }
    }
}

pub fn get(self: *Self, fd: Fd) !*File {
    return self.files[try fd.unwrap()] orelse return error.EBADF;
}

pub fn add(self: *Self, file: *File, start: Fd, flags: FileDescriptorFlag) !Fd {
    const istart : usize = try start.unwrap();
    for (self.files[istart..], self.attributes[istart..], istart..) |*f, *attributes, fd| {
        if (f.* == null) {
            f.* = file;
            attributes.* = flags;
            return .wrap(fd);
        }
    }
    return Errno.EMFILE;
}

pub fn set(self: *Self, fd: Fd, file: *File, flags: FileDescriptorFlag) !void {
    const ifd : usize = try fd.unwrap();
    if (self.files[ifd]) |old_file| {
        try old_file.close();
        self.attributes[ifd] = .{};
    }
    self.files[ifd] = file;
    self.attributes[ifd] = flags;
    file.refs += 1;
}

pub fn set_flags(self: *Self, fd: Fd, flags: FileDescriptorFlag) !void {
    self.attributes[try self.unwrap_fd(fd)] = flags;
}

pub fn get_flags(self: Self, fd: Fd) !FileDescriptorFlag {
    return self.attributes[try self.unwrap_fd(fd)];
}

pub fn remove(self: *Self, fd: Fd) !void {
    const ifd : usize = try fd.unwrap();
    if (self.files[ifd]) |f| {
        try f.*.close();
        self.files[ifd] = null;
        self.attributes[ifd] = .{};
    }
}

fn unwrap_fd(self : Self, fd : Fd) !usize {
    const ifd : usize = try fd.unwrap();
    if (self.files[ifd] == null) {
        return error.EBADF;
    }
    return ifd;
}
