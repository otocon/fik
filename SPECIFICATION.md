# fik - Find Keybinds

A command-line tool for fuzzy searching keybindings across multiple applications.

## Overview

`fik` aggregates keyboard shortcuts from various tools and applications, allowing users to quickly search and find the keybinding they need without searching the web or documentation.

## Problem Statement

Users working with multiple CLI tools (vim, tmux, i3, zathura, mpv, etc.) struggle to remember all keybindings. Currently, there's no tool that:
- Aggregates keybindings from multiple applications
- Provides fuzzy search across all shortcuts
- Allows easy addition of new tools without recompilation

## Features

### Core Features

1. **Fuzzy Search** - Search keybindings by action, key, or description using fuzzy matching
2. **Running Process Priority** - Keybindings for applications currently running displayed on top
3. **Indexed Results** - Display results as numbered list with app name, keybind, and description
4. **Plugin System** - Built-in plugins + user-defined plugins via config
5. **Dynamic Keybind Fetching** - Scripts fetch current keybindings (not static data)

### User Interface

- TUI with fuzzy search input field
- Results list showing: `[index] app_name | keybind | description`
- Real-time filtering as user types
- Keyboard navigation (up/down arrows, enter to copy/select)

## Technical Stack

| Component | Choice | Notes |
|-----------|--------|-------|
| Language | Zig | Single binary, fast, no runtime deps |
| Fuzzy Search | [fuzzig](https://github.com/fjebaker/fuzzig) | Smith-Waterman algorithm, fzf-inspired |
| TUI | [libvaxis](https://github.com/rockorager/libvaxis) | Modern Zig TUI, no terminfo dependency |
| Config Format | TOML | Standard Linux convention |
| Target Zig Version | 0.15.1 | Latest release when starting the project |

## Configuration

Location: `~/.config/fik/config.toml`

```toml
[settings]

# Case-sensitive search
case_sensitive = false

# Theme (default, minimal)
theme = "default"

# Built-in plugins configuration
[builtin.vim]
enabled = true

[builtin.tmux]
enabled = true

[builtin.i3]
enabled = false

[builtin.zathura]
enabled = true

[builtin.mpv]
enabled = true

# User-defined plugins
[[plugins]]
name = "my-custom-app"
check_running = "~/.config/fik/scripts/my-app-check.sh"
fetch_keybinds = "~/.config/fik/scripts/my-app-keys.sh"

[[plugins]]
name = "sway"
check_running = "/usr/local/bin/sway-running.sh"
fetch_keybinds = "/usr/local/bin/sway-keybinds.sh"
```

## Plugin System

### Script Contracts

#### check_running script
- **Input**: None
- **Output**: Exit code
  - `0` = application is running
  - Non-zero = application is not running
- **Example**: `pgrep -x vim > /dev/null`

#### fetch_keybinds script
- **Input**: None
- **Output**: JSON array to stdout
- **Format**:
```json
[
  {
    "key": "C-b c",
    "action": "new-window",
    "description": "Create a new tmux window"
  },
  {
    "key": "C-b n",
    "action": "next-window",
    "description": "Switch to next window"
  }
]
```

### Built-in Plugins

Built-in plugins ship with `fik` and include both check and fetch scripts embedded or installed alongside the binary.

| Plugin | Check Method | Fetch Method |
|--------|--------------|--------------|
| vim | `pgrep -x vim\|nvim` | Parse `~/.vimrc`, `:map` output |
| tmux | `pgrep -x tmux` | `tmux list-keys` parsing |
| i3 | `pgrep -x i3` | Parse `~/.config/i3/config` |
| sway | `pgrep -x sway` | `swaymsg -t get_binding_modes` + config |
| zathura | `pgrep -x zathura` | Parse `~/.config/zathura/zathurarc` |
| mpv | `pgrep -x mpv` | Parse `~/.config/mpv/input.conf` |

## Installation

### curl | bash Installation

```bash
curl -sSL https://raw.githubusercontent.com/<user>/fik/main/install.sh | bash
```

The install script will:
1. Detect OS and architecture
2. Download pre-built binary from GitHub releases
3. Install to `~/.local/bin/fik` (or `/usr/local/bin` with sudo)
4. Create default config at `~/.config/fik/config.toml`

### Manual Build

```bash
git clone https://github.com/<user>/fik
cd fik
zig build -Doptimize=ReleaseFast
./zig-out/bin/fik
```

## CLI Interface

```
USAGE:
    fik [OPTIONS] [QUERY]

ARGS:
    [QUERY]    Optional initial search query

OPTIONS:
    -p, --plugin NAME   Filter to specific plugin only
    -l, --list          List all enabled plugins and exit
    -h, --help          Print help
    -v, --version       Print version

EXAMPLES:
    fik                 # Interactive fuzzy search
    fik "split"         # Start with "split" query
    fik -p tmux         # Only show tmux keybindings
```

## Keybind Data Structure

```zig
const Keybind = struct {
    app: []const u8,         // e.g., "tmux"
    key: []const u8,         // e.g., "C-b c"
    action: []const u8,      // e.g., "new-window"
    description: []const u8, // e.g., "Create a new tmux window"
    
    pub fn searchText(self: Keybind) []const u8 {
        // Concatenated string for fuzzy matching
    }
};
```

## Dependencies

Add to `build.zig.zon`:

```zig
.dependencies = .{
    .fuzzig = .{
        .url = "https://github.com/fjebaker/fuzzig/archive/main.tar.gz",
        .hash = "...",
    },
    .libvaxis = .{
        .url = "https://github.com/rockorager/libvaxis/archive/main.tar.gz",
        .hash = "...",
    },
},
```

## Future Enhancements

- [ ] Daemon mode with caching for faster startup
- [ ] Standalone window/popup

## License

MIT
