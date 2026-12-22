const log = @import("std").log;
const tty = @import("tty/tty.zig");
const colors = @import("colors");
const screen_of_death = @import("screen_of_death.zig").screen_of_death;
const scheduler = @import("task/scheduler.zig");

pub fn kernel_log(
    comptime message_level: log.Level,
    comptime scope: anytype,
    comptime format: []const u8,
    args: anytype,
) void {
    const level_str = comptime message_level.asText();
    const scope_str = if (scope != .default) (@tagName(scope) ++ ": ") else "";
    const color = switch (message_level) {
        .debug => colors.cyan,
        .info => colors.green,
        .warn => colors.yellow,
        .err => colors.red,
    };
    const padding = 7 - level_str.len;

    const pid = if (scheduler.is_initialized()) scheduler.get_current_task().pid else 0;
    tty.printk(
        "[" ++ color ++ level_str ++ colors.reset ++ "] [{d}] " ++
            (" " ** padding) ++ scope_str ++ format ++ "\n",
        .{pid} ++ args,
    );
    tty.flush();
    if (message_level == .err and scope == .default) {
        scheduler.enter_critical();
        if (@import("build_options").ci) {
            const ci = @import("shell/ci/shell.zig");
            var packet = @import("shell/ci/packet.zig").Packet([]u8).init(ci.line.get_writer().any());

            packet.err = error.KernelPanic;
            _ = ci.line.write("\n") catch {}; // Ensure starting a new packet if we panicked in the middle of one
            packet.sendf(format, args);
            // Interrupts are off here, so nothing will drain the line for us.
            ci.line.flush_sync();

            @import("drivers/acpi/acpi.zig").power_off();
        } else if (@import("build_options").optimize != .Debug) {
            screen_of_death(format, args);
            while (true) @import("cpu.zig").halt();
        } else {
            const pic = @import("drivers/pic/pic.zig");
            pic.disable_all_irqs();
            pic.enable_irq(.Keyboard);

            for (0..scheduler.lock_depth) |_|
                scheduler.exit_critical();

            tty.get_tty().config.lflag.ECHO = false;
            tty.get_tty().config.lflag.ECHONL = false;

            @import("debug.zig").dump_current_stack_trace() catch {};

            // The scheduler has just been dismantled, so there is no input task
            // left to run the keyboard. Polling it here is what still lets the
            // backtrace above be scrolled through.
            while (true) {
                @import("cpu.zig").halt();
                @import("drivers/input/keyboard/keyboard.zig").kb_read();
            }
        }
    }
}
