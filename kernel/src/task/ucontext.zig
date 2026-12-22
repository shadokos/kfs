const interrupts = @import("../interrupts.zig");
const signal = @import("signal.zig");
const std = @import("std");
const Abi = @import("../abi.zig");

pub const mcontext_t = interrupts.InterruptFrame;

pub const MContext = extern struct {
    frame : interrupts.InterruptFrame,
    avx : [512]u8 align(16),

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "mcontext",
        .typedef = "mcontext_t",
        .prefix = "mc_",
    } });
};

pub const UContext = extern struct {
    link: ?*UContext = null,
    sigmask: signal.SigSet = .Empty,
    // uc_stack : stack_t,
    mcontext: MContext = undefined,

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "ucontext_s",
        .typedef = "ucontext_t",
        .prefix = "uc_",
    } });
};

pub fn put_data_on_stack(context: *UContext, data: []u8) []u8 {
    const aligned_stack = std.mem.alignBackward(usize, context.mcontext.frame.iret.sp - data.len, 4);
    const sp: []u8 = @as([*]u8, @ptrFromInt(aligned_stack))[0..data.len];
    @memcpy(sp, data);
    context.mcontext.frame.iret.sp = @intFromPtr(sp.ptr);
    return sp;
}

pub fn put_on_stack(context: *UContext, elem: anytype) *@TypeOf(elem) { // todo bound check
    const sp = std.mem.alignBackward(usize, context.mcontext.frame.iret.sp - @sizeOf(@TypeOf(elem)), 4);
    @as(*@TypeOf(elem), @ptrFromInt(sp)).* = elem;
    context.mcontext.frame.iret.sp = sp;
    return @ptrFromInt(sp);
}

pub fn makecontext(context: *UContext, ret_address: usize, f: usize, args: anytype) void {
    const tinfo = @typeInfo(@TypeOf(args));
    inline for (0..tinfo.@"struct".fields.len) |i| {
        _ = put_on_stack(context, args[tinfo.@"struct".fields.len - i - 1]);
    }
    context.mcontext.frame.iret.sp = @intFromPtr(put_on_stack(context, ret_address));
    context.mcontext.frame.iret.ip = f;
}
