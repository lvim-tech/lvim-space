# LVIM SPACE - v1.3.0

**LVIM SPACE** is a Neovim plugin for advanced management of projects, workspaces, tabs, and files, featuring a visual UI, persistent sessions, NerdFont icons, and both automatic and manual save options.

https://github.com/user-attachments/assets/6c20d82b-abb5-445a-a630-2aca3adb76ae

---

[![License: BSD-3-Clause](https://img.shields.io/badge/License-BSD--3--Clause-blue.svg)](https://github.com/lvim-tech/lvim-space/blob/main/LICENSE)

## Installation

Requires Neovim >= 0.12, [sqlite.lua](https://github.com/kkharji/sqlite.lua), [lvim-utils](https://github.com/lvim-tech/lvim-utils),
[lvim-ui](https://github.com/lvim-tech/lvim-ui) and [lvim-picker](https://github.com/lvim-tech/lvim-fuzzy-picker) (which pulls
[lvim-fuzzy](https://github.com/lvim-tech/lvim-fuzzy-nvim)). Optional:
[lvim-msgarea](https://github.com/lvim-tech/lvim-msgarea) (the area dock),
[lvim-pack](https://github.com/lvim-tech/lvim-pack) (remote projects).

### lvim-installer (recommended)

Install and manage it from the LVIM package manager — open the **Plugins** tab and install / update / pin it:

```vim
:LvimInstaller plugins
```

lvim-installer installs plugins through Neovim's built-in `vim.pack`, so no external plugin manager is needed.

### Native (vim.pack)

[lvim-pack](https://github.com/lvim-tech/lvim-pack) installs and loads the required plugins by itself (from
`pack.lua`); other plugin managers do not, so list them as below.

```lua
vim.pack.add({
    { src = "https://github.com/kkharji/sqlite.lua" },
    { src = "https://github.com/lvim-tech/lvim-utils" },
    { src = "https://github.com/lvim-tech/lvim-ui" },
    { src = "https://github.com/lvim-tech/lvim-fuzzy-nvim" },
    { src = "https://github.com/lvim-tech/lvim-fuzzy-picker" },
    { src = "https://github.com/lvim-tech/lvim-space" },
})
require("lvim-space").setup({})
```

---

## Features

- **Projects**: Manage multiple projects, each with its own workspaces, tabs, and files.
- **Workspaces**: Each project can contain multiple workspaces (contexts). You can add, rename, delete, and switch workspaces.
- **Tabs**: Each workspace supports multiple tabs, each with its own window/buffer layout.
- **Files**: Tabs remember their files, window layout, and cursor positions.
- **Remote (SSH) projects**: A project path may be `ssh://[user@]host[:port]/abs/path`; opening it hands the project over to the server and runs Neovim's `:connect ssh://` (see [Remote (SSH) projects](#remote-ssh-projects)).
- **Reordering**: Move projects, workspaces, and tabs up/down to organize them exactly how you want.
- **Picker Search**: File search is the shared lvim-picker finder — fuzzy filter as you type, coloured filetype devicons, `<CR>` to open + add to the tab, `<C-v>`/`<C-x>` to open in a split. Every entity panel also has a filter field over its list (`<C-f>`, `/` or `i`) that filters the rows as you type, and a preview of the row under the cursor: a project's workspaces, a workspace's tabs, a tab's files, a file's text.
- **Session Management**: Automatically or manually save and restore the state of your workspaces, tabs, and files.
- **Dockable UI**: The panels, prompts and search render on the lvim-ui surface in one of three modes — `area` (the Emacs-style cmdline zone, default), `float` (a centred modal), or `bottom` (a bottom dock).
- **NerdFont Icons**: Visual indicators for all entities (project, workspace, tab, file, empty, etc).
- **Autosave**: Choose between automatic or manual session saving.
- **User Commands**: Full suite of commands for tab management, session control, and diagnostics.
- **API Integration**: Public API for integration with other plugins and status lines.
- **Highly Configurable**: Icons, keymaps, UI appearance, notifications, debug logging, and more.

---

## API Integration

LVIM SPACE provides a public API for integration with other plugins, status lines, and custom configurations.

```lua
local pub = require("lvim-space.pub")
```

### Available functions

| Function                   | Returns                                    | Description           |
| -------------------------- | ------------------------------------------ | --------------------- |
| `pub.get_tab_info()`       | `{ project_name, workspace_name, tabs[] }` | Full state summary    |
| `pub.get_active_tab()`     | `{ id, name }` or `nil`                    | Currently active tab  |
| `pub.get_workspace_name()` | `string` or `nil`                          | Active workspace name |
| `pub.get_project_name()`   | `string` or `nil`                          | Active project name   |
| `pub.has_project_for_cwd()` | `boolean`                                 | `true` when the cwd has a saved project (opens the DB first; safe to call early — e.g. from a dashboard `should_open` probe) |

`get_tab_info()` returns:

```lua
local info = {
    project_name = "my-project",
    workspace_name = "Workspace 1",
    tabs = {
        { id = 7, name = "Tab 1", active = true },
        { id = 8, name = "Tab 2", active = false },
    },
}
```

All functions return safe defaults (empty tables / `nil`) when the plugin has not been set up or no session is active — safe to call at any time.

**Example with tabby.nvim:**

```lua
local function get_lvim_space_tabs()
    local ok, pub = pcall(require, "lvim-space.pub")
    if not ok then
        return { project_name = "Unknown", workspace_name = "Unknown", tabs = {} }
    end
    return pub.get_tab_info()
end

local components = function()
    local comps = {}
    local lvim_data = get_lvim_space_tabs()

    for _, tab in ipairs(lvim_data.tabs or {}) do
        local hl = tab.active and active_highlight or inactive_highlight
        table.insert(comps, {
            type = "text",
            text = { "  " .. tab.name .. "  ", hl = hl },
        })
    end

    table.insert(comps, {
        type = "text",
        text = { "  " .. (lvim_data.workspace_name or "Unknown") .. "  " },
    })

    return comps
end

require("tabby").setup({ components = components })
```

---

## Keymaps

Below are the default keybindings. You can customize these in the `keymappings` section of your config.

| Context | Action           | Key         | Description                                    |
| ------- | ---------------- | ----------- | ---------------------------------------------- |
| Global  | Open panel       | `<C-Space>` | Open main lvim-space panel                     |
| Global  | Projects         | `p`         | Open projects panel                            |
| Global  | Workspaces       | `w`         | Open workspaces panel                          |
| Global  | Tabs             | `t`         | Open tabs panel                                |
| Global  | Files            | `f`         | Open files panel                               |
| Global  | Search           | `s`         | Open search panel                              |
| Action  | Add              | `a`         | Add new entity (project, workspace, tab, file) |
| Action  | Delete           | `d`         | Delete selected entity                         |
| Action  | Rename           | `r`         | Rename selected entity                         |
| Action  | Switch           | `<Space>`   | Load entity (keep panel open)                  |
| Action  | Enter/Select     | `<CR>`      | Enter entity (close panels, open deepest view) |
| Action  | Split Vertical   | `v`         | Open file in vertical split (files panel)      |
| Action  | Split Horizontal | `h`         | Open file in horizontal split (files panel)    |
| Action  | Move Up          | `K`         | Move selected entity up in order               |
| Action  | Move Down        | `J`         | Move selected entity down in order             |
| Action  | Filter           | `/`         | Type into the filter field over the list (also `<C-f>`, `i`) |
| Action  | Update Nvim      | `u`         | Remote project: connect and pick Neovim's "Update Nvim" on the server (projects panel) |
| Action  | Help             | `g?`        | The keymap **cheatsheet** (also a `help` chip on the footer bar) |
| Nav     | Sector Down      | `<C-j>`     | Descend the focus sector (list → footer bar → messages) |
| Nav     | Sector Up        | `<C-k>`     | Ascend the focus sector (footer bar → list → editor)    |

> **Note**: Keybindings are context-sensitive and apply only inside the plugin's panels.
> `<C-j>`/`<C-k>` navigate the focus sectors (the same convention as the lvim-utils picker):
> `<C-j>` drops focus into the navigable footer bar, where `h`/`l` move along the buttons and
> `<CR>`/`<Space>` fire the focused one; `<C-k>` returns focus to the list.

### Search picker keys

Inside the file-search picker (`s` / `:LvimSpace open search`):

| Key      | Description                                                  |
| -------- | ------------------------------------------------------------ |
| _typing_ | Fuzzy-filter the file list as you type                       |
| `<CR>`   | Open the file in the editor and add it to the active tab     |
| `<C-v>`  | Open the selection in a vertical split (no tab change)       |
| `<C-x>`  | Open the selection in a horizontal split (no tab change)     |
| `<Esc>`  | Cancel                                                        |

---

## User Commands

Everything is routed through a single `:LvimSpace` command with subcommands and tab-completion.

### UI

| Command                   | Description                                                                 |
| ------------------------- | --------------------------------------------------------------------------- |
| `:LvimSpace`              | Open context-aware panel (projects → workspaces → tabs → files)             |
| `:LvimSpace open [panel]` | Open a specific panel (`projects`, `workspaces`, `tabs`, `files`, `search`) |

#### Layout token

Any `:LvimSpace` invocation may carry a **layout token** — `area`, `bottom` or `float` — anywhere in its
arguments. It applies to whatever the command opens and **sticks for the rest of the session**, so the panel
keeps opening there until another token changes it. A fresh session falls back to `ui.mode` (default `area`).

```vim
:LvimSpace tabs float     " open the tabs panel as a centred modal…
:LvimSpace                " …and this one is a modal too (sticky)
:LvimSpace files area     " back to the minibuffer dock
```

`:checkhealth lvim-space` reports both the configured `ui.mode` and the active session override.

**Switching panels never rebuilds the surface.** Projects · workspaces · tabs · files are four sets of
content on ONE panel: a switch swaps the content, the title, the footer bar, the keys and (for files) the
preview in place — same window, same buffer, no flicker and no hardware-cursor flash. Only a first open or a
layout token that CHANGES the dock mode opens a new surface.

### Session

| Command           | Description                          |
| ----------------- | ------------------------------------ |
| `:LvimSpace save` | Manually save the full session state |

### Tab management

| Command                        | Description                                                  |
| ------------------------------ | ------------------------------------------------------------ |
| `:LvimSpace tab`               | Print current project / workspace / tab state to `:messages` |
| `:LvimSpace tab info`          | Same as above                                                |
| `:LvimSpace tab next`          | Switch to the next tab (wraps around)                        |
| `:LvimSpace tab prev`          | Switch to the previous tab (wraps around)                    |
| `:LvimSpace tab new [name]`    | Create a new tab; **asks** for the name when omitted (empty = auto-named) |
| `:LvimSpace tab close [id]`    | Close the specified tab (defaults to active tab)             |
| `:LvimSpace tab move-next`     | Move active tab one position forward                         |
| `:LvimSpace tab move-prev`     | Move active tab one position backward                        |
| `:LvimSpace tab goto [n]`      | Switch to tab at 1-based position `n`; **asks** when omitted  |
| `:LvimSpace tab rename [name]` | Rename the active tab; **asks** when omitted, pre-filled with the current name |

### Diagnostics

| Command                   | Description                              |
| ------------------------- | ---------------------------------------- |
| `:LvimSpace metrics`      | Show metrics report                      |
| `:LvimSpace metrics live` | Show auto-refreshing live metrics window |

---

## Configuration

Below is the full configuration with all available options and their defaults.

```lua
require("lvim-space").setup({
    -- Where the SQLite database is stored.
    save = "~/.local/share/nvim/lvim-space",

    -- Language pack to load (currently only "en" is bundled).
    lang = "en",

    -- Automatically save session state on buffer events.
    autosave = true,

    -- Automatically restore the last session on startup.
    autorestore = true,

    -- Open the files panel automatically after adding a file.
    open_panel_on_add_file = false,

    -- Remote (SSH) projects — see "Remote (SSH) projects" below.
    ssh = {
        -- How to authenticate before `:connect`:
        --   "auto"     reuse a live shared connection, else try key-based, and only
        --              when that fails open the password terminal (default)
        --   "key"      key-based only (an ssh-agent key included); never prompts
        --   "password" open the password terminal unless a shared connection is alive
        auth = "auto",
        -- Timeout (ms) for each non-interactive ssh call (0 = none).
        timeout = 30000,
        -- What the server's environment lacks, for remote Neovim and for the tools its plugin
        -- manager installs there: an XDG_RUNTIME_DIR exported without its directory (a CageFS
        -- jail), and node/npm or python3 present on the host but not on PATH (CloudLinux
        -- alt-nodejs / alt-python, nvm, mise):
        --   "ask"    offer to write one marked block in ~/.bashrc / ~/.zshenv there (default)
        --   "always" write it unasked
        --   "never"  only report it
        -- (`fix_runtime_dir`, the earlier name, is still read.)
        fix_environment = "ask",
        -- Neovim asks "Connect? Yes / Update Nvim / No" on every :connect ssh://.
        --   "first"  ask until a connect to that address is accepted, then answer Yes (default)
        --   "always" let it ask every time (`u` on a remote project picks "Update Nvim" anyway)
        --   "never"  always answer Yes
        confirm_connect = "first",
        -- Mirror every dir= plugin checkout to the server first (lvim-pack's remote_sync), so the
        -- remote Neovim runs the same code as this one. A failed mirror stops the connection.
        sync_plugins = true,
    },

    -- Shell command listing project files for the picker search (run in the
    -- project root). Requires its first token (fd by default) on PATH.
    search = "fd --type f --hidden --follow"
        .. " --exclude .git"
        .. " --exclude node_modules"
        .. " --exclude target"
        .. " --exclude build"
        .. " --exclude dist"
        .. " --exclude .next"
        .. " --exclude .nuxt"
        .. " --exclude coverage"
        .. " --exclude __pycache__"
        .. " --exclude .pytest_cache"
        .. " --exclude .venv"
        .. " --exclude venv"
        .. " --exclude .env"
        .. " --exclude .idea"
        .. " --exclude .vscode"
        .. " --exclude .egg-info"
        .. " --exclude .mypy_cache"
        .. " --exclude vendor"
        .. " --exclude .svn",

    -- -------------------------------------------------------------------------
    -- UI appearance
    -- -------------------------------------------------------------------------
    ui = {
        filetype = "lvim-space",
        title = "LVIM SPACE",
        -- Title alignment. nil (default) INHERITS the central lvim-utils
        -- `config.ui.title_pos` (default "left"); set "left" | "center" |
        -- "right" to override the placement for lvim-space alone.
        title_pos = nil,

        -- Where every panel, prompt and the search picker docks. Rendered
        -- through lvim-ui.surface:
        --   "area"   (default) the Emacs-style cmdline/minibuffer zone —
        --            hosted above the messages when the lvim-utils msgarea
        --            zone is enabled, otherwise it grows 'cmdheight'; the
        --            editor and statusline stay above it.
        --   "float"  a centred modal with a border-title.
        --   "bottom" a bar docked over the bottom rows.
        mode = "area",

        -- Where the panel title is drawn. nil (default) INHERITS the central
        -- lvim-utils `config.ui.title_line` (default "row"):
        --   "row"        a content row at the top — TITLE flush-left, item
        --                count flush-right, matching the lvim-utils pickers.
        --   "border"     the native border-title on the top border.
        --   "statusline" published to the lvim-utils chrome overlay
        --                (minibuffer style — the heirline file segments give
        --                way to the panel title while a panel is open).
        -- Set this key only to override the placement for lvim-space alone;
        -- the frame border is the single shared lvim-utils `config.ui.border`.
        title_line = nil,

        -- How the add / rename text prompt asks for a name:
        --   "cmd"   = Neovim's command-line prompt (vim.ui.input -> the lvim-hud external cmdline)
        --   "popup" = the centred, themed lvim-ui input popup
        input = "cmd",

        spacing = 2, -- padding spaces in the status/info line

        -- PICKER-PARITY ROWS. Every view (projects / workspaces / tabs / files;
        -- search IS the picker) renders through the one row renderer, so the
        -- lists read exactly like a lvim-picker list.
        --
        -- A FILE row gets a real filetype DEVICON in its own colour instead of
        -- the flat `icons.file` glyph. The glyph can then no longer mark the
        -- ACTIVE file, so the active row is painted with `rows.hl.active`.
        -- Set false to go back to the flat `icons.file` / `icons.file_active`.
        devicons = true,
        -- Icon provider + colour mode for the shared lvim-utils icon lookup
        -- (nil = its defaults), so lvim-space resolves the same glyphs, from
        -- the same source, as every other lvim-tech list.
        icon_provider = nil,
        icon_color_mode = nil,

        rows = {
            -- Odd/even striping + a stronger tint on the SELECTED row — the
            -- picker's list look. The hardware cursor is hidden in these
            -- panels, so the selection IS this tint (not 'cursorline'); turn
            -- the stripes off and 'cursorline' comes back.
            stripes = true,
            -- Every group is overridable. The defaults are the pickers' OWN
            -- list groups, so a theme change moves lvim-space and the pickers
            -- together; name your own to steer lvim-space alone.
            hl = {
                odd = "LvimUiMsgAreaRowOdd",
                even = "LvimUiMsgAreaRowEven",
                sel_odd = "LvimUiMsgAreaSelOdd",
                sel_even = "LvimUiMsgAreaSelEven",
                active = "LvimSpaceActiveRow",
            },
        },

        -- The PREVIEW panel beside the FILES list: the file under the cursor,
        -- rendered as a READ-ONLY scratch copy (the picker's file preview —
        -- not the file's own buffer, so none of its autocmds run inside the
        -- panel). It follows the cursor through the list. Files is the only
        -- entity that names a file, so it is the only view with one.
        preview = {
            enabled = true,
            side = "right", -- "right" | "left"
            width = 0.5, -- the preview's share of the editor width
            numbers = true, -- line numbers in the preview
            empty = "Nothing to preview",
        },

        icons = {
            error = " ",
            warn = " ",
            info = " ",
            -- No per-entity glyph by default: an EMPTY icon keeps the row's
            -- leading air to the single space the row renderer adds (a " "
            -- here would double it). A file row shows its filetype devicon
            -- instead (`devicons`), so these only matter with devicons = false.
            project = "",
            project_active = "",
            project_remote = "󰣀 ", -- marks a remote (ssh://) project in the list
            workspace = "",
            workspace_active = "",
            tab = "",
            tab_active = "",
            file = "",
            file_active = "",
            empty = "󰇘 ",
            pre = "󰅂 ",
        },
    },

    -- -------------------------------------------------------------------------
    -- Highlight groups
    -- -------------------------------------------------------------------------
    -- When false (default), highlight groups are defined only if the active
    -- colorscheme has not already set them — the theme takes priority.
    -- When true, lvim-space always applies its own palette-based colors,
    -- overriding anything the colorscheme may have defined.
    highlights_force = false,

    -- -------------------------------------------------------------------------
    -- Notifications
    -- -------------------------------------------------------------------------
    notify = {
        enabled = true,
        min_level = vim.log.levels.INFO, -- suppress DEBUG / TRACE messages
        title = "Lvim Space",
        timeout = 3000, -- milliseconds
    },

    -- -------------------------------------------------------------------------
    -- Debug file logging (disabled by default)
    -- -------------------------------------------------------------------------
    debug = {
        enabled = false,
        min_level = vim.log.levels.DEBUG,
        file = vim.fn.stdpath("state") .. "/lvim-space/debug.log",
    },

    -- -------------------------------------------------------------------------
    -- Metrics collection (disabled by default, opt-in)
    -- -------------------------------------------------------------------------
    metrics = {
        enabled = false,
        max_examples = 3,
        max_top_messages = 5,
        default_refresh_interval = 2, -- seconds (live window)
        auto_save_interval = 3600000, -- milliseconds (0 = off)
    },

    -- -------------------------------------------------------------------------
    -- Keymaps
    -- -------------------------------------------------------------------------
    keymappings = {
        main = "<C-Space>",
        global = {
            projects = "p",
            workspaces = "w",
            tabs = "t",
            files = "f",
            search = "s",
        },
        action = {
            -- The keymap CHEATSHEET — a CHORD, so `g` stays free as its prefix (it is in
            -- `key_control.allowed` below, or a nowait <Nop> on `g` would kill the chord).
            help = "g?",
            add = "a",
            delete = "d",
            rename = "r",
            switch = "<Space>",
            enter = "<CR>",
            update_nvim = "u", -- remote project: connect and update Nvim on the server
            split_v = "v",
            split_h = "h",
            move_down = "J",
            move_up = "K",
        },
    },

    -- Keys permitted inside plugin panels; all others are blocked. `<C-j>`/`<C-k>` are intentionally NOT
    -- listed: they belong to the surface's sector navigation, not the panel, so they fall through to the
    -- chassis. `K`/`J` are listed so the `uppercase_letters` blanket-disable does not no-op the reorder keys.
    key_control = {
        -- `g` is allowed so it can be the PREFIX of the `g?` cheatsheet chord (lvim-ui owns the prefix on
        -- the panel buffer, so a bare `g` stays inert).
        allowed = { "j", "k", "K", "J", "g" },
        explicitly_disabled = {
            "$",
            "gg",
            "G",
            "<C-d>",
            "<C-u>",
            "<Left>",
            "<Right>",
            "<Up>",
            "<Down>",
            "<Space>",
            "<BS>",
        },
        disable_categories = {
            lowercase_letters = true,
            uppercase_letters = true,
            digits = true,
        },
    },
})
```

---

## Remote (SSH) projects

A project whose path is `ssh://[user@]host[:port]/abs/path` is a **remote project**. It lives in the same
list as local projects (marked with the `ui.icons.project_remote` icon) and is added through the same
*add* prompt — type the `ssh://…` URI instead of a directory. Only the syntax (a host, an absolute path
without `~`, `.` or `..`) and the uniqueness are checked when adding; nothing is contacted.

Loading or entering a remote project:

1. saves the current session, as any project switch does;
2. writes a small request (`path` + project name) to
   `~/.local/share/nvim-remote/lvim-space/request.json` **on the server**, over ssh;
3. mirrors the plugins (`ssh.sync_plugins`, through lvim-pack's `:LvimPackRemoteSync`) so the server runs
   the same plugin code as this editor; a failed mirror withdraws the request and stops;
4. checks the server (see below), and withdraws the request if something there would stop remote-ssh;
5. runs `:connect ssh://[user@]host[:port]` (Neovim's built-in *remote-ssh*).

**The check before `:connect`.** One read-only ssh call reports what remote-ssh depends on, so a server it
cannot start on is named in one sentence instead of a stack trace from the remote Neovim:

- the platform: Linux or macOS, x86_64 or arm64;
- a writable `/tmp`, where remote-ssh puts its socket;
- without a Neovim already installed there, `curl`, `tar` and `sha256sum` (or `shasum`), which it installs
  one with;
- `XDG_RUNTIME_DIR` exported without the directory. A newer remote Neovim listens there and cannot start;
  shared hosting in a CageFS jail does this;
- the runtimes the plugin manager on the server installs language tools with: `node` / `npm` and `python3`
  with `venv`. When one is not on PATH but the host has it elsewhere (CloudLinux alt-nodejs / alt-python,
  nvm, mise), the newest suitable one is picked: the newest LTS Node.js from 18 up, the newest Python from
  3.9 up. A runtime the host does not have at all only warns which tools cannot be installed there.

What the environment needs goes into ONE block, asked first (`ssh.fix_environment`): at the top of the
login shell's startup file on the server (`~/.bashrc` for bash, `~/.zshenv` for zsh), between
`# >>> lvim-space: remote-ssh environment >>>` markers. Later needs are merged into the same block, every
line once; the block an earlier version wrote is folded into it. A second check confirms the shell reads
the file for a remote command; if it does not, nothing connects and the message says so. Declining stops
the connection only for the runtime dir, which Neovim cannot start without. Other shells are reported, not
changed;
- whether lvim-space is installed there, and new enough for remote projects. This only warns: you are
  still connected, just not moved into the project.

The Neovim started on the server (it runs with `NVIM_APPNAME=nvim-remote` and
`v:startreason == "remote-ssh"`) reads that request when lvim-space initialises, changes into the
directory, opens the matching project from **its own** database (creating it with the requested name the
first time), restores its session and deletes the request.

**Authentication** (`ssh.auth`):

- `"key"` — key-based login (including a passphrase-protected key held by `ssh-agent`). ssh never prompts;
  a failure is reported and nothing connects.
- `"password"` — unless a shared connection is already alive (`ssh -O check`), a floating terminal runs
  `ssh -o ControlMaster=yes -o ControlPath=… -o ControlPersist=10m -f -N [-p port] -- [user@]host` so you can
  type the password. Once it is up, the request and `:connect` reuse that connection, so the password is
  not asked for again.
- `"auto"` (default) — reuse a live connection; else try key-based; only if ssh itself fails (no
  connection / no authentication) fall back to the password terminal.

lvim-space's ssh commands use the **same `ControlPath` as Neovim's remote-ssh**
(`stdpath("cache")/ssh/mux_%C`), which is what lets `:connect` — which itself runs ssh with
`BatchMode=yes` and can never prompt — ride on a password-authenticated connection.

Requirements and limits:

- A Neovim that has `:connect ssh://` (a recent nightly). On an older Neovim a remote project refuses to
  open with a clear message; local projects are unaffected.
- A local `ssh` client (OpenSSH 7.6+), and whatever Neovim's remote-ssh itself needs on the server.
- remote-ssh copies your **config** to the server but not your **plugins**: lvim-space (and its
  dependencies, sqlite.lua included) must be installed there by your plugin manager for the remote half to
  act on the request. Without it you are still connected, just not moved into the project.
- The first connection to a host whose key is not yet known needs a confirmation: with `"auto"` /
  `"password"` it is asked in the terminal; with `"key"` the hand-off fails until the host is known.
- IPv6 literals and `user:password@` in the URI are not accepted.
- If `:connect` fails after the request was written, the request stays on the server and is applied by the
  next remote-ssh start on that host.

---

## UI & Appearance

- The UI renders on the shared **lvim-ui surface**. `ui.mode` selects where it docks:
  - **`area`** (default) — the Emacs-style cmdline/minibuffer zone. When the lvim-utils
    msgarea zone is enabled the panel is hosted **above** the messages (the editor and
    statusline stay in place); otherwise it falls back to growing `cmdheight`.
  - **`float`** — a centred modal with a border-title.
  - **`bottom`** — a bar docked over the bottom rows.
- Every mode draws the one shared lvim-utils frame border (`config.ui.border`). By default
  (`ui.title_line` inherits the central `"row"`) the title is a content row at the top of the
  panel — title flush-left, item count flush-right — matching the lvim-utils pickers. Set
  `ui.title_line = "border"` to move it onto the top border, or `"statusline"` to publish an
  `area` panel's title to the chrome overlay (minibuffer style).
- NerdFont icons are used everywhere for clarity.
- The hardware cursor is hidden in panels via the lvim-utils cursor module.
- Empty panels display an icon and message from your language configuration.
- State is stored in a SQLite database for reliability and speed.
- Highlight groups self-theme from the lvim-utils palette and are re-applied automatically when the colorscheme changes (they also follow a transparent theme).

---

## Manual Save

If `autosave = false`, persist the full state manually:

```
:LvimSpace save
```

---

## Requirements

- **Neovim 0.12+** (what lvim-utils, lvim-ui and lvim-picker require)
- **[sqlite.lua](https://github.com/kkharji/sqlite.lua)** — the session persistence backend (**required**; no state can be stored without it)
- **[lvim-utils](https://github.com/lvim-tech/lvim-utils)** — the colour palette, highlight binding and cursor hiding (**required**)
- **[lvim-ui](https://github.com/lvim-tech/lvim-ui)** — the panel surface, the file preview and the input popup (**required**)
- **[lvim-picker](https://github.com/lvim-tech/lvim-fuzzy-picker)** — the file search; it pulls **[lvim-fuzzy](https://github.com/lvim-tech/lvim-fuzzy-nvim)** (**required**)
- **[lvim-msgarea](https://github.com/lvim-tech/lvim-msgarea)** — the zone the `area` layout docks above (optional)
- **[lvim-pack](https://github.com/lvim-tech/lvim-pack)** — remote (SSH) projects (optional)
- **NerdFont** enabled terminal (for icons)
- **Neovim nightly with `:connect ssh://`** and an `ssh` client — only for remote (SSH) projects
- **[fd](https://github.com/sharkdp/fd)** — the default file-search command (only needed for search; everything else works without it)

> Run `:checkhealth lvim-space` to verify the runtime. The search feature needs the first token of `search` (fd by default) on your `PATH`; all other features work without it.

---

## Troubleshooting

- Run `:checkhealth lvim-space` first — it reports a missing sqlite.lua / lvim-utils / lvim-ui / lvim-picker, an unwritable save dir, an invalid `ui.mode`, an `area` mode without the msgarea zone, or a missing search command.
- If icons do not display, ensure your terminal uses a NerdFont.
- If state is not saved/restored, check your `autosave` / `autorestore` setting or run `:LvimSpace save`.
- If the area panel grows `cmdheight` instead of floating above the messages, enable the lvim-utils msgarea zone, or set `ui.mode = "float"` / `"bottom"`.
- If search returns no results, verify the `search` command (fd by default) is installed and on your `PATH`.
- For debug logging, set `debug.enabled = true` in your config — logs are written to `debug.file`.
- For bugs or feature requests, please open an issue on the GitHub repository.

### Schema migration (older databases)

`lua/lvim-space/persistence/migration.lua` is a one-off tool, not part of the plugin's startup: it brings a
`lvimspace.db` created by an older release up to the current table shape through the `sqlite3` command-line
client and prints its progress. Run it once, by hand, with Neovim closed elsewhere:

```vim
:lua require("lvim-space.persistence.migration").run()
```

It refuses to run when the data directory or the database file does not exist, and it never deletes rows.

---

## Icons

Every icon this plugin draws is a Nerd Font glyph. When [lvim-icons](https://github.com/lvim-tech/lvim-icons)
runs in `mode = "material"` and the terminal shows kitty unicode placeholders, the plugin's own UI glyphs are
drawn as images of those same glyphs, in their own colours and with their columns kept; in `nerd` and `mix`
they stay text. There is nothing to set here: the mode is lvim-icons' (`lvim-utils.icons.ui_text` does the
work).

## License

BSD 3-Clause

---

**Enjoy organized, persistent, and beautiful Neovim sessions with lvim-space!**
