-- lvim-space.ui.inside: what the preview shows for an entity that is not a file — what is IN it: a project's
-- workspaces, a workspace's tabs, a tab's files. Rows of the one row renderer, so they look as in their own view.
--
---@module "lvim-space.ui.inside"

local data = require("lvim-space.api.data")
local state = require("lvim-space.api.state")
local rows = require("lvim-space.ui.rows")
local iconlib = require("lvim-utils.icons")
local utils = require("lvim-space.utils")

local M = {}

---@class LvimSpaceInside
---@field title string       the bar over the preview, as a `winbar` value
---@field lines string[]
---@field spans table[]

---@param tab table  a tab record
---@return string[] paths  the files of the tab
local function tab_files(tab)
    local ok, decoded = pcall(vim.json.decode, tab.data or "{}")
    local out = {}
    for _, b in ipairs((ok and type(decoded) == "table" and decoded.buffers) or {}) do
        if type(b.filePath) == "string" and b.filePath ~= "" then
            out[#out + 1] = b.filePath
        end
    end
    return out
end

---A path as the files view names it: relative to the active project's root when it is inside it.
---@param path string
---@param root string|nil
---@return string
local function shown_path(path, root)
    local abs = vim.fn.fnamemodify(path, ":p")
    if root and vim.startswith(abs, root) and #abs > #root then
        return (abs:sub(#root + 1):gsub("^/", ""))
    end
    return vim.fn.fnamemodify(path, ":~:.")
end

---@param kind string  "project" | "workspace" | "tab": the entity under the cursor
---@param ent table    its record
---@return LvimSpaceInside
function M.of(kind, ent)
    local lines, spans = {}, {}
    ---@param text string
    ---@param type_name string
    ---@param active boolean
    ---@param path string|nil
    local function add(text, type_name, active, path)
        lines[#lines + 1], spans[#lines + 1] = rows.line(text, type_name, active, path)
    end
    local holds
    if kind == "project" then
        holds = "workspaces"
        for _, ws in ipairs(data.find_workspaces(ent.id) or {}) do
            local n = #(data.find_tabs(ws.id) or {})
            local active = ws.active == true or ws.active == 1
            add((ws.name or "???") .. utils.string.to_superscript(n), "workspace", active, nil)
        end
    elseif kind == "workspace" then
        holds = "tabs"
        for _, tab in ipairs(data.find_tabs(ent.id) or {}) do
            local active = tostring(tab.id) == tostring(state.tab_active)
            add((tab.name or "???") .. utils.string.to_superscript(#tab_files(tab)), "tab", active, nil)
        end
    else
        holds = "files"
        local project = state.project_id and data.find_project_by_id(state.project_id)
        local root = project and project.path and vim.fn.fnamemodify(project.path, ":p") or nil
        for _, path in ipairs(tab_files(ent)) do
            add(shown_path(path, root), "file", false, path)
        end
    end
    if #lines == 0 then
        lines = { " No " .. holds }
    end
    -- The icon in the bar. An IMAGE icon (lvim-icons "material") is cells whose highlight group names the image,
    -- so it keeps its group, on the bar's background; a font glyph is painted by the bar like any text.
    local glyph, ghl = rows.icon(kind, false, ent.path)
    local icon = vim.trim(glyph)
    if ghl and glyph:find("\u{10EEEE}", 1, true) then
        local group = iconlib.on_bg({ image = true, hl = ghl }, "LvimUiPeekFileIcon") or ghl
        icon = "%#" .. group .. "#" .. icon
    end
    local function esc(t)
        return (t:gsub("%%", "%%%%"))
    end
    return {
        title = "%#LvimUiPeekFileIcon# "
            .. icon
            .. "%#LvimUiPeekFileIcon# %#LvimUiPeekFile#"
            .. esc(ent.name or "???")
            .. " %#LvimUiPeekFileBar# "
            .. holds
            .. "%=",
        lines = lines,
        spans = spans,
    }
end

return M
