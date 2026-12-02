-- lvim-space.pack: what this plugin takes from other plugins. lvim-pack installs `requires` and loads them first; `optional` is used
-- when it happens to be there and is never installed for this plugin's sake.
---@module "lvim-space.pack"

return {
    requires = {
        "lvim-tech/lvim-fuzzy-picker",
        "lvim-tech/lvim-ui",
        "lvim-tech/lvim-utils",
        "kkharji/sqlite.lua",
    },
    optional = {
        "lvim-tech/lvim-msgarea",
        "lvim-tech/lvim-pack",
    },
}
