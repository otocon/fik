const vaxis = @import("vaxis");

pub const Color = vaxis.Cell.Color;

pub const Theme = struct {
    background: Color,
    foreground: Color,
    app_name: Color,
    key: Color,
    description: Color,
    match_highlight: Color,
    selected_bg: Color,
    selected_fg: Color,
    prompt: Color,
    running_indicator: Color,
    highlight_bg: Color,
    highlight_fg: Color,
};

// Catppuccin Mocha (Dark)
pub const dark: Theme = .{
    .background = Color{ .rgb = [3]u8{ 0x1e, 0x1e, 0x2e } }, // #1e1e2e
    .foreground = Color{ .rgb = [3]u8{ 0xcd, 0xd6, 0xf4 } }, // #cdd6f4
    .app_name = Color{ .rgb = [3]u8{ 0x89, 0xb4, 0xfa } }, // #89b4fa (blue)
    .key = Color{ .rgb = [3]u8{ 0xf9, 0xe2, 0xaf } }, // #f9e2af (yellow)
    .description = Color{ .rgb = [3]u8{ 0xa6, 0xad, 0xc8 } }, // #a6adc8 (subtext0)
    .match_highlight = Color{ .rgb = [3]u8{ 0xf3, 0x8b, 0xa8 } }, // #f38ba8 (red)
    .selected_bg = Color{ .rgb = [3]u8{ 0x31, 0x32, 0x44 } }, // #313244 (surface0)
    .selected_fg = Color{ .rgb = [3]u8{ 0xcd, 0xd6, 0xf4 } }, // #cdd6f4
    .prompt = Color{ .rgb = [3]u8{ 0xa6, 0xe3, 0xa1 } }, // #a6e3a1 (green)
    .running_indicator = Color{ .rgb = [3]u8{ 0x94, 0xe2, 0xd5 } }, // #94e2d5 (teal)
    .highlight_bg = Color{ .rgb = [3]u8{ 0x45, 0x38, 0x4a } }, // #45384a (mantle with red tint)
    .highlight_fg = Color{ .rgb = [3]u8{ 0xf9, 0xe2, 0xaf } }, // #f9e2af (yellow)
};

// Catppuccin Latte (Light)
pub const light: Theme = .{
    .background = Color{ .rgb = [3]u8{ 0xef, 0xf1, 0xf5 } }, // #eff1f5
    .foreground = Color{ .rgb = [3]u8{ 0x4c, 0x4f, 0x69 } }, // #4c4f69
    .app_name = Color{ .rgb = [3]u8{ 0x1e, 0x66, 0xf5 } }, // #1e66f5 (blue)
    .key = Color{ .rgb = [3]u8{ 0xdf, 0x8e, 0x1d } }, // #df8e1d (yellow)
    .description = Color{ .rgb = [3]u8{ 0x6c, 0x6f, 0x85 } }, // #6c6f85 (subtext0)
    .match_highlight = Color{ .rgb = [3]u8{ 0xd2, 0x00, 0x00 } }, // #d20000 (red)
    .selected_bg = Color{ .rgb = [3]u8{ 0xcc, 0xd0, 0xda } }, // #ccd0da (surface0)
    .selected_fg = Color{ .rgb = [3]u8{ 0x4c, 0x4f, 0x69 } }, // #4c4f69
    .prompt = Color{ .rgb = [3]u8{ 0x40, 0xa0, 0x2b } }, // #40a02b (green)
    .running_indicator = Color{ .rgb = [3]u8{ 0x17, 0x99, 0x99 } }, // #179999 (teal)
    .highlight_bg = Color{ .rgb = [3]u8{ 0xdc, 0x8a, 0x78 } }, // #dc8a78 (peach)
    .highlight_fg = Color{ .rgb = [3]u8{ 0x4c, 0x4f, 0x69 } }, // #4c4f69 (foreground)
};

pub fn getTheme(use_dark: bool) Theme {
    return if (use_dark) dark else light;
}
