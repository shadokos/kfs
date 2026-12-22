const std = @import("std");
const Errno = @import("../errno.zig").Errno;
const scheduler = @import("../task/scheduler.zig");
const paging = @import("../memory/paging.zig");
const VirtualSpace = @import("../memory/virtual_space.zig").VirtualSpace;
const regions = @import("../memory/regions.zig");
const RegionSet = @import("../memory/region_set.zig").RegionSet;
const tty = @import("../tty/tty.zig");
const Abi = @import("../abi.zig");

pub const Id = 12;

pub const Prot = packed struct(u32) {
    Read: bool = false,
    Write: bool = false,
    Exec: bool = false,
    _unused: u29 = 0,

    pub const abi = Abi.Make(Prot, .{ .orable = .{
        .prefix = "PROT_",
    } });
};

const Privacy = enum(u2) {
    Private = 0b01,
    Shared = 0b10,

    pub const abi = Abi.Make(Privacy, .{ .@"enum" = .{
        .prefix = "MAP_",
        .shift = @bitOffsetOf(Flags, "privacy"),
    } });
};

pub const Flags = packed struct(u32) {
    anonymous: bool = false,
    privacy: Privacy = .Private,
    fixed: bool = false, // todo: implement this flag
    noreplace: bool = false,
    _unused: u27 = 0,

    pub const abi = Abi.Make(Flags, .{ .orable = .{
        .prefix = "MAP_",
    } });
};

fn create_anonymous_mapping(addr: ?*void, len: usize, prot: Prot, flags: Flags) !*allowzero void {
    const task = scheduler.get_current_task();
    const vm = task.vm.?;

    const npage = std.math.divCeil(
        usize,
        len,
        paging.page_size,
    ) catch unreachable;

    const region = RegionSet.create_region() catch return Errno.ENOMEM;
    errdefer RegionSet.destroy_region(region) catch unreachable;

    region.flags.may_read = true;
    region.flags.may_write = true;

    region.flags.read = prot.Read or prot.Exec or prot.Write;
    region.flags.write = prot.Write;

    regions.VirtuallyContiguousRegion.init(region, .{
        .private = flags.privacy == .Private,
    });

    if (addr) |addr_value| {
        if (@as(usize, @intFromPtr(addr_value)) % paging.page_size != 0) // todo: misaligned addr
            @panic("todo");
        const addr_page = @as(usize, @intFromPtr(addr_value)) / paging.page_size;
        vm.add_region_at(region, addr_page, npage, !flags.noreplace) catch {
            if (flags.fixed)
                return Errno.EINVAL;
            vm.add_region(region, npage) catch @panic("todo");
        };
    } else {
        vm.add_region(region, npage) catch @panic("todo");
    }

    return @ptrFromInt(region.begin * paging.page_size);
}

const Params = extern struct {
    addr: ?*void,
    len: usize,
    prot: Prot,
    flags: Flags,
    fildes: i32,
    off: i64,

    pub const abi = Abi.Make(@This(), .{ .@"struct" = .{
        .name = "__mmap_params",
        .typedef = "__mmap_params_t",
        .prefix = "",
    } });
};

//void *addr, size_t len, int prot, int flags, int fildes, off_t off
pub fn do(params : *Params) !*allowzero void {
    // todo : sanitize input

    std.log.debug("{}",.{params.*});
    return if (params.flags.anonymous)
        create_anonymous_mapping(params.addr, params.len, params.prot, params.flags)
    else
        @panic("file mapping not implemented yet");
}
