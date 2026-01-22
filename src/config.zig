const std = @import("std");
const toml = @import("toml");

pub const PluginConfig = struct {
    enabled: bool = true,
    config_paths: ?[]const []const u8 = null,
};

pub const Config = struct {
    theme: []const u8 = "dark",
    case_sensitive: bool = false,
    plugins: struct {
        vim: PluginConfig = .{},
        yazi: PluginConfig = .{},
    } = .{},

    pub fn isDarkTheme(self: *const Config) bool {
        return std.mem.eql(u8, self.theme, "dark");
    }
};

pub fn load(allocator: std.mem.Allocator) !Config {
    const home = std.posix.getenv("HOME") orelse return Config{};
    const config_path = try std.fs.path.join(allocator, &.{ home, ".config", "fik", "config.toml" });
    defer allocator.free(config_path);

    const file = std.fs.openFileAbsolute(config_path, .{}) catch |err| switch (err) {
        error.FileNotFound => return Config{},
        else => return err,
    };
    defer file.close();

    const content = try file.readToEndAlloc(allocator, 1024 * 1024);
    defer allocator.free(content);

    const result = toml.parse(Config, allocator, content) catch return Config{};
    defer result.deinit();
    return result;
}
