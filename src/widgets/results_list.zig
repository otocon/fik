const std = @import("std");
const vaxis = @import("vaxis");
const theme_mod = @import("../theme.zig");
const search = @import("../search.zig");

pub const ResultsList = struct {
    selected: usize,
    scroll_offset: usize,
    results: []const search.SearchResult,
    theme: theme_mod.Theme,

    pub fn init(theme: theme_mod.Theme) ResultsList {
        return .{
            .selected = 0,
            .scroll_offset = 0,
            .results = &.{},
            .theme = theme,
        };
    }

    pub fn setResults(self: *ResultsList, results: []const search.SearchResult) void {
        self.results = results;
        self.selected = 0;
        self.scroll_offset = 0;
    }

    pub fn moveUp(self: *ResultsList) void {
        if (self.selected > 0) {
            self.selected -= 1;
            if (self.selected < self.scroll_offset) {
                self.scroll_offset = self.selected;
            }
        }
    }

    pub fn moveDown(self: *ResultsList, visible_rows: usize) void {
        if (self.selected + 1 < self.results.len) {
            self.selected += 1;
            if (self.selected >= self.scroll_offset + visible_rows) {
                self.scroll_offset = self.selected - visible_rows + 1;
            }
        }
    }

    pub fn pageUp(self: *ResultsList, visible_rows: usize) void {
        if (self.selected >= visible_rows) {
            self.selected -= visible_rows;
        } else {
            self.selected = 0;
        }
        if (self.selected < self.scroll_offset) {
            self.scroll_offset = self.selected;
        }
    }

    pub fn pageDown(self: *ResultsList, visible_rows: usize) void {
        self.selected += visible_rows;
        if (self.selected >= self.results.len) {
            self.selected = if (self.results.len > 0) self.results.len - 1 else 0;
        }
        if (self.selected >= self.scroll_offset + visible_rows) {
            self.scroll_offset = self.selected - visible_rows + 1;
        }
    }

    pub fn getSelected(self: *const ResultsList) ?*const search.SearchResult {
        if (self.results.len == 0) return null;
        return &self.results[self.selected];
    }

    pub fn render(self: *const ResultsList, win: vaxis.Window) void {
        const height = win.height;
        if (height == 0) return;

        var row: usize = 0;
        var idx = self.scroll_offset;

        while (row < height and idx < self.results.len) : ({
            row += 1;
            idx += 1;
        }) {
            const result = &self.results[idx];
            const kb = result.keybind;
            const is_selected = idx == self.selected;

            const bg_color = if (is_selected) self.theme.selected_bg else self.theme.background;
            const fg_color = if (is_selected) self.theme.selected_fg else self.theme.foreground;

            // Clear the row
            var col: usize = 0;
            while (col < win.width) : (col += 1) {
                win.writeCell(@intCast(col), @intCast(row), .{
                    .char = .{ .grapheme = " ", .width = 1 },
                    .style = .{ .bg = bg_color, .fg = fg_color },
                });
            }

            col = 0;

            // Index
            var index_buf: [8]u8 = undefined;
            const index_str = std.fmt.bufPrint(&index_buf, "[{d}] ", .{idx + 1}) catch continue;
            col = writeString(win, col, row, index_str, .{ .fg = fg_color, .bg = bg_color });

            // App name with running indicator
            const app_color = self.theme.app_name;
            if (kb.is_running) {
                col = writeString(win, col, row, "*", .{ .fg = self.theme.running_indicator, .bg = bg_color });
            }
            col = writeString(win, col, row, kb.app, .{ .fg = app_color, .bg = bg_color });
            col = writeString(win, col, row, " | ", .{ .fg = fg_color, .bg = bg_color });

            // Key with highlighting
            col = writeStringWithHighlights(win, col, row, kb.key, .{ .fg = self.theme.key, .bg = bg_color }, result.highlights, self.theme);
            col = writeString(win, col, row, " | ", .{ .fg = fg_color, .bg = bg_color });

            // Description with highlighting
            _ = writeStringWithHighlights(win, col, row, kb.description, .{ .fg = self.theme.description, .bg = bg_color }, result.highlights, self.theme);
        }
    }

    fn writeString(win: vaxis.Window, start_col: usize, row: usize, text: []const u8, style: vaxis.Style) usize {
        var col = start_col;
        for (text) |c| {
            if (col >= win.width) break;
            win.writeCell(@intCast(col), @intCast(row), .{
                .char = .{ .grapheme = &[_]u8{c}, .width = 1 },
                .style = style,
            });
            col += 1;
        }
        return col;
    }

    fn writeStringWithHighlights(win: vaxis.Window, start_col: usize, row: usize, text: []const u8, style: vaxis.Style, highlights: []const usize, theme: theme_mod.Theme) usize {
        var col = start_col;
        var highlight_idx: usize = 0;

        for (text, 0..) |c, i| {
            if (col >= win.width) break;

            var char_style = style;
            // Check if this character should be highlighted
            if (highlight_idx < highlights.len and highlights[highlight_idx] == i) {
                char_style.bg = theme.highlight_bg;
                char_style.fg = theme.highlight_fg;
                highlight_idx += 1;
            }

            win.writeCell(@intCast(col), @intCast(row), .{
                .char = .{ .grapheme = &[_]u8{c}, .width = 1 },
                .style = char_style,
            });
            col += 1;
        }
        return col;
    }
};
