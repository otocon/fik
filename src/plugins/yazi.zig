const std = @import("std");
const toml = @import("toml");
const keybind = @import("../keybind.zig");
const Plugin = @import("plugin.zig").Plugin;
const PluginInfo = @import("plugin.zig").PluginInfo;

pub const plugin: Plugin = .{
    .info = .{
        .name = "yazi",
        .description = "Yazi file manager keybindings",
        .process_names = &.{"yazi"},
    },
    .fetchFn = fetch,
};

fn fetch(allocator: std.mem.Allocator) anyerror![]keybind.Keybind {
    var list = try std.ArrayList(keybind.Keybind).initCapacity(allocator, 0);
    errdefer list.deinit(allocator);

    // First load bundled defaults
    const bundled = @embedFile("../data/yazi_default_keymap.toml");
    try parseYaziToml(allocator, bundled, &list);

    // Then try to load user config (may override defaults)
    if (std.posix.getenv("HOME")) |home| {
        const user_config = std.fs.path.join(allocator, &.{ home, ".config", "yazi", "keymap.toml" }) catch return try list.toOwnedSlice(allocator);
        defer allocator.free(user_config);

        if (std.fs.openFileAbsolute(user_config, .{})) |file| {
            defer file.close();
            const content = file.readToEndAlloc(allocator, 10 * 1024 * 1024) catch return try list.toOwnedSlice(allocator);
            defer allocator.free(content);
            parseYaziToml(allocator, content, &list) catch {};
        } else |_| {}
    }

    return try list.toOwnedSlice(allocator);
}

const YaziKeymap = struct {
    on: toml.Value,
    run: []const u8,
    desc: ?[]const u8 = null,
};

const YaziSection = struct {
    keymap: ?[]const YaziKeymap = null,
};

const YaziConfig = struct {
    mgr: ?YaziSection = null,
    tasks: ?YaziSection = null,
    spot: ?YaziSection = null,
    pick: ?YaziSection = null,
    input: ?YaziSection = null,
    confirm: ?YaziSection = null,
    cmp: ?YaziSection = null,
    help: ?YaziSection = null,
};

fn parseYaziToml(allocator: std.mem.Allocator, content: []const u8, list: *std.ArrayList(keybind.Keybind)) !void {
    var parser = toml.Parser(toml.Table).init(allocator);
    defer parser.deinit();
    var parsed = try parser.parseString(content);
    defer parsed.deinit();

    // Parse each section that has keymap
    const sections = [_][]const u8{ "mgr", "tasks", "spot", "pick", "input", "confirm", "cmp", "help" };
    const table = parsed.value;

    for (sections) |section_name| {
        if (table.get(section_name)) |section_value| {
            if (section_value == .table) {
                if (section_value.table.get("keymap")) |keymap_value| {
                    if (keymap_value == .array) {
                        for (keymap_value.array.items) |item| {
                            if (item == .table) {
                                if (item.table.get("on")) |on_value| {
                                    if (on_value == .string) {
                                        if (item.table.get("run")) |run_value| {
                                            if (run_value == .string) {
                                                const desc_value = item.table.get("desc");
                                                const desc = if (desc_value != null and desc_value.? == .string) desc_value.?.string else run_value.string;
                                                const kb = keybind.Keybind{
                                                    .app = "yazi",
                                                    .key = on_value.string,
                                                    .action = run_value.string,
                                                    .description = desc,
                                                    .is_running = false,
                                                };
                                                try list.append(allocator, kb);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

fn formatKey(value: toml.Value) []const u8 {
    return switch (value) {
        .string => |s| s,
        .array => |arr| blk: {
            var buf: [256]u8 = undefined;
            var stream = std.io.fixedBufferStream(&buf);
            const writer = stream.writer();

            for (arr, 0..) |item, i| {
                if (i > 0) writer.writeAll(" ") catch break;
                switch (item) {
                    .string => |s| writer.writeAll(s) catch break,
                    else => {},
                }
            }

            const len = stream.pos;
            if (len > 0) {
                // Return a static buffer copy - not ideal but works for display
                break :blk buf[0..len];
            }
            break :blk "";
        },
        else => "",
    };
}
