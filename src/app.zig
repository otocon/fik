const std = @import("std");
const vaxis = @import("vaxis");
const Key = vaxis.Key;
const keybind = @import("keybind.zig");
const search = @import("search.zig");
const theme = @import("theme.zig");
const config = @import("config.zig");
const plugin = @import("plugins/plugin.zig");
const SearchInput = @import("widgets/search_input.zig").SearchInput;
const ResultsList = @import("widgets/results_list.zig").ResultsList;

const Event = union(enum) {
    key_press: vaxis.Key,
    mouse: vaxis.Mouse,
    winsize: vaxis.Winsize,
    focus_in,
    focus_out,
};

pub const App = struct {
    allocator: std.mem.Allocator,
    vx: vaxis.Vaxis,
    tty: vaxis.Tty,
    loop: vaxis.Loop(Event),
    current_theme: theme.Theme,
    searcher: search.Searcher,
    keybinds: []keybind.Keybind,
    search_input: SearchInput,
    results_list: ResultsList,
    search_results: []search.SearchResult,
    should_quit: bool,
    initial_query: ?[]const u8,
    filter_plugin: ?[]const u8,

    pub fn init(allocator: std.mem.Allocator, cfg: config.Config, initial_query: ?[]const u8, filter_plugin: ?[]const u8) !App {
        const current_theme = theme.getTheme(cfg.isDarkTheme());

        var vx = try vaxis.init(allocator, .{});

        var tty_buffer: [4096]u8 = undefined;
        var tty = try vaxis.Tty.init(&tty_buffer);
        errdefer tty.deinit();
        errdefer vx.deinit(allocator, tty.writer());

        var loop: vaxis.Loop(Event) = .{
            .vaxis = &vx,
            .tty = &tty,
        };
        try loop.init();
        try loop.start();

        const writer = tty.writer();

        try vx.enterAltScreen(writer);
        try vx.queryTerminal(writer, 1 * std.time.ns_per_s);

        const keybinds = try plugin.fetchAllKeybinds(allocator, filter_plugin);

        var search_input = SearchInput.init(allocator, current_theme);
        if (initial_query) |query| {
            for (query) |c| {
                _ = search_input.handleInput(allocator, .{ .codepoint = c, .text = &[_]u8{c} });
            }
        }

        return .{
            .allocator = allocator,
            .vx = vx,
            .tty = tty,
            .loop = loop,
            .current_theme = current_theme,
            .searcher = search.Searcher.init(allocator, cfg.case_sensitive),
            .keybinds = keybinds,
            .search_input = search_input,
            .results_list = ResultsList.init(current_theme),
            .search_results = &.{},
            .should_quit = false,
            .initial_query = initial_query,
            .filter_plugin = filter_plugin,
        };
    }

    pub fn deinit(self: *App) void {
        self.loop.stop();
        const writer = self.tty.writer();
        self.vx.exitAltScreen(writer) catch {};
        self.vx.deinit(self.allocator, writer);
        self.tty.deinit();
        self.search_input.deinit(self.allocator);
        self.searcher.deinit();
    }

    pub fn run(self: *App) !void {
        // Initial search
        try self.updateSearch();

        while (!self.should_quit) {
            // Handle events
            const event = self.loop.nextEvent();
            try self.handleEvent(event);

            // Render
            try self.render();
        }
    }

    fn handleEvent(self: *App, event: Event) !void {
        switch (event) {
            .key_press => |key| {
                if (key.matches('c', .{ .ctrl = true }) or key.matches('q', .{ .ctrl = true })) {
                    self.should_quit = true;
                } else if (key.matches(Key.escape, .{})) {
                    self.should_quit = true;
                } else if (key.matches(Key.enter, .{})) {
                    self.should_quit = true;
                } else if (key.matches(Key.up, .{}) or key.matches('k', .{ .ctrl = true })) {
                    self.results_list.moveUp();
                } else if (key.matches(Key.down, .{}) or key.matches('j', .{ .ctrl = true })) {
                    const visible_rows = self.getResultsHeight();
                    self.results_list.moveDown(visible_rows);
                } else if (key.matches(Key.page_up, .{})) {
                    const visible_rows = self.getResultsHeight();
                    self.results_list.pageUp(visible_rows);
                } else if (key.matches(Key.page_down, .{})) {
                    const visible_rows = self.getResultsHeight();
                    self.results_list.pageDown(visible_rows);
                } else {
                    if (self.search_input.handleInput(self.allocator, key)) {
                        try self.updateSearch();
                    }
                }
            },
            .winsize => |ws| {
                const writer = self.tty.writer();
                try self.vx.resize(self.allocator, writer, ws);
            },
            else => {},
        }
    }

    fn getResultsHeight(self: *App) usize {
        const win = self.vx.window();
        return if (win.height > 2) win.height - 2 else 1;
    }

    fn updateSearch(self: *App) !void {
        const query = self.search_input.getText();
        self.search_results = try self.searcher.search(self.keybinds, query);
        self.results_list.setResults(self.search_results);
    }

    fn render(self: *App) !void {
        const win = self.vx.window();

        // Clear with background color
        win.fill(.{
            .char = .{ .grapheme = " ", .width = 1 },
            .style = .{ .bg = self.current_theme.background, .fg = self.current_theme.foreground },
        });

        // Render search input at top
        const search_row = win.child(.{
            .x_off = 0,
            .y_off = 0,
            .width = win.width,
            .height = 1,
        });
        self.search_input.render(search_row);

        // Render separator
        if (win.height > 1) {
            var col: usize = 0;
            while (col < win.width) : (col += 1) {
                win.writeCell(@intCast(col), 1, .{
                    .char = .{ .grapheme = "-", .width = 1 },
                    .style = .{ .fg = self.current_theme.description, .bg = self.current_theme.background },
                });
            }
        }

        // Render results list
        if (win.height > 2) {
            const results_row = win.child(.{
                .x_off = 0,
                .y_off = 2,
                .width = win.width,
                .height = win.height - 2,
            });
            self.results_list.render(results_row);
        }

        const writer = self.tty.writer();
        try self.vx.render(writer);
    }
};
