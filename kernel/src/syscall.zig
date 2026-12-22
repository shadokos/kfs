const std = @import("std");
const interrupts = @import("interrupts.zig");
const tty = @import("./tty/tty.zig");
const scheduler = @import("task/scheduler.zig");
const syscall_table = @import("syscall_table.zig");
const errno = @import("errno.zig");

const syscall_logger = std.log.scoped(.syscall);

pub fn syscall_enum(comptime T: type) type {
    const decls: []const std.builtin.Type.Declaration = @typeInfo(T).@"struct".decls;
    comptime var enumFields: [decls.len]std.builtin.Type.EnumField = undefined;
    for (decls, enumFields[0..]) |d, *f| {
        f.name = d.name;
        f.value = @field(T, d.name).Id;
    }
    return @Type(.{ .@"enum" = .{
        .tag_type = usize,
        .fields = enumFields[0..],
        .decls = &.{},
        .is_exhaustive = true,
    } });
}

// Todo: Maybe found a better name for this enum
// /!\ these syscalls are dummy ones for the example
pub const Code = syscall_enum(syscall_table); // todo use std ones

fn get_fn_proto_tuple(comptime proto: std.builtin.Type.Fn) type {
    comptime var fields: [proto.params.len]std.builtin.Type.StructField = undefined;

    for (proto.params, fields[0..], 0..) |p, *f, i| {
        f.* = .{
            .name = &.{'0' + i},
            .type = p.type.?,
            .default_value_ptr = null,
            .is_comptime = false,
            .alignment = @alignOf(p.type.?),
        };
    }
    return @Type(.{ .@"struct" = .{
        .layout = .auto,
        .backing_integer = null,
        .fields = fields[0..],
        .decls = &.{},
        .is_tuple = true,
    } });
}

fn convert_param(comptime T: type, comptime In : type, reg: In) errno.Errno!T {
    if (@typeInfo(T) == .pointer or
        (@typeInfo(T) == .optional and @typeInfo(@typeInfo(T).optional.child) == .pointer))
    {
        return @ptrFromInt(reg);
    } else if (@typeInfo(T) == .@"enum") {
        return std.meta.intToEnum(T, @as(
            std.meta.Int(.unsigned, @bitSizeOf(T)),
            @truncate(reg),
        )) catch errno.Errno.EINVAL;
    } else {
        return @bitCast(@as(
            std.meta.Int(.unsigned, @bitSizeOf(T)),
            @truncate(reg),
        ));
    }
}

fn convert_ret(comptime T: type, val: T) usize {
    if (@typeInfo(T) == .pointer or
        (@typeInfo(T) == .optional and @typeInfo(@typeInfo(T).optional.child) == .Pointer))
    {
        return @intFromPtr(val);
    } else if (@typeInfo(T) == .@"enum") {
        return convert_ret(@typeInfo(T).@"enum".tag_type, @intFromEnum(val));
    } else {
        if (@bitSizeOf(T) <= @bitSizeOf(usize)) {
            return @intCast(@as(
                std.meta.Int(.unsigned, @bitSizeOf(T)),
                @bitCast(val),
            ));
        } else if (@typeInfo(T).int.signedness == .signed) {
            return @bitCast(@as(isize, @intCast(val)));
        } else {
            return @intCast(val);
        }
    }
}

fn SyscallType(sys_struct: type) enum { do, do_raw } {
    if (@hasDecl(sys_struct, "do")) {
        return .do;
    } else if (@hasDecl(sys_struct, "do_raw")) {
        return .do_raw;
    } else @compileError("Missing do or do_raw function for syscall");
}

fn get_params(comptime proto: std.builtin.Type.Fn, fr: interrupts.InterruptFrame) errno.Errno!get_fn_proto_tuple(proto) {
    if (proto.params.len > 6)
        @compileError("syscall cannot have more than 6 parameter");

    const TupleType = get_fn_proto_tuple(proto);
    var tuple: TupleType = undefined;
    const param_register = [_][]const u8{ "ebx", "ecx", "edx", "esi", "edi", "ebp" };
    comptime var reg : usize = 0;
    inline for (0..tuple.len) |i| {
        const registers_needed = comptime std.math.divCeil(usize, @bitSizeOf(@TypeOf(tuple[i])), @bitSizeOf(usize)) catch unreachable;
        const t = std.meta.Int(.unsigned, registers_needed * @bitSizeOf(usize));
        var v : t = 0;
        inline for (0..registers_needed) |_| {
            if (comptime registers_needed > 1) {
                v <<= @bitSizeOf(usize);
            }
            v |= @field(fr, param_register[reg]);
            reg += 1;
        }
        tuple[i] = try convert_param(@TypeOf(tuple[i]), t, v);
    }
    return tuple;
}

fn call_syscall(comptime code: Code) void {
    const current_task = scheduler.get_current_task();
    const sys_struct = @field(syscall_table, @tagName(code));
    const syscall_type = comptime SyscallType(sys_struct);
    if (current_task.rq_node.data) {
        @panic("task in ready queue");
    }

    switch (comptime syscall_type) {
        .do => {
            const ret_type = if (@typeInfo(@TypeOf(sys_struct.do)).@"fn".return_type) |return_type|
                if (@typeInfo(return_type) == .error_union) errno.Errno!@typeInfo(return_type).error_union.payload else errno.Errno!return_type
            else
                errno.Errno!void;

            syscall_logger.debug("{} called ebx={} ecx={} edx={} esi={} edi={}", .{
                code,
                current_task.ucontext.mcontext.frame.ebx,
                current_task.ucontext.mcontext.frame.ecx,
                current_task.ucontext.mcontext.frame.edx,
                current_task.ucontext.mcontext.frame.esi,
                current_task.ucontext.mcontext.frame.edi,
            });

            const ret: ret_type = if (get_params(
                @typeInfo(@TypeOf(sys_struct.do)).@"fn",
                current_task.ucontext.mcontext.frame,
            )) |params| @call(.auto, sys_struct.do, params)
            else |err| err;

            syscall_logger.debug("syscall end {} {!}", .{code, ret});

            if (ret) |v| {
                current_task.ucontext.mcontext.frame.eax = if (comptime @TypeOf(v) != void)
                    convert_ret(@TypeOf(v), v)
                else
                    0;
                current_task.ucontext.mcontext.frame.ebx = 0;
            } else |e| if (errno.is_in_set(e, errno.Errno)) {
                current_task.ucontext.mcontext.frame.ebx = errno.error_num(e);
            } else syscall_logger.err("unhandled error: {s}", .{@errorName(e)});
        },
        .do_raw => @call(.auto, sys_struct.do_raw, .{}),
    }
}

pub fn syscall_handler(_: interrupts.InterruptFrame) void {
    const current_task = scheduler.get_current_task();
    const code: Code = std.meta.intToEnum(Code, current_task.ucontext.mcontext.frame.eax) catch {
        syscall_logger.debug("Unknown call ({d})", .{current_task.ucontext.mcontext.frame.eax});
        current_task.ucontext.mcontext.frame.ebx = errno.error_num(errno.Errno.ENOSYS);
        return;
    };
    switch (code) {
        inline else => |c| call_syscall(c),
    }
}

pub fn init() void {
    interrupts.set_system_gate(0x80, interrupts.Handler.create(syscall_handler, false));
}
