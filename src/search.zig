const std = @import("std");
const fuzzig = @import("fuzzig");
const keybind = @import("keybind.zig");

pub const SearchResult = struct {
    keybind: *const keybind.Keybind,
    score: i32,
    highlights: []const usize,
};

pub const Searcher = struct {
    allocator: std.mem.Allocator,
    case_sensitive: bool,
    fuzzy: fuzzig.Ascii,

    pub fn init(allocator: std.mem.Allocator, case_sensitive: bool) Searcher {
        return .{
            .allocator = allocator,
            .case_sensitive = case_sensitive,
            .fuzzy = fuzzig.Ascii.init(allocator, 256, 256, .{
                .case_sensitive = case_sensitive,
            }) catch unreachable,
        };
    }

    pub fn deinit(self: *Searcher) void {
        self.fuzzy.deinit();
    }

    pub fn search(self: *Searcher, keybinds: []const keybind.Keybind, query: []const u8) ![]SearchResult {
        var results = try std.ArrayList(SearchResult).initCapacity(self.allocator, 0);
        errdefer results.deinit(self.allocator);

        if (query.len == 0) {
            // Return all keybinds with default score
            for (keybinds) |*kb| {
                try results.append(self.allocator, .{
                    .keybind = kb,
                    .score = if (kb.is_running) 1000 else 0,
                    .highlights = &.{},
                });
            }
        } else {
            for (keybinds) |*kb| {
                // Create searchable text
                var buf: [1024]u8 = undefined;
                const searchable = std.fmt.bufPrint(&buf, "{s} {s} {s}", .{
                    kb.key,
                    kb.action,
                    kb.description,
                }) catch continue;

                if (self.fuzzy.score(searchable, query)) |score| {
                    // Boost score if app is running
                    const final_score = score + @as(i32, if (kb.is_running) 1000 else 0);
                    try results.append(self.allocator, .{
                        .keybind = kb,
                        .score = final_score,
                        .highlights = &.{},
                    });
                }
            }
        }

        // Sort by score (descending)
        std.mem.sort(SearchResult, results.items, {}, struct {
            fn lessThan(_: void, a: SearchResult, b: SearchResult) bool {
                return a.score > b.score;
            }
        }.lessThan);

        return results.toOwnedSlice(self.allocator);
    }
};
