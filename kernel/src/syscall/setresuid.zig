pub const Id = 64;
const scheduler = @import("../task/scheduler.zig");
const Task = @import("../task/task.zig").TaskDescriptor;

pub fn do(ruid: Task.Uid, euid: Task.Uid, suid: Task.Uid) !void {
    const task = scheduler.get_current_task();
    const is_privileged = task.euid == .Root;
    const can_set_suid = is_privileged or (suid != task.uid and suid != task.euid and suid != task.suid);
    const can_set_ruid = is_privileged or (ruid != task.uid and ruid != task.euid and ruid != task.suid);
    const can_set_euid = is_privileged or (euid != task.uid and euid != task.euid and euid != task.suid);
    if ((ruid != .Invalid and !can_set_ruid) or (euid != .Invalid and !can_set_euid) or (suid != .Invalid and !can_set_suid)) {
        return error.EPERM;
    }
    if (ruid != .Invalid) {
        task.uid = ruid;
    }
    if (euid != .Invalid) {
        task.euid = euid;
    }
    if (suid != .Invalid) {
        task.suid = suid;
    }
}
