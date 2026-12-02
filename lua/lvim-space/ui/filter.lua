-- lvim-space.ui.filter: the filter of the search field over a panel's list. The rows that do not match leave
-- the list buffer and the view's line → id map is refilled IN PLACE, so every action keeps working on the row
-- under the cursor. What the panel wrote is kept whole and comes back when the field is emptied.
--
---@module "lvim-space.ui.filter"

local api = vim.api

local M = {}

---@class LvimSpaceFilterHost
---@field buf integer                     the list buffer
---@field ctx table                       the view's context (`id_list_map` is read live)
---@field spans fun(): table              the row spans the list is painted from
---@field repaint fun(spans: table)       paint the rows just written
---@field no_match string                 the row shown when nothing matches

---@type LvimSpaceFilterHost?
local host
local query = ""
---@type { lines: string[], spans: table, ids: table }?  the whole list, while a query narrows it
local full
local writing = false

---@return boolean
function M.active()
    return query ~= ""
end

---@return table  the view's line → id map
local function id_map()
    return assert(host).ctx.id_list_map
end

---@param lines string[]
---@param spans table
---@param ids table
local function write(lines, spans, ids)
    local h = assert(host)
    local map = id_map()
    for k in pairs(map) do
        map[k] = nil
    end
    for k, v in pairs(ids) do
        map[k] = v
    end
    local modifiable = vim.bo[h.buf].modifiable
    vim.bo[h.buf].modifiable = true
    api.nvim_buf_set_lines(h.buf, 0, -1, false, lines)
    vim.bo[h.buf].modifiable = modifiable
    writing = true
    h.repaint(spans)
    writing = false
end

---Keep what is in the list now: the whole of it.
local function snapshot()
    local h = assert(host)
    full = {
        lines = api.nvim_buf_get_lines(h.buf, 0, -1, false),
        spans = vim.deepcopy(h.spans()),
        ids = vim.deepcopy(id_map()),
    }
end

---The matched characters (0-based indexes) as byte ranges of the line.
---@param line string
---@param chars integer[]
---@return { [1]: integer, [2]: integer }[]
local function byte_ranges(line, chars)
    local out = {}
    for _, c in ipairs(chars) do
        out[#out + 1] = { vim.fn.byteidx(line, c), vim.fn.byteidx(line, c + 1) }
    end
    return out
end

---Write the rows of the whole list that match the query (their order is the list's own, not the matcher's).
local function narrow()
    local h, all = assert(host), assert(full)
    local matched = {}
    local items = {}
    for i, line in ipairs(all.lines) do
        items[i] = { i = i, text = line }
    end
    local found, positions = unpack(vim.fn.matchfuzzypos(items, query, { key = "text" }))
    for k, it in ipairs(found) do
        matched[it.i] = positions[k]
    end
    local lines, spans, ids = {}, {}, {}
    for i, line in ipairs(all.lines) do
        if matched[i] then
            lines[#lines + 1] = line
            -- a copy: the whole list's spans stay without the marks of this query
            local span = vim.tbl_extend("force", all.spans[i] or { c0 = 0, c1 = 0 }, {})
            span.matches = byte_ranges(line, matched[i])
            spans[#lines] = span
            ids[#lines] = all.ids[i]
        end
    end
    if #lines == 0 then
        lines = { " " .. h.no_match }
    end
    write(lines, spans, ids)
end

---A new view in the panel: nothing is filtered.
---@param new LvimSpaceFilterHost?
function M.attach(new)
    host, query, full = new, "", nil
end

---@param q string
---@return boolean changed
function M.set(q)
    if not (host and api.nvim_buf_is_valid(host.buf)) or q == query or host.ctx.is_empty then
        return false
    end
    if query == "" then
        snapshot()
    end
    query = q
    if q == "" then
        local all = assert(full)
        write(all.lines, all.spans, all.ids)
        full = nil
    else
        narrow()
    end
    return true
end

---The panel rewrote its list (a refresh, a switch, a delete) while a query narrows it: that is the new whole
---list. Scheduled — a panel hands the new line → id map to its context after the rows are painted.
function M.rewritten()
    if writing or query == "" or not host then
        return
    end
    local h = host
    vim.schedule(function()
        if host == h and query ~= "" and api.nvim_buf_is_valid(h.buf) then
            snapshot()
            narrow()
        end
    end)
end

return M
