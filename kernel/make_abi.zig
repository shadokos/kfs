const std = @import("std");
const syscalls = @import("src/syscall_table.zig");


pub fn upper(allocator : std.mem.Allocator, s : []const u8) ![]u8 {
    const owned = try allocator.dupe(u8, s);
    for (owned) |*c| {
        c.* = std.ascii.toUpper(c.*);
    }
    return owned;
}

pub fn print_syscalls(allocator : std.mem.Allocator, writer: *std.Io.Writer) !void {
    inline for (comptime std.meta.declarations(syscalls)) |d| {
        const owned = try upper(allocator, d.name);
        defer allocator.free(owned);
        try writer.print("#define {s} {}\n", .{owned, @field(syscalls, d.name).Id});
    }
}

pub fn print_orable(allocator : std.mem.Allocator, writer: *std.Io.Writer, comptime T : type) !void {
    inline for (comptime std.meta.fields(T), 0..) |f, i| {
        if (f.name[0] == '_') continue;
        const owned = try upper(allocator,  f.name);
        defer allocator.free(owned);
        try writer.print("#define {s} (1 << {})\n", .{owned, i});
    }
}

pub fn print_enum(allocator : std.mem.Allocator, writer: *std.Io.Writer, comptime T : type) !void {
    inline for (comptime std.meta.fields(T)) |f| {
        if (f.name[0] == '_') continue;
        const owned = try upper(allocator,  f.name);
        defer allocator.free(owned);
        try writer.print("#define {s} {}\n", .{owned, f.value});
    }
}

pub fn main() !void {
    var buf : [100]u8 = undefined;
    var fswriter: std.fs.File.Writer = std.fs.File.stdout().writer(buf[0..]);
    const writer: *std.Io.Writer = &fswriter.interface;
    defer writer.flush() catch {};

    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    const allocator = gpa.allocator();

    try print_syscalls(allocator, writer);
    _ = try writer.write("\n");
    try print_orable(allocator, writer, @import("src/syscall/mmap.zig").Flags);
    _ = try writer.write("\n");
    try print_enum(allocator, writer, @import("src/syscall/mmap.zig").Privacy);
    _ = try writer.write("\n");

}