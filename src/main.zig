const std = @import("std");
const App = @import("app.zig").App;
const config = @import("config.zig");
const plugin = @import("plugins/plugin.zig");

const version = "0.1.0";

const help_text =
    \\fik - Fuzzy Interactive Keybind finder
    \\
    \\Usage: fik [OPTIONS] [QUERY]
    \\
    \\Options:
    \\  -p, --plugin NAME   Filter to specific plugin (vim, yazi)
    \\  -l, --list          List enabled plugins
    \\  -h, --help          Print help
    \\  -v, --version       Print version
    \\
    \\Keybindings in TUI:
    \\  Up/Down, Ctrl-k/j   Navigate results
    \\  PageUp/PageDown     Navigate by page
    \\  Enter               Select and quit
    \\  Escape, Ctrl-c      Quit
    \\
;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    var filter_plugin: ?[]const u8 = null;
    var initial_query: ?[]const u8 = null;
    var show_help = false;
    var show_version = false;
    var list_plugins = false;

    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        const arg = args[i];

        if (std.mem.eql(u8, arg, "-h") or std.mem.eql(u8, arg, "--help")) {
            show_help = true;
        } else if (std.mem.eql(u8, arg, "-v") or std.mem.eql(u8, arg, "--version")) {
            show_version = true;
        } else if (std.mem.eql(u8, arg, "-l") or std.mem.eql(u8, arg, "--list")) {
            list_plugins = true;
        } else if (std.mem.eql(u8, arg, "-p") or std.mem.eql(u8, arg, "--plugin")) {
            i += 1;
            if (i < args.len) {
                filter_plugin = args[i];
            } else {
                std.debug.print("Error: --plugin requires an argument\n", .{});
                std.process.exit(1);
            }
        } else if (!std.mem.startsWith(u8, arg, "-")) {
            initial_query = arg;
        } else {
            std.debug.print("Unknown option: {s}\n", .{arg});
            std.process.exit(1);
        }
    }

    if (show_help) {
        std.debug.print("{s}", .{help_text});
        return;
    }

    if (show_version) {
        std.debug.print("fik {s}\n", .{version});
        return;
    }

    if (list_plugins) {
        try listPlugins();
        return;
    }

    // Validate plugin filter
    if (filter_plugin) |name| {
        if (plugin.getPluginByName(name) == null) {
            std.debug.print("Unknown plugin: {s}\n", .{name});
            std.debug.print("Available plugins: ", .{});
            for (plugin.all_plugins, 0..) |p, idx| {
                if (idx > 0) std.debug.print(", ", .{});
                std.debug.print("{s}", .{p.info.name});
            }
            std.debug.print("\n", .{});
            std.process.exit(1);
        }
    }

    // Run the TUI
    const cfg = config.Config{};
    var app = try App.init(allocator, cfg, initial_query, filter_plugin);
    defer app.deinit();

    try app.run();
}

fn listPlugins() !void {
    std.debug.print("Available plugins:\n\n", .{});

    for (plugin.all_plugins) |p| {
        std.debug.print("  {s}\n", .{p.info.name});
        std.debug.print("    {s}\n", .{p.info.description});
        std.debug.print("    Processes: ", .{});
        for (p.info.process_names, 0..) |name, idx| {
            if (idx > 0) std.debug.print(", ", .{});
            std.debug.print("{s}", .{name});
        }
        std.debug.print("\n\n", .{});
    }
}
