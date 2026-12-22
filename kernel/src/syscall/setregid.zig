pub const Id = 63;
const scheduler = @import("../task/scheduler.zig");
const Task = @import("../task/task.zig").TaskDescriptor;

pub fn do(rgid: Task.Gid, egid: Task.Gid) !void {
    const task = scheduler.get_current_task();
    const is_privileged = task.euid == .Root;
    const can_set_rgid = is_privileged or (rgid != task.gid and rgid != task.egid);
    const can_set_egid = is_privileged or (egid != task.gid and egid != task.egid and egid != task.sgid);
    if ((rgid != .Invalid and !can_set_rgid) or (egid != .Invalid and !can_set_egid)) {
        return error.EPERM;
    }
    const old_gid = task.gid;
    if (rgid != .Invalid) {
        task.gid = rgid;
    }
    if (egid != .Invalid) {
        task.egid = egid;
    }
    if (rgid != .Invalid or egid != old_gid) {
        task.sgid = task.egid;
    }
}
