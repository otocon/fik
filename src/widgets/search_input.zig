const std = @import("std");
const vaxis = @import("vaxis");
const Key = vaxis.Key;
const theme_mod = @import("../theme.zig");

pub const SearchInput = struct {
    buffer: std.ArrayList(u8),
    cursor: usize,
    theme: theme_mod.Theme,

    pub fn init(allocator: std.mem.Allocator, theme: theme_mod.Theme) SearchInput {
        return .{
            .buffer = std.ArrayList(u8).initCapacity(allocator, 0) catch unreachable,
            .cursor = 0,
            .theme = theme,
        };
    }

    pub fn deinit(self: *SearchInput, allocator: std.mem.Allocator) void {
        self.buffer.deinit(allocator);
    }

    pub fn getText(self: *const SearchInput) []const u8 {
        return self.buffer.items;
    }

    pub fn handleInput(self: *SearchInput, allocator: std.mem.Allocator, key: vaxis.Key) bool {
        if (key.matches(Key.backspace, .{})) {
            if (self.cursor > 0) {
                _ = self.buffer.orderedRemove(self.cursor - 1);
                self.cursor -= 1;
                return true;
            }
        } else if (key.matches(Key.delete, .{})) {
            if (self.cursor < self.buffer.items.len) {
                _ = self.buffer.orderedRemove(self.cursor);
                return true;
            }
        } else if (key.matches(Key.left, .{})) {
            if (self.cursor > 0) {
                self.cursor -= 1;
            }
        } else if (key.matches(Key.right, .{})) {
            if (self.cursor < self.buffer.items.len) {
                self.cursor += 1;
            }
        } else if (key.matches(Key.home, .{})) {
            self.cursor = 0;
        } else if (key.matches(Key.end, .{})) {
            self.cursor = self.buffer.items.len;
        } else if (key.matches('a', .{ .ctrl = true })) {
            self.cursor = 0;
        } else if (key.matches('e', .{ .ctrl = true })) {
            self.cursor = self.buffer.items.len;
        } else if (key.matches('u', .{ .ctrl = true })) {
            self.buffer.clearRetainingCapacity();
            self.cursor = 0;
            return true;
        } else if (key.text) |text| {
            self.buffer.insertSlice(allocator, self.cursor, text) catch return false;
            self.cursor += text.len;
            return true;
        }
        return false;
    }

    pub fn render(self: *const SearchInput, win: vaxis.Window) void {
        const prompt = "Search: ";
        const prompt_style: vaxis.Style = .{
            .fg = self.theme.prompt,
            .bg = self.theme.background,
        };
        const text_style: vaxis.Style = .{
            .fg = self.theme.foreground,
            .bg = self.theme.background,
        };

        var col: usize = 0;

        // Render prompt
        for (prompt) |c| {
            win.writeCell(@intCast(col), 0, .{
                .char = .{ .grapheme = &[_]u8{c}, .width = 1 },
                .style = prompt_style,
            });
            col += 1;
        }

        // Render input text
        for (self.buffer.items) |c| {
            win.writeCell(@intCast(col), 0, .{
                .char = .{ .grapheme = &[_]u8{c}, .width = 1 },
                .style = text_style,
            });
            col += 1;
        }

        // Show cursor
        const cursor_col = prompt.len + self.cursor;
        win.showCursor(@intCast(cursor_col), 0);
    }
};
