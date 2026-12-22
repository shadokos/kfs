const std = @import("std");
const Abi = @import("abi.zig");

flat_set: []type = &[_]type{},
quick_lookup: ?type = null,
len: usize = 0,

const Self = @This();

pub fn add(self: *Self, t: type) void {
    if (self.get(t)) {
        return;
    }
    if (self.len == self.flat_set.len) {
        const new_len = if (self.len == 0) 1 else 2 * self.len;
        var new_buf: [new_len]type = undefined;
        @memcpy(new_buf[0..self.len], self.flat_set[0..]);
        self.flat_set = new_buf[0..];
    }
    self.flat_set[self.len] = t;
    self.len += 1;
    // self.make_quick_lookup();
}

pub fn make_quick_lookup(self: *Self) void {
    var fields: [self.len]std.builtin.Type.EnumField = undefined;
    for (0..self.len) |i| {
        fields[i] = std.builtin.Type.EnumField{
            .name = @typeName(self.flat_set[i]),
            .value = i,
        };
    }
    self.quick_lookup = @Type(std.builtin.Type{ .@"enum" = .{
        .tag_type = usize,
        .is_exhaustive = true,
        .fields = fields[0..],
        .decls = &.{},
    } });
}

pub fn get(comptime self: Self, comptime t: type) bool {
    if (self.quick_lookup) |l| {
        return @hasField(l, @typeName(t));
    }
    for (self.flat_set[0..self.len]) |e| {
        if (e == t) {
            return true;
        }
    }
    return false;
}

pub fn remove(comptime self: *Self, comptime t: type) void {
    for (self.flat_set[0..self.len]) |*e| {
        if (e.* == t) {
            e.* = self.flat_set[self.len - 1];
            self.len -= 1;
            // self.make_quick_lookup();
            return;
        }
    }
}

pub fn visit(comptime self: *Self, comptime t: type) void {
    comptime {
        if (std.mem.startsWith(u8, @typeName(t), "std.") or
            (std.mem.startsWith(u8, @typeName(t), "fs.") and !std.mem.startsWith(u8, @typeName(t), "fs.vfs.")) or
            std.mem.startsWith(u8, @typeName(t), "array_list.") or
            self.get(t))
        {
            return;
        }
        self.add(t);
        const ti = @typeInfo(t);
        switch (ti) {
            inline .@"struct", .@"union" => |s| {
                for (s.fields) |f| {
                    self.visit(f.type);
                }
            },
            .@"fn" => |f| {
                if (f.return_type) |rt| {
                    self.visit(rt);
                }
                for (f.params) |p| {
                    if (p.type) |pt| {
                        self.visit(pt);
                    }
                }
            },
            inline .array, .optional, .pointer, .vector => |a| {
                self.visit(a.child);
            },
            else => {},
        }
        switch (ti) {
            inline .@"struct", .@"enum", .@"union" => |c| {
                for (c.decls) |f| {
                    if (!@hasDecl(t, f.name)) {
                        continue;
                    }
                    const field_type = @TypeOf(@field(t, f.name));
                    if (field_type == type) {
                        self.visit(@field(t, f.name));
                    } else {
                        self.visit(field_type);
                    }
                }
            },
            else => {},
        }
    }
}
