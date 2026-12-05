-- lvim-space.ui.search: file search, a THIN ADAPTER over the shared lvim-utils FILES picker — the SAME
-- `:LvimPicker files` finder (fzf TUI backend with a real-Neovim preview + coloured ft devicons, Lua fallback
-- otherwise), embedded in lvim-space's configured zone (`config.ui.mode` → area | float | bottom) so it docks
-- exactly where the panels do instead of opening a separate window. The candidate set is the picker's own
-- file list (`config.picker.source` in lvim-utils) run in the cwd — which lvim-space pins to the active
-- project root on project load, so the listing is project-scoped. ON SELECT it reuses the existing
-- data/session flow to open the file in the editor AND add it to the active tab (persisted) — the exact
-- behaviour of the old custom search panel. The split keys (`<C-v>` / `<C-x>`) open the selection in a
-- vertical / horizontal split. The picker owns matching, preview and rendering.
--
---@module "lvim-space.ui.search"

local config = require("lvim-space.config")
local notify = require("lvim-space.api.notify")
local state = require("lvim-space.api.state")
local data = require("lvim-space.api.data")
local session = require("lvim-space.core.session")
local ui = require("lvim-space.ui")
local picker = require("lvim-picker")

--- The badge before the query: the search glyph as an IMAGE where lvim-icons shows its UI icons as images ("material"
--- mode), on the picker's own prompt tint (an image group carries only the image id, so a group with the id and the
--- badge's background is made); the plain glyph on the tint otherwise. Then the gap on the input tint.
---@return table chunks
local function search_prompt()
    local glyph = ((config.ui or {}).icons or {}).search or "󰍉"
    local text, img_hl = require("lvim-space.ui.rows").image_cells(glyph, "LvimUiPickerPrompt")
    if img_hl then
        local ig = vim.api.nvim_get_hl(0, { name = img_hl, link = false })
        local pb = vim.api.nvim_get_hl(0, { name = "LvimUiPickerPrompt", link = false })
        vim.api.nvim_set_hl(0, "LvimSpaceSearchBadge", { fg = ig.fg, bg = pb.bg })
        -- space + image (2 cells) + space = 4 cells: the typed text starts where the names of the rows below do
        -- (their space, their icon of 2 cells, a space) — so NO gap on the input tint after it
        return { { " ", "LvimUiPickerPrompt" }, { text, "LvimSpaceSearchBadge" }, { " ", "LvimUiPickerPrompt" } }
    end
    -- a font glyph is one cell: the badge is 3, and one cell of the input tint makes it the same 4
    return { { " " .. glyph .. " ", "LvimUiPickerPrompt" }, { " ", "LvimUiPickerInput" } }
end

local M = {}

--- The search badge, for the field over a panel's list as well.
M.prompt = search_prompt

---Open the selected file in the best non-plugin editor window AND add it to the active tab's buffer list,
---persisting the change — preserving the legacy search on-select behaviour 1:1 (open + record + save), via
---the existing data / session functions. No panel is opened.
---@param path string|nil Absolute path of the chosen file.
local function select_file(path)
    if not path or vim.trim(path) == "" then
        notify.error(state.lang.FILE_PATH_NOT_FOUND or "Cannot find path for selected file")
        return
    end
    if vim.fn.filereadable(path) ~= 1 then
        notify.error(state.lang.FILE_NOT_READABLE or "File is not readable")
        return
    end

    -- `bufadd` only — the window below loads it. Pre-loading with `bufload` and then displaying the buffer
    -- flags it `modified` without a single edit (see the note in ui/files.lua's open path).
    local bufnr = vim.fn.bufadd(path)

    -- Pick a real (non-plugin, non-floating) editor window to load the file into; fall back to `:edit`.
    local cur_win = vim.api.nvim_get_current_win()
    ---@type integer?
    local target = cur_win
    if ui.is_plugin_window(cur_win) or vim.api.nvim_win_get_config(cur_win).relative ~= "" then
        target = nil
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            if vim.api.nvim_win_get_config(w).relative == "" and not ui.is_plugin_window(w) then
                target = w
                break
            end
        end
    end
    if target and vim.api.nvim_win_is_valid(target) then
        vim.api.nvim_win_set_buf(target, bufnr)
    else
        -- Wrapped: `vim.cmd` is a callable TABLE, which `pcall`'s `fun` parameter does not accept.
        pcall(function()
            vim.cmd("edit " .. vim.fn.fnameescape(path))
        end)
    end
    -- (the former `session.save_window_context` guard was dead — the core session module exports no such
    -- function; the real-window selection above already covers the "load into the right window" intent.)

    -- Record the file in the active tab (persisted) when it is not already there.
    local tab = data.find_tab_by_id(state.tab_active, state.workspace_id)
    if tab then
        local ok, tdata = pcall(vim.json.decode, tab.data or "{}")
        if not ok or type(tdata) ~= "table" then
            tdata = {}
        end
        tdata.buffers = tdata.buffers or {}
        local exists = false
        for _, buf in ipairs(tdata.buffers) do
            if buf.filePath == path then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(tdata.buffers, { filePath = path, bufnr = bufnr })
            data.update_tab_data(state.tab_active, vim.json.encode(tdata), state.workspace_id)
            session.save_current_state(state.tab_active, true)
        end
    end
    notify.info(state.lang.SEARCH_FILE_OPENED or "File opened successfully.")
end

---Open the selected file in a split (no tab mutation — matching the legacy split-open keys).
---@param split_cmd "vsplit"|"split" The Vim split command.
---@param path string|nil Absolute path of the chosen file.
local function open_in_split(split_cmd, path)
    if not path or vim.trim(path) == "" then
        notify.error(state.lang.FILE_PATH_NOT_FOUND or "Cannot find path for selected file")
        return
    end
    if vim.fn.filereadable(path) ~= 1 then
        notify.error(state.lang.FILE_NOT_READABLE or "File is not readable")
        return
    end
    -- Wrapped: `vim.cmd` is a callable TABLE, which `pcall`'s `fun` parameter does not accept.
    local ok = pcall(function()
        vim.cmd(split_cmd .. " " .. vim.fn.fnameescape(path))
    end)
    if split_cmd == "vsplit" then
        if ok then
            notify.info(state.lang.FILE_OPENED_VERTICAL or "File opened in vertical split")
        else
            notify.error(state.lang.FILE_OPEN_VERTICAL_FAILED or "Failed to open file in vertical split")
        end
    else
        if ok then
            notify.info(state.lang.FILE_OPENED_HORIZONTAL or "File opened in horizontal split")
        else
            notify.error(state.lang.FILE_OPEN_HORIZONTAL_FAILED or "Failed to open file in horizontal split")
        end
    end
end

---Resolve a picker item's path to an absolute path. The files picker emits paths relative to the cwd (fd
---`--strip-cwd-prefix`); lvim-space pins the cwd to the active project root, so `:p` absolutises correctly.
---@param item table|nil The confirmed/acted picker item (`{ path = <relative path> }`).
---@return string|nil abs Absolute path, or nil when the item carries none.
local function item_abs(item)
    if not (item and item.path and vim.trim(item.path) ~= "") then
        return nil
    end
    return vim.fn.fnamemodify(item.path, ":p")
end

---Open the file-search picker: the shared `:LvimPicker files` finder, embedded in lvim-space's zone. Requires
---an active project, workspace and tab (the same preconditions as the legacy panel). Releases any open
---lvim-space panel first so the picker takes the shared area zone cleanly.
---@param opts? { on_back?: fun() }  `on_back` re-opens the panel the search was launched from when the picker
---  is DISMISSED (Esc/abort with no selection), so the search behaves like a sub-panel you can step back out of.
M.init = function(opts)
    opts = opts or {}
    if not state.project_id then
        notify.error(state.lang.PROJECT_NOT_ACTIVE or "No active project")
        return
    end
    if not state.workspace_id then
        notify.error(state.lang.WORKSPACE_NOT_ACTIVE or "No active workspace")
        return
    end
    if not state.tab_active then
        notify.error(state.lang.TAB_NOT_ACTIVE or "No active tab")
        return
    end

    local picker_opts = {
        title = state.lang.SEARCH or "Search",
        layout = config.ui.mode,
        -- the badge before the query: a search glyph on the picker's own prompt tint (its default pointer is not shown
        -- by this finder), then the gap on the input tint
        prompt = search_prompt(),
        -- ONE-SHOT: our on_confirm/on_cancel step BACK to the launching panel, so the finder MUST close on select.
        -- `area` globally sets `auto_hide = false` (a finder stays open on file-open and restarts in place) — that
        -- fights lvim-space, which reopens its panel in the same zone right after. Force `auto_hide = true` for THIS
        -- open (a documented per-call geometry override) so the fzf backend takes the normal close path, not
        -- keep-open; the Lua backend already closes before the callback. No effect off area/bottom.
        force = { area = { auto_hide = true }, bottom = { auto_hide = true } },
        -- Our on_confirm/on_cancel/<BS> re-open the launching panel in the SAME area zone. Ask the finder to run
        -- that callback BEFORE closing itself: the panel's `surface.open` then evicts the finder in the background
        -- (after the panel's windows already hold focus), so closing the finder steals no focus to the editor —
        -- no inactive→active→inactive flip of the editor's focus-dependent highlights (the last "backdrop tremble"
        -- on the way back). The finder's own close afterwards is a no-op (already evicted).
        replace_before_close = true,
        start_in_list = false, -- a search the person asked for: type at once
        on_confirm = function(item)
            local abs = item_abs(item)
            if abs then
                select_file(abs)
            end
            if opts.on_back then
                opts.on_back()
            end
        end,
        -- Dismissed (Esc/abort, no pick) → step BACK to the panel the search was opened from. Run it
        -- SYNCHRONOUSLY: the picker's `finish` calls this inside a msgarea HANDOFF, so the picker's close and
        -- this panel re-open coalesce into one zone reflow (no flicker on the way back).
        on_cancel = opts.on_back and function()
            opts.on_back()
        end or nil,
        -- Split-open row actions. The picker binds these in the INSERT query prompt too, so they MUST be
        -- chord keys (a plain "v"/"h" would be swallowed while typing a query containing those letters) — the
        -- picker-idiomatic <C-v> / <C-x>. The panels keep their plain v/h (normal-mode, not a picker).
        keys = {
            {
                key = "<C-v>",
                name = "vsplit",
                run = function(item, close)
                    close()
                    open_in_split("vsplit", item_abs(item))
                end,
            },
            {
                key = "<C-x>",
                name = "hsplit",
                run = function(item, close)
                    close()
                    open_in_split("split", item_abs(item))
                end,
            },
            -- <BS> steps BACK to the launching panel — NORMAL mode only (`mode = "n"`), so insert-mode <BS> still
            -- edits the query. Reuses the same step-back path as a plain dismiss (close the picker, re-open the panel).
            {
                key = "<BS>",
                name = "back",
                mode = "n",
                run = function(_, close)
                    -- Re-open the panel FIRST, then close the finder: opening the panel evicts this finder in the
                    -- background (via surface.open's replace-before-close), so the finder window closes without
                    -- stealing focus to the editor (no tremble). The finder's `close()` after is idempotent. Both
                    -- run inside the picker's zone handoff → one coalesced reflow.
                    if opts.on_back then
                        opts.on_back()
                    end
                    close()
                end,
            },
        },
    }
    -- Swap the panel for the picker in ONE msgarea reflow (a "handoff") so the area zone never collapses
    -- between the close and the open — without it the editor flickers (the zone shrinks, then grows again).
    -- Off the area zone (float / bottom) there is nothing to coalesce, so just run it directly.
    local function open()
        ui.close_all() -- release any open panel so the picker takes the shared zone without stacking over it
        picker.files(picker_opts)
    end
    local ok_ma, msgarea = pcall(require, "lvim-msgarea")
    if ok_ma and msgarea.handoff and config.ui.mode == "area" and msgarea.is_enabled() then
        msgarea.handoff(open)
    else
        open()
    end
end

return M
