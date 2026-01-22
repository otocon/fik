const std = @import("std");

pub fn isProcessRunning(allocator: std.mem.Allocator, process_name: []const u8) !bool {
    var child = std.process.Child.init(&.{ "pgrep", "-x", process_name }, allocator);
    child.stdout_behavior = .Ignore;
    child.stderr_behavior = .Ignore;

    const term = try child.spawnAndWait();

    return switch (term) {
        .Exited => |code| code == 0,
        else => false,
    };
}

pub fn isAnyProcessRunning(allocator: std.mem.Allocator, process_names: []const []const u8) !bool {
    for (process_names) |name| {
        if (try isProcessRunning(allocator, name)) {
            return true;
        }
    }
    return false;
}
