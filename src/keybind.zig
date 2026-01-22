const std = @import("std");

pub const Keybind = struct {
    app: []const u8,
    key: []const u8,
    action: []const u8,
    description: []const u8,
    is_running: bool,

    pub fn searchableText(self: *const Keybind, allocator: std.mem.Allocator) ![]const u8 {
        return std.fmt.allocPrint(allocator, "{s} {s} {s} {s}", .{
            self.app,
            self.key,
            self.action,
            self.description,
        });
    }

    pub fn format(
        self: *const Keybind,
        comptime _: []const u8,
        _: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        try writer.print("{s} | {s} | {s}", .{ self.app, self.key, self.description });
    }
};

pub const KeybindList = struct {
    items: std.ArrayList(Keybind),
    allocator: std.mem.Allocator,

    pub fn init(allocator: std.mem.Allocator) KeybindList {
        return .{
            .items = try std.ArrayList(Keybind).initCapacity(allocator, 0),
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *KeybindList) void {
        self.items.deinit();
    }

    pub fn append(self: *KeybindList, keybind: Keybind) !void {
        try self.items.append(keybind);
    }

    pub fn slice(self: *const KeybindList) []const Keybind {
        return self.items.items;
    }
};
