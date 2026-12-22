pub const Id = 59;
const scheduler = @import("../task/scheduler.zig");
const Task = @import("../task/task.zig").TaskDescriptor;

pub fn do(uid: Task.Uid) !void {
    const task = scheduler.get_current_task();
    if (task.euid != .Root) {
        task.uid = uid;
        task.euid = uid;
        task.suid = uid;
    } else if (uid == task.uid or uid == task.suid) {
        task.euid = uid;
    } else return error.EPERM;
}

pub const name = "le setuid";
