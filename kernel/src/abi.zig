const std = @import("std");
const TypeSet = @import("type_set.zig");

pub const Namer = union(enum) {
    Raw,
    UpperSnake,
    Explicit: std.StaticStringMap([]const u8),
    Upper,

    pub fn transform_name(self: @This(), name: []const u8) []const u8 {
        return switch (self) {
            .Raw => name,
            .UpperSnake => (try call_with_writer(write_upper_snake, .{name}))[0..],
            .Upper => b: {
                var buffer: [name.len]u8 = undefined;
                break :b std.ascii.upperString(buffer[0..], name[0..]);
            },
            .Explicit => |map| map.get(name) orelse @compileError("No mapping provided for " ++ name),
        };
    }

    pub fn MakeExplicit(v: anytype) @This() {
        return .{ .Explicit = .initComptime(v) };
    }
};

pub const Options = union(enum) {
    orable: Orable,
    @"enum": Enum,
    @"struct": Struct,
    typedef: Typedef,

    pub const Orable = struct {
        typedef: ?[]const u8 = null,
        subtype: type = c_int,
        prefix: []const u8 = "",
        namer: Namer = .UpperSnake,
        shift: comptime_int = 0,
        sub: []const Options = &[0]Options{},
    };

    pub const Enum = struct {
        typedef: ?[]const u8 = null,
        subtype: type = c_int,
        prefix: []const u8 = "",
        namer: Namer = .UpperSnake,
        shift: comptime_int = 0,
    };

    pub const Struct = struct {
        name: []const u8,
        typedef: ?[]const u8 = null,
        prefix: []const u8,
    };

    pub const Typedef = struct {
        name: []const u8,
        target: type,
    };
};

fn write_upper_snake(writer: *std.io.Writer, str: []const u8) !void {
    for (str, 0..) |c, i| {
        if (std.ascii.isUpper(c) and i != 0) {
            try writer.writeByte('_');
        }
        try writer.writeByte(std.ascii.toUpper(c));
    }
}

fn count(f: anytype, args: anytype) usize {
    var trash_buffer: [64]u8 = undefined;
    var dw: std.io.Writer.Discarding = .init(&trash_buffer);
    @call(.compile_time, f, .{&dw.writer} ++ args) catch {};
    return @intCast(dw.count + dw.writer.end);
}

// pub fn call_with_writer(f: anytype, args: anytype) ![count(f, args)]u8 {
//     var buffer: [count(f, args)]u8 = undefined;
//     var w: std.Io.Writer = .fixed(buffer[0..]);
//     try @call(.compile_time, f, .{&w} ++ args);
//     return buffer;
// }

pub fn call_with_writer(f: anytype, args: anytype) ![]const u8 {
    var buffer: [10000]u8 = undefined;
    var w: std.Io.Writer = .fixed(buffer[0..]);
    try @call(.compile_time, f, .{&w} ++ args);

    var shrinked: [w.end]u8 = undefined;
    @memcpy(shrinked[0..], buffer[0..w.end]);
    const const_buf: [w.end]u8 = shrinked;
    return const_buf[0..];
}

fn get_basic_type(t: type) []const u8 {
    return switch (t) {
        i8 => "char",
        u8 => "unsigned char",
        i16 => "int16_t",
        u16 => "uint16_t",
        i32 => "int32_t",
        u32 => "uint32_t",
        i64 => "int64_t",
        u64 => "uint64_t",
        i128 => "__int128",
        u128 => "unsigned __int128",
        f16 => "_Float16",
        f32 => "_Float32",
        f64 => "_Float64",
        f80 => "_Float80",
        f128 => "_Float128",
        usize => "size_t",
        isize => "ssize_t",
        c_char => "char",
        c_short => "short",
        c_ushort => "unsigned short",
        c_int => "int",
        c_uint => "unsigned int",
        c_long => "long",
        c_ulong => "unsigned long",
        c_longlong => "long long",
        c_ulonglong => "unsigned long long",
        c_longdouble => "long double",
        anyopaque, void => "void",
        bool => "bool",
        else => b: {
            const ti = @typeInfo(t);
            if (ti == .int) { // non standard size int
                break :b "int";
            } else @compileError("not a basic type: " ++ @typeName(t));
        },
    };
}

fn get_subtype_writer(writer: *std.Io.Writer, t: type, name: ?[]const u8) !void {
    if (type_abi(t)) |abi| {
        try writer.writeAll(abi.CType);
        if (name) |n| {
            try writer.writeByte(' ');
            try writer.writeAll(n);
        }
    } else switch (@typeInfo(t)) {
        .pointer => |p| {
            const s = std.fmt.comptimePrint("*{s}", .{name orelse ""});
            try get_subtype_writer(writer, p.child, s);
        },
        .optional => |o| switch (@typeInfo(o.child)) {
            .pointer => {
                const s = std.fmt.comptimePrint("NULLABLE {s}", .{name orelse ""});
                try get_subtype_writer(writer, o.child, s);
            },
            else => @compileError("cannot serialize type " ++ @typeName(t)),
        },
        inline .@"struct", .@"union" => |u| {
            if (u.layout == .@"packed") {
                const sub = std.meta.Int(.unsigned, @bitSizeOf(t));
                try get_subtype_writer(writer, sub, name);
            } else @compileError("cannot serialize type " ++ @typeName(t));
        },
        .@"enum" => |e| {
            try get_subtype_writer(writer, e.tag_type, name);
        },
        .int, .float, .bool, .void => {
            try writer.writeAll(get_basic_type(t));
            if (name) |n| {
                try writer.writeByte(' ');
                try writer.writeAll(n);
            }
        },
        .array => |a| {
            const s = std.fmt.comptimePrint("({s})[{d}]", .{ name orelse "", a.len });
            try get_subtype_writer(writer, a.child, s);
        },
        .@"fn" => |f| {
            var s: []const u8 = &.{};
            for (f.params) |p| {
                s = std.fmt.comptimePrint("{s}{s}{s}", .{ s, if (s.len == 0) "" else ", ", get_subtype(p.type.?, null) })[0..];
            }
            s = std.fmt.comptimePrint("({s})({s})", .{ name orelse "", s })[0..];
            try get_subtype_writer(writer, f.return_type.?, s);
        },
        else => @compileError("cannot serialize type " ++ @typeName(t)),
    }
}

fn get_subtype(t: type, name: ?[]const u8) []const u8 {
    return (call_with_writer(get_subtype_writer, .{ t, name }) catch @compileError("error while serializing subtype: " ++ @typeName(t)))[0..];
}

fn get_C(writer: *std.io.Writer, t: type, options: Options) !void {
    @setEvalBranchQuota(10000000);
    switch (options) {
        .orable => |opt| {
            if (opt.typedef) |n| {
                try writer.print("typedef {s};\n\n", .{get_subtype(opt.subtype, n)});
            }
            inline for (std.meta.fields(t)) |f| {
                if (f.name[0] == '_') continue;
                const constant_name = opt.namer.transform_name(f.name);
                const offset = @bitOffsetOf(t, f.name) + opt.shift;
                if (f.type == bool) {
                    try writer.print("#define {s}{s} (1 << {})\n", .{
                        opt.prefix,
                        constant_name,
                        offset,
                    });
                } else {
                    try writer.print("#define _SET_{s}{s}(value) (((value) & 0b{s}) << {})\n", .{
                        opt.prefix,
                        constant_name,
                        [1]u8{'1'} ** @bitSizeOf(f.type),
                        offset,
                    });
                    try writer.print("#define _GET_{s}{s}(value) (({s})(((value) >> {}) & 0b{s}))\n", .{
                        opt.prefix,
                        constant_name,
                        get_subtype(f.type, null),
                        offset,
                        [1]u8{'1'} ** @bitSizeOf(f.type),
                    });
                }
            }
        },
        .@"enum" => |opt| {
            if (opt.typedef) |n| {
                try writer.print("typedef {s};\n\n", .{get_subtype(opt.subtype, n)});
            }
            inline for (std.meta.fields(t)) |f| {
                if (f.name[0] == '_') continue;
                try writer.print("#define {s}{s} ({} << {})\n", .{
                    opt.prefix,
                    opt.namer.transform_name(f.name),
                    f.value,
                    opt.shift,
                });
            }
        },
        .@"struct" => |opt| {
            if (opt.typedef) |_| {
                try writer.print("typedef ", .{});
            }
            try writer.print("struct {s} {{\n", .{opt.name});
            inline for (std.meta.fields(t)) |f| {
                if (f.name[0] == '_') continue;
                const name = std.fmt.comptimePrint("{s}{s}", .{ opt.prefix, f.name });
                try writer.print("\t{s};\n", .{
                    get_subtype(f.type, name),
                });
            }
            if (opt.typedef) |n| {
                try writer.print("}} {s};\n\n", .{n});
            } else {
                try writer.print("}};\n", .{});
            }
        },
        .typedef => |opt| {
            try writer.print("typedef {s};\n", .{get_subtype(opt.target, opt.name)});
        },
    }
}

fn count_deps(t: type, options: Options) usize {
    return switch (options) {
        .typedef, .orable, .@"enum" => 1,
        .@"struct" => b: {
            const fields = std.meta.fields(t);
            var ret: usize = 0;
            for (fields, 0..) |f, i| {
                for (fields[0..i]) |f2| {
                    if (f2.type == f.type) break;
                } else ret += 1;
            }
            break :b ret;
        },
    };
}

fn get_deps(t: type, options: Options) [count_deps(t, options)]type {
    return switch (options) {
        .typedef => |opt| [1]type{opt.target},
        .orable => |opt| [1]type{opt.subtype},
        .@"enum" => |opt| [1]type{opt.subtype},
        .@"struct" => b: {
            const fields = std.meta.fields(t);
            var pos = 0;
            var ret: [count_deps(t, options)]type = undefined;
            for (fields, 0..) |f, i| {
                for (fields[0..i]) |f2| {
                    if (f2.type == f.type) break;
                } else {
                    ret[pos] = f.type;
                    pos += 1;
                }
            }
            break :b ret;
        },
    };
}

pub fn Make(t: type, options: Options) type {
    return struct {
        pub const C = b: {
            const slice = call_with_writer(get_C, .{ t, options }) catch @compileError("couldn't generate C abi");
            var array: [slice.len]u8 = undefined;
            @memcpy(array[0..], slice[0..]);
            break :b array;
        };
        pub const CType: []const u8 = switch (options) {
            .@"struct" => |s| std.fmt.comptimePrint("struct {s}", .{s.name})[0..],
            .typedef => |opt| opt.name,
            .@"enum" => |opt| opt.typedef orelse get_subtype(opt.subtype, null),
            .orable => |opt| opt.typedef orelse get_subtype(opt.subtype, null),
        };
        pub const Deps = get_deps(t, options);
    };
}

pub fn MakeTypedef(comptime t: type, s: []const u8) type {
    return packed struct {
        v: Type,
        pub const Type = t;
        pub const abi = Make(@This(), .{
            .typedef = .{
                .name = s,
            },
        });
    };
}

fn is_of_type(t: type, list: []const std.meta.FieldEnum(std.builtin.Type)) bool {
    return std.mem.indexOfScalar(std.meta.FieldEnum(std.builtin.Type), list, @typeInfo(t)) != null;
}

fn is_namespace(t: type) bool {
    @setEvalBranchQuota(10000);
    return is_of_type(t, &.{ .@"struct", .@"enum", .@"union" });
}

fn type_abi(t: type) ?type {
    return if (is_namespace(t) and @hasDecl(t, "abi"))
        @field(t, "abi")
    else
        null;
}

fn gen(writer: *std.io.Writer, set: *TypeSet, t: type) void {
    if (type_abi(t)) |abi| {
        for (abi.Deps) |d| {
            if (set.get(d)) {
                gen(writer, set, d);
            }
        }
        try writer.print("{s}\n", .{abi.C});
    } else switch (@typeInfo(t)) {
        .@"fn" => |f| {
            if (f.return_type != null and set.get(f.return_type.?)) {
                gen(writer, set, f.return_type.?);
            }
            for (f.params) |p| {
                if (p.type != null and set.get(p.type.?)) {
                    gen(writer, set, p.type.?);
                }
            }
        },
        .pointer => |p| {
            // todo: loops
            if (set.get(p.child)) {
                gen(writer, set, p.child);
            }
        },
        else => {},
    }
    set.remove(t);
}

fn generate_internal(writer: *std.io.Writer, type_list: []const type) !void {
    comptime {
        var set: TypeSet = .{};
        for (type_list) |t| {
            set.visit(t);
        }
        while (set.len != 0) {
            gen(writer, &set, set.flat_set[0]);
        }
    }
}

pub fn generate(comptime type_list: []const type) []const u8 {
    return comptime call_with_writer(generate_internal, .{type_list}) catch @compileError("can't generate C abi");
}
