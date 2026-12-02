-- lvim-space.health: :checkhealth lvim-space
--
-- Validates the runtime lvim-space depends on: a recent Neovim, the sqlite.lua persistence backend
-- (hard requirement — it is the session store), the three chassis plugins the UI renders through
-- (lvim-utils cursor/palette, lvim-ui surface, lvim-picker), a writable save directory, and a coherent `ui.mode`
-- (config default + the session layout token). The area dock
-- additionally wants the lvim-utils msgarea zone enabled — without it the panel falls back to growing
-- 'cmdheight', so we warn rather than fail.
--
---@module "lvim-space.health"

local M = {}

---Run the lvim-space health checks. Auto-discovered by `:checkhealth lvim-space`.
function M.check()
    local health = vim.health
    health.start("lvim-space")

    -- Neovim version --------------------------------------------------------
    -- 0.12: what the chassis this plugin renders through (lvim-utils, lvim-ui, lvim-picker) requires.
    if vim.fn.has("nvim-0.12") == 1 then
        health.ok("Neovim >= 0.12")
    else
        health.error("Neovim >= 0.12 is required (lvim-utils / lvim-ui / lvim-picker need it)")
    end

    -- Persistence backend (hard requirement) --------------------------------
    local ok_db = pcall(require, "sqlite.db")
    local ok_tbl = pcall(require, "sqlite.tbl")
    if ok_db and ok_tbl then
        health.ok("sqlite.lua found (session persistence backend)")
    else
        health.error("sqlite.lua not found — install kkharji/sqlite.lua; without it no state can be stored")
    end

    -- The UI chassis: THREE plugins, each reported under its own name so a missing one is named as the
    -- thing to install (the surface is lvim-ui's, the finder is lvim-picker's, the cursor/palette are
    -- lvim-utils'). `lvim-picker` pulls `lvim-fuzzy`; a load error there is reported as the picker's.
    local missing = false
    for _, dep in ipairs({
        { "lvim-utils.cursor", "lvim-utils", "palette, highlight, cursor hiding" },
        { "lvim-ui.surface", "lvim-ui", "the panel surface, preview, input" },
        { "lvim-picker", "lvim-picker", "the file search and the / filter (needs lvim-fuzzy)", "lvim-fuzzy-picker" },
    }) do
        local ok, err = pcall(require, dep[1])
        if ok then
            health.ok(("%s found (%s)"):format(dep[2], dep[3]))
        else
            missing = true
            local why = tostring(err):match("^[^\n]*") or ""
            health.error(
                ("%s not loadable — %s; install lvim-tech/%s (%s)"):format(dep[2], dep[3], dep[4] or dep[2], why)
            )
        end
    end

    -- The checks below load the plugin's config, which requires the chassis.
    if missing then
        return
    end
    local config = require("lvim-space.config")
    local state = require("lvim-space.api.state")

    -- Save directory writable ----------------------------------------------
    local save = config.save and vim.fn.expand(config.save) or nil
    if not save then
        health.warn("config.save is unset — nowhere to store the session database")
    else
        local exists = vim.fn.isdirectory(save) == 1
        if not exists then
            -- The plugin creates it on first write; report the parent's writability instead.
            local parent = vim.fn.fnamemodify(save, ":h")
            if vim.fn.filewritable(parent) == 2 then
                health.ok("save dir parent writable: " .. parent .. " (will be created on first save)")
            else
                health.warn("save dir does not exist and its parent is not writable: " .. save)
            end
        elseif vim.fn.filewritable(save) == 2 then
            health.ok("save dir writable: " .. save)
        else
            health.error("save dir is not writable: " .. save)
        end
    end

    -- Remote (SSH) projects --------------------------------------------------
    -- Optional: only projects whose path is `ssh://…` need it, so its absence is information, not a fault.
    local ok_ssh, ssh = pcall(require, "lvim-space.core.ssh")
    if ok_ssh and ssh.supported() then
        if vim.fn.executable(ssh.exe) == 1 then
            health.ok("remote projects available (':connect ssh://' and the ssh client found)")
        else
            health.warn("':connect ssh://' is available but no `ssh` executable is — remote projects cannot open")
        end
    else
        health.info("this Neovim has no ':connect ssh://' — remote (ssh://) projects cannot be opened")
    end

    -- UI mode + area-zone coherence ----------------------------------------
    -- The EFFECTIVE layout is what the panel actually opens in: the session override (the `:LvimSpace …
    -- area|bottom|float` token) wins over `config.ui.mode`. Report both, so a user who typed a token once
    -- and forgot can see why the panel is not where the config says.
    local mode = config.ui and config.ui.mode or nil
    local override = state.ui_mode_override
    local valid = { area = true, float = true, bottom = true }
    if valid[mode] then
        health.ok("ui.mode = '" .. mode .. "'")
        if override then
            if valid[override] then
                health.ok("session layout override = '" .. override .. "' (from a :LvimSpace layout token)")
            else
                health.warn("session layout override = '" .. tostring(override) .. "' is invalid — ignored")
            end
        end
        mode = (valid[override] and override) or mode
        if mode == "area" then
            local ok_msg, msgarea = pcall(require, "lvim-msgarea")
            if ok_msg and msgarea.is_enabled and msgarea.is_enabled() then
                health.ok("msgarea zone enabled — area panels dock above the messages")
            else
                health.warn(
                    "ui.mode = 'area' but the lvim-utils msgarea zone is OFF — "
                        .. "panels fall back to growing 'cmdheight' (enable the zone, or use ui.mode 'float'/'bottom')"
                )
            end
        end
    else
        health.error("ui.mode = '" .. tostring(mode) .. "' is invalid — expected one of 'area' | 'float' | 'bottom'")
    end

    -- File search dependency (soft) ----------------------------------------
    local fd_bin = (config.search or ""):match("^%S+")
    if fd_bin then
        if vim.fn.executable(fd_bin) == 1 then
            health.ok("file-search command available: '" .. fd_bin .. "'")
        else
            health.warn("search command '" .. fd_bin .. "' not on PATH — :LvimSpace open search will be unavailable")
        end
    end
end

return M
