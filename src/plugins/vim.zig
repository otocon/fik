const std = @import("std");
const keybind = @import("../keybind.zig");
const Plugin = @import("plugin.zig").Plugin;
const PluginInfo = @import("plugin.zig").PluginInfo;

pub const plugin: Plugin = .{
    .info = .{
        .name = "vim",
        .description = "Vim/Neovim keybindings",
        .process_names = &.{ "vim", "nvim" },
    },
    .fetchFn = fetch,
};

fn fetch(allocator: std.mem.Allocator) anyerror![]keybind.Keybind {
    var list = try std.ArrayList(keybind.Keybind).initCapacity(allocator, 0);
    errdefer list.deinit(allocator);

    const home = std.posix.getenv("HOME") orelse return try list.toOwnedSlice(allocator);

    const config_paths = [_][]const u8{
        try std.fs.path.join(allocator, &.{ home, ".vimrc" }),
        try std.fs.path.join(allocator, &.{ home, ".config", "nvim", "init.vim" }),
        try std.fs.path.join(allocator, &.{ home, ".config", "nvim", "init.lua" }),
    };

    for (config_paths) |path| {
        parseConfigFile(allocator, path, &list) catch continue;
        allocator.free(path);
    }

    return try list.toOwnedSlice(allocator);
}

fn parseConfigFile(allocator: std.mem.Allocator, path: []const u8, list: *std.ArrayList(keybind.Keybind)) !void {
    const file = std.fs.openFileAbsolute(path, .{}) catch return;
    defer file.close();
    const content = try file.readToEndAlloc(allocator, 10 * 1024 * 1024);
    defer allocator.free(content);

    if (std.mem.endsWith(u8, path, ".lua")) {
        try parseLuaKeybinds(allocator, content, list);
    } else {
        try parseVimscriptKeybinds(allocator, content, list);
    }
}

fn parseVimscriptKeybinds(allocator: std.mem.Allocator, content: []const u8, list: *std.ArrayList(keybind.Keybind)) !void {
    var lines = std.mem.splitScalar(u8, content, '\n');

    while (lines.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \t\r");
        if (trimmed.len == 0 or trimmed[0] == '"') continue;

        if (parseMapCommand(allocator, trimmed)) |kb| {
            try list.append(allocator, kb);
        }
    }
}

fn parseMapCommand(allocator: std.mem.Allocator, line: []const u8) ?keybind.Keybind {
    _ = allocator;
    const map_commands = [_][]const u8{
        "nnoremap", "nmap", "vnoremap", "vmap", "inoremap", "imap",
        "xnoremap", "xmap", "snoremap", "smap", "cnoremap", "cmap",
        "onoremap", "omap", "tnoremap", "tmap", "noremap",  "map",
    };

    var cmd_len: usize = 0;
    var mode: []const u8 = "n";

    for (map_commands) |cmd| {
        if (std.mem.startsWith(u8, line, cmd)) {
            if (line.len > cmd.len and !isWordChar(line[cmd.len])) {
                cmd_len = cmd.len;
                mode = getModeFromCommand(cmd);
                break;
            }
        }
    }

    if (cmd_len == 0) return null;

    var rest = std.mem.trim(u8, line[cmd_len..], " \t");

    // Skip options like <silent>, <buffer>, etc.
    while (rest.len > 0 and rest[0] == '<') {
        if (std.mem.indexOf(u8, rest, ">")) |end| {
            const opt = rest[0 .. end + 1];
            if (isMapOption(opt)) {
                rest = std.mem.trim(u8, rest[end + 1 ..], " \t");
                continue;
            }
        }
        break;
    }

    // Extract key sequence
    const key_end = findKeyEnd(rest);
    if (key_end == 0) return null;

    const key = rest[0..key_end];
    const action = std.mem.trim(u8, rest[key_end..], " \t");

    if (key.len == 0 or action.len == 0) return null;

    return .{
        .app = "vim",
        .key = key,
        .action = action,
        .description = formatDescription(mode, action),
        .is_running = false,
    };
}

fn getModeFromCommand(cmd: []const u8) []const u8 {
    if (cmd.len == 0) return "n";
    return switch (cmd[0]) {
        'n' => "normal",
        'v' => "visual",
        'i' => "insert",
        'x' => "visual",
        's' => "select",
        'c' => "command",
        'o' => "operator",
        't' => "terminal",
        else => "normal",
    };
}

fn isMapOption(opt: []const u8) bool {
    const options = [_][]const u8{
        "<silent>", "<buffer>", "<nowait>",  "<script>",
        "<expr>",   "<unique>", "<special>",
    };
    for (options) |o| {
        if (std.ascii.eqlIgnoreCase(opt, o)) return true;
    }
    return false;
}

fn findKeyEnd(s: []const u8) usize {
    var i: usize = 0;
    var in_angle = false;

    while (i < s.len) : (i += 1) {
        const c = s[i];
        if (c == '<') {
            in_angle = true;
        } else if (c == '>') {
            in_angle = false;
        } else if (!in_angle and (c == ' ' or c == '\t')) {
            break;
        }
    }

    return i;
}

fn isWordChar(c: u8) bool {
    return std.ascii.isAlphanumeric(c) or c == '_';
}

fn formatDescription(mode: []const u8, action: []const u8) []const u8 {
    _ = mode;
    return action;
}

fn parseLuaKeybinds(allocator: std.mem.Allocator, content: []const u8, list: *std.ArrayList(keybind.Keybind)) !void {
    var lines = std.mem.splitScalar(u8, content, '\n');

    while (lines.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \t\r");
        if (trimmed.len == 0 or std.mem.startsWith(u8, trimmed, "--")) continue;

        if (try parseLuaKeymap(allocator, trimmed)) |kb| {
            try list.append(allocator, kb);
        }
    }
}

fn parseLuaKeymap(allocator: std.mem.Allocator, line: []const u8) !?keybind.Keybind {
    _ = allocator;

    // Match vim.keymap.set('mode', 'key', ...
    const pattern = "vim.keymap.set(";
    const idx = std.mem.indexOf(u8, line, pattern) orelse return null;
    const after_call = line[idx + pattern.len ..];

    // Parse arguments
    var args = try std.ArrayList([]const u8).initCapacity(std.heap.page_allocator, 0);
    defer args.deinit(std.heap.page_allocator);

    var in_string = false;
    var string_char: u8 = 0;
    var start: usize = 0;
    var depth: usize = 0;
    var i: usize = 0;

    while (i < after_call.len) : (i += 1) {
        const c = after_call[i];

        if (in_string) {
            if (c == string_char and (i == 0 or after_call[i - 1] != '\\')) {
                in_string = false;
            }
        } else {
            if (c == '\'' or c == '"') {
                in_string = true;
                string_char = c;
            } else if (c == '(' or c == '{' or c == '[') {
                depth += 1;
            } else if (c == ')' or c == '}' or c == ']') {
                if (depth > 0) {
                    depth -= 1;
                } else {
                    // End of function call
                    if (i > start) {
                        try args.append(std.heap.page_allocator, std.mem.trim(u8, after_call[start..i], " \t,"));
                    }
                    break;
                }
            } else if (c == ',' and depth == 0) {
                args.append(std.heap.page_allocator, std.mem.trim(u8, after_call[start..i], " \t")) catch {};
                start = i + 1;
            }
        }
    }

    if (args.items.len < 3) return null;

    const mode = extractStringContent(args.items[0]);
    const key = extractStringContent(args.items[1]);

    if (key.len == 0) return null;

    var description: []const u8 = args.items[2];
    // Try to extract desc from options table
    if (args.items.len > 3) {
        const opts = args.items[3];
        if (std.mem.indexOf(u8, opts, "desc")) |desc_idx| {
            const after_desc = opts[desc_idx + 4 ..];
            if (std.mem.indexOf(u8, after_desc, "=")) |eq_idx| {
                const after_eq = std.mem.trim(u8, after_desc[eq_idx + 1 ..], " \t");
                description = extractStringContent(after_eq);
            }
        }
    }

    return .{
        .app = "vim",
        .key = key,
        .action = args.items[2],
        .description = if (description.len > 0) description else getModeFromCommand(mode),
        .is_running = false,
    };
}

fn extractStringContent(s: []const u8) []const u8 {
    const trimmed = std.mem.trim(u8, s, " \t");
    if (trimmed.len < 2) return trimmed;

    const first = trimmed[0];
    const last = trimmed[trimmed.len - 1];

    if ((first == '\'' or first == '"') and first == last) {
        return trimmed[1 .. trimmed.len - 1];
    }

    return trimmed;
}
