const std = @import("std");
const keybind = @import("../keybind.zig");
const process = @import("../process.zig");

pub const PluginInfo = struct {
    name: []const u8,
    description: []const u8,
    process_names: []const []const u8,
};

pub const Plugin = struct {
    info: PluginInfo,
    fetchFn: *const fn (allocator: std.mem.Allocator) anyerror![]keybind.Keybind,

    pub fn fetch(self: *const Plugin, allocator: std.mem.Allocator) ![]keybind.Keybind {
        return self.fetchFn(allocator);
    }

    pub fn checkRunning(self: *const Plugin, allocator: std.mem.Allocator) !bool {
        return try process.isAnyProcessRunning(allocator, self.info.process_names);
    }
};

pub const vim_plugin = @import("vim.zig").plugin;
pub const yazi_plugin = @import("yazi.zig").plugin;

pub const all_plugins: []const *const Plugin = &.{
    &vim_plugin,
    &yazi_plugin,
};

pub fn getPluginByName(name: []const u8) ?*const Plugin {
    for (all_plugins) |p| {
        if (std.mem.eql(u8, p.info.name, name)) {
            return p;
        }
    }
    return null;
}

pub fn fetchAllKeybinds(allocator: std.mem.Allocator, filter_plugin: ?[]const u8) ![]keybind.Keybind {
    var list = try std.ArrayList(keybind.Keybind).initCapacity(allocator, 0);
    errdefer list.deinit(allocator);

    for (all_plugins) |p| {
        if (filter_plugin) |name| {
            if (!std.mem.eql(u8, p.info.name, name)) {
                continue;
            }
        }

        const is_running = try p.checkRunning(allocator);
        const keybinds = try p.fetch(allocator);

        for (keybinds) |kb| {
            try list.append(allocator, .{
                .app = kb.app,
                .key = kb.key,
                .action = kb.action,
                .description = kb.description,
                .is_running = is_running,
            });
        }
    }

    return try list.toOwnedSlice(allocator);
}
