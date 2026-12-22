pub const Id = 65;
const scheduler = @import("../task/scheduler.zig");
const Task = @import("../task/task.zig").TaskDescriptor;

pub fn do(rgid: Task.Gid, egid: Task.Gid, sgid: Task.Gid) !void {
    const task = scheduler.get_current_task();
    const is_privileged = task.euid == .Root;
    const can_set_sgid = is_privileged or (sgid != task.gid and sgid != task.egid and sgid != task.sgid);
    const can_set_rgid = is_privileged or (rgid != task.gid and rgid != task.egid and rgid != task.sgid);
    const can_set_egid = is_privileged or (egid != task.gid and egid != task.egid and egid != task.sgid);
    if ((rgid != .Invalid and !can_set_rgid) or (egid != .Invalid and !can_set_egid) or (sgid != .Invalid and !can_set_sgid)) {
        return error.EPERM;
    }
    if (rgid != .Invalid) {
        task.gid = rgid;
    }
    if (egid != .Invalid) {
        task.egid = egid;
    }
    if (sgid != .Invalid) {
        task.sgid = sgid;
    }
}
